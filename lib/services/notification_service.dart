import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api_client.dart';

const earthquakeChannelId = 'jagara_earthquake_v1';
const checkInChannelId = 'jagara_check_in_v1';
const defaultChannelId = 'selamet_default_v1';
const _smallIcon = 'ic_stat_jagara';
const _alarmChannel = MethodChannel('jagara/alarm');
const _alarmDuration = Duration(seconds: 45);
const _checkInNoticeKey = 'jagara_notified_check_in';

final Int64List earthquakeVibration = Int64List.fromList([
  0,
  900,
  350,
  900,
  350,
  900,
  350,
  1400,
]);

class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();
  final _messaging = FirebaseMessaging.instance;
  final _local = FlutterLocalNotificationsPlugin();
  final _api = ApiClient();
  final _storage = const FlutterSecureStorage();
  final _openedNotifications =
      StreamController<Map<String, dynamic>>.broadcast();
  Map<String, dynamic>? _initialNotification;
  Timer? _alarmTimer;
  int? _activeEarthquakeId;

  Stream<Map<String, dynamic>> get openedNotifications =>
      _openedNotifications.stream;

  Map<String, dynamic>? takeInitialNotification() {
    final value = _initialNotification;
    _initialNotification = null;
    return value;
  }

  Future<void> initialize() async {
    const androidInit = AndroidInitializationSettings(_smallIcon);
    await _local.initialize(
      settings: const InitializationSettings(android: androidInit),
      onDidReceiveNotificationResponse: (response) {
        unawaited(stopEarthquakeAlarm());
        final payload = response.payload;
        if (payload == null) return;
        try {
          _openedNotifications.add(jsonDecode(payload) as Map<String, dynamic>);
        } on FormatException {
          // Ignore an invalid notification payload.
        }
      },
    );
    await _ensureChannels(_local);

    FirebaseMessaging.onMessage.listen(_showForegroundNotification);
    FirebaseMessaging.onMessageOpenedApp.listen(_handleRemoteOpen);
    final initialMessage = await _messaging.getInitialMessage().timeout(
      const Duration(seconds: 4),
      onTimeout: () => null,
    );
    if (initialMessage != null) _initialNotification = initialMessage.data;
    final localLaunch = await _local.getNotificationAppLaunchDetails();
    final localPayload = localLaunch?.notificationResponse?.payload;
    if (localLaunch?.didNotificationLaunchApp == true && localPayload != null) {
      try {
        _initialNotification = jsonDecode(localPayload) as Map<String, dynamic>;
      } on FormatException {
        // Ignore an invalid notification payload.
      }
    }
    // The API contract requires an FCM registration token, so keep using the
    // legacy token refresh stream instead of Firebase Installation IDs.
    // ignore: deprecated_member_use
    _messaging.onTokenRefresh.listen((_) => syncToken());
  }

  void _handleRemoteOpen(RemoteMessage message) {
    unawaited(stopEarthquakeAlarm());
    _openedNotifications.add(message.data);
  }

  Future<void> registerDevice() async {
    try {
      final android = _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.requestNotificationsPermission();
      await _messaging.requestPermission(alert: true, badge: true, sound: true);
      await syncToken();
    } catch (_) {
      // The app stays usable if notification permission or FCM is unavailable.
    }
  }

  Future<void> removeCurrentDevice() async {
    // The API contract uses an FCM registration token for device deletion.
    // ignore: deprecated_member_use
    final token = await _messaging.getToken();
    if (token == null) return;
    await _api.delete('/device-tokens', body: {'token': token});
    // ignore: deprecated_member_use
    await _messaging.deleteToken();
  }

  Future<void> syncToken() async {
    // The JAGARA API expects the FCM registration token (not an installation ID).
    // ignore: deprecated_member_use
    final token = await _messaging.getToken().timeout(
      const Duration(seconds: 8),
      onTimeout: () => null,
    );
    if (token == null) return;
    try {
      await _api.post('/device-tokens', {
        'token': token,
        'platform': 'android',
        'device_name': 'JAGARA Android',
        'app_version': '1.0.0',
      }, authenticated: true);
    } on ApiException {
      // App may be signed out; token registration is retried after authentication.
    }
  }

  Future<void> showEarthquakeAlert({
    required Map<String, dynamic> data,
    String? title,
    String? body,
  }) async {
    await _ensureChannels(_local);
    final id =
        int.tryParse('${data['earthquake_event_id'] ?? data['id'] ?? ''}') ??
        90001;
    final resolvedTitle =
        title ?? data['title']?.toString() ?? _titleFor('earthquake_alert');
    final resolvedBody =
        body ?? data['body']?.toString() ?? _bodyFor('earthquake_alert', data);
    _activeEarthquakeId = id;
    await _local.show(
      id: id,
      title: resolvedTitle,
      body: resolvedBody,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          earthquakeChannelId,
          'Alert gempa',
          channelDescription: 'Peringatan gempa keras dan berulang',
          icon: _smallIcon,
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
          audioAttributesUsage: AudioAttributesUsage.alarm,
          playSound: true,
          enableVibration: true,
          vibrationPattern: earthquakeVibration,
          fullScreenIntent: true,
          ongoing: true,
          autoCancel: false,
          visibility: NotificationVisibility.public,
          ticker: 'Peringatan gempa',
        ),
      ),
      payload: jsonEncode(data),
    );
    await startEarthquakeAlarm();
  }

  Future<void> remindCheckIn(Map<String, dynamic> pending) async {
    final id = int.tryParse('${pending['id'] ?? ''}');
    if (id == null) return;
    final already = await _storage.read(key: _checkInNoticeKey);
    if (already == '$id') return;
    await _ensureChannels(_local);
    final question =
        (pending['question'] ?? 'Apakah kondisi Anda baik hari ini?')
            .toString();
    await _local.show(
      id: 91000 + (id % 1000),
      title: 'Pantau kondisi',
      body: question,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          checkInChannelId,
          'Pantau kondisi',
          channelDescription: 'Pengingat check-in kondisi harian',
          icon: _smallIcon,
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
          playSound: true,
          enableVibration: true,
          visibility: NotificationVisibility.public,
        ),
      ),
      payload: jsonEncode({
        'type': 'check_in_prompt',
        'check_in_id': '$id',
        'question': question,
      }),
    );
    await _storage.write(key: _checkInNoticeKey, value: '$id');
  }

  Future<void> startEarthquakeAlarm() async {
    await stopEarthquakeAlarm();
    try {
      await _alarmChannel.invokeMethod<void>('startAlarm');
      _alarmTimer = Timer(_alarmDuration, () {
        unawaited(dismissEarthquakeAlert(_activeEarthquakeId));
      });
    } on MissingPluginException {
      // Alarm channel is Android-only.
    } on PlatformException {
      // The notification itself still remains visible.
    }
  }

  Future<void> dismissEarthquakeAlert(int? eventId) async {
    await stopEarthquakeAlarm();
    final ids = <int>{?eventId, ?_activeEarthquakeId};
    _activeEarthquakeId = null;
    for (final id in ids) {
      try {
        await _local.cancel(id: id);
      } catch (_) {
        // The alarm is already stopped even if the tray item cannot be cleared.
      }
    }
  }

  Future<void> stopEarthquakeAlarm() async {
    _alarmTimer?.cancel();
    _alarmTimer = null;
    try {
      await _alarmChannel.invokeMethod<void>('stopAlarm');
    } on MissingPluginException {
      // Alarm channel is Android-only.
    } on PlatformException {
      // Ignore a stop failure after the alert has already ended.
    }
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    final data = Map<String, dynamic>.from(message.data);
    final type = data['type']?.toString() ?? '';
    if (type == 'earthquake_alert' || type.startsWith('earthquake')) {
      await showEarthquakeAlert(
        data: data,
        title: message.notification?.title,
        body: message.notification?.body,
      );
      return;
    }
    if (type.startsWith('check_in')) {
      await remindCheckIn({
        'id': data['check_in_id'],
        'question':
            message.notification?.body ??
            data['question'] ??
            _bodyFor(type, data),
      });
      return;
    }
    await _local.show(
      id: message.hashCode,
      title: message.notification?.title ?? _titleFor(type),
      body: message.notification?.body ?? _bodyFor(type, data),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          defaultChannelId,
          'JAGARA',
          icon: _smallIcon,
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      ),
      payload: jsonEncode(data),
    );
  }

  String _titleFor(String type) => switch (type) {
    'earthquake_alert' => 'Peringatan gempa',
    'check_in_prompt' => 'Pantau kondisi',
    'check_in_warning' => 'Pengingat Pantau',
    _ => 'JAGARA',
  };

  String _bodyFor(String type, Map<String, dynamic> data) {
    if (type == 'earthquake_alert') {
      final region = data['region']?.toString();
      final magnitude = data['magnitude']?.toString();
      final matchType = data['match_type']?.toString();
      final details = [
        ?region,
        if (magnitude != null) 'M$magnitude',
      ].join(' • ');
      final estimated = matchType == 'epicenter_proximity'
          ? ' Kedekatan adalah estimasi, bukan kepastian bahaya.'
          : '';
      return '${details.isEmpty ? 'Periksa informasi gempa' : details}.$estimated';
    }
    if (type == 'check_in_prompt') return 'Apakah kondisi Anda baik hari ini?';
    if (type == 'check_in_warning') {
      return 'Anda belum menjawab check-in kondisi.';
    }
    return 'Anda menerima pemberitahuan dari JAGARA.';
  }
}

