import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/doc.dart';

import '../../domain/setup/setup_rules.dart';
import 'third_party_repository.dart';

/// Use cases of the third parties (RF-FIN-17). A refused change throws [SetupException].
final class ThirdPartyActions {
  const ThirdPartyActions(this._repository);

  final ThirdPartyRepository _repository;

  /// [opening] is what was to settle before the first transaction; positive when they owe the owner.
  void save(
    String name,
    Money opening, {
    required DocList<FinanceThirdParty> thirdParties,
    Doc<FinanceThirdParty>? before,
  }) {
    final wanted = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    // Two people with the same name could not be told apart in a list.
    final isTaken = thirdParties.docs.any(
      (other) => other.id != before?.id && normalizeText(other.value.name) == normalizeText(wanted),
    );
    if (isTaken) throw const SetupException(SetupIssue.thirdPartyNameTaken);
    if (before != null) {
      _repository.update(before, before.value.copyWith(name: wanted, openingBalanceCents: opening));
    } else {
      _repository.create(
        FinanceThirdParty(
          name: wanted,
          openingBalanceCents: opening,
          balanceCents: opening,
          archived: false,
          schemaVersion: 1,
        ),
      );
    }
  }

  /// Someone with a balance stays in sight.
  void setArchived(Doc<FinanceThirdParty> thirdParty, {required bool archived}) {
    if (archived && !thirdParty.value.balanceCents.isZero) {
      throw const SetupException(SetupIssue.thirdPartyNotSettled);
    }
    _repository.update(thirdParty, thirdParty.value.copyWith(archived: archived));
  }

  Future<void> delete(String id) async {
    if (await _repository.isInUse(id)) throw const SetupException(SetupIssue.thirdPartyInUse);
    _repository.delete(id);
  }
}
