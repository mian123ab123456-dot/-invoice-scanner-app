/// Money is int paisa. Quantity is int thousandths (1.25 = 1250).
enum InvoiceStatus { unpaid, partial, paid }

class Product {
  final int? id;
  final String nameEn, nameUr, unit;
  final String? barcode;
  final int costPaisa, retailPaisa, wholesalePaisa;
  final int wholesaleMinMilli, stockMilli, lowStockMilli;

  const Product({
    this.id,
    required this.nameEn,
    this.nameUr = '',
    this.unit = 'pcs',
    this.barcode,
    this.costPaisa = 0,
    this.retailPaisa = 0,
    this.wholesalePaisa = 0,
    this.wholesaleMinMilli = 0,
    this.stockMilli = 0,
    this.lowStockMilli = 0,
  });

  bool get isLowStock => stockMilli <= lowStockMilli;

  Map<String, Object?> toMap() => {
        'id': id, 'name_en': nameEn, 'name_ur': nameUr, 'unit': unit,
        'barcode': (barcode?.trim().isEmpty ?? true) ? null : barcode!.trim(),
        'cost': costPaisa, 'retail': retailPaisa, 'wholesale': wholesalePaisa,
        'wholesale_min': wholesaleMinMilli, 'stock': stockMilli,
        'low_stock': lowStockMilli,
      };

  factory Product.fromMap(Map<String, Object?> m) => Product(
        id: m['id'] as int?,
        nameEn: m['name_en'] as String,
        nameUr: m['name_ur'] as String,
        unit: m['unit'] as String,
        barcode: m['barcode'] as String?,
        costPaisa: m['cost'] as int,
        retailPaisa: m['retail'] as int,
        wholesalePaisa: m['wholesale'] as int,
        wholesaleMinMilli: m['wholesale_min'] as int,
        stockMilli: m['stock'] as int,
        lowStockMilli: m['low_stock'] as int,
      );
}

class Customer {
  final int? id;
  final String name, phone, address;
  const Customer({this.id, required this.name, this.phone = '', this.address = ''});

  Map<String, Object?> toMap() =>
      {'id': id, 'name': name, 'phone': phone, 'address': address};

  factory Customer.fromMap(Map<String, Object?> m) => Customer(
        id: m['id'] as int?,
        name: m['name'] as String,
        phone: m['phone'] as String,
        address: m['address'] as String,
      );
}

class InvoiceItem {
  final int? id, productId;
  final String name, unit;
  final int qtyMilli, ratePaisa, discountPaisa;

  const InvoiceItem({
    this.id,
    this.productId,
    required this.name,
    this.unit = 'pcs',
    required this.qtyMilli,
    required this.ratePaisa,
    this.discountPaisa = 0,
  });

  int get totalPaisa => (qtyMilli * ratePaisa + 500) ~/ 1000 - discountPaisa;

  Map<String, Object?> toMap(int invoiceId) => {
        'invoice_id': invoiceId, 'product_id': productId, 'name': name,
        'unit': unit, 'qty': qtyMilli, 'rate': ratePaisa,
        'discount': discountPaisa, 'total': totalPaisa,
      };

  factory InvoiceItem.fromMap(Map<String, Object?> m) => InvoiceItem(
        id: m['id'] as int?,
        productId: m['product_id'] as int?,
        name: m['name'] as String,
        unit: m['unit'] as String,
        qtyMilli: m['qty'] as int,
        ratePaisa: m['rate'] as int,
        discountPaisa: m['discount'] as int,
      );
}

class InvoiceDraft {
  final int? id, customerId;
  final String customerName, phone, address, language, notes;
  final DateTime date;
  final DateTime? dueDate;
  final bool wholesale;
  final List<InvoiceItem> items;

  /// Discount is a fixed amount; convert a percentage before building.
  final int discountPaisa, deliveryPaisa;

  /// Basis points: 18% = 1800.
  final int taxBps;

  const InvoiceDraft({
    this.id,
    this.customerId,
    this.customerName = '',
    this.phone = '',
    this.address = '',
    this.language = 'both',
    this.notes = '',
    required this.date,
    this.dueDate,
    this.wholesale = false,
    required this.items,
    this.discountPaisa = 0,
    this.deliveryPaisa = 0,
    this.taxBps = 0,
  });

  int get subtotalPaisa => items.fold(0, (s, i) => s + i.totalPaisa);
  int get taxPaisa =>
      ((subtotalPaisa - discountPaisa) * taxBps + 5000) ~/ 10000;
  int get totalPaisa =>
      subtotalPaisa - discountPaisa + taxPaisa + deliveryPaisa;

  void validate() {
    if (items.isEmpty) throw StateError('no_items');
    for (final i in items) {
      if (i.qtyMilli <= 0 ||
          i.ratePaisa < 0 ||
          i.discountPaisa < 0 ||
          i.totalPaisa < 0) {
        throw StateError('bad_item');
      }
    }
    if (discountPaisa < 0 ||
        discountPaisa > subtotalPaisa ||
        deliveryPaisa < 0 ||
        taxBps < 0) {
      throw StateError('bad_totals');
    }
  }
}
