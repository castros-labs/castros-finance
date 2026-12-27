import 'dart:async';
import 'dart:convert';

import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Writes in the transaction where its receipt is. It runs in the background worker, so it waits for
/// the server. It adds nothing up: repeating it changes nothing, and it needs no write receipt.
class ReceiptTarget implements UploadTarget {
  const ReceiptTarget();

  static const _timeout = Duration(seconds: 20);
  static const _fromServer = GetOptions(source: Source.server);

  DocumentReference<Map<String, dynamic>> get _main => FirebaseFirestore.instance.collection('finance').doc('main');

  @override
  Future<bool> attach(Upload upload, DriveFileRef file) async {
    final transaction = _main.collection(upload.target.split('/').first).doc(upload.target.split('/').last);
    // Recorded without a connection, the transaction itself may still be on its way.
    await FirebaseFirestore.instance.waitForPendingWrites().timeout(_timeout);
    final stored = (await transaction.get(_fromServer).timeout(_timeout)).data();
    if (stored == null) throw TimeoutException('the transaction is not on the server yet');
    if (stored['receipt'] case {'fileId': final String id} when id == file.fileId) return true;
    if (stored['receiptPending'] != true) return false;

    final details = jsonDecode(upload.details) as Map<String, Object?>;
    final receipt = FinanceReceipt.fromJson({...file.toJson(), ...details}).toJson();
    await transaction
        .update({
          'receipt': {...receipt, 'uploadedAt': Timestamp.fromDate(file.uploadedAt)},
          'receiptPending': FieldValue.delete(),
          'updatedAt': FieldValue.serverTimestamp(),
        })
        .timeout(_timeout);
    return true;
  }

  /// Deleted transactions count: they can be restored.
  @override
  Future<bool> isUsed(Upload upload, String driveId) async {
    final found = await _main
        .collection('transactions')
        .where('receipt.fileId', isEqualTo: driveId)
        .limit(1)
        .get(_fromServer)
        .timeout(_timeout);
    return found.docs.isNotEmpty;
  }
}
