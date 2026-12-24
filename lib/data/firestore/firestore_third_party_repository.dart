import 'package:castros_contracts/castros_contracts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../application/doc.dart';
import '../../application/third_parties/third_party_repository.dart';
import 'finance_store.dart';
import 'firestore_json.dart';

/// `finance/main/thirdParties`.
class FirestoreThirdPartyRepository implements ThirdPartyRepository {
  const FirestoreThirdPartyRepository(this._store);

  final FinanceStore _store;

  CollectionReference<Map<String, dynamic>> get _thirdParties => _store.collection('thirdParties');

  @override
  Stream<DocList<FinanceThirdParty>> watchThirdParties() => _store.watchCached(
    _thirdParties,
    FinanceThirdParty.fromJson,
    (a, b) => normalizeText(a.value.name).compareTo(normalizeText(b.value.name)),
  );

  @override
  void create(FinanceThirdParty thirdParty) =>
      _store.commit((batch) => batch.set(_thirdParties.doc(), forCreate(_checked(thirdParty))));

  @override
  void update(Doc<FinanceThirdParty> before, FinanceThirdParty after) {
    // The balance belongs to the increments: it only follows a corrected opening balance.
    final json = changes(before.value.toJson(), _checked(after.copyWith(balanceCents: before.value.balanceCents)));
    final difference = after.openingBalanceCents - before.value.openingBalanceCents;
    if (!difference.isZero) json['balanceCents'] = FieldValue.increment(difference.cents);
    if (json.isEmpty) return;
    _store.commit(
      (batch) => batch.update(_thirdParties.doc(before.id), {...json, 'updatedAt': FieldValue.serverTimestamp()}),
    );
  }

  @override
  void delete(String id) => _store.commit((batch) {
    _store.deleteForGood(batch, [_thirdParties.doc(id)]);
    _store.audit(batch, _thirdParties.doc(id), 'Terceiro sem movimentos apagado');
  });

  @override
  Future<bool> isInUse(String id) =>
      _store.anyOnServer([_store.collection('transactions').where('thirdParty.thirdPartyId', isEqualTo: id)]);

  static Map<String, Object?> _checked(FinanceThirdParty thirdParty) =>
      FinanceThirdParty.fromJson(thirdParty.toJson()).toJson();
}
