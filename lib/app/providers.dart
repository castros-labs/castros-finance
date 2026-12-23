import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/categorization/rules_actions.dart';
import '../application/categorization/rules_repository.dart';
import '../application/doc.dart';
import '../application/ledger/ledger_actions.dart';
import '../application/ledger/ledger_repository.dart';
import '../application/setup/setup_actions.dart';
import '../application/setup/setup_repository.dart';
import '../data/firestore/finance_store.dart';
import '../data/firestore/firestore_ledger_repository.dart';
import '../data/firestore/firestore_rules_repository.dart';
import '../data/firestore/firestore_setup_repository.dart';

/// Composition root: the only place that knows which repositories are used.
final _storeProvider = Provider<FinanceStore>((ref) {
  final store = FinanceStore();
  ref.onDispose(store.dispose);
  return store;
});
final setupRepositoryProvider = Provider<SetupRepository>((ref) => FirestoreSetupRepository(ref.watch(_storeProvider)));
final ledgerRepositoryProvider = Provider<LedgerRepository>(
  (ref) => FirestoreLedgerRepository(ref.watch(_storeProvider)),
);
final rulesRepositoryProvider = Provider<RulesRepository>((ref) => FirestoreRulesRepository(ref.watch(_storeProvider)));

/// The device's calendar date. The phone is assumed to be in Portugal.
LisbonDate today() {
  final now = DateTime.now();
  return LisbonDate(now.year, now.month, now.day);
}

final setupActionsProvider = Provider<SetupActions>((ref) => SetupActions(ref.watch(setupRepositoryProvider), today));
final ledgerActionsProvider = Provider<LedgerActions>(
  (ref) => LedgerActions(ref.watch(ledgerRepositoryProvider), today),
);
final rulesActionsProvider = Provider<RulesActions>((ref) => RulesActions(ref.watch(rulesRepositoryProvider)));

final settingsProvider = StreamProvider<Doc<FinanceSettings>>(
  (ref) => _perSession(ref, setupRepositoryProvider, (r) => r.watchSettings()),
);
final accountsProvider = StreamProvider<DocList<FinanceAccount>>(
  (ref) => _perSession(ref, setupRepositoryProvider, (r) => r.watchAccounts()),
);
final methodsProvider = StreamProvider<DocList<FinancePaymentMethod>>(
  (ref) => _perSession(ref, setupRepositoryProvider, (r) => r.watchMethods()),
);
final categoriesProvider = StreamProvider<DocList<FinanceCategory>>(
  (ref) => _perSession(ref, setupRepositoryProvider, (r) => r.watchCategories()),
);
final entitiesProvider = StreamProvider<DocList<FinanceEntity>>(
  (ref) => _perSession(ref, rulesRepositoryProvider, (r) => r.watchEntities()),
);
final rulesProvider = StreamProvider<DocList<FinanceCategoryRule>>(
  (ref) => _perSession(ref, rulesRepositoryProvider, (r) => r.watchRules()),
);
final writeErrorsProvider = StreamProvider<String>((ref) => ref.watch(_storeProvider).writeErrors);

/// What a transaction needs from the other documents; null until everything is loaded.
final ledgerSetupProvider = Provider<LedgerSetup?>(
  (ref) => switch ((
    ref.watch(accountsProvider).value,
    ref.watch(methodsProvider).value,
    ref.watch(categoriesProvider).value,
    ref.watch(entitiesProvider).value,
    ref.watch(rulesProvider).value,
  )) {
    (final accounts?, final methods?, final categories?, final entities?, final rules?) => (
      accounts: accounts,
      methods: methods,
      categories: categories,
      entities: entities,
      rules: rules,
    ),
    _ => null,
  },
);

/// Only the months on screen are listened to (RNF-02).
final transactionsProvider = StreamProvider.autoDispose.family<DocList<FinanceTransaction>, YearMonth>(
  (ref, month) => _perSession(ref, ledgerRepositoryProvider, (r) => r.watchMonth(month)),
);
final summaryProvider = StreamProvider.autoDispose.family<FinanceMonthSummary?, YearMonth>(
  (ref, month) => _perSession(ref, ledgerRepositoryProvider, (r) => r.watchSummary(month)),
);
final transactionProvider = StreamProvider.autoDispose.family<Doc<FinanceTransaction>?, String>(
  (ref, id) => _perSession(ref, ledgerRepositoryProvider, (r) => r.watchTransaction(id)),
);

/// Listens only while the owner session is active: signing out closes the listeners before the
/// local cache is wiped, and the next session starts new ones.
Stream<T> _perSession<T, R>(Ref ref, Provider<R> repository, Stream<T> Function(R repository) watch) {
  final active = ref.watch(ownerSessionProvider.select((session) => session.isActive));
  return active ? watch(ref.watch(repository)) : const Stream.empty();
}
