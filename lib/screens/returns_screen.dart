import 'package:flutter/material.dart';
import '../db/invoice_dao.dart';
import '../db/lookup_dao.dart';
import '../l10n/app_strings.dart';
import '../utils/money.dart';
import 'common.dart';

class ReturnsScreen extends StatefulWidget {
  final int invoiceId;
  const ReturnsScreen(this.invoiceId, {super.key});
  @override
  State<ReturnsScreen> createState() => _ReturnsState();
}

class _ReturnsState extends State<ReturnsScreen> {
  List<Map<String, Object?>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await LookupDao().returnableItems(widget.invoiceId);
    if (mounted) setState(() => _items = items);
  }

  Future<void> _return(Map<String, Object?> i) async {
    final text = await askValue(context, '${AppStrings.t('returns')}: ${i['name']}');
    if (text == null) return;
    try {
      final amount = await InvoiceDao()
          .returnItem(i['id'] as int, parseQty(text) ?? 0);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(formatPaisa(amount))));
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(AppStrings.t('returns'))),
        body: ListView(children: [
          for (final i in _items)
            ListTile(
              title: Text(i['name'] as String),
              subtitle: Text(
                  '${AppStrings.t('qty')}: ${formatQty(i['qty'] as int)} • ${AppStrings.t('returns')}: ${formatQty(i['returned'] as int)}'),
              trailing: const Icon(Icons.undo),
              onTap: (i['returned'] as int) < (i['qty'] as int)
                  ? () => _return(i)
                  : null,
            ),
        ]),
      );
}
