import 'dart:io';
import 'package:flutter/material.dart';
import '../db/home_dao.dart';
import '../db/invoice_dao.dart';
import '../l10n/app_strings.dart';
import '../services/pdf_service.dart';
import '../utils/money.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _dao = HomeDao();
  Map<String, int> _summary = {};
  List<Map<String, Object?>> _rows = [];
  String _filter = 'all', _search = '';
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    final summary = await _dao.summary();
    final rows = await _dao.list(_filter, _search);
    if (!mounted || request != _request) return;
    setState(() {
      _summary = summary;
      _rows = rows;
    });
  }

  Future<void> _open(String route, [Object? args]) async {
    await Navigator.pushNamed(context, route, arguments: args);
    await _load();
  }

  Future<void> _action(String action, Map<String, Object?> row) async {
    final id = row['id'] as int;
    final scan = row['kind'] == 'scan';
    switch (action) {
      case 'preview':
        await _open('/preview', id);
      case 'edit':
        await _open('/invoice', {'id': id});
      case 'duplicate':
        await _open('/invoice', {'copyFrom': id});
      case 'returns':
        await _open('/returns', id);
      case 'share':
        await PdfService()
            .share(File(row['path'] as String), row['title'] as String);
      case 'delete':
        final yes = await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
                  title: Text('${AppStrings.t('delete')}: ${row['title']}'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(c, false),
                        child: Text(AppStrings.t('cancel'))),
                    FilledButton(
                        onPressed: () => Navigator.pop(c, true),
                        child: Text(AppStrings.t('delete'))),
                  ],
                ));
        if (yes != true) return;
        if (scan) {
          await _dao.deleteDocument(id);
          final file = File(row['path'] as String);
          if (await file.exists()) await file.delete();
        } else {
          await InvoiceDao().delete(id);
        }
        await _load();
    }
  }

  Widget _button(IconData icon, String key, String route) => Expanded(
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: FilledButton(
            style: FilledButton.styleFrom(
                padding: const EdgeInsets.all(16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16))),
            onPressed: () => _open(route),
            child: Column(children: [
              Icon(icon, size: 32),
              Text(AppStrings.t(key),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center),
            ]),
          ),
        ),
      );

  Widget _total(String label, String key) => ListTile(
        dense: true,
        title: Text(AppStrings.t(label)),
        trailing: Text(formatPaisa(_summary[key] ?? 0),
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      );

  Widget _tile(Map<String, Object?> row) {
    final scan = row['kind'] == 'scan';
    final details = [
      (row['date'] as String).substring(0, 10),
      if (!scan) ...[
        row['sub'] as String,
        formatPaisa(row['total'] as int),
        AppStrings.t(row['status'] as String),
      ],
    ].where((s) => s.isNotEmpty).join(' • ');
    return Card(
      child: ListTile(
        leading: Icon(scan ? Icons.description : Icons.receipt_long),
        title: Text(row['title'] as String,
            maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(details, maxLines: 3, overflow: TextOverflow.ellipsis),
        onTap: () => _action(scan ? 'share' : 'preview', row),
        trailing: PopupMenuButton<String>(
          onSelected: (a) => _action(a, row),
          itemBuilder: (_) => [
            for (final a in [
              if (scan) 'share' else ...[
                'preview', 'edit', 'returns', 'duplicate',
              ],
              'delete',
            ])
              PopupMenuItem(value: a, child: Text(AppStrings.t(a))),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context); // Rebuild when the language changes.
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.t('app_title')), actions: [
        TextButton(
            onPressed: AppStrings.toggle,
            child: Text(AppStrings.isUrdu ? 'English' : 'اردو')),
        IconButton(
            onPressed: () => _open('/printer'), icon: const Icon(Icons.print)),
        IconButton(
            onPressed: () => _open('/settings'),
            icon: const Icon(Icons.settings)),
      ]),
      body: ListView(padding: const EdgeInsets.all(8), children: [
        Row(children: [
          _button(Icons.document_scanner, 'scan', '/scanner'),
          _button(Icons.post_add, 'new_invoice', '/invoice'),
        ]),
        Row(children: [
          _button(Icons.inventory_2, 'stock', '/stock'),
          _button(Icons.people, 'khata', '/khata'),
        ]),
        Card(
          child: Column(children: [
            _total('today_sales', 'sales'),
            _total('received', 'received'),
            _total('returns', 'returned'),
            _total('balance', 'due'),
          ]),
        ),
        TextField(
          decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: AppStrings.t('search')),
          onChanged: (v) {
            _search = v;
            _load();
          },
        ),
        Wrap(spacing: 8, children: [
          for (final f in ['all', 'scans', 'invoices', 'unpaid', 'returns'])
            ChoiceChip(
              label: Text(AppStrings.t(f)),
              selected: _filter == f,
              onSelected: (_) {
                setState(() => _filter = f);
                _load();
              },
            ),
        ]),
        for (final row in _rows) _tile(row),
      ]),
    );
  }
}
