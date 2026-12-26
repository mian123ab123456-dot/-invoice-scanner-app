import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const _en =
      'Your bills, customers, stock and scans are stored only on this phone. '
      'The app has no account and no server, and does not send your data to us. '
      'Camera is used for scanning pages and barcodes. Bluetooth is used for '
      'your receipt printer. Data leaves the app only when you share, print or '
      'export it. Backup files are not encrypted, so keep them safe. '
      'Uninstalling the app deletes its data.';
  static const _ur =
      'آپ کے بل، گاہک، اسٹاک اور اسکینز صرف اسی فون میں محفوظ ہوتے ہیں۔ '
      'ایپ میں کوئی اکاؤنٹ یا سرور نہیں، اور آپ کا ڈیٹا ہمیں نہیں بھیجا جاتا۔ '
      'کیمرہ کاغذ اور بارکوڈ اسکین کرنے کے لیے، اور بلوٹوتھ رسید پرنٹر کے لیے '
      'استعمال ہوتا ہے۔ ڈیٹا ایپ سے صرف تب باہر جاتا ہے جب آپ خود شیئر، پرنٹ '
      'یا ایکسپورٹ کریں۔ بیک اپ فائل انکرپٹ نہیں ہوتی، اسے محفوظ رکھیں۔ '
      'ایپ ان انسٹال کرنے سے اس کا ڈیٹا حذف ہو جاتا ہے۔';

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(AppStrings.t('privacy'))),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Text(AppStrings.isUrdu ? _ur : _en,
              style: const TextStyle(fontSize: 16, height: 1.9)),
        ),
      );
}
