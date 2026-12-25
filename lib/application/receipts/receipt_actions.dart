import 'package:castros_contracts/castros_contracts.dart';

import '../../domain/receipts/fiscal_qr_parser.dart';
import '../../domain/receipts/receipt_reading.dart';
import '../../domain/receipts/receipt_text_reader.dart';
import 'receipt_reader.dart';

/// Reads a receipt to fill in a transaction (RF-FIN-77…80).
final class ReceiptActions {
  const ReceiptActions(this._reader, this._today);

  final ReceiptReader _reader;
  final LisbonDate Function() _today;

  /// Null when the owner gave up. [isKnown] tells whether an entity has a NIF: without one, the
  /// printed name is read too.
  Future<ReceiptReading?> read(ReceiptSource source, {required bool Function(String nif) isKnown}) =>
      _reader.open(source, (pages) async {
        final (:reading, :issue) = await _fiscalQr(pages);
        if (reading != null) {
          final nif = reading.issuerNif;
          if (nif != null && isKnown(nif)) return reading;
          return reading.withPrintedName(ReceiptTextReader.printedName(await pages.lines(0)));
        }
        final lines = [for (var page = 0; page < pages.count; page++) await pages.lines(page)];
        return ReceiptReading.ofText(lines, today: _today(), qrIssue: issue);
      });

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
