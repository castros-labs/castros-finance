import 'package:castros_contracts/castros_contracts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../application/home/home_repository.dart';
import 'finance_store.dart';

class FirestoreHomeRepository implements HomeRepository {
  const FirestoreHomeRepository(this._store);

  final FinanceStore _store;

  @override
  Stream<HomeSettings> watch() => _store.systemSettings
      .snapshots(includeMetadataChanges: true)
      .map((snapshot) => (layout: _layout(snapshot.data()), fromServer: !snapshot.metadata.isFromCache));

  @override
  void saveLayout(DashboardLayout layout) => _store.commit(
    (batch) => batch.set(_store.systemSettings, {
      'dashboards': {'finance': DashboardLayout.fromJson(layout.toJson()).toJson()},
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true)),
  );

  /// Null, so the first order, when there is none or it breaks its contract.
  static DashboardLayout? _layout(Map<String, dynamic>? data) {
    final stored = switch (data?['dashboards']) {
      final Map<Object?, Object?> dashboards => dashboards['finance'],
      _ => null,
    };
    if (stored is! Map) return null;
    try {
      return DashboardLayout.fromJson({for (final MapEntry(:key, :value) in stored.entries) '$key': value});
    } on ContractViolation catch (violation) {
      debugPrint('finance: invalid dashboard at ${violation.path}');
      return null;
    }
  }
}
