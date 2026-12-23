import '../../domain/alerts/alert.dart';

/// Reminders of the phone. They are kept by Android, so they appear with the app closed.
abstract interface class AlertScheduler {
  /// Leaves exactly [alerts] scheduled, touching only what is different.
  Future<void> sync(List<Alert> alerts);

  /// Removes everything, scheduled or on screen: the session ended.
  Future<void> clear();

  Future<bool> isAllowed();

  /// Android asks the owner once or twice; after that, only [openSettings] helps.
  Future<bool> requestPermission();
  Future<void> openSettings();

  /// Target ids of the notifications that were tapped, including the one that opened the app.
  Stream<String> get taps;
}
