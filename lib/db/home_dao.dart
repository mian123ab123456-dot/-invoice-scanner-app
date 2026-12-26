import 'app_database.dart';

class HomeDao {
  Future<Map<String, int>> summary() async {
    final db = await AppDatabase.instance;
    final today = '${DateTime.now().toIso8601String().substring(0, 10)}%';
    final r = await db.rawQuery('''SELECT
      (SELECT COALESCE(SUM(total),0) FROM invoices WHERE date LIKE ?) sales,
      (SELECT COALESCE(SUM(amount),0) FROM payments WHERE date LIKE ?) received,
      (SELECT COALESCE(SUM(amount),0) FROM returns WHERE date LIKE ?) returned,
      (SELECT COALESCE(SUM(MAX(v.total
        - COALESCE((SELECT SUM(amount) FROM payments WHERE invoice_id=v.id),0)
        - COALESCE((SELECT SUM(amount) FROM returns WHERE invoice_id=v.id),0),
        0)),0) FROM invoices v) due''', [today, today, today]);
    return r.first.map((k, v) => MapEntry(k, v as int));
  }

  /// filter: all, scans, invoices, unpaid, returns. Newest first.
  Future<List<Map<String, Object?>>> list(String filter, String search) async {
    final db = await AppDatabase.instance;
    final like = '%${search.trim()}%';
    final out = <Map<String, Object?>>[];
    if (filter != 'scans') {
      final where = switch (filter) {
        'unpaid' => "AND v.status != 'paid'",
        'returns' => 'AND EXISTS(SELECT 1 FROM returns WHERE invoice_id=v.id)',
        _ => '',
      };
      out.addAll(await db.rawQuery(
          '''SELECT 'invoice' kind, v.id, v.number title, v.customer_name sub,
          v.date date, v.total total, v.status status FROM invoices v
          WHERE (v.number LIKE ? OR v.customer_name LIKE ?) $where
          ORDER BY v.date DESC LIMIT 100''', [like, like]));
    }
    if (filter == 'all' || filter == 'scans') {
      out.addAll(await db.rawQuery(
          '''SELECT 'scan' kind, id, name title, path, created date
          FROM documents WHERE name LIKE ? ORDER BY created DESC LIMIT 100''',
          [like]));
    }
    out.sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
    return out;
  }

  Future<void> deleteDocument(int id) async {
    final db = await AppDatabase.instance;
    await db.delete('documents', where: 'id = ?', whereArgs: [id]);
  }
}
