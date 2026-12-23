import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/strings.dart';
import '../../app/widgets/async_docs.dart';
import '../../app/widgets/feedback.dart';
import '../../app/widgets/form_scaffold.dart';
import '../../app/widgets/month_field.dart';
import '../../app/widgets/transaction_fields.dart';
import '../../application/doc.dart';
import '../../application/ledger/ledger_actions.dart';
import '../../application/recurring/recurring_actions.dart';
import '../../domain/recurring/recurring_rules.dart';

/// Creates or changes what repeats every month (RF-FIN-18). [transactionId] is one to repeat.
class RecurringFormPage extends ConsumerWidget {
  const RecurringFormPage({super.key, this.id, this.transactionId});

  final String? id;
  final String? transactionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final setup = ref.watch(ledgerSetupProvider);
    final settings = ref.watch(settingsProvider).value;
    if (setup == null || settings == null) return _page(const Center(child: CircularProgressIndicator()));
    final defaultMethodId = settings.value.defaultPaymentMethodId;
    if (id case final id?) {
      return AsyncDocs(
        value: ref.watch(recurringProvider),
        builder: (context, recurring) {
          final item = recurring.find(id);
          if (item == null) return _page(const Center(child: Text('Este recorrente já não existe.')));
          return _RecurringForm(setup: setup, defaultMethodId: null, before: item);
        },
      );
    }
    if (transactionId case final transactionId?) {
      return AsyncDocs(
        value: ref.watch(transactionProvider(transactionId)),
        builder: (context, tx) => tx == null
            ? _page(const Center(child: Text('Este movimento já não existe.')))
            : _RecurringForm(setup: setup, defaultMethodId: null, source: tx.value),
      );
    }
    return _RecurringForm(setup: setup, defaultMethodId: defaultMethodId);
  }

  static Widget _page(Widget body) => Scaffold(
    appBar: AppBar(title: const Text('Recorrente')),
    body: body,
  );
}

class _RecurringForm extends ConsumerStatefulWidget {
  const _RecurringForm({required this.setup, required this.defaultMethodId, this.before, this.source});

  final LedgerSetup setup;
  final String? defaultMethodId;
  final Doc<FinanceRecurring>? before;

  /// Transaction to repeat: its month already has one.
  final FinanceTransaction? source;

  @override
  ConsumerState<_RecurringForm> createState() => _RecurringFormState();
}

class _RecurringFormState extends ConsumerState<_RecurringForm> {
  final _fields = GlobalKey<TransactionFieldsState>();
  late final _initial = switch ((widget.before, widget.source)) {
    (final before?, _) => RecurringActions.occurrence(before, before.value.nextDueDate, widget.setup),
    // Only fills the fields: nothing of what it moved is repeated.
    (_, final source?) => source.copyWith(status: FinanceTransactionStatus.pending),
    _ => null,
  };
  late var _day =
      widget.before?.value.dayOfMonth ??
      (widget.source?.transactionDate ?? today()).day.clamp(1, RecurringRules.lastDay);
  late var _isVariable = widget.before?.value.variableAmount ?? false;
  late var _start = widget.before?.value.nextDueDate.yearMonth;
  late var _end = widget.before?.value.endMonth;
  var _busy = false;

  LisbonDate get _earliest => RecurringRules.earliest(
    _day,
    today: today(),
    before: widget.before?.value,
    after: widget.source?.transactionDate.yearMonth,
  );

  /// The month that was chosen, unless the day made it impossible.
  LisbonDate get _next {
    final earliest = _earliest;
    final start = _start;
    return start == null || start.isBefore(earliest.yearMonth) ? earliest : RecurringRules.dateIn(start, _day);
  }

  Future<void> _save() async {
    if (_busy) return;
    final input = await _fields.currentState!.submit();
    if (input == null || _busy || !mounted) return;
    final next = _next;
    final before = widget.before;
    final saved = await attempt(
      context,
      () async => ref
          .read(recurringActionsProvider)
          .save(
            input.draft,
            (day: _day, variableAmount: _isVariable, start: next.yearMonth, end: _end),
            widget.setup,
            before: before,
            after: widget.source?.transactionDate.yearMonth,
          ),
    );
    if (!saved || !mounted) return;
    _busy = true;
    if (before == null) {
      // Without a reminder, a month would wait until the app is opened (RF-FIN-71).
      final scheduler = ref.read(alertSchedulerProvider);
      if (!await scheduler.isAllowed()) await scheduler.requestPermission();
      ref.invalidate(alertsAllowedProvider);
      if (!mounted) return;
    }
    showMessage(context, 'Guardado · próxima vez ${PtFormat.date(next)}');
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final next = _next;
    final end = _end;
    final left = RecurringRules.remaining(next, end);
    return FormScaffold(
      title: widget.before == null ? 'Novo recorrente' : 'Editar recorrente',
      action: FinanceStrings.save,
      onAction: _save,
      child: TransactionFields(
        key: _fields,
        initial: _initial,
        setup: widget.setup,
        defaultMethodId: widget.defaultMethodId,
        isRecurring: true,
        children: [
          const Divider(height: 32),
          DropdownButtonFormField<int>(
            initialValue: _day,
            isExpanded: true,
            menuMaxHeight: 320,
            decoration: const InputDecoration(
              labelText: 'Dia do mês',
              helperText: 'Até 28, para existir em todos os meses.',
            ),
            items: [
              for (var day = 1; day <= RecurringRules.lastDay; day++) DropdownMenuItem(value: day, child: Text('$day')),
            ],
            onChanged: (day) => setState(() => _day = day!),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('O valor varia'),
            subtitle: const Text('Como a luz ou a água: escreve o valor antes de confirmar.'),
            value: _isVariable,
            onChanged: (isVariable) => setState(() => _isVariable = isVariable),
          ),
          MonthField(
            icon: Icons.event_repeat_outlined,
            label: widget.before == null ? 'Começa em' : 'Próxima vez',
            value: next.yearMonth,
            text: PtFormat.date(next),
            first: _earliest.yearMonth,
            onChanged: (month) => setState(() => _start = month),
          ),
          MonthField(
            icon: Icons.event_busy_outlined,
            label: 'Termina em',
            value: end,
            text: end == null
                ? 'Sem fim'
                : [FinanceStrings.month(end), if (left != null && left > 0) FinanceStrings.left(left)].join(' · '),
            first: next.yearMonth,
            onChanged: (month) => setState(() => _end = month),
            onCleared: () => setState(() => _end = null),
          ),
        ],
      ),
    );
  }
}
