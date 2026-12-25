import 'dart:async';
import 'dart:io';

import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';

import '../../domain/receipts/receipt_file.dart';
import '../doc.dart';
import '../ledger/ledger_repository.dart';

/// Keeps the receipts of the transactions in the owner's Google Drive (RF-FIN-82, 83). Nothing here
/// changes an amount, a balance or a month.
final class ReceiptKeeper {
  const ReceiptKeeper(this._repository, this._uploads);

  final LedgerRepository _repository;
  final DriveUploads _uploads;

  static String targetOf(String transactionId) => 'transactions/$transactionId';

  /// Leaves [file] waiting to be sent. False when it could not be stored on the phone.
  Future<bool> attach(Doc<FinanceTransaction> tx, ReceiptFile file) async {
    // First: the worker throws away a file that its transaction is not waiting for.
    if (tx.value.receiptPending != true) _repository.awaitReceipt(tx.id);
    try {
      await _uploads.add(
        target: targetOf(tx.id),
        folder: ReceiptPlace.folderOf(tx.value),
        name: ReceiptPlace.nameOf(tx.value),
        mimeType: DriveFileRefMimeType.pdf.wire,
        file: File(file.path),
        details: {'source': file.source.wire, 'docType': ?file.docType?.wire, 'atcud': ?file.atcud},
      );
      return true;
    } on FileSystemException {
      _repository.removeReceipt(tx.id);
      return false;
    }
  }

  /// "Remover fatura": one that was sent goes to the trash of the Drive.
  Future<void> remove(Doc<FinanceTransaction> tx) async {
    _repository.removeReceipt(tx.id);
    await _uploads.discardOf(targetOf(tx.id));
    if (tx.value.receipt case final receipt?) {
      await _uploads.trash(target: targetOf(tx.id), driveId: receipt.fileId, name: receipt.name);
    }
  }

  /// "Desfazer" a new transaction: what was not sent yet stays off the Drive.
  Future<void> forget(String transactionId) => _uploads.discardOf(targetOf(transactionId));

  /// "Descartar" one that could not be sent.
  Future<void> discard(Upload upload) async {
    await _uploads.discard(upload);
    if (upload.kind == UploadKind.upload) _repository.removeReceipt(upload.target.split('/').last);
  }
}
