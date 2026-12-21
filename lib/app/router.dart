import 'package:go_router/go_router.dart';

import '../features/home/home_page.dart';
import '../features/settings/settings_page.dart';

abstract final class Routes {
  static const home = '/';
  static const settings = '/definicoes';
}

/// The router sits under the biometric lock and the owner gate (castros_core), so no route is
/// reachable without an active owner session.
GoRouter buildRouter() => GoRouter(
  initialLocation: Routes.home,
  routes: [
    GoRoute(path: Routes.home, builder: (context, state) => const HomePage()),
    GoRoute(path: Routes.settings, builder: (context, state) => const SettingsPage()),
  ],
);
