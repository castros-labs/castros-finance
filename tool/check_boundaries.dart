// Boundary check (docs/05-architecture.md): runs import_lint with the rules in analysis_options.yaml
// and fails when it reports any violation (import_lint itself always exits 0).
// Usage: dart run tool/check_boundaries.dart
import 'dart:io';

Future<void> main() async {
  final result = await Process.run(Platform.resolvedExecutable, ['run', 'import_lint'], runInShell: true);
  final output = '${result.stdout}${result.stderr}';
  final violations = output.split('\n').where((line) => line.trimLeft().startsWith('warning')).toList();
  if (result.exitCode != 0 || violations.isNotEmpty) {
    stderr.writeln(output.trim());
    stderr.writeln('✗ ${violations.length} boundary violation(s).');
    exit(1);
  }
  stdout.writeln('✓ No boundary violations.');
}
