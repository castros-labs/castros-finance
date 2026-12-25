enum ReceiptSource { camera, file }

enum ReceiptIssue {
  /// Google downloads the scanner the first time it is used, and that needs a connection.
  scannerUnavailable,
  unreadableFile,
}

final class ReceiptException implements Exception {
  const ReceiptException(this.issue);

  final ReceiptIssue issue;
}

/// The pages of a receipt. What they say is never stored or logged (RF-FIN-83).
abstract interface class ReceiptPages {
  int get count;

  /// Text of the QR codes on a page.
  Future<List<String>> codes(int page);

  /// Lines of text on a page, from top to bottom. Slower than [codes].
  Future<List<String>> lines(int page);

  /// Path of the receipt as a PDF, kept until [ReceiptReader.drop]. Null when it is too big to send.
  Future<String?> keep();
}

/// Gets a receipt and reads it on the phone (ADR-0012).
abstract interface class ReceiptReader {
  /// At most this many pages are read.
  static const maxPages = 5;

  /// Null when the owner gave up. The images are deleted when [work] ends, except what it kept. A failure throws
  /// [ReceiptException].
  Future<T?> open<T>(ReceiptSource source, Future<T> Function(ReceiptPages pages) work);

  /// Opens a receipt that is in Google Drive. False when the phone has nothing to open it.
  Future<bool> show(String link);

  /// Deletes a receipt that was kept and will not be used.
  Future<void> drop(String path);

  /// Deletes what a reading that did not end left on the phone, and what was kept.
  Future<void> cleanUp();
}
