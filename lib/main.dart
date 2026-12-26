import 'package:flutter/material.dart';
import 'app.dart';
import 'l10n/app_strings.dart';
import 'services/pin_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppStrings.load();
  runApp(InvoiceApp(locked: await PinService().enabled));
}
