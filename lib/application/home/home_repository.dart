import 'package:castros_contracts/castros_contracts.dart';

/// [layout] is null until the owner changes something. [fromServer] is false while the phone only
/// has its local copy.
typedef HomeSettings = ({DashboardLayout? layout, bool fromServer});

/// `system/settings.dashboards.finance`, shared with the Hub (RF-HUB-43).
abstract interface class HomeRepository {
  Stream<HomeSettings> watch();

  /// The rest of the document belongs to the Hub and stays as it is.
  void saveLayout(DashboardLayout layout);
}
