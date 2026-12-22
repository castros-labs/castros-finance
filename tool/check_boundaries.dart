// Boundary check (docs/05-architecture.md). Two parts:
//   1. import_lint with the rules in analysis_options.yaml (import_lint itself always exits 0);
//   2. no feature imports another feature, for every pair of folders in lib/features.
// Usage: dart run tool/check_boundaries.dart
import 'dart:io';

final _import = RegExp(r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''', multiLine: true);
final _feature = RegExp(r'(?:^|/)features/([^/]+)/');

Future<void> main() async {
  final violations = [...await _importLint(), ..._featureToFeature()];
  if (violations.isNotEmpty) {
    stderr.writeln(violations.join('\n'));
    stderr.writeln('✗ ${violations.length} boundary violation(s).');
    exit(1);
  }
  stdout.writeln('✓ No boundary violations.');
}

Future<List<String>> _importLint() async {
  final result = await Process.run(Platform.resolvedExecutable, ['run', 'import_lint'], runInShell: true);
  final output = '${result.stdout}${result.stderr}';
  if (result.exitCode != 0) return [output.trim()];
  return [
    for (final line in output.split('\n'))
      if (line.trimLeft().startsWith('warning')) line.trim(),
  ];
}

List<String> _featureToFeature() {
  final violations = <String>[];
  final base = Directory('lib').absolute.uri;
  for (final file in Directory('lib/features').absolute.listSync(recursive: true).whereType<File>()) {
    if (!file.path.endsWith('.dart')) continue;
    final path = file.uri.path.substring(base.path.length);
    final from = _feature.firstMatch('/$path')?.group(1);
    for (final match in _import.allMatches(file.readAsStringSync())) {
      final uri = match.group(1)!;
      if (uri.startsWith('dart:')) continue;
      // Relative imports are resolved, so ../accounts/x.dart is caught too.
      final target = uri.startsWith('package:castros_finance/')
          ? '/${uri.substring('package:castros_finance/'.length)}'
          : uri.startsWith('package:')
          ? ''
          : '/${file.uri.resolve(uri).path.substring(base.path.length)}';
      final to = _feature.firstMatch(target)?.group(1);
      if (to != null && to != from) violations.add('lib/$path imports features/$to ($uri)');
    }
  }
  return violations;
}
