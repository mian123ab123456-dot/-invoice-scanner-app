import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../db/app_database.dart';
import '../utils/file_name.dart';

enum ScanFilter { original, clean, gray }

Uint8List _process((String, ScanFilter) job) {
  var image = img.decodeImage(File(job.$1).readAsBytesSync());
  if (image == null) throw StateError('bad_image');
  image = img.bakeOrientation(image);
  if (image.width > 1600) image = img.copyResize(image, width: 1600);
  if (job.$2 != ScanFilter.original) image = img.grayscale(image);
  if (job.$2 == ScanFilter.clean) {
    image = img.adjustColor(image, contrast: 1.5, brightness: 1.15);
  }
  return img.encodeJpg(image, quality: 80);
}

// Separate function, so the isolate closure captures only these two values.
Future<Uint8List> _inIsolate(String path, ScanFilter filter) =>
    Isolate.run(() => _process((path, filter)));

class ScannerService {
  final _picker = ImagePicker();

  Future<List<String>> fromCamera() async {
    final x = await _picker.pickImage(
        source: ImageSource.camera, maxWidth: 2400, maxHeight: 2400);
    return [if (x != null) x.path];
  }

  Future<List<String>> fromGallery() async {
    final list =
        await _picker.pickMultiImage(maxWidth: 2400, maxHeight: 2400);
    return [for (final x in list) x.path];
  }

  /// Crop and rotate. Returns the old path if cancelled.
  Future<String> crop(String path, String title) async {
    final result = await ImageCropper().cropImage(sourcePath: path, uiSettings: [
      AndroidUiSettings(toolbarTitle: title, lockAspectRatio: false),
    ]);
    return result?.path ?? path;
  }

  /// Pages are processed one at a time, off the UI thread.
  Future<File> savePdf(List<String> pages, String name, ScanFilter filter,
      {bool receipt = false}) async {
    if (pages.isEmpty) throw StateError('no_items');
    final doc = pw.Document();
    for (final path in pages) {
      final jpg = await _inIsolate(path, filter);
      final image = pw.MemoryImage(jpg);
      final format = receipt
          ? PdfPageFormat(80 * PdfPageFormat.mm,
              80 * PdfPageFormat.mm * image.height! / image.width!)
          : PdfPageFormat.a4;
      doc.addPage(pw.Page(
          pageFormat: format,
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Center(child: pw.Image(image))));
    }
    final dir = await getApplicationDocumentsDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final clean = safeFileName(name);
    final file = File(p.join(dir.path, '${clean}_$stamp.pdf'));
    await file.writeAsBytes(await doc.save(), flush: true);
    final db = await AppDatabase.instance;
    await db.insert('documents', {
      'name': clean,
      'path': file.path,
      'created': DateTime.now().toIso8601String(),
    });
    return file;
  }

  /// Deletes picker and cropper leftovers. Call only with no scan open.
  Future<void> clearTemp() async {
    final dir = await getTemporaryDirectory();
    await for (final f in dir.list()) {
      await f.delete(recursive: true);
    }
  }
}