Future<void> _ensureChannels(FlutterLocalNotificationsPlugin local) async {
  final android = local
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  if (android == null) return;
  // Android restores a deleted channel's old settings when the same id is
  // created again, so the louder alert uses new channel ids.
  await android.createNotificationChannel(
    AndroidNotificationChannel(
      earthquakeChannelId,
      'Alert gempa',
      description: 'Peringatan gempa keras, memakai suara alarm',
      importance: Importance.max,
      playSound: true,
      sound: const UriAndroidNotificationSound(
        'content://settings/system/alarm_alert',
      ),
      enableVibration: true,
      vibrationPattern: earthquakeVibration,
      audioAttributesUsage: AudioAttributesUsage.alarm,
    ),
  );
  await android.createNotificationChannel(
    AndroidNotificationChannel(
      checkInChannelId,
      'Pantau kondisi',
      description: 'Pengingat check-in kondisi harian',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
      vibrationPattern: Int64List.fromList([0, 400, 200, 400]),
    ),
  );
  await android.createNotificationChannel(
    const AndroidNotificationChannel(
      defaultChannelId,
      'JAGARA',
      description: 'Notifikasi JAGARA lainnya',
      importance: Importance.defaultImportance,
    ),
  );
}

@pragma('vm:entry-point')
Future<void> jagaraFirebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  final data = Map<String, dynamic>.from(message.data);
  final type = data['type']?.toString() ?? '';
  final local = FlutterLocalNotificationsPlugin();
  const init = InitializationSettings(
    android: AndroidInitializationSettings(_smallIcon),
  );
  await local.initialize(settings: init);
  await _ensureChannels(local);

  // Notification payloads are already placed on the tray by Android.
  // Data-only alerts still need a local notification from this handler.
  if (message.notification != null) return;

  if (type == 'earthquake_alert') {
    final id = int.tryParse('${data['earthquake_event_id'] ?? ''}') ?? 90001;
    await local.show(
      id: id,
      title: data['title']?.toString() ?? 'Peringatan gempa',
      body:
          data['body']?.toString() ??
          'Periksa informasi gempa dan konfirmasi kondisi Anda.',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          earthquakeChannelId,
          'Alert gempa',
          icon: _smallIcon,
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
          audioAttributesUsage: AudioAttributesUsage.alarm,
          playSound: true,
          enableVibration: true,
          vibrationPattern: earthquakeVibration,
          fullScreenIntent: true,
          ongoing: true,
          autoCancel: false,
        ),
      ),
      payload: jsonEncode(data),
    );
    return;
  }

  if (type.startsWith('check_in')) {
    final checkInId = int.tryParse('${data['check_in_id'] ?? ''}') ?? 91001;
    await local.show(
      id: checkInId,
      title: data['title']?.toString() ?? 'Pantau kondisi',
      body:
          data['body']?.toString() ??
          data['question']?.toString() ??
          'Saatnya pantau kondisi.',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          checkInChannelId,
          'Pantau kondisi',
          icon: _smallIcon,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      payload: jsonEncode(data),
    );
  }
}
