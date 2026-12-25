import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:image/image.dart' as img;
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import '../utils/money.dart';
import 'invoice_renderer.dart';

/// Errors: 'permission', 'bluetooth_off', 'connect_failed', 'write_failed'.
class ThermalPrintService {
  Future<List<BluetoothInfo>> pairedPrinters() async {
    await _ready();
    return PrintBluetoothThermal.pairedBluetooths;
  }

  Future<void> printBill(BillData data, String mac, {bool wide = false}) async {
    final paper = wide ? PaperSize.mm80 : PaperSize.mm58;
    final gen = Generator(paper, await CapabilityProfile.load());
    final bytes = <int>[...gen.reset()];
    if (_plainAscii(data)) {
      bytes.addAll(_textBill(gen, data));
    } else {
      final page =
          (await InvoiceRenderer(data, width: wide ? 576 : 384).render())
              .single;
      final full = img.decodePng(page.png)!;
      // Short strips avoid overflowing cheap printer buffers.
      for (var y = 0; y < full.height; y += 256) {
        final h = full.height - y < 256 ? full.height - y : 256;
        bytes.addAll(gen.imageRaster(
            img.copyCrop(full, x: 0, y: y, width: full.width, height: h)));
      }
    }
    bytes.addAll(gen.feed(3));
    await _send(mac, bytes);
  }

  Future<void> testPrint(String mac) async {
    final gen = Generator(PaperSize.mm58, await CapabilityProfile.load());
    await _send(mac, [...gen.reset(), ...gen.text('Test OK'), ...gen.feed(3)]);
  }

  bool _plainAscii(BillData d) =>
      d.draft.language == 'en' &&
      d.signature == null &&
      [
        d.shop.name, d.shop.phone, d.shop.address, d.shop.payInfo,
        d.draft.customerName, d.draft.notes,
        for (final i in d.draft.items) '${i.name}${i.unit}',
      ].every((s) => s.codeUnits.every((c) => c == 10 || c >= 32 && c < 127));

  List<int> _textBill(Generator g, BillData data) {
    final d = data.draft;
    const center = PosStyles(align: PosAlign.center);
    List<int> pair(String a, String b) => g.row([
          PosColumn(text: a, width: 6),
          PosColumn(
              text: b,
              width: 6,
              styles: const PosStyles(align: PosAlign.right)),
        ]);
    List<int> line(String s) =>
        s.isEmpty ? const [] : g.text(s, styles: center);
    return [
      ...g.text(data.shop.name,
          styles: const PosStyles(align: PosAlign.center, bold: true)),
      ...line(data.shop.address),
      ...line(data.shop.phone),
      ...g.hr(),
      ...pair(data.number, d.date.toIso8601String().substring(0, 10)),
      if (d.customerName.isNotEmpty) ...g.text(d.customerName),
      ...g.hr(),
      for (final i in d.items) ...[
        ...g.text(i.name),
        ...pair(
            '${formatQty(i.qtyMilli)} ${i.unit} x ${formatPaisa(i.ratePaisa, symbol: false)}',
            formatPaisa(i.totalPaisa, symbol: false)),
        if (i.discountPaisa > 0)
          ...pair('Item discount', formatPaisa(i.discountPaisa)),
      ],
      ...g.hr(),
      ...pair('Subtotal', formatPaisa(d.subtotalPaisa)),
      if (d.discountPaisa > 0)
        ...pair('Discount', formatPaisa(d.discountPaisa)),
      if (d.taxPaisa > 0) ...pair('Tax', formatPaisa(d.taxPaisa)),
      if (d.deliveryPaisa > 0)
        ...pair('Delivery', formatPaisa(d.deliveryPaisa)),
      ...pair('Total', formatPaisa(d.totalPaisa)),
      ...pair('Received', formatPaisa(data.paid)),
      if (data.returned > 0) ...pair('Returns', formatPaisa(data.returned)),
      ...pair('Balance', formatPaisa(data.balance)),
      ...line(data.shop.payInfo),
      ...line(d.notes),
    ];
  }

  Future<void> _ready() async {
    // Denied here means Android 12+ refused "Nearby devices".
    if (!(await Permission.bluetoothConnect.request()).isGranted) {
      throw StateError('permission');
    }
    if (!await PrintBluetoothThermal.bluetoothEnabled) {
      throw StateError('bluetooth_off');
    }
  }

  Future<void> _send(String mac, List<int> bytes) async {
    await _ready();
    if (!await PrintBluetoothThermal.connect(macPrinterAddress: mac)) {
      throw StateError('connect_failed');
    }
    try {
      if (!await PrintBluetoothThermal.writeBytes(bytes)) {
        throw StateError('write_failed');
      }
    } finally {
      await PrintBluetoothThermal.disconnect;
    }
  }
}
