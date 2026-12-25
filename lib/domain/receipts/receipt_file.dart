import 'package:castros_contracts/castros_contracts.dart';

/// A receipt on the phone, ready to be sent to Google Drive. [docType] and [atcud] come from its QR.
final class ReceiptFile {
  const ReceiptFile({required this.path, required this.source, this.docType, this.atcud});

  final String path;
  final FinanceReceiptSource source;
  final FinanceReceiptDocType? docType;
  final String? atcud;
}

/// Where the receipt of a transaction goes in Google Drive (docs/04-domain/receipt-scan.md). What
/// changes in the transaction later does not move or rename it.
abstract final class ReceiptPlace {
  static String folderOf(FinanceTransaction tx) {
    final date = tx.transactionDate.yearMonth;
    return 'Finance/Receipts/${'$date'.replaceAll('-', '/')}';
  }

  /// `2026-12-15_Loja A_12,40.pdf`
  static String nameOf(FinanceTransaction tx) {
    final who = (tx.entityName ?? tx.description).replaceAll(_notInNames, ' ').replaceAll(_spaces, ' ').trim();
    final cents = tx.amountCents.cents;
    final amount = '${cents ~/ 100},${'${cents % 100}'.padLeft(2, '0')}';
    return '${tx.transactionDate}_${who}_$amount.pdf';
  }

  /// Not accepted by Windows, where the owner may keep a copy.
  static final _notInNames = RegExp(r'[\\/:*?"<>|\x00-\x1f]');
  static final _spaces = RegExp(r'\s+');
}
