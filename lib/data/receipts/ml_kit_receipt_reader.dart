import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../application/receipts/receipt_reader.dart';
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
      final images = switch (source) {
        ReceiptSource.camera => await _scan(),
        ReceiptSource.file => await _choose(),
      };
      if (images == null) return null;
      pages = _MlKitPages(images);
      return await work(pages);
    } on PlatformException {
      throw const ReceiptException(ReceiptIssue.unreadableFile);
    } finally {
      await pages?.close();
      await cleanUp();
    }
  }

  @override
  Future<void> cleanUp() => _android.invokeMethod('clean');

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

  Future<List<String>?> _choose() async {
    final file = await openFile(acceptedTypeGroups: const [_types]);
    if (file == null) return null;
    if (!await _isPdf(file)) return [file.path];
    return _android.invokeListMethod<String>('renderPdf', {'path': file.path, 'maxPages': ReceiptReader.maxPages});
  }

  /// By its content: the name and the type come from the app that shared the file.
  static Future<bool> _isPdf(XFile file) async {
    final start = await File(file.path).openRead(0, 5).expand((bytes) => bytes).toList();
    return String.fromCharCodes(start) == '%PDF-';
  }
}

class _MlKitPages implements ReceiptPages {
  _MlKitPages(List<String> paths) : _images = [for (final path in paths) InputImage.fromFilePath(path)];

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

  Future<void> close() => Future.wait([_codes.close(), _text.close()]);
}
