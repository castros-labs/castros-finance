import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';

import '../application/receipts/receipt_reader.dart';
import '../domain/ledger/transaction_flow.dart';
import '../domain/ledger/transaction_rules.dart';
import '../domain/receipts/receipt_reading.dart';
import '../domain/setup/setup_rules.dart';

/// pt-PT texts used by more than one screen.
abstract final class FinanceStrings {
  static const save = 'Guardar';
  static const archive = 'Arquivar';
  static const unarchive = 'Repor';
  static const delete = 'Apagar';
  static const archived = 'Arquivadas';
  static const required = 'Preencha este campo.';

  static const changeLost = 'Alteração não guardada';
  static String changedElsewhere(String name) =>
      '$name: este movimento foi alterado noutro aparelho. A sua alteração não foi guardada. Repita-a.';
  static const changedWhileOpen = 'Este movimento foi alterado noutro aparelho. Volte a abri-lo para o alterar.';

  static const merchantOrDescription = 'Indique o comerciante ou escreva uma descrição.';
  static const uncategorized = 'Por categorizar';
  static const starterRules = 'Regras iniciais';

  static const transfer = 'Transferência';
  static const withdrawal = 'Levantamento';
  static const cardPayment = 'Pagamento de cartão';
  static const onBehalfOf = 'Por conta de';
  static const settle = 'Registar acerto';

  static const recurring = 'Recorrentes';
  static const repeat = 'Repetir todos os meses';
  static const pending = 'Pendentes';
  static const confirm = 'Confirmar';
  static const skip = 'Saltar';
  static const dismiss = 'Ignorar';

  static String left(int count) => count == 1 ? 'falta 1' : 'faltam $count';

  static const customizeHome = 'Personalizar Início';

  /// `a 10 de novembro`, or `em novembro` when all of it counts.
  static String comparedDate(LisbonDate date, {required bool isWholeMonth}) =>
      isWholeMonth ? 'em ${monthName(date.month)}' : 'a ${date.day} de ${monthName(date.month)}';

  /// `menos 45,00 € do que a 10 de novembro`.
  static String comparedAmount(Money difference, String since) =>
      _compared(difference.cents, PtFormat.money(difference.abs()), since);

  static String comparedPoints(int points, String since) =>
      _compared(points, points.abs() == 1 ? '1 ponto' : '${points.abs()} pontos', since);

  static String _compared(int difference, String size, String since) =>
      difference == 0 ? 'O mesmo que $since' : '${difference < 0 ? 'menos' : 'mais'} $size do que $since';

  /// `Atualizado às 09:12`, with the day when it is not today.
  static String updatedAt(DateTime at, {required LisbonDate today}) {
    final date = LisbonDate(at.year, at.month, at.day);
    final time = '${'${at.hour}'.padLeft(2, '0')}:${'${at.minute}'.padLeft(2, '0')}';
    return date == today ? 'Atualizado às $time' : 'Atualizado a ${PtFormat.date(date)} às $time';
  }

  static String transactionFlow(TransactionFlow flow) => switch (flow) {
    TransactionFlow.income => 'Rendimentos',
    TransactionFlow.expense => 'Gastos',
    TransactionFlow.activity => 'Atividades',
    TransactionFlow.neutral => 'Transferências e outros',
  };

  static const _months = [
    'janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', //
    'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro',
  ];
  static const _weekdays = ['Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado', 'Domingo'];

  static String monthName(int month) => _months[month - 1];

  /// `fevereiro de 2026`.
  static String month(YearMonth month) => '${_months[month.month - 1]} de ${month.year}';

  static String statement(YearMonth accountingMonth) => 'Extrato de ${month(accountingMonth)}';

  static String statementStatus(FinanceStatementStatus status) => switch (status) {
    FinanceStatementStatus.open => 'Em curso',
    FinanceStatementStatus.closed => 'Por pagar',
    FinanceStatementStatus.paid => 'Pago',
  };

  /// `Sexta, 16/01/2026`.
  static String day(LisbonDate date) => '${_weekdays[date.weekday - 1]}, ${PtFormat.date(date)}';

  static String transactionType(FinanceTransactionType type) => switch (type) {
    FinanceTransactionType.expense => 'Despesa',
    FinanceTransactionType.income => 'Receita',
    FinanceTransactionType.transfer => transfer,
    FinanceTransactionType.investment => 'Investimento',
    FinanceTransactionType.settlement => 'Acerto',
  };

