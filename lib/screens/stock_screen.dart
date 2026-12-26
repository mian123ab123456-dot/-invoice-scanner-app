import 'package:flutter/material.dart';
import '../db/lookup_dao.dart';
import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../services/barcode_service.dart';
import '../utils/money.dart';
import 'common.dart';

class StockScreen extends StatefulWidget {
  const StockScreen({super.key});
  @override
  State<StockScreen> createState() => _StockState();
}

class _StockState extends State<StockScreen> {
  final _dao = LookupDao();
  List<Product> _all = [];
  String _search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await _dao.products();
    if (mounted) setState(() => _all = list);
  }

  Future<void> _edit(Product p) async {
    await showDialog(context: context, builder: (_) => _ProductDialog(p));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final q = _search.toLowerCase();
    final list = _all
        .where((p) =>
            '${p.nameEn} ${p.nameUr} ${p.barcode}'.toLowerCase().contains(q))
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.t('stock'))),
      floatingActionButton: FloatingActionButton(
          onPressed: () => _edit(const Product(nameEn: '')),
          child: const Icon(Icons.add)),
      body: Column(children: [
        TextField(
            decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: AppStrings.t('search')),
            onChanged: (v) => setState(() => _search = v)),
        Expanded(
          child: ListView.builder(
            itemCount: list.length,
            itemBuilder: (_, n) {
              final p = list[n];
              return ListTile(
                title: Text('${p.nameEn} ${p.nameUr}'),
                subtitle: Text(
                    '${formatQty(p.stockMilli)} ${p.unit} • ${formatPaisa(p.retailPaisa)}'),
                leading: Icon(Icons.inventory_2,
                    color: p.isLowStock ? Colors.red : null),
                onTap: () => _edit(p),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _ProductDialog extends StatefulWidget {
  final Product p;
  const _ProductDialog(this.p);
  @override
  State<_ProductDialog> createState() => _ProductDialogState();
}

class _ProductDialogState extends State<_ProductDialog> {
  late final p = widget.p;
  String _money(int v) => formatPaisa(v, symbol: false);
  late final _c = <String, TextEditingController>{
    for (final e in {
      'name_en': p.nameEn,
      'name_ur': p.nameUr,
      'unit': p.unit,
      'barcode': p.barcode ?? '',
      'cost_price': _money(p.costPaisa),
      'retail': _money(p.retailPaisa),
      'wholesale': _money(p.wholesalePaisa),
      'min_wholesale': formatQty(p.wholesaleMinMilli),
      'stock': formatQty(p.stockMilli),
      'low_alert': formatQty(p.lowStockMilli),
    }.entries)
      e.key: TextEditingController(text: e.value)
  };

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    String text(String k) => _c[k]!.text.trim();
    int money(String k) =>
        parsePaisa(text(k)) ?? (throw StateError('bad_item'));
    int qty(String k) => parseQty(text(k)) ?? (throw StateError('bad_item'));
    try {
      if (text('name_en').isEmpty) throw StateError('bad_item');
      await _dao.saveProduct(Product(
          id: p.id,
          nameEn: text('name_en'),
          nameUr: text('name_ur'),
          unit: text('unit').isEmpty ? 'pcs' : text('unit'),
          barcode: text('barcode'),
          costPaisa: money('cost_price'),
          retailPaisa: money('retail'),
          wholesalePaisa: money('wholesale'),
          wholesaleMinMilli: qty('min_wholesale'),
          stockMilli: p.stockMilli < 0 && text('stock') == formatQty(p.stockMilli)
              ? p.stockMilli
              : qty('stock'),
          lowStockMilli: qty('low_alert')));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  final _dao = LookupDao();

  @override
  Widget build(BuildContext context) => AlertDialog(
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final e in _c.entries)
              TextField(
                controller: e.value,
                decoration: InputDecoration(
                  labelText: AppStrings.t(e.key),
                  suffixIcon: e.key != 'barcode'
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.qr_code_scanner),
                          onPressed: () async {
                            final code = await scanBarcode(context);
                            if (code != null && mounted) e.value.text = code;
                          }),
                ),
              ),
          ]),
        ),
        actions: [
          if (p.id != null)
            TextButton(
                onPressed: () async {
                  await _dao.deleteProduct(p.id!);
                  if (context.mounted) Navigator.pop(context);
                },
                child: Text(AppStrings.t('delete'))),
          FilledButton(onPressed: _save, child: Text(AppStrings.t('save'))),
        ],
      );
}
