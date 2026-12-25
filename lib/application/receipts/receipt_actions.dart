import 'package:castros_contracts/castros_contracts.dart';

import '../../domain/receipts/fiscal_qr_parser.dart';
import '../../domain/receipts/receipt_file.dart';
import '../../domain/receipts/receipt_reading.dart';
import '../../domain/receipts/receipt_text_reader.dart';
import 'receipt_reader.dart';

/// [file] is null when it is too big to keep in Google Drive.
typedef ReadReceipt = ({ReceiptReading reading, ReceiptFile? file});

/// Reads a receipt to fill in a transaction (RF-FIN-77…80), or only to attach it.
final class ReceiptActions {
  const ReceiptActions(this._reader, this._today);

  final ReceiptReader _reader;
  final LisbonDate Function() _today;

  /// Null when the owner gave up. [isKnown] tells whether an entity has a NIF: without one, the
  /// printed name is read too.
  Future<ReadReceipt?> read(ReceiptSource source, {required bool Function(String nif) isKnown}) =>
      _reader.open(source, (pages) async => _kept(source, pages, await _read(pages, isKnown)));

  /// Only the QR: nothing is filled in with it.
  Future<ReadReceipt?> readToAttach(ReceiptSource source) => _reader.open(
    source,
    (pages) async => _kept(source, pages, (await _fiscalQr(pages)).reading ?? const ReceiptReading()),
  );

  Future<ReceiptReading> _read(ReceiptPages pages, bool Function(String nif) isKnown) async {
    final (:reading, :issue) = await _fiscalQr(pages);
    if (reading != null) {
      final nif = reading.issuerNif;
      if (nif != null && isKnown(nif)) return reading;
      return reading.withPrintedName(ReceiptTextReader.printedName(await pages.lines(0)));
    }
    final lines = [for (var page = 0; page < pages.count; page++) await pages.lines(page)];
    return ReceiptReading.ofText(lines, today: _today(), qrIssue: issue);
  }

  Future<ReadReceipt> _kept(ReceiptSource source, ReceiptPages pages, ReceiptReading reading) async {
    final path = await pages.keep();
    return (
      reading: reading,
      file: path == null
          ? null
          : ReceiptFile(
              path: path,
              source: switch (source) {
                ReceiptSource.camera => FinanceReceiptSource.scan,
                ReceiptSource.file => FinanceReceiptSource.file,
              },
              docType: reading.docType,
              atcud: reading.atcud,
            ),
    );
  }

  Future<bool> show(String link) => _reader.show(link);
  Future<void> drop(ReceiptFile file) => _reader.drop(file.path);
  Future<void> cleanUp() => _reader.cleanUp();

  /// The first one that can be used, in whatever page it is, or why the first one found cannot.
  /// Other codes, such as the site of the shop, say nothing about the receipt.
  Future<({ReceiptReading? reading, FiscalQrIssue? issue})> _fiscalQr(ReceiptPages pages) async {
    FiscalQrIssue? issue;
    for (var page = 0; page < pages.count; page++) {
      for (final code in await pages.codes(page)) {
        final result = FiscalQrParser.parse(code, today: _today());
        if (result.reading != null) return result;
        if (result.issue != FiscalQrIssue.notFiscalQr) issue ??= result.issue;
      }
    }
    return (reading: null, issue: issue);
  }
}
