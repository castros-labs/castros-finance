import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/doc.dart';

import '../../domain/ledger/third_party_share.dart';
import '../../domain/ledger/transaction_rules.dart';
import '../../domain/recurring/recurring_rules.dart';
import '../ledger/ledger_actions.dart';
import 'recurring_repository.dart';

/// When it repeats. [start] is the month of the next one.
typedef RecurringSchedule = ({int day, bool variableAmount, YearMonth start, YearMonth? end});

/// Use cases of the recurring transactions (RF-FIN-18). A refused change throws [LedgerException].
final class RecurringActions {
  const RecurringActions(this._repository, this._ledger, this._today);

  final RecurringRepository _repository;
  final LedgerActions _ledger;
  final LisbonDate Function() _today;

  /// The draft goes through the same checks as a transaction made today. [after] is the month of the
  /// transaction it was copied from: that month is not repeated.
  void save(
    TransactionDraft draft,
    RecurringSchedule schedule,
    LedgerSetup setup, {
    Doc<FinanceRecurring>? before,
    YearMonth? after,
  }) {
    final known = before?.value;
    final template = _ledger.templateOf(draft, setup, before: known?.template);
    final earliest = RecurringRules.earliest(schedule.day, today: _today(), before: known, after: after);
    final chosen = RecurringRules.dateIn(schedule.start, schedule.day);
    final next = chosen.isBefore(earliest) ? earliest : chosen;
    if (RecurringRules.remaining(next, schedule.end) == 0) throw const LedgerException(LedgerIssue.recurringEnded);
    final recurring = FinanceRecurring(
      template: template,
      dayOfMonth: schedule.day,
      variableAmount: schedule.variableAmount,
      nextDueDate: next,
      lastGeneratedMonth: known?.lastGeneratedMonth,
      endMonth: schedule.end,
      // One that ended starts again with a later last month; one the owner stopped stays stopped.
      active: known == null || known.active || RecurringRules.hasEnded(known),
      schemaVersion: 1,
    );
    if (before == null) {
      _repository.create(recurring);
    } else {
      _repository.update(before, recurring);
    }
  }

  /// Starting again never creates the months in which it was stopped.
  void setActive(Doc<FinanceRecurring> recurring, {required bool active}) {
    final value = recurring.value;
    if (!active) return _repository.update(recurring, value.copyWith(active: false));
    final next = RecurringRules.firstDue(value.dayOfMonth, from: _today(), after: value.lastGeneratedMonth);
    if (RecurringRules.remaining(next, value.endMonth) == 0) throw const LedgerException(LedgerIssue.recurringEnded);
    _repository.update(recurring, value.copyWith(active: true, nextDueDate: next));
  }

  void delete(String id) => _repository.delete(id);

  /// Creates what is due and not created yet. All the months go in one write: in separate ones, the
  /// server could end with the next date of the wrong month.
  void generate(Doc<FinanceRecurring> recurring, LedgerSetup setup) {
    if (needsReview(recurring.value, setup)) return;
    final dates = RecurringRules.datesUntil(recurring.value, _today());
    if (dates.isEmpty) return;
    _repository.createOccurrences(
      recurring,
      dates.fold(recurring.value, (value, date) => RecurringRules.advance(value, date.yearMonth)),
      {for (final date in dates) date.yearMonth: occurrence(recurring, date, setup)},
    );
  }

  void rememberAmount(String id, Money amount) => _repository.rememberAmount(id, amount);

  /// Something it uses was archived or deleted: nothing is created until the owner chooses another.
  /// The months wait, they are not lost.
  static bool needsReview(FinanceRecurring recurring, LedgerSetup setup) {
    final template = recurring.template;
    bool hasAccount(String? id) => setup.accounts.find(id)?.value.archived == false;
    final method = setup.methods.find(template.paymentMethodId)?.value;
    final isReady = switch (template.type) {
      FinanceTransactionType.expense => method != null && !method.archived && hasAccount(method.accountId),
      FinanceTransactionType.transfer => hasAccount(template.accountId) && hasAccount(template.toAccountId),
      _ => hasAccount(template.accountId),
    };
    final personId = template.thirdParty?.thirdPartyId;
    return !isReady ||
        (personId != null && setup.thirdParties.find(personId)?.value.archived != false) ||
        (template.categoryId != null && setup.categories.find(template.categoryId) == null);
  }

  /// The transaction of [date], waiting for the owner. Statement, card payment and Round Up are
  /// decided when it is confirmed; of the Round Up it only says that it was not wanted.
  static FinanceTransaction occurrence(Doc<FinanceRecurring> recurring, LisbonDate date, LedgerSetup setup) {
    final template = recurring.value.template;
    final method = setup.methods.find(template.paymentMethodId)?.value;
    final share = template.thirdParty;
    final isOwn = template.type != FinanceTransactionType.transfer;
    final entity = isOwn ? LedgerActions.findEntity(setup, template.entityName ?? '') : null;
    // One without a category learns it like any other transaction.
    final category = template.categoryId == null && isOwn
        ? LedgerActions.suggest(
            setup,
            type: template.type,
            description: template.description,
            entityName: template.entityName ?? '',
            entity: entity,
          )
        : (categoryId: template.categoryId, source: template.categorySource, ruleId: null);
    return FinanceTransaction(
      type: template.type,
      status: FinanceTransactionStatus.pending,
      transactionDate: date,
      accountingMonth: date.yearMonth,
      description: template.description,
      entityId: template.entityId ?? entity?.id,
      entityName: template.entityName,
      categoryId: category.categoryId,
      categorySource: category.source,
      amountCents: template.amountCents,
      accountId: method?.accountId ?? template.accountId,
      paymentMethodId: template.paymentMethodId,
      toAccountId: template.toAccountId,
      roundUp: (template.skipRoundUp ?? false) && method?.roundUp != null
          ? FinanceTransactionRoundUp(
              cents: Money.zero,
              skipped: true,
              portfolioId: method!.roundUp!.destinationPortfolioId,
            )
          : null,
      // The amount of a variable one changes after the part was calculated.
      thirdParty: share == null ? null : ThirdPartyPart.of(share).shareOf(template.amountCents) ?? share,
      recurringId: recurring.id,
      notes: template.notes,
      schemaVersion: 1,
    );
  }
}
