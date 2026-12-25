import 'dart:async';

import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../application/doc.dart';
import '../domain/alerts/alert.dart';
import '../domain/ledger/statements.dart';
import 'providers.dart';
import 'router.dart';
import 'routes.dart';

class FinanceApp extends ConsumerStatefulWidget {
  const FinanceApp({super.key});

  @override
  ConsumerState<FinanceApp> createState() => _FinanceAppState();
}

class _FinanceAppState extends ConsumerState<FinanceApp> {
  final _router = buildRouter();
  late final StreamSubscription<AlertTarget> _taps;

  /// To open, tapped before there was a session.
  AlertTarget? _tapped;

  /// Last status written to each statement, so that one the server refuses is not written forever.
  final _written = <String, String>{};

  /// Next date of each recurring transaction already asked for, for the same reason.
  final _generated = <String, LisbonDate>{};

  @override
  void initState() {
    super.initState();
    _taps = ref.read(alertSchedulerProvider).taps.listen((target) {
      _tapped = target;
      if (ref.read(ownerSessionProvider).isActive) _openTapped();
    });
    _router.routerDelegate.addListener(_openTapped);
    // Android can close the app while a receipt is being read.
    unawaited(ref.read(receiptActionsProvider).cleanUp());
  }

  @override
  void dispose() {
    unawaited(_taps.cancel());
    _router.dispose();
    super.dispose();
  }

  /// Over what is on screen, so that "back" returns to it. The biometric lock stays above the
  /// router: nothing shows before it is unlocked.
  void _openTapped() {
    final target = _tapped;
    // Right after the start, Início is not there yet: the listener calls again.
    if (target == null || _router.routerDelegate.currentConfiguration.isEmpty) return;
    _tapped = null;
    unawaited(
      _router.push(switch (target.kind) {
        AlertKind.cardStatement => Routes.card(target.id),
        AlertKind.recurringPending => Routes.pending,
      }),
    );
  }

  void _syncAlerts(List<Alert>? alerts) {
    if (alerts == null || !ref.read(ownerSessionProvider).isActive) return;
    unawaited(ref.read(alertSchedulerProvider).sync(alerts));
  }

  void _updateStatus(Map<String, List<CardBill>>? cards) {
    if (cards == null || !ref.read(ownerSessionProvider).isActive) return;
    final late = <String, FinanceStatementStatus>{};
    for (final bill in cards.values.expand((bills) => bills)) {
      if (bill.statement.status == bill.status) continue;
      final attempt = '${bill.status.wire} ${bill.statement.totalCents} ${bill.statement.paidCents}';
      if (_written[bill.id] == attempt) continue;
      _written[bill.id] = attempt;
      late[bill.id] = bill.status;
    }
    ref.read(ledgerActionsProvider).updateStatementStatus(late);
  }

  /// Creates the pending transactions on opening the app and when the day changes (RF-FIN-18).
  void _generate(List<Doc<FinanceRecurring>>? due) {
    final setup = ref.read(ledgerSetupProvider);
    if (due == null || setup == null || !ref.read(ownerSessionProvider).isActive) return;
    for (final recurring in due) {
      final next = recurring.value.nextDueDate;
      if (_generated[recurring.id] == next) continue;
      _generated[recurring.id] = next;
      ref.read(recurringActionsProvider).generate(recurring, setup);
    }
  }

  @override
  Widget build(BuildContext context) {
    // A new session always starts on the home screen.
    ref.listen(ownerSessionProvider.select((s) => s.isActive), (wasActive, isActive) {
      if (wasActive == true && !isActive) _router.go(Routes.home);
      if (isActive) {
        _syncAlerts(ref.read(alertsProvider));
        unawaited(ref.read(driveUploadsProvider).resume());
        WidgetsBinding.instance.addPostFrameCallback((_) => _openTapped());
      }
    });
    ref.listen(ownerSessionProvider.select((s) => s.status), (_, status) {
      if (status == SessionStatus.signedOut || status == SessionStatus.noAccess) {
        _written.clear();
        _generated.clear();
        unawaited(ref.read(alertSchedulerProvider).clear());
      }
    });
    ref.listen(alertsProvider, (_, alerts) => _syncAlerts(alerts));
    ref.listen(cardBillsProvider, (_, cards) => _updateStatus(cards));
    ref.listen(dueRecurringProvider, (_, due) => _generate(due));
    // Biometric lock is mandatory in Finance (RF-FIN-74): CastrosModule.finance turns it on.
    return CastrosApp(module: CastrosModule.finance, routerConfig: _router);
  }
}
