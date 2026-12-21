import 'package:castros_core/castros_core.dart';
import 'package:material_ui/material_ui.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(CoreStrings.settings)),
      body: ListView(children: const [CoreSettingsSection()]),
    );
  }
}
