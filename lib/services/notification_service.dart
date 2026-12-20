import 'dart:async';
import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'api_client.dart';

const earthquakeChannelId = 'selamet_earthquake_v6';
const checkInChannelId = 'selamet_check_in_v1';
const defaultChannelId = 'selamet_default_v1';

class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();
  final _messaging = FirebaseMessaging.instance;
  final _local = FlutterLocalNotificationsPlugin();
  final _api = ApiClient();
  final _openedNotifications =
      StreamController<Map<String, dynamic>>.broadcast();
  Map<String, dynamic>? _initialNotification;

  Stream<Map<String, dynamic>> get openedNotifications =>
      _openedNotifications.stream;

  Map<String, dynamic>? takeInitialNotification() {
    final value = _initialNotification;
    _initialNotification = null;
    return value;
  }

  Future<void> initialize() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _local.initialize(
      settings: const InitializationSettings(android: androidInit),
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload == null) return;
        try {
          _openedNotifications.add(jsonDecode(payload) as Map<String, dynamic>);
        } on FormatException {
          // Ignore an invalid notification payload.
        }
      },
    );
    final android = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        earthquakeChannelId,
        'Alert gempa',
        description: 'Peringatan gempa dan konfirmasi keselamatan',
        importance: Importance.max,
      ),
    );
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        checkInChannelId,
        'Pantau kondisi',
        description: 'Pengingat check-in kondisi harian',
        importance: Importance.high,
      ),
    );
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        defaultChannelId,
        'JAGARA',
        description: 'Notifikasi JAGARA lainnya',
        importance: Importance.defaultImportance,
      ),
    );

    FirebaseMessaging.onMessage.listen(_showForegroundNotification);
    FirebaseMessaging.onMessageOpenedApp.listen(_handleRemoteOpen);
    final initialMessage = await _messaging.getInitialMessage();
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
    if (await _api.hasToken()) await registerDevice();
  }

  void _handleRemoteOpen(RemoteMessage message) {
    _openedNotifications.add(message.data);
  }

  Future<void> registerDevice() async {
    await _messaging.requestPermission(alert: true, badge: true, sound: true);
    await syncToken();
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
    final token = await _messaging.getToken();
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

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    final type = message.data['type']?.toString() ?? '';
    final channel = type.startsWith('earthquake')
        ? earthquakeChannelId
        : type.startsWith('check_in')
        ? checkInChannelId
        : defaultChannelId;
    await _local.show(
      id: message.hashCode,
      title: message.notification?.title ?? _titleFor(type),
      body: message.notification?.body ?? _bodyFor(type, message.data),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel,
          _channelName(channel),
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      payload: jsonEncode(message.data),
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

  String _channelName(String id) => switch (id) {
    earthquakeChannelId => 'Alert gempa',
    checkInChannelId => 'Pantau kondisi',
    _ => 'JAGARA',
  };
}

@pragma('vm:entry-point')
Future<void> jagaraFirebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  if (message.notification != null) return;
  final local = FlutterLocalNotificationsPlugin();
  const init = InitializationSettings(
    android: AndroidInitializationSettings('@mipmap/ic_launcher'),
  );
  await local.initialize(settings: init);
  final type = message.data['type']?.toString() ?? '';
  final channel = type.startsWith('earthquake')
      ? earthquakeChannelId
      : type.startsWith('check_in')
      ? checkInChannelId
      : defaultChannelId;
  final android = local
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  await android?.createNotificationChannel(
    AndroidNotificationChannel(channel, channel, importance: Importance.high),
  );
  await local.show(
    id: message.hashCode,
    title: type == 'earthquake_alert' ? 'Peringatan gempa' : 'Pantau kondisi',
    body: type == 'earthquake_alert'
        ? 'Periksa informasi gempa dan konfirmasi kondisi Anda.'
        : 'Anda menerima pembaruan kondisi dari JAGARA.',
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        channel,
        channel,
        importance: Importance.high,
        priority: Priority.high,
      ),
    ),
    payload: jsonEncode(message.data),
  );
}
