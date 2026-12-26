import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../utils/money.dart';

class ItemDialog extends StatefulWidget {
  final InvoiceItem item;
  const ItemDialog(this.item, {super.key});
  @override
  State<ItemDialog> createState() => _ItemDialogState();
}

class _ItemDialogState extends State<ItemDialog> {
  late final i = widget.item;
  late final _name = TextEditingController(text: i.name);
  late final _qty = TextEditingController(text: formatQty(i.qtyMilli));
  late final _rate = TextEditingController(
      text: formatPaisa(i.ratePaisa, symbol: false));
  late final _off = TextEditingController(
      text: formatPaisa(i.discountPaisa, symbol: false));
  late String _unit = i.unit;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _qty, _rate, _off]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _field(TextEditingController c, String key, {bool number = true}) =>
      TextField(
        controller: c,
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(labelText: AppStrings.t(key)),
      );

  void _done() {
    final q = parseQty(_qty.text), r = parsePaisa(_rate.text);
    final d = parsePaisa(_off.text);
    if (_name.text.trim().isEmpty || q == null || r == null || d == null) {
      setState(() => _error = AppStrings.t('bad_item'));
      return;
    }
    final item = InvoiceItem(
        productId: i.productId,
        name: _name.text.trim(),
        unit: _unit,
        qtyMilli: q,
        ratePaisa: r,
        discountPaisa: d);
    if (q <= 0 || item.totalPaisa < 0) {
      setState(() => _error = AppStrings.t('bad_item'));
      return;
    }
    Navigator.pop(context, item);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(AppStrings.t('item')),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _field(_name, 'item', number: false),
            _field(_qty, 'qty'),
            DropdownButtonFormField<String>(
              initialValue: _unit,
              decoration: InputDecoration(labelText: AppStrings.t('unit')),
              items: [
                for (final u in {'pcs', 'kg', 'g', 'dozen', 'box', 'carton', _unit})
                  DropdownMenuItem(value: u, child: Text(u)),
              ],
              onChanged: (v) => _unit = v!,
            ),
            _field(_rate, 'rate'),
            _field(_off, 'discount'),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: Colors.red)),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(AppStrings.t('cancel'))),
          FilledButton(onPressed: _done, child: Text(AppStrings.t('save'))),
        ],
      );
}