  static const fromReceipt = 'da fatura';
  static const receiptEmpty = 'Não foi possível ler a fatura. Preencha os campos.';
  static const receiptDateMissing = 'Data não lida: confirme-a.';

  static const receiptTooBig = 'O ficheiro tem mais de 5 MB: a fatura não fica guardada.';
  static const receiptNotKept = 'Não foi possível guardar a fatura neste telemóvel.';

  /// The app of the repairs.
  static const tech = 'castro\'s tech';
  static const fundingAccounts = 'Contas do castro\'s tech';
  static const bridgeBeforeOpening =
      'É anterior à abertura da conta: o saldo de abertura já inclui este dinheiro. Ignore-o ou escolha outra conta.';

  static String bridgePending(int count) =>
      count == 1 ? '1 movimento do $tech por confirmar' : '$count movimentos do $tech por confirmar';

  /// Finance only knows the keys: the names are written in castro's tech.
  static String fundingKey(String key) => switch (key) {
    'cash' => 'Numerário',
    'checking' => 'Conta à ordem',
    _ => key,
  };

  static const uploads = 'Faturas por enviar';
  static const authorizeDrive = 'Autorizar o Google Drive';

  static String uploadState(Upload upload) => switch (upload.issue) {
    UploadIssue.authorization => 'Falta autorizar o Google Drive.',
    UploadIssue.network =>
      upload.state == UploadState.failed ? 'Não foi possível falar com o Google Drive.' : 'Volta a tentar sozinha.',
    UploadIssue.quota => 'O Google Drive está cheio.',
    UploadIssue.disabled => 'A Google Drive API não está ativa no projeto.',
    UploadIssue.rejected => 'O Google Drive recusou o pedido.',
    UploadIssue.missingFile => 'O ficheiro já não está neste telemóvel.',
    null => upload.kind == UploadKind.trash ? 'Vai para o lixo do Google Drive.' : 'Segue assim que houver rede.',
  };

  static String receiptIssue(ReceiptIssue issue) => switch (issue) {
    ReceiptIssue.scannerUnavailable =>
      'O digitalizador não abriu. A primeira vez precisa de rede; pode escolher um ficheiro.',
    ReceiptIssue.unreadableFile => 'Não foi possível abrir este ficheiro.',
  };

  static String fiscalQrIssue(FiscalQrIssue issue) => switch (issue) {
    FiscalQrIssue.cancelledDocument => 'Documento anulado',
    FiscalQrIssue.unsupportedDocType => 'O QR não é de uma fatura',
    FiscalQrIssue.incompleteQr || FiscalQrIssue.notFiscalQr => 'QR incompleto',
    FiscalQrIssue.futureDate => 'O QR tem uma data futura',
  };

  static String receiptWarning(ReceiptWarning warning) => switch (warning) {
    ReceiptWarning.oldDocument => 'Fatura antiga.',
    ReceiptWarning.invalidIssuerNif => 'O NIF do QR não é válido.',
  };

  static String ledgerIssue(LedgerIssue issue) => switch (issue) {
    LedgerIssue.descriptionMissing => merchantOrDescription,
    LedgerIssue.dateInFuture => 'A data não pode ser futura.',
    LedgerIssue.dateBeforeOpening => 'Data anterior à abertura da conta.',
    LedgerIssue.methodMissing => 'Escolha o método de pagamento.',
    LedgerIssue.methodNotFound => 'O método escolhido já não existe.',
    LedgerIssue.accountNotFound => 'A conta escolhida já não existe.',
    LedgerIssue.accountArchived => 'Esta conta foi arquivada. Escolha outra.',
    LedgerIssue.sameAccount => 'Escolha duas contas diferentes.',
    LedgerIssue.cardTransfer => 'Não é possível transferir dinheiro a partir de um cartão de crédito.',
    LedgerIssue.categoryNotFound => 'Não foi possível ler a categoria deste movimento.',
    LedgerIssue.categoryNotAllowed => 'Esta categoria não serve para este tipo de movimento.',
    LedgerIssue.thirdPartyNotFound => 'A pessoa escolhida já não existe.',
    LedgerIssue.shareNotPossible => shareTooBig,
    LedgerIssue.directionMissing => 'Indique se recebeu ou pagou.',
    LedgerIssue.cardSettlement => 'Um acerto não pode usar um cartão de crédito.',
    LedgerIssue.recurringEnded => 'O último mês já passou. Mude «Termina em».',
    LedgerIssue.bridgeChanged => 'Este movimento mudou entretanto e nada foi gravado. Veja o que diz agora e repita.',
    LedgerIssue.bridgeAnswered => 'Este movimento já foi tratado noutro aparelho ou anulado no castro\'s tech.',
    LedgerIssue.readOnly => 'Este movimento não se altera aqui.',
  };

