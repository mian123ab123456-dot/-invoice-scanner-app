import 'package:flutter/material.dart';
import '../db/invoice_dao.dart';
import '../db/lookup_dao.dart';
import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../services/barcode_service.dart';
import '../utils/calculator.dart';
import '../utils/money.dart';
import 'item_dialog.dart';

class InvoiceBuilderScreen extends StatefulWidget {
  final int? id, copyFrom;
  const InvoiceBuilderScreen({super.key, this.id, this.copyFrom});
  @override
  State<InvoiceBuilderScreen> createState() => _BuilderState();
}

class _BuilderState extends State<InvoiceBuilderScreen> {
  final _c = {
    for (final k in [
      'customer', 'phone', 'address', 'discount', 'tax', 'delivery',
      'received', 'notes',
    ])
      k: TextEditingController()
  };
  final _items = <InvoiceItem>[];
  List<Product> _products = [];
  List<Customer> _customers = [];
  String _language = 'both', _method = 'cash';
  bool _wholesale = false, _percent = false;
  bool _dirty = false, _saving = false, _ready = false;
  int? _customerId;
  int _previous = 0;
  DateTime _date = DateTime.now();
  DateTime? _due;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final dao = LookupDao();
    _products = await dao.products();
    _customers = await dao.customers();
    final source = widget.id ?? widget.copyFrom;
    if (source != null) {
      final d = (await dao.bill(source)).draft;
      _customerId = d.customerId;
      _c['customer']!.text = d.customerName;
      _c['phone']!.text = d.phone;
      _c['address']!.text = d.address;
      _c['notes']!.text = d.notes;
      _c['discount']!.text = formatPaisa(d.discountPaisa, symbol: false);
      _c['delivery']!.text = formatPaisa(d.deliveryPaisa, symbol: false);
      _c['tax']!.text = formatPaisa(d.taxBps, symbol: false);
      _language = d.language;
      _wholesale = d.wholesale;
      _items.addAll(d.items);
      if (widget.id != null) {
        _date = d.date;
        _due = d.dueDate;
      }
    }
    if (mounted) setState(() => _ready = true);
  }

  void _change(VoidCallback f) => setState(() {
        f();
        _dirty = true;
      });

  /// Empty means zero; invalid text is rejected.
  int _number(String key) {
    final text = _c[key]!.text.trim();
    final v = text.isEmpty ? 0 : parsePaisa(text);
    if (v == null) throw StateError('bad_totals');
    return v;
  }

  InvoiceDraft _draft() {
    var discount = _number('discount');
    if (_percent) {
      if (discount > 10000) throw StateError('bad_totals');
      final sub = _items.fold(0, (s, i) => s + i.totalPaisa);
      discount = percentOf(sub, discount);
    }
    return InvoiceDraft(
      id: widget.id,
      customerId: _customerId,
      customerName: _c['customer']!.text,
      phone: _c['phone']!.text,
      address: _c['address']!.text,
      language: _language,
      notes: _c['notes']!.text,
      date: _date,
      dueDate: _due,
      wholesale: _wholesale,
      items: List.of(_items),
      discountPaisa: discount,
      deliveryPaisa: _number('delivery'),
      taxBps: _number('tax'), // "18" parses to 1800 basis points.
    );
  }

  Future<void> _edit(InvoiceItem item, [int? index]) async {
    final result = await showDialog<InvoiceItem>(
        context: context, builder: (_) => ItemDialog(item));
    if (result == null || !mounted) return;
    var line = result;
    // Unless the rate was typed by hand, follow the new quantity.
    final p = _products.where((p) => p.id == item.productId).firstOrNull;
    if (p != null &&
        result.ratePaisa == item.ratePaisa &&
        item.ratePaisa ==
            rateFor(p, wholesale: _wholesale, qtyMilli: item.qtyMilli)) {
      line = InvoiceItem(
          productId: result.productId,
          name: result.name,
          unit: result.unit,
          qtyMilli: result.qtyMilli,
          ratePaisa:
              rateFor(p, wholesale: _wholesale, qtyMilli: result.qtyMilli),
          discountPaisa: result.discountPaisa);
    }
    _change(() => index == null ? _items.add(line) : _items[index] = line);
  }

  InvoiceItem _fromProduct(Product p) => InvoiceItem(
      productId: p.id,
      name: _language == 'en' || p.nameUr.isEmpty ? p.nameEn : p.nameUr,
      unit: p.unit,
      qtyMilli: 1000,
      ratePaisa: rateFor(p, wholesale: _wholesale, qtyMilli: 1000));

  void _setWholesale(bool value) => _change(() {
        _wholesale = value;
        for (var n = 0; n < _items.length; n++) {
          final i = _items[n];
          final p = _products.where((p) => p.id == i.productId).firstOrNull;
          if (p == null) continue;
          _items[n] = InvoiceItem(
              productId: i.productId,
              name: i.name,
              unit: i.unit,
              qtyMilli: i.qtyMilli,
              ratePaisa:
                  rateFor(p, wholesale: value, qtyMilli: i.qtyMilli),
              discountPaisa: i.discountPaisa);
        }
      });

  Future<T?> _pick<T>(List<T> list, String Function(T) label) =>
      showModalBottomSheet<T>(
          context: context,
          builder: (c) => ListView(children: [
                for (final x in list)
                  ListTile(
                      title: Text(label(x)),
                      onTap: () => Navigator.pop(c, x)),
              ]));

  Future<void> _pickCustomer() async {
    final c = await _pick<Customer>(_customers, (c) => '${c.name} ${c.phone}');
    if (c == null) return;
    final balance = await InvoiceDao().customerBalance(c.id!);
    if (!mounted) return;
    _change(() {
      _customerId = c.id;
      _previous = balance;
      _c['customer']!.text = c.name;
      _c['phone']!.text = c.phone;
      _c['address']!.text = c.address;
    });
  }

  Future<void> _barcode() async {
    final code = await scanBarcode(context);
    if (code == null || !mounted) return;
    final p = _products.where((p) => p.barcode == code).firstOrNull;
    await _edit(p == null
        ? const InvoiceItem(name: '', qtyMilli: 1000, ratePaisa: 0)
        : _fromProduct(p));
  }

  void _message(String key) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(AppStrings.t(key))));

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final id = await InvoiceDao().save(_draft(),
          initialPaid: widget.id == null ? _number('received') : 0,
          method: _method);
      if (!mounted) return;
      setState(() => _dirty = false);
      await Navigator.pushNamed(context, '/preview', arguments: id);
      if (mounted) Navigator.pop(context);
    } on StateError catch (e) {
      if (!mounted) return;
      _message(e.message);
      setState(() => _saving = false);
    }
  }

  Future<void> _leave() async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: Text(AppStrings.t('discard')),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: Text(AppStrings.t('cancel'))),
                FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: Text(AppStrings.t('delete'))),
              ],
            ));
    if (yes == true && mounted) Navigator.pop(context);
  }

  Widget _field(String key, {bool number = false, Widget? suffix}) => TextField(
        controller: _c[key],
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(
            labelText: AppStrings.t(key), suffixIcon: suffix),
        onChanged: (_) => _change(() {
          if (key == 'customer' || key == 'phone') {
            _customerId = null;
            _previous = 0;
          }
        }),
      );

  String _total() {
    try {
      return formatPaisa(_draft().totalPaisa);
    } on StateError {
      return '—';
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_dirty,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _leave();
        },
        child: Scaffold(
          appBar: AppBar(title: Text(AppStrings.t('new_invoice'))),
          body: !_ready
              ? const Center(child: CircularProgressIndicator())
              : ListView(padding: const EdgeInsets.all(12), children: [
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'ur', label: Text('اردو')),
                      ButtonSegment(value: 'en', label: Text('English')),
                      ButtonSegment(value: 'both', label: Text('دونوں')),
                    ],
                    selected: {_language},
                    onSelectionChanged: (s) =>
                        _change(() => _language = s.first),
                  ),
                  SwitchListTile(
                      title: Text(AppStrings.t('wholesale')),
                      value: _wholesale,
                      onChanged: _setWholesale),
                  _field('customer',
                      suffix: IconButton(
                          onPressed: _pickCustomer,
                          icon: const Icon(Icons.people))),
                  _field('phone'),
                  _field('address'),
                  if (_previous != 0)
                    Text('${AppStrings.t('balance')}: ${formatPaisa(_previous)}'),
                  ListTile(
                    leading: const Icon(Icons.event),
                    title: Text(_due?.toIso8601String().substring(0, 10) ??
                        AppStrings.t('due_date')),
                    onTap: () async {
                      final d = await showDatePicker(
                          context: context,
                          initialDate: _due ?? _date,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100));
                      if (d != null && mounted) _change(() => _due = d);
                    },
                  ),
                  for (var n = 0; n < _items.length; n++)
                    Card(
                      child: ListTile(
                        title: Text(_items[n].name),
                        subtitle: Text(
                            '${formatQty(_items[n].qtyMilli)} ${_items[n].unit} × ${formatPaisa(_items[n].ratePaisa)} = ${formatPaisa(_items[n].totalPaisa)}'),
                        onTap: () => _edit(_items[n], n),
                        trailing: IconButton(
                            onPressed: () =>
                                _change(() => _items.removeAt(n)),
                            icon: const Icon(Icons.delete)),
                      ),
                    ),
                  Wrap(spacing: 8, children: [
                    FilledButton.icon(
                        onPressed: () => _edit(const InvoiceItem(
                            name: '', qtyMilli: 1000, ratePaisa: 0)),
                        icon: const Icon(Icons.add),
                        label: Text(AppStrings.t('item'))),
                    OutlinedButton.icon(
                        onPressed: () async {
                          final p = await _pick<Product>(_products,
                              (p) => '${p.nameEn} ${p.nameUr}');
                          if (p != null && mounted) {
                            await _edit(_fromProduct(p));
                          }
                        },
                        icon: const Icon(Icons.inventory),
                        label: Text(AppStrings.t('stock'))),
                    IconButton(
                        onPressed: _barcode,
                        icon: const Icon(Icons.qr_code_scanner)),
                  ]),
                  _field('discount',
                      number: true,
                      suffix: TextButton(
                          onPressed: () =>
                              _change(() => _percent = !_percent),
                          child: Text(_percent ? '%' : 'Rs'))),
                  _field('tax',
                      number: true, suffix: const Icon(Icons.percent)),
                  _field('delivery', number: true),
                  if (widget.id == null) ...[
                    _field('received', number: true),
                    DropdownButtonFormField<String>(
                      initialValue: _method,
                      items: [
                        for (final m in {
                          'cash': AppStrings.t('cash'),
                          'jazzcash': 'JazzCash',
                          'easypaisa': 'Easypaisa',
                          'bank': AppStrings.t('bank'),
                        }.entries)
                          DropdownMenuItem(value: m.key, child: Text(m.value)),
                      ],
                      onChanged: (v) => _method = v!,
                    ),
                  ],
                  _field('notes'),
                  ListTile(
                      title: Text(AppStrings.t('total')),
                      trailing: Text(_total(),
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.w700))),
                  FilledButton(
                      onPressed: _saving ? null : _save,
                      child: Text(AppStrings.t('save'))),
                ]),
        ),
      );
}
