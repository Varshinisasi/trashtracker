import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationService {
  final String truckId;
  final BuildContext context;

  NotificationService({required this.truckId, required this.context});

  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  Future<void> initialize() async {
    await _messaging.requestPermission();

    final token = await _messaging.getToken();
    if (token != null) {
      await FirebaseFirestore.instance.collection("trucks").doc(truckId).update(
        {"fcmToken": token},
      );
    }

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const iosSettings = DarwinInitializationSettings();
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (details) {
        if (details.payload == "pickup_request") {
          Navigator.pushNamed(context, "/driverPickups");
        }
      },
    );

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final notification = message.notification;
      if (notification != null) {
        _showLocalNotification(
          notification.title ?? "New Notification",
          notification.body ?? "",
          payload: "pickup_request",
        );
      }
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      Navigator.pushNamed(context, "/driverPickups");
    });
  }

  Future<void> _showLocalNotification(
    String title,
    String body, {
    String payload = "",
  }) async {
    const android = AndroidNotificationDetails(
      "pickup_channel",
      "Pickup Notifications",
      importance: Importance.max,
      priority: Priority.high,
    );
    const details = NotificationDetails(android: android);

    await _localNotifications.show(0, title, body, details, payload: payload);
  }
}
