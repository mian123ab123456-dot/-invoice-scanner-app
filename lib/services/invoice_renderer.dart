import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/painting.dart';
import '../l10n/app_strings.dart';
import '../l10n/urdu_text.dart';
import '../models/models.dart';
import '../utils/money.dart';

class ShopProfile {
  final String name, nameUr, phone, address, payInfo;
  final Uint8List? logo;
  const ShopProfile(
      {required this.name,
      this.nameUr = '',
      this.phone = '',
      this.address = '',
      this.payInfo = '',
      this.logo});
}

class BillData {
  final String number;
  final InvoiceDraft draft;
  final ShopProfile shop;
  final int paid, returned;
  final Uint8List? signature;
  const BillData(
      {required this.number,
      required this.draft,
      required this.shop,
      this.paid = 0,
      this.returned = 0,
      this.signature});

  int get balance => draft.totalPaisa - paid - returned;
}

typedef _Block = ({double height, void Function(Canvas, double) paint});

/// Draws the bill with Flutter's text engine, so Urdu letters join correctly.
class InvoiceRenderer {
  final BillData data;
  final int width;
  final int? pageHeight; // null: one long receipt
  InvoiceRenderer(this.data, {required this.width, this.pageHeight});

  bool get _rtl => data.draft.language != 'en';
  bool get _narrow => width < 700;
  double get _margin => _narrow ? 8 : 70;
  double get _size => _narrow ? 22 : 26;
  double get _inner => width - 2 * _margin;
  final _blocks = <_Block>[];

