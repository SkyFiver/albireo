import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as db;
import 'package:timezone/timezone.dart' as tz;
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

const project = String.fromEnvironment('FIREBASE_PROJECT_ID');
const appId = String.fromEnvironment('FIREBASE_APP_ID');
const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
const sender = String.fromEnvironment('FIREBASE_SENDER_ID');
Future<bool> configureFirebase() async {
  if ([project, appId, apiKey, sender].any((x) => x.isEmpty)) return false;
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: apiKey,
        appId: appId,
        messagingSenderId: sender,
        projectId: project,
        iosBundleId: 'com.albireodive.albireo',
      ),
    );
  }
  FirebaseMessaging.onBackgroundMessage(backgroundMessage);
  return true;
}

NotificationPayload fromMessage(RemoteMessage m) => NotificationPayload.parse({
  ...m.data,
  if (m.notification?.title != null) 'title': m.notification!.title,
  if (m.notification?.body != null) 'body': m.notification!.body,
});
@pragma('vm:entry-point')
Future<void> backgroundMessage(RemoteMessage message) async {
  // Notification messages are shown by the OS. Store the event for the next resume.
  final store = SharedPreferencesAsync();
  final uid = await store.getString('push_owner');
  if (uid == null) return;
  final key = 'queue_$uid';
  await store.setStringList(
    key,
    [
      jsonEncode(fromMessage(message).toJson()),
      ...?await store.getStringList(key),
    ].take(30).toList(),
  );
}

abstract interface class PushRepository {
  Future<bool> allow();
  Future<void> schedule(bool enabled);
  Future<void> show(NotificationPayload payload);
  Future<void> topic(String name, bool on);
}

class PushService implements PushRepository {
  final bool cloud;
  PushService(this.cloud);
  final local = FlutterLocalNotificationsPlugin();
  bool ready = false;
  static const channel = AndroidNotificationChannel(
    'albireo_flights',
    'Альбирео',
    importance: Importance.high,
  );
  static const details = NotificationDetails(
    android: AndroidNotificationDetails(
      'albireo_flights',
      'Альбирео',
      importance: Importance.high,
      priority: Priority.high,
      icon: 'ic_star',
    ),
    iOS: DarwinNotificationDetails(),
  );
  Future<void> init(
    void Function(NotificationPayload) open,
    void Function(NotificationPayload) receive,
  ) async {
    void tapped(NotificationResponse response) {
      try {
        open(NotificationPayload.parse(jsonDecode(response.payload ?? '{}')));
      } catch (_) {}
    }

    await local.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_star'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: tapped,
    );
    ready = true;
    await local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);
    final launch = await local.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true &&
        launch?.notificationResponse != null)
      tapped(launch!.notificationResponse!);
    if (!cloud) return;
    FirebaseMessaging.onMessage.listen((m) => receive(fromMessage(m)));
    FirebaseMessaging.onMessageOpenedApp.listen((m) => open(fromMessage(m)));
    final initial = await FirebaseMessaging.instance.getInitialMessage();
    if (initial != null) open(fromMessage(initial));
  }

  @override
  Future<bool> allow() async {
    if (!ready) return false;
    if (cloud) {
      final status = await FirebaseMessaging.instance.requestPermission();
      return [
        AuthorizationStatus.authorized,
        AuthorizationStatus.provisional,
      ].contains(status.authorizationStatus);
    }
    if (Platform.isAndroid)
      return await local
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          false;
    return await local
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, sound: true, badge: true) ??
        false;
  }

  @override
  Future<void> show(NotificationPayload payload) => local.show(
    DateTime.now().millisecondsSinceEpoch % 2147483647,
    payload.title,
    payload.body,
    details,
    payload: jsonEncode(payload.toJson()),
  );
  @override
  Future<void> schedule(bool enabled) async {
    if (!ready) return;
    await local.cancel(700);
    if (!enabled) return;
    db.initializeTimeZones();
    final zone = tz.getLocation(await FlutterTimezone.getLocalTimezone());
    final now = tz.TZDateTime.now(zone);
    var next = tz.TZDateTime(zone, now.year, now.month, now.day, 19);
    if (!next.isAfter(now))
      next = tz.TZDateTime(zone, now.year, now.month, now.day + 1, 19);
    const p = NotificationPayload.daily;
    await local.zonedSchedule(
      700,
      p.title,
      p.body,
      next,
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: jsonEncode(p.toJson()),
    );
  }

  @override
  Future<void> topic(String name, bool on) async {
    if (!cloud) return;
    final messaging = FirebaseMessaging.instance;
    if (on) {
      await messaging
          .subscribeToTopic('albireo_$name')
          .timeout(const Duration(seconds: 12));
    } else {
      await messaging
          .unsubscribeFromTopic('albireo_$name')
          .timeout(const Duration(seconds: 12));
    }
  }

  Future<void> clear() async {
    if (ready) await local.cancelAll();
    if (cloud)
      await FirebaseMessaging.instance.deleteToken().timeout(
        const Duration(seconds: 6),
      );
  }
}
