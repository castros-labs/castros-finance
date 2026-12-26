import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_10y.dart';
import 'package:timezone/timezone.dart';

import '../../application/alerts/alert_scheduler.dart';
import '../../domain/alerts/alert.dart';

/// Local notifications (docs/04-domain/warranties-vehicles-alerts.md#scheduling-rules-android).
/// Nothing leaves the phone.
class LocalAlertScheduler implements AlertScheduler {
  static const _hour = 9;

  /// One channel per kind, so that Android lets the owner turn off only one of them.
  static NotificationDetails _detailsOf(AlertKind kind) {
    final (id, name, description, icon) = switch (kind) {
      AlertKind.cardStatement => ('cards', 'Cartões', 'Extratos de cartão de crédito por pagar', 'ic_stat_card'),
      AlertKind.recurringPending => (
        'recurring',
        'Recorrentes',
        'Movimentos recorrentes por confirmar',
        'ic_stat_repeat',
      ),
      AlertKind.bridgePending => ('bridge', 'castro\'s tech', 'Dinheiro das reparações por confirmar', 'ic_stat_build'),
    };
    return NotificationDetails(
      android: AndroidNotificationDetails(
        id,
        name,
        channelDescription: description,
        icon: icon,
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
        // On a locked phone, Android hides the text if the owner chose to hide private content.
        visibility: NotificationVisibility.private,
      ),
    );
  }

  final _plugin = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<AlertTarget>.broadcast();
  late final Location _lisbon;
  late final Future<void> _ready = _init();

  /// One change at a time: two diffs over the same list would undo each other.
  Future<void> _queue = Future.value();

  /// The first time in each start schedules everything again: Android drops the alarms of an app that
  /// was forced to stop, and the plugin still lists them as pending.
  bool _isFirstSync = true;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  Future<void> _init() async {
    initializeTimeZones();
    _lisbon = getLocation('Europe/Lisbon');
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_card')),
      onDidReceiveNotificationResponse: (response) => _tapped(response.payload),
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) _tapped(launch!.notificationResponse?.payload);
  }

  static String _payloadOf(Alert alert) => '${alert.date} ${alert.kind.name} ${alert.targetId}';

  void _tapped(String? payload) {
    if (payload?.split(' ') case [_, final name, final id]) {
      final kind = AlertKind.values.asNameMap()[name];
      if (kind != null) _taps.add((kind: kind, id: id));
    }
  }

  @override
  Stream<AlertTarget> get taps {
    unawaited(_run(() async {}));
    return _taps.stream;
  }

  @override
  Future<void> sync(List<Alert> alerts) => _run(() async {
    final now = TZDateTime.now(_lisbon);
    final current = {for (final request in await _plugin.pendingNotificationRequests()) request.id: request};
    final wanted = {
      for (final alert in alerts)
        // After its time, one that is still pending is about to appear: Android can be an hour late.
        if (_timeOf(alert).isAfter(now) || current.containsKey(alert.id)) alert.id: alert,
    };
    for (final id in current.keys) {
      if (!wanted.containsKey(id)) await _plugin.cancel(id: id);
    }
    for (final MapEntry(key: id, value: alert) in wanted.entries) {
      final payload = _payloadOf(alert);
      final same = current[id];
      final isSame = same != null && same.title == alert.title && same.body == alert.body && same.payload == payload;
      if (isSame && !_isFirstSync) continue;
      final time = _timeOf(alert);
      await _plugin.zonedSchedule(
        id: id,
        title: alert.title,
        body: alert.body,
        payload: payload,
        scheduledDate: time.isAfter(now) ? time : now.add(const Duration(minutes: 1)),
        notificationDetails: _detailsOf(alert.kind),
        // A few minutes late is fine, and exact alarms need a permission of their own.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
    _isFirstSync = false;
  });

  @override
  Future<void> clear() => _run(_plugin.cancelAll);

  @override
  Future<bool> isAllowed() async {
    await _ready;
    return await _android?.areNotificationsEnabled() ?? false;
  }

  @override
  Future<bool> requestPermission() async {
    await _ready;
    return await _android?.requestNotificationsPermission() ?? false;
  }

  @override
  Future<void> openSettings() async {
    await _ready;
    await _android?.openAppNotificationSettings();
  }

  TZDateTime _timeOf(Alert alert) => TZDateTime(_lisbon, alert.date.year, alert.date.month, alert.date.day, _hour);

  /// A reminder that fails never stops the app. The log has no names or amounts.
  Future<void> _run(Future<void> Function() action) => _queue = _queue.then((_) async {
    try {
      await _ready;
      await action();
    } on Object catch (error) {
      debugPrint('finance: reminders failed (${error.runtimeType})');
    }
  });
}
