import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';import 'dart:typed_data';
import 'package:shared_preferences/shared_preferences.dart';

/// A screen lock only: it does not encrypt the data.
class PinService {
  String _hash(String pin, String salt) {
    var bytes = utf8.encode('$salt:$pin');
    for (var i = 0; i < 10000; i++) {
    bytes = Uint8List.fromList(sha256.convert(bytes).bytes);
    }
    return base64Encode(bytes);
  }

  Future<bool> get enabled async =>
      (await SharedPreferences.getInstance()).containsKey('pin_hash');

  Future<void> set(String pin) async {
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) throw StateError('wrong_pin');
    final prefs = await SharedPreferences.getInstance();
    final random = Random.secure();
    final salt = base64Encode(List.generate(16, (_) => random.nextInt(256)));
    await prefs.setString('pin_salt', salt);
    await prefs.setString('pin_hash', _hash(pin, salt));
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    for (final k in ['pin_salt', 'pin_hash', 'pin_fails', 'pin_until']) {
      await prefs.remove(k);
    }
  }

  /// After 5 wrong tries, waits 30 seconds. Throws 'pin_wait' meanwhile.
  Future<bool> verify(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now < (prefs.getInt('pin_until') ?? 0)) throw StateError('pin_wait');
    final ok = _hash(pin, prefs.getString('pin_salt') ?? '') ==
        prefs.getString('pin_hash');
    var fails = ok ? 0 : (prefs.getInt('pin_fails') ?? 0) + 1;
    if (fails >= 5) {
      fails = 0;
      await prefs.setInt('pin_until', now + 30000);
    }
    await prefs.setInt('pin_fails', fails);
    return ok;
  }
}
