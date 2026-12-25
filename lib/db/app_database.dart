import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase._();
  static Future<Database>? _db;

  static Future<Database> get instance => _db ??= _open();

  static Future<void> close() async {
    final db = _db;
    _db = null;
    if (db != null) await (await db).close();
  }

  static Future<Database> _open() async => openDatabase(
        p.join(await getDatabasesPath(), 'invoice_maker.db'),
        version: 1,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          final batch = db.batch();
          for (final sql in _schema) {
            batch.execute(sql);
          }
          await batch.commit(noResult: true);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          // Version 1 is the first schema: nothing to migrate.
        },
      );

  static const _schema = [
    '''CREATE TABLE products(id INTEGER PRIMARY KEY AUTOINCREMENT,
      name_en TEXT NOT NULL, name_ur TEXT NOT NULL, unit TEXT NOT NULL,
      barcode TEXT UNIQUE, cost INTEGER NOT NULL, retail INTEGER NOT NULL,
      wholesale INTEGER NOT NULL, wholesale_min INTEGER NOT NULL,
      stock INTEGER NOT NULL, low_stock INTEGER NOT NULL)''',
    '''CREATE TABLE customers(id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL, phone TEXT NOT NULL, address TEXT NOT NULL)''',
    '''CREATE TABLE counters(year INTEGER PRIMARY KEY, last INTEGER NOT NULL)''',
    '''CREATE TABLE invoices(id INTEGER PRIMARY KEY AUTOINCREMENT,
      number TEXT NOT NULL UNIQUE,
      customer_id INTEGER REFERENCES customers(id) ON DELETE SET NULL,
      customer_name TEXT NOT NULL, date TEXT NOT NULL, due_date TEXT,
      language TEXT NOT NULL, wholesale INTEGER NOT NULL,
      subtotal INTEGER NOT NULL, discount INTEGER NOT NULL,
      tax_bps INTEGER NOT NULL, tax INTEGER NOT NULL,
      delivery INTEGER NOT NULL, total INTEGER NOT NULL,
      status TEXT NOT NULL, notes TEXT NOT NULL)''',
    '''CREATE TABLE invoice_items(id INTEGER PRIMARY KEY AUTOINCREMENT,
      invoice_id INTEGER NOT NULL REFERENCES invoices(id) ON DELETE CASCADE,
      product_id INTEGER REFERENCES products(id) ON DELETE SET NULL,
      name TEXT NOT NULL, unit TEXT NOT NULL, qty INTEGER NOT NULL,
      rate INTEGER NOT NULL, discount INTEGER NOT NULL,
      total INTEGER NOT NULL)''',
    '''CREATE TABLE payments(id INTEGER PRIMARY KEY AUTOINCREMENT,
      invoice_id INTEGER NOT NULL REFERENCES invoices(id) ON DELETE CASCADE,
      amount INTEGER NOT NULL, method TEXT NOT NULL, date TEXT NOT NULL)''',
    '''CREATE TABLE returns(id INTEGER PRIMARY KEY AUTOINCREMENT,
      invoice_id INTEGER NOT NULL REFERENCES invoices(id) ON DELETE CASCADE,
      item_id INTEGER NOT NULL REFERENCES invoice_items(id) ON DELETE CASCADE,
      qty INTEGER NOT NULL, amount INTEGER NOT NULL, date TEXT NOT NULL)''',
    '''CREATE TABLE documents(id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL, path TEXT NOT NULL, created TEXT NOT NULL)''',
    'CREATE INDEX ix_inv_customer ON invoices(customer_id)',
    'CREATE INDEX ix_inv_date ON invoices(date)',
    'CREATE INDEX ix_items_inv ON invoice_items(invoice_id)',
    'CREATE INDEX ix_pay_inv ON payments(invoice_id)',
    'CREATE INDEX ix_ret_inv ON returns(invoice_id)',
  ];
}
