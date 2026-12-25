import 'dart:io';

import 'package:castros_core/castros_core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../application/receipts/receipt_reader.dart';
import '../../domain/receipts/receipt_pdf.dart';
import '../../domain/receipts/receipt_rows.dart';

/// ML Kit: the scanner belongs to Google Play services; QR and text are read by models inside the
/// app, so they work offline. What was read is never logged, not even when something fails.
class MlKitReceiptReader implements ReceiptReader {
  const MlKitReceiptReader();

  /// ReceiptChannel.kt.
  static const _android = MethodChannel('castros_finance/receipts');
  static const _types = XTypeGroup(label: 'Faturas', mimeTypes: ['application/pdf', 'image/jpeg', 'image/png']);

  @override
  Future<T?> open<T>(ReceiptSource source, Future<T> Function(ReceiptPages pages) work) async {
    _MlKitPages? pages;
    try {
      final (:images, :pdf) = switch (source) {
        ReceiptSource.camera => (images: await _scan(), pdf: null),
        ReceiptSource.file => await _choose(),
      };
      if (images == null) return null;
      pages = _MlKitPages(images, pdf);
      return await work(pages);
    } on PlatformException {
      throw const ReceiptException(ReceiptIssue.unreadableFile);
    } finally {
      await pages?.close();
      await _android.invokeMethod<void>('clean', {'drafts': false});
    }
  }

  @override
  Future<bool> show(String link) async => await _android.invokeMethod<bool>('openLink', {'link': link}) ?? false;

  @override
  Future<void> drop(String path) async {
    try {
      await File(path).delete();
    } on FileSystemException {
      // Gone already.
    }
  }

  @override
  Future<void> cleanUp() => _android.invokeMethod('clean', {'drafts': true});

  Future<List<String>?> _scan() async {
    if (await _android.invokeMethod<bool>('canScan') != true) {
      throw const ReceiptException(ReceiptIssue.scannerUnavailable);
    }
    final scanner = DocumentScanner(options: DocumentScannerOptions(pageLimit: ReceiptReader.maxPages));
    try {
      return (await scanner.scanDocument()).images;
    } on PlatformException catch (error) {
      // The plugin has a single code; giving up only differs in the message.
      if (error.message == 'Operation cancelled') return null;
      throw const ReceiptException(ReceiptIssue.scannerUnavailable);
    } finally {
      await scanner.close();
    }
  }

  Future<({List<String>? images, String? pdf})> _choose() async {
    final file = await openFile(acceptedTypeGroups: const [_types]);
    if (file == null) return (images: null, pdf: null);
    if (!await _isPdf(file)) return (images: [file.path], pdf: null);
    final images = await _android.invokeListMethod<String>('renderPdf', {
      'path': file.path,
      'maxPages': ReceiptReader.maxPages,
    });
    return (images: images, pdf: file.path);
  }

  /// By its content: the name and the type come from the app that shared the file.
  static Future<bool> _isPdf(XFile file) async {
    final start = await File(file.path).openRead(0, 5).expand((bytes) => bytes).toList();
    return String.fromCharCodes(start) == '%PDF-';
  }
}

class _MlKitPages implements ReceiptPages {
  _MlKitPages(this._paths, this._pdf) : _images = [for (final path in _paths) InputImage.fromFilePath(path)];

  final List<String> _paths;

  /// The file that was chosen, if it was a PDF: it is kept as it is.
  final String? _pdf;
  final List<InputImage> _images;
  final _codes = BarcodeScanner(formats: [BarcodeFormat.qrCode]);
  final _text = TextRecognizer();

  @override
  int get count => _images.length;

  @override
  Future<List<String>> codes(int page) async => [
    for (final code in await _codes.processImage(_images[page])) ?code.rawValue,
  ];

  @override
  Future<List<String>> lines(int page) async {
    final recognised = await _text.processImage(_images[page]);
    return receiptRows([
      for (final block in recognised.blocks)
        for (final line in block.lines)
          (text: line.text, left: line.boundingBox.left, top: line.boundingBox.top, bottom: line.boundingBox.bottom),
    ]);
  }

  @override
  Future<String?> keep() async {
    final Uint8List bytes;
    if (_pdf case final pdf?) {
      if (await File(pdf).length() > DriveClient.maxBytes) return null;
      bytes = await File(pdf).readAsBytes();
    } else {
      final pages = await MlKitReceiptReader._android.invokeListMethod<Map<Object?, Object?>>('compress', {
        'paths': _paths,
      });
      bytes = receiptPdf([
        for (final page in pages!)
          (jpeg: page['jpeg']! as Uint8List, width: page['width']! as int, height: page['height']! as int),
      ]);
    }
    final path = await MlKitReceiptReader._android.invokeMethod<String>('newDraft');
    await File(path!).writeAsBytes(bytes, flush: true);
    return path;
  }

  Future<void> close() => Future.wait([_codes.close(), _text.close()]);
}
