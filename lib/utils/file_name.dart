/// Removes characters Android file names cannot hold.
String safeFileName(String input, {String fallback = 'document'}) {
  var s = input
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '')
      .trim()
      .replaceAll(RegExp(r'^\.+'), '');
  // Urdu letters use 2 bytes each; 80 runes stays under the 255-byte limit.
  if (s.runes.length > 80) s = String.fromCharCodes(s.runes.take(80));
  return s.isEmpty ? fallback : s;
}
