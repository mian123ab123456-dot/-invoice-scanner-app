/// Converts Urdu (۰-۹) and Arabic (٠-٩) digits to 0-9.
String latinDigits(String s) => String.fromCharCodes(s.runes.map((c) {
      if (c >= 0x06F0 && c <= 0x06F9) return c - 0x06F0 + 0x30;
      if (c >= 0x0660 && c <= 0x0669) return c - 0x0660 + 0x30;
      return c;
    }));

final _bidiControls = RegExp('[\u200E\u200F\u202A-\u202E\u2066-\u2069]');
final _arabic = RegExp('[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]');

/// Cleans user text before it goes to a PDF or printer.
String safeText(String s) =>
    latinDigits(s).replaceAll(_bidiControls, '').trim();

bool isRtlText(String s) => _arabic.hasMatch(s);
