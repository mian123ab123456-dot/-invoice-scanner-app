import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'l10n/app_strings.dart';
import 'screens/home_screen.dart';
import 'screens/pin_lock_screen.dart';

class InvoiceApp extends StatelessWidget {
  final bool locked;
  const InvoiceApp({super.key, required this.locked});

  static final _theme = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF1B5E20),
        primary: const Color(0xFF1B5E20),
        surface: const Color(0xFFF5F7F5)),
    cardTheme: const CardThemeData(color: Colors.white),
    fontFamily: 'Inter',
    fontFamilyFallback: const ['NotoSansArabic'],
  );

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Locale>(
        valueListenable: AppStrings.locale,
        builder: (_, locale, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _theme,
          locale: locale,
          supportedLocales: const [Locale('en'), Locale('ur')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: locked ? const PinLockScreen() : const HomeScreen(),
          // Screens from later parts are registered under "routes".
          onUnknownRoute: (s) => MaterialPageRoute(
              builder: (_) => Scaffold(
                  appBar: AppBar(), body: Center(child: Text(s.name ?? '')))),
        ),
      );
}
