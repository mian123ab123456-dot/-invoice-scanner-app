import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../services/pin_service.dart';
import 'home_screen.dart';

class PinLockScreen extends StatefulWidget {
  const PinLockScreen({super.key});
  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  final _pin = TextEditingController();
  String? _error;
  bool _busy = false;

  Future<void> _check(String value) async {
    if (value.length != 4 || _busy) return;
    _busy = true;
    try {
      final ok = await PinService().verify(value);
      if (!mounted) return;
      if (ok) {
        Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const HomeScreen()));
        return;
      }
      setState(() => _error = AppStrings.t('wrong_pin'));
    } on StateError catch (e) {
      if (mounted) setState(() => _error = AppStrings.t(e.message));
    }
    _pin.clear();
    _busy = false;
  }

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(48),
            child: Column(children: [
              const Icon(Icons.lock, size: 64),
              TextField(
                controller: _pin,
                autofocus: true,
                obscureText: true,
                maxLength: 4,
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(errorText: _error),
                onChanged: _check,
              ),
            ]),
          ),
        ),
      );
}
