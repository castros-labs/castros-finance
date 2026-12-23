import 'dart:async';

import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/alerts/alert_scheduler.dart';
import '../application/categorization/rules_actions.dart';
import '../application/categorization/rules_repository.dart';
import '../application/doc.dart';
import '../application/ledger/ledger_actions.dart';
import '../application/ledger/ledger_repository.dart';
import '../application/recurring/recurring_actions.dart';
import '../application/recurring/recurring_repository.dart';
import '../application/setup/setup_actions.dart';
import '../application/setup/setup_repository.dart';
import '../application/third_parties/third_party_actions.dart';
import '../application/third_parties/third_party_repository.dart';
import '../data/firestore/finance_store.dart';
import '../data/firestore/firestore_ledger_repository.dart';
import '../data/firestore/firestore_recurring_repository.dart';
import '../data/firestore/firestore_rules_repository.dart';
import '../data/firestore/firestore_setup_repository.dart';
import '../data/firestore/firestore_third_party_repository.dart';
import '../data/notifications/local_alert_scheduler.dart';
import '../domain/alerts/alert.dart';
import '../domain/ledger/statements.dart';
import '../domain/ledger/transaction_rules.dart';
import '../domain/recurring/recurring_rules.dart';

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
final thirdPartyRepositoryProvider = Provider<ThirdPartyRepository>(
  (ref) => FirestoreThirdPartyRepository(ref.watch(_storeProvider)),
);
final recurringRepositoryProvider = Provider<RecurringRepository>(
  (ref) => FirestoreRecurringRepository(ref.watch(_storeProvider)),
);

/// The device's calendar date. The phone is assumed to be in Portugal.
LisbonDate today() {
  final now = DateTime.now();
  return LisbonDate(now.year, now.month, now.day);
}

/// [today] for what has to change by itself at midnight: statements close with the app open.
final todayProvider = NotifierProvider<_Today, LisbonDate>(_Today.new);

class _Today extends Notifier<LisbonDate> {
  Timer? _midnight;

  @override
  LisbonDate build() {
    // The timer stops while the phone sleeps.
    final lifecycle = AppLifecycleListener(onResume: _refresh);
    ref.onDispose(() {
      lifecycle.dispose();
      _midnight?.cancel();
    });
    _wait();
    return today();
  }

  void _refresh() {
    state = today();
    _wait();
  }

  void _wait() {
    final now = DateTime.now();
    _midnight?.cancel();
    _midnight = Timer(DateTime(now.year, now.month, now.day + 1, 0, 0, 1).difference(now), _refresh);
  }
}

final setupActionsProvider = Provider<SetupActions>((ref) => SetupActions(ref.watch(setupRepositoryProvider), today));
final ledgerActionsProvider = Provider<LedgerActions>(
  (ref) => LedgerActions(ref.watch(ledgerRepositoryProvider), today),
);
final rulesActionsProvider = Provider<RulesActions>((ref) => RulesActions(ref.watch(rulesRepositoryProvider)));
final thirdPartyActionsProvider = Provider<ThirdPartyActions>(
  (ref) => ThirdPartyActions(ref.watch(thirdPartyRepositoryProvider)),
);
final recurringActionsProvider = Provider<RecurringActions>(
  (ref) => RecurringActions(ref.watch(recurringRepositoryProvider), ref.watch(ledgerActionsProvider), today),
);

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
final statementsProvider = StreamProvider<DocList<FinanceCardStatement>>(
  (ref) => _perSession(ref, ledgerRepositoryProvider, (r) => r.watchStatements()),
);
final thirdPartiesProvider = StreamProvider<DocList<FinanceThirdParty>>(
  (ref) => _perSession(ref, thirdPartyRepositoryProvider, (r) => r.watchThirdParties()),
);
final recurringProvider = StreamProvider<DocList<FinanceRecurring>>(
  (ref) => _perSession(ref, recurringRepositoryProvider, (r) => r.watchRecurring()),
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
    ref.watch(statementsProvider).value,
    ref.watch(thirdPartiesProvider).value,
  )) {
    (
      final accounts?,
      final methods?,
      final categories?,
      final entities?,
      final rules?,
      final statements?,
      final thirdParties?,
    ) =>
      (
        accounts: accounts,
        methods: methods,
        categories: categories,
        entities: entities,
        rules: rules,
        statements: statements,
        thirdParties: thirdParties,
      ),
    _ => null,
  },
);

/// Recurring transactions waiting to be confirmed or skipped, oldest first (RF-FIN-18).
final pendingProvider = StreamProvider<List<Doc<FinanceTransaction>>>(
  (ref) => _perSession(
    ref,
    ledgerRepositoryProvider,
    (r) => r.watchPending().map((list) => [...list.docs.where((tx) => TransactionRules.isPending(tx.value))]),
  ),
);
final occurrencesProvider = StreamProvider.autoDispose.family<DocList<FinanceTransaction>, String>(
  (ref, id) => _perSession(ref, ledgerRepositoryProvider, (r) => r.watchOccurrences(id)),
);

