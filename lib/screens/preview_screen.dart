import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:signature/signature.dart';
import '../db/invoice_dao.dart';
import '../db/lookup_dao.dart';
import '../l10n/app_strings.dart';
import '../services/invoice_renderer.dart';
import '../services/pdf_service.dart';
import '../services/shop_service.dart';
import '../services/thermal_print_service.dart';
import '../utils/money.dart';

class PreviewScreen extends StatefulWidget {
  final int id;
  const PreviewScreen(this.id, {super.key});
  @override
  State<PreviewScreen> createState() => _PreviewState();
}

class _PreviewState extends State<PreviewScreen> {
  BillData? _data;
  Uint8List? _pdf;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _run(_load);
  }

  Future<void> _load() async {
    final bill = await LookupDao().bill(widget.id);
    final prefs = await SharedPreferences.getInstance();
    final sig = prefs.getString('sig_${widget.id}');
    final data = BillData(
        number: bill.number,
        draft: bill.draft,
        shop: await ShopService().load(),
        paid: bill.paid,
        returned: bill.returned,
        signature: sig == null ? null : base64Decode(sig));
    final pdf = await PdfService().build(data);
    if (!mounted) return;
    setState(() {
      _data = data;
      _pdf = pdf;
    });
  }

  Future<void> _run(Future<void> Function() task) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await task();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                e is StateError ? AppStrings.t(e.message) : e.toString())));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _share() async {
    final file = await PdfService().save(_pdf!, _data!.number);
    await PdfService().share(file,
        '${_data!.number}: ${formatPaisa(_data!.draft.totalPaisa)}');
  }

  Future<void> _thermal() async {
    final prefs = await SharedPreferences.getInstance();
    final mac = prefs.getString('printer_mac');
    if (mac == null) {
      if (mounted) await Navigator.pushNamed(context, '/printer');
      return;
    }
    await ThermalPrintService().printBill(_data!, mac,
        wide: prefs.getBool('printer_wide') ?? false);
  }

  Future<void> _payment() async {
    var text = '';
    final value = await showDialog<String>(
        context: context,
        builder: (c) => AlertDialog(
              title: Text(
                  '${AppStrings.t('balance')}: ${formatPaisa(_data!.balance)}'),
              content: TextField(
                  keyboardType: TextInputType.number,
                  onChanged: (v) => text = v),
              actions: [
                FilledButton(
                    onPressed: () => Navigator.pop(c, text),
                    child: Text(AppStrings.t('save'))),
              ],
            ));
    if (value == null) return;
    await InvoiceDao().addPayment(widget.id, parsePaisa(value) ?? 0, 'cash');
    await _load();
  }

  Future<void> _sign() async {
    final controller = SignatureController(penStrokeWidth: 3);
    final png = await showDialog<Uint8List>(
        context: context,
        builder: (c) => AlertDialog(
              content: SizedBox(
                  width: 300,
                  child: Signature(
                      controller: controller,
                      height: 180,
                      backgroundColor: Colors.white)),
              actions: [
                TextButton(
                    onPressed: controller.clear,
                    child: Text(AppStrings.t('delete'))),
                FilledButton(
                    onPressed: () async {
                      final bytes = await controller.toPngBytes();
                      if (c.mounted) Navigator.pop(c, bytes);
                    },
                    child: Text(AppStrings.t('save'))),
              ],
            ));
    controller.dispose();
    if (png == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('sig_${widget.id}', base64Encode(png));
    await _load();
  }

  Widget _action(IconData icon, Future<void> Function() task) => IconButton(
      iconSize: 30,
      onPressed: _busy || _pdf == null ? null : () => _run(task),
      icon: Icon(icon));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(_data?.number ?? '')),
        body: _pdf == null
            ? const Center(child: CircularProgressIndicator())
            : PdfPreview(
                key: ObjectKey(_pdf),
                build: (_) async => _pdf!,
                useActions: false),
        bottomNavigationBar: SafeArea(
          child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _action(Icons.share, _share),
                _action(Icons.print, () => PdfService().printPdf(_pdf!)),
                _action(Icons.receipt, _thermal),
                _action(Icons.payments, _payment),
                _action(Icons.draw, _sign),
              ]),
        ),
      );
}
