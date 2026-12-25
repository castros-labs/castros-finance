import 'package:castros_contracts/castros_contracts.dart';

import 'receipt_text_reader.dart';

/// Why the fiscal QR was not used (RF-FIN-78).
enum FiscalQrIssue { notFiscalQr, cancelledDocument, unsupportedDocType, incompleteQr, futureDate }

enum ReceiptWarning { oldDocument, invalidIssuerNif }

/// What a receipt says. A field that was not read with confidence is null: the app never guesses.
final class ReceiptReading {
  const ReceiptReading({
    this.amount,
    this.date,
    this.issuerNif,
    this.printedName,
    this.docType,
    this.atcud,
    this.qrIssue,
    this.warnings = const {},
  });

  /// A receipt older than this is read with a warning, and its date in the text is not trusted.
  static const maxAgeDays = 400;

  /// Without a fiscal QR that can be used. The name is at the top of the first page.
  factory ReceiptReading.ofText(List<List<String>> pages, {required LisbonDate today, FiscalQrIssue? qrIssue}) {
    final text = ReceiptTextReader.read([for (final page in pages) ...page], today: today);
    final isReadable = text.amount != null || text.date != null || text.issuerNif != null;
    return ReceiptReading(
      amount: text.amount,
      date: text.date,
      issuerNif: text.issuerNif,
      printedName: isReadable ? ReceiptTextReader.printedName(pages.firstOrNull ?? const []) : null,
      qrIssue: qrIssue,
    );
  }

  /// The QR does not have the name.
  ReceiptReading withPrintedName(String? name) => ReceiptReading(
    amount: amount,
    date: date,
    issuerNif: issuerNif,
    printedName: name,
    docType: docType,
    atcud: atcud,
    qrIssue: qrIssue,
    warnings: warnings,
  );

  final Money? amount;
  final LisbonDate? date;
  final String? issuerNif;

  /// Only a proposal, for a NIF that no entity has.
  final String? printedName;

  /// From the QR only.
  final FinanceReceiptDocType? docType;
  final String? atcud;

  /// Why the text was read instead of the QR; null without a fiscal QR.
  final FiscalQrIssue? qrIssue;
  final Set<ReceiptWarning> warnings;

  /// A credit note gives the money back.
  bool get isRefund => docType == FinanceReceiptDocType.creditNote;

  bool get isEmpty => amount == null && date == null && issuerNif == null && printedName == null;
}