/// Active ones that cannot create anything until the owner looks at them.
final recurringToReviewProvider = Provider<Set<String>>((ref) {
  final setup = ref.watch(ledgerSetupProvider);
  final recurring = ref.watch(recurringProvider).value;
  if (setup == null || recurring == null) return const {};
  return {
    for (final item in recurring.docs)
      if (item.value.active && RecurringActions.needsReview(item.value, setup)) item.id,
  };
});

/// With a transaction to create today; null until everything is loaded.
final dueRecurringProvider = Provider<List<Doc<FinanceRecurring>>?>((ref) {
  final recurring = ref.watch(recurringProvider).value;
  if (recurring == null || ref.watch(ledgerSetupProvider) == null) return null;
  final today = ref.watch(todayProvider);
  final toReview = ref.watch(recurringToReviewProvider);
  return [
    for (final item in recurring.docs)
      if (!toReview.contains(item.id) && RecurringRules.datesUntil(item.value, today).isNotEmpty) item,
  ];
});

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

final statementTransactionsProvider = StreamProvider.autoDispose.family<DocList<FinanceTransaction>, String>(
  (ref, id) => _perSession(ref, ledgerRepositoryProvider, (r) => r.watchStatementTransactions(id)),
);
final statementPaymentsProvider = StreamProvider.autoDispose.family<DocList<FinanceTransaction>, String>(
  (ref, id) => _perSession(ref, ledgerRepositoryProvider, (r) => r.watchStatementPayments(id)),
);
final thirdPartyTransactionsProvider = StreamProvider.autoDispose.family<DocList<FinanceTransaction>, String>(
  (ref, id) => _perSession(ref, ledgerRepositoryProvider, (r) => r.watchThirdPartyTransactions(id)),
);

/// Statements of each card, by account id; null until everything is loaded.
final cardBillsProvider = Provider<Map<String, List<CardBill>>?>((ref) {
  final accounts = ref.watch(accountsProvider).value;
  final statements = ref.watch(statementsProvider).value;
  if (accounts == null || statements == null) return null;
  final byId = {for (final statement in statements.docs) statement.id: statement.value};
  return {
    for (final account in accounts.docs)
      if (account.value.creditCard case final card?)
        account.id: StatementRules.billsOf(account.id, card, byId, today: ref.watch(todayProvider)),
  };
});

final alertSchedulerProvider = Provider<AlertScheduler>((ref) => LocalAlertScheduler());
final alertsAllowedProvider = FutureProvider.autoDispose<bool>((ref) {
  // The owner may have changed it in the settings of the phone.
  final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(lifecycle.dispose);
  return ref.watch(alertSchedulerProvider).isAllowed();
});

/// Every reminder that should be scheduled (RF-FIN-71); null until everything is loaded.
final alertsProvider = Provider<List<Alert>?>((ref) {
  final bills = ref.watch(cardBillsProvider);
  final accounts = ref.watch(accountsProvider).value;
  final recurring = ref.watch(recurringProvider).value;
  final pending = ref.watch(pendingProvider).value;
  if (bills == null || accounts == null || recurring == null || pending == null) return null;
  final today = ref.watch(todayProvider);
  final toReview = ref.watch(recurringToReviewProvider);
  return [
    ...cardAlerts(
      [
        for (final account in accounts.docs)
          if (!account.value.archived)
            (accountId: account.id, name: account.value.name, bills: bills[account.id] ?? const []),
      ],
      today: today,
      formatMoney: PtFormat.money,
      formatDate: PtFormat.date,
    ),
    ...recurringAlerts([
      for (final tx in pending) (date: tx.value.transactionDate, name: tx.value.entityName ?? tx.value.description),
      for (final item in recurring.docs)
        if (!toReview.contains(item.id))
          for (final date in RecurringRules.datesUntil(item.value, today.addDays(_alertDays)))
            (date: date, name: item.value.template.entityName ?? item.value.template.description),
    ], today: today),
  ];
});

/// How far ahead recurring transactions have a reminder: two months without opening the app.
const _alertDays = 62;

/// Listens only while the owner session is active: signing out closes the listeners before the
/// local cache is wiped, and the next session starts new ones.
Stream<T> _perSession<T, R>(Ref ref, Provider<R> repository, Stream<T> Function(R repository) watch) {
  final active = ref.watch(ownerSessionProvider.select((session) => session.isActive));
  return active ? watch(ref.watch(repository)) : const Stream.empty();
}
