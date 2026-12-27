import 'dart:async';

import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/alerts/alert.dart';
import '../domain/ledger/statements.dart';
import 'providers.dart';
import 'router.dart';
import 'routes.dart';
import 'strings.dart';

class FinanceApp extends ConsumerStatefulWidget {
  const FinanceApp({super.key});

  @override
  ConsumerState<FinanceApp> createState() => _FinanceAppState();
}

class _FinanceAppState extends ConsumerState<FinanceApp> {
  final _router = buildRouter();
  late final StreamSubscription<AlertTarget<AlertKind>> _taps;
  late final StreamSubscription<String> _lost;

  /// To open, tapped before there was a session.
  AlertTarget<AlertKind>? _tapped;

  /// Names still to show in [_showLost].
  final _lostNames = <String>[];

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
    _lost = ref.read(lostChangesProvider).names.listen((name) {
      _lostNames.add(name);
      _showLost();
    });
    _router.routerDelegate.addListener(_openTapped);
    // Android can close the app while a receipt is being read.
    unawaited(ref.read(receiptActionsProvider).cleanUp());
  }

  @override
  void dispose() {
    unawaited(_taps.cancel());
    unawaited(_lost.cancel());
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
        AlertKind.recurringPending || AlertKind.bridgePending => Routes.pending,
      }),
    );
  }

  /// A dialog, over any page: what the owner wrote is gone, and a message of a few seconds could be
  /// missed. Behind the PIN screen nothing is drawn, so there may be no page yet: it waits for one.
  void _showLost() {
    if (!mounted || _lostNames.isEmpty) return;
    final context = _router.routerDelegate.navigatorKey.currentContext;
    if (context == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showLost());
      return;
    }
    for (final name in _lostNames) {
      unawaited(
        showDialog<void>(
          context: context,
          // Only its button closes it: a tap meant for the page would hide it.
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            title: const Text(FinanceStrings.changeLost),
            content: Text(FinanceStrings.changedElsewhere(name)),
            actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
          ),
        ),
      );
    }
    _lostNames.clear();
  }

  void _syncAlerts(List<Alert<AlertKind>>? alerts) {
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
        unawaited(ref.read(lostChangesProvider).checkInherited());
        WidgetsBinding.instance.addPostFrameCallback((_) => _openTapped());
      }
    });
    ref.listen(ownerSessionProvider.select((s) => s.status), (_, status) {
      if (status == SessionStatus.signedOut || status == SessionStatus.noAccess) {
        _written.clear();
        _generated.clear();
        _lostNames.clear();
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
