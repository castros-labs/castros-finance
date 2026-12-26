import 'package:castros_contracts/castros_contracts.dart';

import '../domain/ledger/transaction_flow.dart';

/// Paths of the app. Screens open each other by path, so no feature imports another.
abstract final class Routes {
  static const home = '/';
  static const customizeHome = '/inicio/personalizar';
  static const transactions = '/movimentos';
  static const newTransaction = '/movimentos/novo';

  /// Over the screen that opens it, unlike the tab. An empty [categoryId] is "Por categorizar".
  static const filteredTransactions = '/movimentos/lista';
  static String transactionList({
    required YearMonth month,
    TransactionFlow? flow,
    String? categoryId,
    String? accountId,
    bool hasRoundUp = false,
  }) => Uri(
    path: filteredTransactions,
    queryParameters: {
      'mes': '$month',
      'tipo': ?flow?.name,
      'categoria': ?categoryId,
      'conta': ?accountId,
      if (hasRoundUp) 'roundup': 'sim',
    },
  ).toString();
  static String payCard(String accountId) => '$newTransaction?cartao=$accountId';
  static String transaction(String id) => '/movimentos/ver/$id';
  static String repeatTransaction(String id) => '$newRecurring?movimento=$id';
  static const pending = '/pendentes';
  static const fundingAccounts = '/castros-tech/contas';
  static const uploads = '/faturas';
  static const wealth = '/patrimonio';
  static const more = '/mais';

  static const settings = '/definicoes';
  static const onboarding = '/configuracao';

  static const accounts = '/contas';
  static const newAccount = '/contas/nova';
  static const newCard = '/contas/novo-cartao';
  static String account(String id) => '/contas/editar/$id';

  static String card(String id) => '/cartoes/$id';
  static String statement(String accountId, String id) => '/cartoes/$accountId/extratos/$id';

  static const methods = '/metodos';
  static const newMethod = '/metodos/novo';
  static String method(String id) => '/metodos/editar/$id';

  static const categories = '/categorias';
  static const newCategory = '/categorias/nova';
  static String category(String id) => '/categorias/editar/$id';

  static const thirdParties = '/terceiros';
  static const newThirdParty = '/terceiros/novo';
  static String thirdParty(String id) => '/terceiros/ver/$id';
  static String editThirdParty(String id) => '/terceiros/editar/$id';
  static String newSettlement(String thirdPartyId) => '/acertos/novo/$thirdPartyId';
  static String settlement(String id) => '/acertos/ver/$id';

  static const recurring = '/recorrentes';
  static const newRecurring = '/recorrentes/novo';
  static String recurringItem(String id) => '/recorrentes/ver/$id';
  static String editRecurring(String id) => '/recorrentes/editar/$id';

  static const rules = '/regras';
  static const starterRules = '/regras/iniciais';
}
