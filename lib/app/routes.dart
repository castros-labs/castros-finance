/// Paths of the app. Screens open each other by path, so no feature imports another.
abstract final class Routes {
  static const home = '/';
  static const transactions = '/movimentos';
  static const newTransaction = '/movimentos/novo';
  static String payCard(String accountId) => '$newTransaction?cartao=$accountId';
  static String transaction(String id) => '/movimentos/ver/$id';
  static String repeatTransaction(String id) => '$newRecurring?movimento=$id';
  static const pending = '/pendentes';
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
