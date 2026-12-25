import 'package:sqflite/sqflite.dart';
import '../models/models.dart';
import 'app_database.dart';

class InvoiceDao {
  /// Creates or edits an invoice atomically. initialPaid applies to new ones.
  Future<int> save(
    InvoiceDraft d, {
    int initialPaid = 0,
    String method = 'cash',
    bool allowNegativeStock = false,
  }) async {
    d.validate();
    if (initialPaid < 0 || (d.id == null && initialPaid > d.totalPaisa)) {
      throw StateError('bad_payment');
    }
    final db = await AppDatabase.instance;
    return db.transaction((tx) async {
      final stock = <int, int>{};
      if (d.id != null) {
        if (await _sum(tx, 'returns', 'amount', d.id!) > 0) {
          throw StateError('has_returns');
        }
        final old = await tx.query('invoice_items',
            where: 'invoice_id = ?', whereArgs: [d.id]);
        for (final row in old) {
          final i = InvoiceItem.fromMap(row);
          if (i.productId != null) {
            stock[i.productId!] = (stock[i.productId!] ?? 0) + i.qtyMilli;
          }
        }
      }
      for (final i in d.items) {
        if (i.productId != null) {
          stock[i.productId!] = (stock[i.productId!] ?? 0) - i.qtyMilli;
        }
      }
      for (final e in stock.entries) {
        await _moveStock(tx, e.key, e.value, allowNegativeStock);
      }

      var customerId = d.customerId;
      final name = d.customerName.trim();
      if (customerId == null && name.isNotEmpty) {
        final found = await tx.query('customers',
            where: 'name = ? AND phone = ?', whereArgs: [name, d.phone.trim()]);
        customerId = found.isNotEmpty
            ? found.first['id'] as int
            : await tx.insert(
                'customers',
                Customer(name: name, phone: d.phone.trim(), address: d.address)
                    .toMap());
      }

      final row = <String, Object?>{
        'customer_id': customerId,
        'customer_name': name,
        'date': d.date.toIso8601String(),
        'due_date': d.dueDate?.toIso8601String(),
        'language': d.language,
        'wholesale': d.wholesale ? 1 : 0,
        'subtotal': d.subtotalPaisa,
        'discount': d.discountPaisa,
        'tax_bps': d.taxBps,
        'tax': d.taxPaisa,
        'delivery': d.deliveryPaisa,
        'total': d.totalPaisa,
        'status': InvoiceStatus.unpaid.name,
        'notes': d.notes,
      };

      final int id;
      if (d.id == null) {
        row['number'] = await _nextNumber(tx, d.date.year);
        id = await tx.insert('invoices', row);
        if (initialPaid > 0) await _insertPayment(tx, id, initialPaid, method);
      } else {
        id = d.id!;
        await tx.update('invoices', row, where: 'id = ?', whereArgs: [id]);
        await tx.delete('invoice_items',
            where: 'invoice_id = ?', whereArgs: [id]);
      }
      for (final i in d.items) {
        await tx.insert('invoice_items', i.toMap(id));
      }
      await _refreshStatus(tx, id);
      return id;
    });
  }

  Future<void> addPayment(int invoiceId, int amount, String method) async {
    final db = await AppDatabase.instance;
    await db.transaction((tx) async {
      if (amount <= 0 || amount > await _balance(tx, invoiceId)) {
        throw StateError('bad_payment');
      }
      await _insertPayment(tx, invoiceId, amount, method);
      await _refreshStatus(tx, invoiceId);
    });
  }

  /// Returns the credited amount, including a share of discount and tax.
  Future<int> returnItem(int itemId, int qtyMilli) async {
    final db = await AppDatabase.instance;
    return db.transaction((tx) async {
      final item = (await tx.query('invoice_items',
              where: 'id = ?', whereArgs: [itemId]))
          .single;
      final invoiceId = item['invoice_id'] as int;
      final inv = (await tx.query('invoices',
              where: 'id = ?', whereArgs: [invoiceId]))
          .single;
      final prev = (await tx.rawQuery(
              'SELECT COALESCE(SUM(qty),0) q FROM returns WHERE item_id = ?',
              [itemId]))
          .first['q'] as int;
      final sold = item['qty'] as int;
      if (qtyMilli <= 0 || prev + qtyMilli > sold) {
        throw StateError('bad_return_qty');
      }

      final subtotal = inv['subtotal'] as int;
      final goods = (inv['total'] as int) - (inv['delivery'] as int);
      // Cumulative rounding, so partial returns add up exactly.
      int creditFor(int q) => subtotal == 0
          ? 0
          : (BigInt.from(item['total'] as int) *
                  BigInt.from(q) *
                  BigInt.from(goods) ~/
                  (BigInt.from(sold) * BigInt.from(subtotal)))
              .toInt();
      final amount = creditFor(prev + qtyMilli) - creditFor(prev);

      await tx.insert('returns', {
        'invoice_id': invoiceId,
        'item_id': itemId,
        'qty': qtyMilli,
        'amount': amount,
        'date': DateTime.now().toIso8601String(),
      });
      final productId = item['product_id'] as int?;
      if (productId != null) await _moveStock(tx, productId, qtyMilli, true);
      await _refreshStatus(tx, invoiceId);
      return amount;
    });
  }

