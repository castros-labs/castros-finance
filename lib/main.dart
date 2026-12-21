import 'package:castros_core/castros_core.dart';

import 'app/app.dart';

/// One entry point for both flavors: the environment comes from
/// `--dart-define-from-file=env/<flavor>.json` (see dart-defines.example.json).
Future<void> main() => bootstrapCastrosApp(module: CastrosModule.finance, app: const FinanceApp());
