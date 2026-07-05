import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
    );

    // Add logging
    debugPrint('Initializing Notification Service...');

    await flutterLocalNotificationsPlugin.initialize(initializationSettings,
      onDidReceiveNotificationResponse: (details) {
         debugPrint('Notification clicked: ${details.payload}');
      },
    );
    
    // Explicitly request permission
    final bool? granted = await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
        
    debugPrint('Notification Permission granted: $granted');
  }

  Future<void> showNotification(String title, String body) async {
    debugPrint('Showing notification: $title, $body'); // Debug log
    
    // Reverting to original ID but ensuring high importance
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
      'geofence_channel', 
      'Geofence Alerts',
      channelDescription: 'Notifications for geofence entry/exit',
      importance: Importance.max,
      priority: Priority.high,
      ticker: 'ticker',
      playSound: true,
      enableVibration: true,
      // Adding these to ensure it pops up
      visibility: NotificationVisibility.public,
      fullScreenIntent: true,
    );
    
    const NotificationDetails platformChannelSpecifics =
        NotificationDetails(android: androidPlatformChannelSpecifics);
    
    try {
      await flutterLocalNotificationsPlugin.show(
        0, // Fixed ID to prevent spam feeling, or use DateTime.now().millisecond
        title,
        body,
        platformChannelSpecifics,
      );
      debugPrint('Notification shown successfully via plugin');
    } catch (e) {
      debugPrint('Error showing notification: $e');
    }
  }
}
