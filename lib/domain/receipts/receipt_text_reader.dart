import 'package:castros_contracts/castros_contracts.dart';

import 'nif_validator.dart';
import 'receipt_reading.dart';

/// Conservative rules for a receipt without a usable QR (RF-FIN-79; finance-receipt.json, `text`).
/// When in doubt a field stays null: typing it costs less than noticing that it is wrong.
abstract final class ReceiptTextReader {
  static final _total = RegExp('total|a pagar');
  static final _notTotal = RegExp('iva|sub.?total|base|desconto|iliquido|imposto|artigos|qtd');

  /// `12,40`, `12.40` or `1.234,56`; not part of a date or a longer number, not a percentage.
  static final _amount = RegExp(r'(?<![\d.,-])(\d{1,3}(?:\.\d{3})+|\d{1,6})[.,](\d{2})(?![.,]?\d|\s*%)');
  static final _onlyAmount = RegExp(r'^(?:€|eur)?\s*[\d.,]+\s*(?:€|eur|euros)?$');

  /// Thousands apart by a space look like two numbers: `1 234,56` or a quantity and a price.
  static final _splitAmount = RegExp(r'\d\s+\d{3}[.,]\d{2}(?!\d)');

  static final _date = RegExp(
    r'(?<!\d)(?:(\d{4})-(\d{2})-(\d{2})|(\d{2})/(\d{2})/(\d{4})|(\d{2})-(\d{2})-(\d{4})|(\d{2})\.(\d{2})\.(\d{4}))(?!\d)',
  );

  static final _nifLabel = RegExp(r'\bn\.?i\.?f(?![a-z])|contribuinte|nipc');
  static final _customer = RegExp('cliente|adquirente|consumidor');
  static final _nif = RegExp(r'(?<!\d)\d{3}[ .]?\d{3}[ .]?\d{3}(?!\d)');

  static final _notName = RegExp(r'fatura|factura|recibo|talao|original|duplicado|contribuinte|nipc|\bnif\b');
  static final _letter = RegExp('[a-z]');

  static ({Money? amount, LisbonDate? date, String? issuerNif}) read(List<String> lines, {required LisbonDate today}) {
    final plain = [
      for (final line in lines)
        if (normalizeText(line) case final text when text.isNotEmpty) text,
    ];
    return (amount: _amountOf(plain), date: _dateOf(plain, today), issuerNif: _nifOf(plain));
  }

  /// First line at the top that can be a name.
  static String? printedName(List<String> lines) {
    for (final line in lines) {
      final name = line.trim().replaceAll(RegExp(r'\s+'), ' ');
      final plain = normalizeText(name);
      if (_letter.allMatches(plain).length < 3 || _notName.hasMatch(plain)) continue;
      return name.length > 200 ? name.substring(0, 200).trim() : name;
    }
    return null;
  }

  static Money? _amountOf(List<String> lines) {
    Money? largest;
    for (final (i, line) in lines.indexed) {
      if (!_total.hasMatch(line) || _notTotal.hasMatch(line)) continue;
      var source = line;
      if (!_amount.hasMatch(line) && i + 1 < lines.length && _onlyAmount.hasMatch(lines[i + 1])) source = lines[i + 1];
      // Which of the two it is decides the total, so there is none.
      if (_splitAmount.hasMatch(source)) return null;
      for (final m in _amount.allMatches(source)) {
        final amount = Money.parseEuros('${m[1]!.replaceAll('.', '')}.${m[2]}');
        if (amount.isPositive && (largest == null || amount > largest)) largest = amount;
      }
    }
    return largest;
  }

  static LisbonDate? _dateOf(List<String> lines, LisbonDate today) {
    for (final m in lines.expand(_date.allMatches)) {
      final isIso = m[1] != null;
      final parts = [
        for (var i = 1; i <= m.groupCount; i++)
          if (m[i] case final part?) int.parse(part),
      ];
      final LisbonDate date;
      try {
        date = isIso ? LisbonDate(parts[0], parts[1], parts[2]) : LisbonDate(parts[2], parts[1], parts[0]);
      } on ArgumentError {
        continue;
      }
      if (!date.isAfter(today) && date.daysUntil(today) <= ReceiptReading.maxAgeDays) return date;
    }
    return null;
  }

  /// The issuer comes before the customer, whose NIF may be on a line of its own.
  static String? _nifOf(List<String> lines) {
    for (final line in lines) {
      if (_customer.hasMatch(line)) return null;
      if (!_nifLabel.hasMatch(line)) continue;
      for (final m in _nif.allMatches(line)) {
        final nif = m[0]!.replaceAll(RegExp('[ .]'), '');
        if (NifValidator.isIssuer(nif)) return nif;
      }
    }
    return null;
  }
}