  TextPainter _text(String s, double w, TextAlign align,
      {bool bold = false, double scale = 1}) {
    final clean = safeText(s);
    return TextPainter(
      text: TextSpan(
          text: clean,
          style: TextStyle(
              color: const Color(0xFF000000),
              fontSize: _size * scale,
              height: 1.6,
              fontFamily: 'Inter',
              fontFamilyFallback: const ['NotoSansArabic'],
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
      textDirection: isRtlText(clean) ? TextDirection.rtl : TextDirection.ltr,
      textAlign: align,
      maxLines: 6,
      ellipsis: '…',
    )..layout(minWidth: w, maxWidth: w);
  }

  void _center(String s, {bool bold = false, double scale = 1}) {
    if (s.trim().isEmpty) return;
    final t = _text(s, _inner, TextAlign.center, bold: bold, scale: scale);
    _blocks.add(
        (height: t.height, paint: (c, y) => t.paint(c, Offset(_margin, y))));
  }

  /// First column is on the right for Urdu bills.
  void _row(List<String> cells, List<int> flex, {bool bold = false}) {
    final sum = flex.reduce((a, b) => a + b);
    final painters = <TextPainter>[];
    final xs = <double>[];
    var used = 0.0;
    for (var i = 0; i < cells.length; i++) {
      final w = _inner * flex[i] / sum;
      final start = i == 0;
      painters.add(_text(cells[i], w - 4,
          start == _rtl ? TextAlign.right : TextAlign.left,
          bold: bold));
      xs.add(_margin + (_rtl ? _inner - used - w : used) + 2);
      used += w;
    }
    final h = painters.map((t) => t.height).reduce((a, b) => a > b ? a : b);
    _blocks.add((
      height: h,
      paint: (c, y) {
        for (var i = 0; i < painters.length; i++) {
          painters[i].paint(c, Offset(xs[i], y));
        }
      }
    ));
  }

  void _line() => _blocks.add((
        height: 16,
        paint: (c, y) => c.drawLine(Offset(_margin, y + 8),
            Offset(width - _margin, y + 8), Paint()..strokeWidth = 2)
      ));

  Future<void> _image(Uint8List? bytes, double maxHeight) async {
    if (bytes == null) return;
    final codec = await ui.instantiateImageCodec(bytes);
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    final fit = applyBoxFit(
        BoxFit.scaleDown,
        Size(image.width.toDouble(), image.height.toDouble()),
        Size(_inner, maxHeight));
    final size = fit.destination;
    _blocks.add((
      height: size.height,
      paint: (c, y) => paintImage(
          canvas: c,
          rect: Offset((width - size.width) / 2, y) & size,
          image: image,
          fit: BoxFit.contain)
    ));
  }

  Future<void> _build() async {
    final d = data.draft, s = data.shop, lang = d.language;
    String l(String k) => AppStrings.label(k, lang);
    await _image(s.logo, _narrow ? 90 : 160);
    _center(lang == 'en' || s.nameUr.isEmpty ? s.name : s.nameUr,
        bold: true, scale: 1.4);
    if (lang == 'both' && s.nameUr.isNotEmpty) _center(s.name, bold: true);
    _center(s.address);
    _center(s.phone);
    _line();
    _row([l('invoice'), data.number], [2, 3], bold: true);
    _row([l('date'), d.date.toIso8601String().substring(0, 10)], [2, 3]);
    if (d.customerName.isNotEmpty) {
      _row([l('customer'), d.customerName], [2, 3]);
    }
    _line();
    if (!_narrow) {
      _row([l('item'), l('qty'), l('rate'), l('total')], [4, 2, 2, 2],
          bold: true);
    }
    for (final i in d.items) {
      final qty = '${formatQty(i.qtyMilli)} ${i.unit}';
      final rate = formatPaisa(i.ratePaisa, symbol: false);
      final total = formatPaisa(i.totalPaisa, symbol: false);
      if (_narrow) {
        _row([i.name], [1], bold: true);
        _row(['$qty × $rate', total], [3, 2]);
      } else {
        _row([i.name, qty, rate, total], [4, 2, 2, 2]);
      }
      if (i.discountPaisa > 0) {
        _row([l('discount'), formatPaisa(i.discountPaisa)], [3, 2]);
      }
    }
    _line();
    void sum(String k, int v, {bool bold = false, bool always = false}) {
      if (v != 0 || always) _row([l(k), formatPaisa(v)], [3, 2], bold: bold);
    }

    sum('subtotal', d.subtotalPaisa, always: true);
    sum('discount', d.discountPaisa);
    sum('tax', d.taxPaisa);
    sum('delivery', d.deliveryPaisa);
    sum('total', d.totalPaisa, bold: true, always: true);
    sum('received', data.paid, always: true);
    sum('returns', data.returned);
    sum('balance', data.balance, bold: true, always: true);
    _line();
    _center(s.payInfo);
    _center(d.notes);
    await _image(data.signature, _narrow ? 80 : 140);
  }

  /// Returns one PNG per page.
  Future<List<({Uint8List png, int height})>> render() async {
    _blocks.clear();
    await _build();
    final pages = <List<_Block>>[[]];
    var used = 2 * _margin;
    for (final b in _blocks) {
      if (pageHeight != null &&
          used + b.height > pageHeight! &&
          pages.last.isNotEmpty) {
        pages.add([]);
        used = 2 * _margin;
      }
      pages.last.add(b);
      used += b.height;
    }
    final out = <({Uint8List png, int height})>[];
    for (final page in pages) {
      final h = pageHeight ??
          (page.fold(0.0, (a, b) => a + b.height) + 2 * _margin).ceil();
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(Rect.fromLTWH(0, 0, width.toDouble(), h.toDouble()),
          Paint()..color = const Color(0xFFFFFFFF));
      var y = _margin;
      for (final b in page) {
        b.paint(canvas, y);
        y += b.height;
      }
      final picture = recorder.endRecording();
      final image = await picture.toImage(width, h);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      picture.dispose();
      out.add((png: bytes!.buffer.asUint8List(), height: h));
    }
    return out;}
   String formatPaisa(int paisa) {
    final rupees = paisa / 100;
    return rupees.toStringAsFixed(2);
   }
}
