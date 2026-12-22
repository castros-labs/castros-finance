import 'package:castros_contracts/castros_contracts.dart';

import '../domain/setup/setup_rules.dart';

/// pt-PT texts used by more than one screen.
abstract final class FinanceStrings {
  static const save = 'Guardar';
  static const archive = 'Arquivar';
  static const unarchive = 'Repor';
  static const delete = 'Apagar';
  static const archived = 'Arquivadas';
  static const pendingSync = 'Por sincronizar';
  static const loadFailed = 'Não foi possível ler os dados.';
  static const writeRefused = 'O servidor recusou uma alteração. Confirme os dados.';
  static const required = 'Preencha este campo.';

  static String invalidDocuments(int count) =>
      count == 1 ? 'Há 1 registo que não foi possível ler.' : 'Há $count registos que não foi possível ler.';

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
    SetupIssue.cardTermsMissing => 'Indique o limite e os dias do cartão.',
    SetupIssue.creditCardNeedsCardAccount =>
      'Um método de cartão de crédito tem de usar uma conta de cartão de crédito.',
    SetupIssue.roundUpNotAllowed => 'O Round Up só funciona com contas à ordem ou de corretora.',
    SetupIssue.accountNotFound => 'A conta escolhida já não existe.',
    SetupIssue.accountInUse =>
      'Esta conta tem movimentos, métodos de pagamento ou cartões associados. Só pode ser arquivada.',
    SetupIssue.methodInUse => 'Este método já tem movimentos. Só pode ser arquivado.',
    SetupIssue.systemCategoryLocked => 'As categorias do sistema não podem ser arquivadas nem apagadas.',
    SetupIssue.needsConnection => 'Precisa de ligação à internet para isto. Tente novamente com rede.',
  };
}
