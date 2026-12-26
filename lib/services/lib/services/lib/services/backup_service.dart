import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../db/app_database.dart';

class BackupService {
  // Parents come before children.
  static const _tables = [
    'products', 'customers', 'counters', 'invoices',
    'invoice_items', 'payments', 'returns', 'documents',
  ];

  Future<File> export() async {
    final db = await AppDatabase.instance;
    final tables = await db.transaction((tx) async =>
        {for (final t in _tables) t: await tx.query(t)});
    final files = <String, String>{};
    for (final row in tables['documents']!) {
      final f = File(row['path'] as String);
      if (await f.exists()) {
        files[p.basename(f.path)] = base64Encode(await f.readAsBytes());
      }
    }
    final prefs = await SharedPreferences.getInstance();
    final settings = {
      for (final k in prefs.getKeys())
        if (!k.startsWith('pin_')) k: prefs.get(k)
    };
    final dir = await getTemporaryDirectory();
    final day = DateTime.now().toIso8601String().substring(0, 10);
    return File(p.join(dir.path, 'backup_$day.json')).writeAsString(jsonEncode({
      'app': 'pdf_invoice_maker',
      'schema': 1,
      'tables': tables,
      'files': files,
      'settings': settings,
    }));
  }

  /// Replaces all data. A failed database write rolls back.
  Future<void> restore(File backup) async {
    Directory? folder;
    try {
      final json = jsonDecode(await backup.readAsString()) as Map;
      if (json['app'] != 'pdf_invoice_maker' || json['schema'] != 1) {
        throw const FormatException();
      }
      final tables = json['tables'] as Map;
      final files = json['files'] as Map;
      final settings = json['settings'] as Map;
      final docs = await getApplicationDocumentsDirectory();
      folder = await docs.createTemp('restored_');
      for (final e in files.entries) {
        await File(p.join(folder.path, p.basename(e.key as String)))
            .writeAsBytes(base64Decode(e.value as String));
      }
      final db = await AppDatabase.instance;
      await db.transaction((tx) async {
        for (final t in _tables.reversed) {
          await tx.delete(t);
        }
        for (final t in _tables) {
          for (final r in tables[t] as List) {
            final row = Map<String, Object?>.from(r as Map);
            if (t == 'documents') {
              row['path'] =
                  p.join(folder!.path, p.basename(row['path'] as String));
            }
            await tx.insert(t, row);
          }
        }
      });
      folder = null; // Committed: keep the files.
      final prefs = await SharedPreferences.getInstance();
      for (final e in settings.entries) {
        final k = e.key as String, v = e.value;
        if (k.startsWith('pin_')) continue;
        if (v is String) await prefs.setString(k, v);
        if (v is bool) await prefs.setBool(k, v);
        if (v is int) await prefs.setInt(k, v);
      }
    } catch (_) {
      await folder?.delete(recursive: true);
      throw StateError('bad_backup');
    }
  }
}
