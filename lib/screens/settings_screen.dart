import 'dart:convert';
import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../l10n/app_strings.dart';
import '../services/backup_service.dart';
import '../services/pdf_service.dart';
import '../services/pin_service.dart';
import '../services/scanner_service.dart';
import 'common.dart';
import 'privacy_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsState();
}

class _SettingsState extends State<SettingsScreen> {
  static const _keys = [
    'shop_name', 'shop_name_ur', 'shop_phone', 'shop_address', 'shop_pay',
  ];
  final _c = {for (final k in _keys) k: TextEditingController()};
  SharedPreferences? _prefs;
  bool _pin = false;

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
    final prefs = await SharedPreferences.getInstance();
    final pin = await PinService().enabled;
    for (final k in _keys) {
      _c[k]!.text = prefs.getString(k) ?? '';
    }
    if (mounted) {
      setState(() {
        _prefs = prefs;
        _pin = pin;
      });
    }
  }

  void _done() => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(AppStrings.t('done'))));

  Future<void> _try(Future<void> Function() task) async {
    try {
      await task();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _saveProfile() async {
    for (final k in _keys) {
      await _prefs!.setString(k, _c[k]!.text.trim());
    }
    if (mounted) _done();
  }

  Future<void> _image(String key) async {
    final x = await ImagePicker()
        .pickImage(source: ImageSource.gallery, maxWidth: 500, maxHeight: 500);
    if (x == null) return;
    await _prefs!.setString(key, base64Encode(await x.readAsBytes()));
    if (mounted) setState(() {});
  }

  Future<void> _setPin(bool on) async {
    if (!on) {
      final old = await askValue(context, 'PIN');
      if (old == null) return;
      if (!await PinService().verify(old)) throw StateError('wrong_pin');
      await PinService().clear();
    } else {
      final pin = await askValue(context, 'PIN (4)');
      if (pin == null) return;
      await PinService().set(pin);
    }
    if (mounted) setState(() => _pin = on);
  }

  Future<void> _export() async {
    final file = await BackupService().export();
    await PdfService().share(file, 'Backup');
  }

  Future<void> _restore() async {
    final picked = await openFile();
    if (picked == null || !mounted) return;
    final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: Text(AppStrings.t('replace_all')),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: Text(AppStrings.t('cancel'))),
                FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: Text(AppStrings.t('restore'))),
              ],
            ));
    if (yes != true) return;
    await BackupService().restore(File(picked.path));
    await AppStrings.load();
    await _load();
    if (mounted) _done();
  }

  Widget _tile(IconData icon, String key, Future<void> Function() task) =>
      ListTile(
          leading: Icon(icon),
          title: Text(AppStrings.t(key)),
          onTap: () => _try(task));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(AppStrings.t('settings'))),
        body: _prefs == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(padding: const EdgeInsets.all(12), children: [
                for (final k in _keys)
                  TextField(
                      controller: _c[k],
                      decoration:
                          InputDecoration(labelText: AppStrings.t(k))),
                FilledButton(
                    onPressed: () => _try(_saveProfile),
                    child: Text(AppStrings.t('save'))),
                _tile(Icons.image, 'logo', () => _image('shop_logo')),
                _tile(Icons.draw, 'signature', () => _image('shop_stamp')),
                SwitchListTile(
                    title: Text(AppStrings.t('negative_stock')),
                    value: _prefs!.getBool('negative_stock') ?? false,
                    onChanged: (v) async {
                      await _prefs!.setBool('negative_stock', v);
                      if (mounted) setState(() {});
                    }),
                SwitchListTile(
                    title: const Text('PIN'),
                    value: _pin,
                    onChanged: (v) => _try(() => _setPin(v))),
                _tile(Icons.upload, 'backup', _export),
                _tile(Icons.download, 'restore', _restore),
                _tile(Icons.cleaning_services, 'clean_temp', () async {
                  await ScannerService().clearTemp();
                  if (mounted) _done();
                }),
                _tile(Icons.privacy_tip, 'privacy', () async {
                  await Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const PrivacyScreen()));
                }),
              ]),
      );
}