  static const shareTooBig = 'A parte da outra pessoa não pode ser maior do que o movimento.';

  /// Balance with a third party: `Deve-me 60,00 €`.
  static String thirdPartyBalance(Money balance) => balance.isZero
      ? 'Contas certas'
      : balance.isPositive
      ? 'Deve-me ${PtFormat.money(balance)}'
      : 'Devo ${PtFormat.money(-balance)}';

  /// What a shared transaction means, before saving it.
  static String share(FinanceTransactionType type, String name, {required Money part, required Money own}) =>
      type == FinanceTransactionType.expense
      ? '$name deve-me ${PtFormat.money(part)} · gasto meu ${PtFormat.money(own)}'
      : 'Devo ${PtFormat.money(part)} a $name · receita minha ${PtFormat.money(own)}';

  static String settlementWith(String name) => 'Acerto com $name';

  static String accountType(FinanceAccountType type) => switch (type) {
    FinanceAccountType.cash => 'Numerário',
    FinanceAccountType.checking => 'Conta à ordem',
    FinanceAccountType.broker => 'Corretora',
    FinanceAccountType.emergencyFund => 'Fundo de emergência',
    FinanceAccountType.savingsCertificates => 'Certificados de Aforro',
    FinanceAccountType.ppr => 'PPR',
    FinanceAccountType.creditCard => 'Cartão de crédito',
  };

  static String methodKind(FinancePaymentMethodKind kind) => switch (kind) {
    FinancePaymentMethodKind.cash => 'Numerário',
    FinancePaymentMethodKind.debitCard => 'Cartão de débito',
    FinancePaymentMethodKind.creditCard => 'Cartão de crédito',
    FinancePaymentMethodKind.mbway => 'MB Way',
    FinancePaymentMethodKind.transfer => 'Transferência',
    FinancePaymentMethodKind.directDebit => 'Débito direto',
  };

  static String categoryGroup(FinanceCategoryGroup group) => switch (group) {
    FinanceCategoryGroup.essentials => 'Essenciais',
    FinanceCategoryGroup.lifestyle => 'Estilo de vida',
    FinanceCategoryGroup.activities => 'Atividades',
    FinanceCategoryGroup.income => 'Rendimentos',
    FinanceCategoryGroup.neutral => 'Neutras (do sistema)',
  };

  static String issue(SetupIssue issue) => switch (issue) {
    SetupIssue.openingDateInFuture => 'A data de abertura não pode ser futura.',
    SetupIssue.openingDateAfterTransactions =>
      'Esta conta já tem movimentos anteriores a essa data. Escolha uma data mais antiga.',
    SetupIssue.cardTermsMissing => 'Indique o limite e os dias do cartão.',
    SetupIssue.creditCardNeedsCardAccount =>
      'Um método de cartão de crédito tem de usar uma conta de cartão de crédito.',
    SetupIssue.roundUpNotAllowed => 'O Round Up só funciona com contas à ordem ou de corretora.',
    SetupIssue.accountNotFound => 'A conta escolhida já não existe.',
    SetupIssue.accountInUse =>
      'Esta conta tem movimentos, métodos de pagamento ou cartões associados. Só pode ser arquivada.',
    SetupIssue.methodInUse => 'Este método já tem movimentos. Só pode ser arquivado.',
    SetupIssue.systemCategoryLocked => 'As categorias do sistema não podem ser arquivadas nem apagadas.',
    SetupIssue.thirdPartyNameTaken => 'Já existe uma pessoa com este nome.',
    SetupIssue.thirdPartyNotSettled => 'Ainda há contas por acertar com esta pessoa. Só se arquiva com o saldo a zero.',
    SetupIssue.thirdPartyInUse => 'Esta pessoa já tem movimentos. Só pode ser arquivada.',
    SetupIssue.needsConnection => 'Precisa de ligação à internet para isto. Tente novamente com rede.',
  };
}
