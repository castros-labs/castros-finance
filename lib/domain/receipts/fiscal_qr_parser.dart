import 'package:castros_contracts/castros_contracts.dart';

import 'nif_validator.dart';
import 'receipt_reading.dart';

/// Fiscal QR of the AT (Portaria 195/2020): `code:value` fields joined by `*` (RF-FIN-78;
/// finance-receipt.json, `qr`).
abstract final class FiscalQrParser {
  static final _start = RegExp(r'^A:[^*]*\*B:');
  static final _date = RegExp(r'^(\d{4})(\d{2})(\d{2})$');

  /// The only decimal separator allowed is the point, always with two digits.
  static final _amount = RegExp(r'^\d{1,9}\.\d{2}$');

  static ({ReceiptReading? reading, FiscalQrIssue? issue}) parse(String text, {required LisbonDate today}) {
    if (!_start.hasMatch(text)) return _refused(FiscalQrIssue.notFiscalQr);
    final fields = <String, String>{};
    for (final field in text.split('*')) {
      final colon = field.indexOf(':');
      if (colon > 0) fields.putIfAbsent(field.substring(0, colon), () => field.substring(colon + 1).trim());
    }
    if (fields['E'] == 'A') return _refused(FiscalQrIssue.cancelledDocument);
    final docType = FinanceReceiptDocType.values.where((type) => type.wire == fields['D']).firstOrNull;
    if (docType == null) return _refused(FiscalQrIssue.unsupportedDocType);

    final date = _dateOf(fields['F'] ?? '');
    final total = fields['O'] ?? '';
    final amount = _amount.hasMatch(total) ? Money.parseEuros(total) : Money.zero;
    if (date == null || amount.isZero) return _refused(FiscalQrIssue.incompleteQr);
    if (date.isAfter(today)) return _refused(FiscalQrIssue.futureDate);

    final nif = fields['A']!;
    final isIssuer = NifValidator.isIssuer(nif);
    final atcud = fields['H'] ?? '';
    return (
      reading: ReceiptReading(
        amount: amount,
        date: date,
        issuerNif: isIssuer ? nif : null,
        docType: docType,
        atcud: atcud.isEmpty || atcud.length > 70 ? null : atcud,
        warnings: {
          if (date.daysUntil(today) > ReceiptReading.maxAgeDays) ReceiptWarning.oldDocument,
          if (!isIssuer) ReceiptWarning.invalidIssuerNif,
        },
      ),
      issue: null,
    );
  }

  static ({ReceiptReading? reading, FiscalQrIssue? issue}) _refused(FiscalQrIssue issue) =>
      (reading: null, issue: issue);

  static LisbonDate? _dateOf(String text) {
    final m = _date.firstMatch(text);
    if (m == null) return null;
    try {
      return LisbonDate(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
    } on ArgumentError {
      return null;
    }
  }
}
