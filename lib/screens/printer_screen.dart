import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../l10n/app_strings.dart';
import '../services/thermal_print_service.dart';
import 'common.dart';

class PrinterScreen extends StatefulWidget {
  const PrinterScreen({super.key});
  @override
  State<PrinterScreen> createState() => _PrinterState();
}

class _PrinterState extends State<PrinterScreen> {
  final _service = ThermalPrintService();
  List<BluetoothInfo> _list = [];
  String? _mac;
  bool _wide = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = await _service.pairedPrinters();
      if (!mounted) return;
      setState(() {
        _list = list;
        _mac = prefs.getString('printer_mac');
        _wide = prefs.getBool('printer_wide') ?? false;
      });
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _select(String mac) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('printer_mac', mac);
    if (mounted) setState(() => _mac = mac);
  }

  Future<void> _test() async {
    try {
      await _service.testPrint(_mac!);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(AppStrings.t('printer')), actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ]),
        body: ListView(children: [
          SwitchListTile(
              title: const Text('80mm'),
              value: _wide,
              onChanged: (v) async {
                setState(() => _wide = v);
                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('printer_wide', v);
              }),
          for (final b in _list)
            ListTile(
              leading: const Icon(Icons.print),
              title: Text(b.name),
              subtitle: Text(b.macAdress),
              trailing: b.macAdress == _mac ? const Icon(Icons.check) : null,
              onTap: () => _select(b.macAdress),
            ),
          if (_mac != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                  onPressed: _test, child: Text(AppStrings.t('test_print'))),
            ),
        ]),
      );
}
