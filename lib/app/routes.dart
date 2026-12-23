/// Paths of the app. Screens open each other by path, so no feature imports another.
abstract final class Routes {
  static const home = '/';
  static const transactions = '/movimentos';
  static const newTransaction = '/movimentos/novo';
  static String transaction(String id) => '/movimentos/ver/$id';
  static const wealth = '/patrimonio';
  static const more = '/mais';

  static const settings = '/definicoes';
  static const onboarding = '/configuracao';

  static const accounts = '/contas';
  static const newAccount = '/contas/nova';
  static const newCard = '/contas/novo-cartao';
  static String account(String id) => '/contas/editar/$id';

  static const methods = '/metodos';
  static const newMethod = '/metodos/novo';
  static String method(String id) => '/metodos/editar/$id';

  static const categories = '/categorias';
  static const newCategory = '/categorias/nova';
  static String category(String id) => '/categorias/editar/$id';

  static const rules = '/regras';
  static const starterRules = '/regras/iniciais';
}