  Future<void> delete(int invoiceId) async {
    final db = await AppDatabase.instance;
    await db.transaction((tx) async {
      final rows = await tx.rawQuery('''
        SELECT i.product_id pid,
          i.qty - COALESCE((SELECT SUM(r.qty) FROM returns r
                            WHERE r.item_id = i.id), 0) q
        FROM invoice_items i WHERE i.invoice_id = ?''', [invoiceId]);
      for (final r in rows) {
        if (r['pid'] != null) {
          await _moveStock(tx, r['pid'] as int, r['q'] as int, true);
        }
      }
      await tx.delete('invoices', where: 'id = ?', whereArgs: [invoiceId]);
    });
  }

  /// Positive: customer owes the shop. Negative: shop owes the customer.
  Future<int> customerBalance(int customerId) async {
    final db = await AppDatabase.instance;
    final r = await db.rawQuery('''
      SELECT COALESCE(SUM(v.total
        - COALESCE((SELECT SUM(amount) FROM payments WHERE invoice_id=v.id),0)
        - COALESCE((SELECT SUM(amount) FROM returns WHERE invoice_id=v.id),0)
      ),0) b FROM invoices v WHERE v.customer_id = ?''', [customerId]);
    return r.first['b'] as int;
  }

  Future<String> _nextNumber(Transaction tx, int year) async {
    await tx.rawInsert(
        'INSERT OR IGNORE INTO counters(year,last) VALUES(?,0)', [year]);
    await tx.rawUpdate(
        'UPDATE counters SET last = last + 1 WHERE year = ?', [year]);
    final r = await tx.query('counters', where: 'year = ?', whereArgs: [year]);
    return 'INV-$year-${(r.first['last'] as int).toString().padLeft(4, '0')}';
  }

  Future<void> _moveStock(
      Transaction tx, int productId, int delta, bool allowNegative) async {
    final r = await tx.query('products',
        columns: ['stock'], where: 'id = ?', whereArgs: [productId]);
    if (r.isEmpty) return;
    final next = (r.first['stock'] as int) + delta;
    if (delta < 0 && next < 0 && !allowNegative) {
      throw StateError('low_stock');
    }
    await tx.update('products', {'stock': next},
        where: 'id = ?', whereArgs: [productId]);
  }

  Future<void> _insertPayment(
          Transaction tx, int id, int amount, String method) =>
      tx.insert('payments', {
        'invoice_id': id,
        'amount': amount,
        'method': method,
        'date': DateTime.now().toIso8601String(),
      });

  // table and column are internal constants, never user input.
  Future<int> _sum(
      Transaction tx, String table, String column, int invoiceId) async {
    final r = await tx.rawQuery(
        'SELECT COALESCE(SUM($column),0) s FROM $table WHERE invoice_id = ?',
        [invoiceId]);
    return r.first['s'] as int;
  }

  Future<int> _balance(Transaction tx, int id) async {
    final inv =
        (await tx.query('invoices', where: 'id = ?', whereArgs: [id])).single;
    return (inv['total'] as int) -
        await _sum(tx, 'payments', 'amount', id) -
        await _sum(tx, 'returns', 'amount', id);
  }

  Future<void> _refreshStatus(Transaction tx, int id) async {
    final balance = await _balance(tx, id);
    final paid = await _sum(tx, 'payments', 'amount', id);
    final status = balance <= 0
        ? InvoiceStatus.paid
        : (paid > 0 ? InvoiceStatus.partial : InvoiceStatus.unpaid);
    await tx.update('invoices', {'status': status.name},
        where: 'id = ?', whereArgs: [id]);
  }
}
