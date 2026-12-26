import '../models/models.dart';
import 'app_database.dart';

typedef StoredBill = ({InvoiceDraft draft, String number, int paid, int returned});

class LookupDao {
  Future<List<Product>> products() async => (await (await AppDatabase.instance)
          .query('products', orderBy: 'name_en'))
      .map(Product.fromMap)
      .toList();

  Future<List<Customer>> customers() async =>
      (await (await AppDatabase.instance).query('customers', orderBy: 'name'))
          .map(Customer.fromMap)
          .toList();

  Future<StoredBill> bill(int id) async {
    final db = await AppDatabase.instance;
    final v =
        (await db.query('invoices', where: 'id = ?', whereArgs: [id])).single;
    final items = await db
        .query('invoice_items', where: 'invoice_id = ?', whereArgs: [id]);
    final c = await db
        .query('customers', where: 'id = ?', whereArgs: [v['customer_id']]);
    Future<int> sum(String table) async => (await db.rawQuery(
            'SELECT COALESCE(SUM(amount),0) s FROM $table WHERE invoice_id = ?',
            [id]))
        .first['s'] as int;
    final due = v['due_date'] as String?;
    return (
      draft: InvoiceDraft(
        id: id,
        customerId: v['customer_id'] as int?,
        customerName: v['customer_name'] as String,
        phone: c.isEmpty ? '' : c.first['phone'] as String,
        address: c.isEmpty ? '' : c.first['address'] as String,
        language: v['language'] as String,
        notes: v['notes'] as String,
        date: DateTime.parse(v['date'] as String),
        dueDate: due == null ? null : DateTime.parse(due),
        wholesale: v['wholesale'] == 1,
        items: items.map(InvoiceItem.fromMap).toList(),
        discountPaisa: v['discount'] as int,
        deliveryPaisa: v['delivery'] as int,
        taxBps: v['tax_bps'] as int,
      ),
      number: v['number'] as String,
      paid: await sum('payments'),
      returned: await sum('returns'),
    );
  }
}
