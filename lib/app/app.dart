import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'router.dart';
import 'routes.dart';

class FinanceApp extends ConsumerStatefulWidget {
  const FinanceApp({super.key});

  @override
  ConsumerState<FinanceApp> createState() => _FinanceAppState();
}

class _FinanceAppState extends ConsumerState<FinanceApp> {
  final _router = buildRouter();

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A new session always starts on the home screen.
    ref.listen(ownerSessionProvider.select((s) => s.isActive), (wasActive, isActive) {
      if (wasActive == true && !isActive) _router.go(Routes.home);
    });
    // Biometric lock is mandatory in Finance (RF-FIN-74): CastrosModule.finance turns it on.
    return CastrosApp(module: CastrosModule.finance, routerConfig: _router);
  }
}
