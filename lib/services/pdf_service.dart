import 'dart:io';
import 'dart:typed_data';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../utils/file_name.dart';
import 'invoice_renderer.dart';

class PdfService {
  Future<Uint8List> build(BillData data, {bool receipt = false}) async {
    final pages = await InvoiceRenderer(data,
            width: receipt ? 576 : 1240, pageHeight: receipt ? null : 1754)
        .render();
    final doc = pw.Document();
    for (final page in pages) {
      final format = receipt
          ? PdfPageFormat(
              80 * PdfPageFormat.mm, 80 * PdfPageFormat.mm * page.height / 576)
          : PdfPageFormat.a4;
      final image = pw.MemoryImage(page.png);
      doc.addPage(pw.Page(
          pageFormat: format,
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Image(image, fit: pw.BoxFit.contain)));
    }
    return doc.save();
  }

  Future<File> save(Uint8List bytes, String name) async {
    final dir = await getApplicationDocumentsDirectory();
    return File(p.join(dir.path, '${safeFileName(name)}.pdf'))
        .writeAsBytes(bytes, flush: true);
  }

  /// Opens the share sheet; the user picks WhatsApp and the contact.
  Future<void> share(File file, String message) => SharePlus.instance
      .share(ShareParams(files: [XFile(file.path)], text: message));

  Future<void> printPdf(Uint8List bytes) =>
      Printing.layoutPdf(onLayout: (_) async => bytes);
}
