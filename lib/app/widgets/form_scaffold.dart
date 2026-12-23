import 'package:material_ui/material_ui.dart';

/// Page of a long form: its button stays above the keyboard, always in sight.
class FormScaffold extends StatelessWidget {
  const FormScaffold({
    super.key,
    required this.title,
    this.actions,
    required this.action,
    required this.onAction,
    required this.child,
  });

  final String title;
  final List<Widget>? actions;
  final String action;
  final VoidCallback onAction;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title), actions: actions),
    body: Column(
      children: [
        Expanded(child: child),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: onAction, child: Text(action)),
            ),
          ),
        ),
      ],
    ),
  );
}
