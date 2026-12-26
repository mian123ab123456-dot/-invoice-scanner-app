import 'package:flutter/material.dart';
import 'dart:io';
import '../l10n/app_strings.dart';
import '../services/pdf_service.dart';
import '../services/scanner_service.dart';
import 'common.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});
  @override
  State<ScannerScreen> createState() => _ScannerState();
}

class _ScannerState extends State<ScannerScreen> {
  final _service = ScannerService();
  final _name = TextEditingController(text: 'scan');
  final _pages = <String>[];
  ScanFilter _filter = ScanFilter.clean;
  bool _receipt = false, _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() task) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await task();
    } catch (e) {
      if (mounted) showError(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _save() async {
    final file = await _service.savePdf(_pages, _name.text, _filter,
        receipt: _receipt);
    await _service.clearTemp();
    _pages.clear();
    await PdfService().share(file, _name.text);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(AppStrings.t('scan'))),
        body: Column(children: [
          if (_busy) const LinearProgressIndicator(),
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
                controller: _name,
                decoration:
                    InputDecoration(labelText: AppStrings.t('name'))),
          ),
          SegmentedButton<ScanFilter>(
            segments: [
              for (final f in ScanFilter.values)
                ButtonSegment(value: f, label: Text(AppStrings.t(f.name))),
            ],
            selected: {_filter},
            onSelectionChanged: (s) => setState(() => _filter = s.first),
          ),
          SwitchListTile(
              title: Text(AppStrings.t('receipt')),
              value: _receipt,
              onChanged: (v) => setState(() => _receipt = v)),
          Expanded(
            child: ReorderableListView(
              onReorder: (from, to) => setState(() {
                if (to > from) to--;
                _pages.insert(to, _pages.removeAt(from));
              }),
              children: [
                for (var n = 0; n < _pages.length; n++)
                  ListTile(
                    key: ValueKey('$n ${_pages[n]}'),
                    leading: Image.file(File(_pages[n]),
                        width: 56, cacheWidth: 120, fit: BoxFit.cover),
                    title: Text('${n + 1}'),
                    onTap: () => _run(() async {
                      _pages[n] = await _service.crop(
                          _pages[n], AppStrings.t('edit'));
                    }),
                    trailing: IconButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() => _pages.removeAt(n)),
                        icon: const Icon(Icons.delete)),
                  ),
              ],
            ),
          ),
          SafeArea(
            child: Wrap(spacing: 8, children: [
              OutlinedButton.icon(
                  onPressed: () => _run(() async =>
                      _pages.addAll(await _service.fromCamera())),
                  icon: const Icon(Icons.camera_alt),
                  label: Text(AppStrings.t('camera'))),
              OutlinedButton.icon(
                  onPressed: () => _run(() async =>
                      _pages.addAll(await _service.fromGallery())),
                  icon: const Icon(Icons.photo),
                  label: Text(AppStrings.t('gallery'))),
              FilledButton(
                  onPressed:
                      _pages.isEmpty || _busy ? null : () => _run(_save),
                  child: Text(AppStrings.t('save'))),
            ]),
          ),
        ]),
      );
}
