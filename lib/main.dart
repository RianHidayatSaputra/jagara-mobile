import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'app/jagara_app.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tzdata.initializeTimeZones();
  try {
    await Firebase.initializeApp().timeout(const Duration(seconds: 8));
    FirebaseMessaging.onBackgroundMessage(jagaraFirebaseBackgroundHandler);
  } catch (_) {
    // The first screen must still open if Firebase stalls.
  }
  try {
    await NotificationService.instance.initialize().timeout(
      const Duration(seconds: 8),
    );
  } catch (_) {
    // Check-in reminders retry notification setup after login.
  }
  runApp(const JagaraApp());
}
