import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/setup/setup_actions.dart';
import '../application/setup/setup_repository.dart';
import '../data/firestore/firestore_setup_repository.dart';

/// Composition root: the only place that knows which repositories are used.
final setupRepositoryProvider = Provider<SetupRepository>((ref) {
  final repository = FirestoreSetupRepository();
  ref.onDispose(repository.dispose);
  return repository;
});

/// The device's calendar date. The phone is assumed to be in Portugal.
LisbonDate today() {
  final now = DateTime.now();
  return LisbonDate(now.year, now.month, now.day);
}

final setupActionsProvider = Provider<SetupActions>((ref) => SetupActions(ref.watch(setupRepositoryProvider), today));

final settingsProvider = StreamProvider<Doc<FinanceSettings>>((ref) => _perSession(ref, (r) => r.watchSettings()));
final accountsProvider = StreamProvider<DocList<FinanceAccount>>((ref) => _perSession(ref, (r) => r.watchAccounts()));
final methodsProvider = StreamProvider<DocList<FinancePaymentMethod>>(
  (ref) => _perSession(ref, (r) => r.watchMethods()),
);
final categoriesProvider = StreamProvider<DocList<FinanceCategory>>(
  (ref) => _perSession(ref, (r) => r.watchCategories()),
);
final writeErrorsProvider = StreamProvider<String>((ref) => ref.watch(setupRepositoryProvider).writeErrors);

/// Listens only while the owner session is active: signing out closes the listeners before the
/// local cache is wiped, and the next session starts new ones.
Stream<T> _perSession<T>(Ref ref, Stream<T> Function(SetupRepository repository) watch) {
  final active = ref.watch(ownerSessionProvider.select((session) => session.isActive));
  return active ? watch(ref.watch(setupRepositoryProvider)) : const Stream.empty();
}
