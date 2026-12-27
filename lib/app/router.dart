import 'package:castros_core/castros_core.dart';
import 'package:go_router/go_router.dart';

import '../features/accounts/account_form_page.dart';
import '../features/accounts/accounts_page.dart';
import '../features/bridge/funding_accounts_page.dart';
import '../features/cards/card_page.dart';
import '../features/cards/statement_page.dart';
import '../features/categories/categories_page.dart';
import '../features/categories/category_form_page.dart';
import '../features/home/customize_home_page.dart';
import '../features/home/home_page.dart';
import '../features/more/more_page.dart';
import '../features/onboarding/onboarding_page.dart';
import '../features/payment_methods/method_form_page.dart';
import '../features/payment_methods/methods_page.dart';
import '../features/pending/pending_page.dart';
import '../features/receipts/uploads_page.dart';
import '../features/recurring/recurring_form_page.dart';
import '../features/recurring/recurring_list_page.dart';
import '../features/recurring/recurring_page.dart';
import '../features/rules/rules_page.dart';
import '../features/rules/starter_rules_page.dart';
import '../features/settings/settings_page.dart';
import '../features/third_parties/settlement_form_page.dart';
import '../features/third_parties/third_parties_page.dart';
import '../features/third_parties/third_party_form_page.dart';
import '../features/third_parties/third_party_page.dart';
import '../features/transactions/transaction_form_page.dart';
import '../features/transactions/transactions_page.dart';
import 'routes.dart';
import 'shell.dart';

/// The router sits under the biometric lock and the owner gate (castros_core), so no route is
/// reachable without an active owner session.
GoRouter buildRouter() => GoRouter(
  initialLocation: Routes.home,
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigation) => AppShell(navigation),
      branches: [
        StatefulShellBranch(
          routes: [GoRoute(path: Routes.home, builder: (context, state) => const HomePage())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: Routes.transactions, builder: (context, state) => const TransactionsPage())],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.wealth,
              builder: (context, state) => const PlaceholderTab(
                title: 'Património',
                body: ComingSoon(title: 'Património', release: 'R4'),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: Routes.more, builder: (context, state) => const MorePage())],
        ),
      ],
    ),
    GoRoute(path: Routes.customizeHome, builder: (context, state) => const CustomizeHomePage()),
    GoRoute(
      path: Routes.filteredTransactions,
      builder: (context, state) => TransactionsPage(query: state.uri.queryParameters),
    ),
    GoRoute(
      path: Routes.newTransaction,
      builder: (context, state) => TransactionFormPage(payCardId: state.uri.queryParameters['cartao']),
    ),
    GoRoute(
      path: Routes.transaction(':id'),
      builder: (context, state) => TransactionFormPage(id: state.pathParameters['id']),
    ),
    GoRoute(path: Routes.settings, builder: (context, state) => const SettingsPage()),
    GoRoute(path: Routes.onboarding, builder: (context, state) => const OnboardingPage()),
    GoRoute(path: Routes.accounts, builder: (context, state) => const AccountsPage()),
    GoRoute(path: Routes.newAccount, builder: (context, state) => const AccountFormPage()),
    GoRoute(path: Routes.newCard, builder: (context, state) => const AccountFormPage(newCard: true)),
    GoRoute(
      path: Routes.account(':id'),
      builder: (context, state) => AccountFormPage(id: state.pathParameters['id']),
    ),
    GoRoute(path: Routes.card(':id'), builder: (context, state) => CardPage(state.pathParameters['id']!)),
    GoRoute(
      path: Routes.statement(':id', ':statement'),
      builder: (context, state) =>
          StatementPage(accountId: state.pathParameters['id']!, id: state.pathParameters['statement']!),
    ),
    GoRoute(path: Routes.methods, builder: (context, state) => const MethodsPage()),
    GoRoute(path: Routes.newMethod, builder: (context, state) => const MethodFormPage()),
    GoRoute(
      path: Routes.method(':id'),
      builder: (context, state) => MethodFormPage(id: state.pathParameters['id']),
    ),
    GoRoute(path: Routes.categories, builder: (context, state) => const CategoriesPage()),
    GoRoute(path: Routes.newCategory, builder: (context, state) => const CategoryFormPage()),
    GoRoute(
      path: Routes.category(':id'),
      builder: (context, state) => CategoryFormPage(id: state.pathParameters['id']),
    ),
    GoRoute(path: Routes.thirdParties, builder: (context, state) => const ThirdPartiesPage()),
    GoRoute(path: Routes.newThirdParty, builder: (context, state) => const ThirdPartyFormPage()),
    GoRoute(path: Routes.thirdParty(':id'), builder: (context, state) => ThirdPartyPage(state.pathParameters['id']!)),
    GoRoute(
      path: Routes.editThirdParty(':id'),
      builder: (context, state) => ThirdPartyFormPage(id: state.pathParameters['id']),
    ),
    GoRoute(
      path: Routes.newSettlement(':person'),
      builder: (context, state) => SettlementFormPage(thirdPartyId: state.pathParameters['person']),
    ),
    GoRoute(
      path: Routes.settlement(':id'),
      builder: (context, state) => SettlementFormPage(id: state.pathParameters['id']),
    ),
    GoRoute(path: Routes.pending, builder: (context, state) => const PendingPage()),
    GoRoute(path: Routes.fundingAccounts, builder: (context, state) => const FundingAccountsPage()),
    GoRoute(path: Routes.uploads, builder: (context, state) => const ReceiptUploadsPage()),
    GoRoute(path: Routes.recurring, builder: (context, state) => const RecurringListPage()),
    GoRoute(
      path: Routes.newRecurring,
      builder: (context, state) => RecurringFormPage(transactionId: state.uri.queryParameters['movimento']),
    ),
    GoRoute(path: Routes.recurringItem(':id'), builder: (context, state) => RecurringPage(state.pathParameters['id']!)),
    GoRoute(
      path: Routes.editRecurring(':id'),
      builder: (context, state) => RecurringFormPage(id: state.pathParameters['id']),
    ),
    GoRoute(path: Routes.rules, builder: (context, state) => const RulesPage()),
    GoRoute(path: Routes.starterRules, builder: (context, state) => const StarterRulesPage()),
  ],
);
