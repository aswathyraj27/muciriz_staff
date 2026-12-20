import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:alarm_controller/alarm_controller.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibration/vibration.dart';
import 'api_service.dart';
import '../main.dart';

const String kOrderAlarmChannelId = 'muciriz_order_alarms';
const String kOrderAlarmChannelName = 'Order Alerts';
const String kOrderAlarmChannelDesc = 'High-priority notifications and alarms for incoming orders';

const String kGeneralChannelId = 'muciriz_general_notifications';
const String kGeneralChannelName = 'General Notifications';
const String kGeneralChannelDesc = 'General status updates and staff notifications';

final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();

// Top-level background message handler - MUST be registered before runApp()
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('Firebase already initialized or error: $e');
  }

  debugPrint('Handling background FCM message: ${message.messageId}, data: ${message.data}');

  final data = message.data;
  final type = data['type'];
  final orderId = data['orderId'];
  final step = data['step'] ?? '0';

  if (type == 'NEW_ORDER_ALARM' && orderId != null) {
    // 1. Immediately send Ring ACK to backend
    await _sendBackgroundRingAck(orderId);

    // Persist pending order ID in SharedPreferences so UI displays overlay if opened via launcher
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('pending_alarm_order_id', orderId);
      await prefs.setString('pending_alarm_step', step);
    } catch (e) {
      debugPrint('Error persisting pending alarm: $e');
    }

    // 2. Display high-priority Heads-Up Notification in Android system tray
    await _showOrderAlarmLocalNotification(
      orderId: orderId,
      step: step,
      title: '🚨 NEW ORDER ALARM!',
      body: 'New order waiting for acceptance. Tap to view and accept.',
    );

    // 3. Play Looping Alarm Sound & Vibrate
    _startAlarmEffects();
  } else if (type == 'SILENCE_ALARM') {
    // Dismiss alarm notification and stop ringing
    await _stopAlarmEffects();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('pending_alarm_order_id');
      await prefs.remove('pending_alarm_step');
    } catch (_) {}
    try {
      final int notifId = orderId != null ? (orderId.hashCode.abs() % 2147483647) : 999;
      await _localNotifications.cancel(id: notifId);
      await _localNotifications.cancel(id: 999);
    } catch (e) {
      debugPrint('Error cancelling notification: $e');
    }
  } else {
    // Display general notification if present
    final notif = message.notification;
    if (notif != null) {
      await _showGeneralLocalNotification(
        id: (message.messageId?.hashCode ?? DateTime.now().millisecondsSinceEpoch).abs() % 2147483647,
        title: notif.title ?? 'Muciriz Notification',
        body: notif.body ?? '',
        payload: json.encode(data),
      );
    }
  }
}

// Helper to show order alarm notification in background or foreground
Future<void> _showOrderAlarmLocalNotification({
  required String orderId,
  required String step,
  required String title,
  required String body,
}) async {
  try {
    final int notifId = (orderId.hashCode.abs() % 2147483647);
    final vibrationPattern = Int64List.fromList([0, 1000, 500, 1000, 500, 1000]);

    final androidDetails = AndroidNotificationDetails(
      kOrderAlarmChannelId,
      kOrderAlarmChannelName,
      channelDescription: kOrderAlarmChannelDesc,
      importance: Importance.max,
      priority: Priority.max,
      fullScreenIntent: true,
      category: AndroidNotificationCategory.alarm,
      visibility: NotificationVisibility.public,
      ongoing: true,
      autoCancel: true,
      enableVibration: true,
      vibrationPattern: vibrationPattern,
      actions: <AndroidNotificationAction>[
        const AndroidNotificationAction(
          'action_silence',
          'SILENCE ALARM',
          showsUserInterface: true,
          cancelNotification: false,
        ),
      ],
      styleInformation: BigTextStyleInformation(
        body,
        contentTitle: title,
        summaryText: 'Escalation Step ${int.tryParse(step) != null ? (int.parse(step) + 1) : step}',
      ),
    );

    final details = NotificationDetails(android: androidDetails);
    final payload = json.encode({
      'type': 'NEW_ORDER_ALARM',
      'orderId': orderId,
      'step': step,
    });

    await _localNotifications.show(
      id: notifId,
      title: title,
      body: body,
      notificationDetails: details,
      payload: payload,
    );
    debugPrint('Local alarm notification shown successfully for order: $orderId');
  } catch (e) {
    debugPrint('Error showing local alarm notification: $e');
  }
}

Future<void> _showGeneralLocalNotification({
  required int id,
  required String title,
  required String body,
  String? payload,
}) async {
  try {
    const androidDetails = AndroidNotificationDetails(
      kGeneralChannelId,
      kGeneralChannelName,
      channelDescription: kGeneralChannelDesc,
      importance: Importance.high,
      priority: Priority.high,
      autoCancel: true,
    );
    const details = NotificationDetails(android: androidDetails);
    await _localNotifications.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: details,
      payload: payload,
    );
  } catch (e) {
    debugPrint('Error showing general notification: $e');
  }
}

// Alarm sound and vibration starter
void _startAlarmEffects() {
  NotificationService.isRingingNotifier.value = true;
  try {
    AlarmController.play();
    debugPrint('Native AlarmController alarm started.');
  } catch (e) {
    debugPrint('Error starting native alarm: $e');
  }
}

// Alarm silencing helper
Future<void> _stopAlarmEffects() async {
  NotificationService.isRingingNotifier.value = false;
  try {
    await AlarmController.stop();
    debugPrint('Native AlarmController alarm stopped.');
  } catch (e) {
    debugPrint('Error stopping native alarm: $e');
  }
  try {
    await FlutterRingtonePlayer().stop();
  } catch (e) {
    debugPrint('Error stopping ringtone: $e');
  }
  try {
    await Vibration.cancel();
  } catch (e) {
    debugPrint('Error cancelling vibration: $e');
  }
}

// Send ring ACK from background process
Future<void> _sendBackgroundRingAck(String orderId) async {
  try {
    final apiService = ApiService();
    await apiService.init();
    if (apiService.isAuthenticated) {
      await apiService.ringAckOrder(orderId);
      debugPrint('Background Ring ACK successfully sent for order $orderId');
    } else {
      debugPrint('Background Ring ACK skipped: Staff not authenticated in storage.');
    }
  } catch (e) {
    debugPrint('Error sending background Ring ACK: $e');
  }
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  bool _isInitialized = false;

  // Active alarm notifier to let the UI know when to show the full screen alarm
  static final ValueNotifier<Map<String, dynamic>?> activeAlarm = ValueNotifier<Map<String, dynamic>?>(null);

  // Status notifier whether alarm is currently ringing
  static final ValueNotifier<bool> isRingingNotifier = ValueNotifier<bool>(false);
  static bool get isAlarmRinging => isRingingNotifier.value || activeAlarm.value != null;

  // ValueNotifier for general notification clicks navigation target
  static final ValueNotifier<Map<String, dynamic>?> navigationTarget = ValueNotifier<Map<String, dynamic>?>(null);

  // Status notifiers for UI monitoring
  static final ValueNotifier<String?> fcmTokenNotifier = ValueNotifier<String?>(null);
  static final ValueNotifier<bool> isTokenRegisteredNotifier = ValueNotifier<bool>(false);

  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // 1. Initialize Flutter Local Notifications
      const androidInitSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidInitSettings);

      await _localNotifications.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: _handleLocalNotificationResponse,
      );

      // Create Android Notification Channels for High Importance Alerts
      final androidFlutterLocalNotificationsPlugin =
          _localNotifications.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

      if (androidFlutterLocalNotificationsPlugin != null) {
        final orderAlarmChannel = AndroidNotificationChannel(
          kOrderAlarmChannelId,
          kOrderAlarmChannelName,
          description: kOrderAlarmChannelDesc,
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          vibrationPattern: Int64List.fromList([0, 1000, 500, 1000, 500, 1000]),
        );

        const generalChannel = AndroidNotificationChannel(
          kGeneralChannelId,
          kGeneralChannelName,
          description: kGeneralChannelDesc,
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
        );

        await androidFlutterLocalNotificationsPlugin.createNotificationChannel(orderAlarmChannel);
        await androidFlutterLocalNotificationsPlugin.createNotificationChannel(generalChannel);
        debugPrint('Android Notification Channels created successfully.');
      }

      // 2. Request Notification Permissions
      final settings = await _fcm.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: true,
        provisional: false,
        sound: true,
      );
      debugPrint('FCM Authorization status: ${settings.authorizationStatus}');

      // 3. Configure Foreground FCM Listener
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        debugPrint('FCM Foreground message received: ${message.messageId}');
        _handleIncomingMessage(message);
      });

      // 4. Configure App Open Listeners
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        debugPrint('App opened via FCM notification click: ${message.messageId}');
        _handleNotificationClick(message);
      });

      // 5. Check if app was opened from terminated state via FCM
      final initialMessage = await _fcm.getInitialMessage();
      if (initialMessage != null) {
        debugPrint('Initial FCM message found: ${initialMessage.messageId}');
        _handleNotificationClick(initialMessage);
      }

      // 6. Check if app was opened from terminated state via local notification
      final launchDetails = await _localNotifications.getNotificationAppLaunchDetails();
      if (launchDetails != null && launchDetails.didNotificationLaunchApp) {
        final response = launchDetails.notificationResponse;
        if (response != null) {
          _handleLocalNotificationResponse(response);
        }
      }

      // 7. Subscribe to Token Refresh stream
      _fcm.onTokenRefresh.listen((newToken) async {
        debugPrint('FCM Token refreshed by Google Play Services: $newToken');
        fcmTokenNotifier.value = newToken;
        await _uploadTokenToBackend(newToken);
      });

      _isInitialized = true;
      debugPrint('NotificationService initialization complete.');

      // Check if an alarm arrived while app was closed or backgrounded
      await checkPendingAlarm();

      // Try registering device token immediately if user is already logged in
      registerDeviceToken();
    } catch (e) {
      debugPrint('Failed to initialize NotificationService: $e');
    }
  }

  // Handle click on local notification
  void _handleLocalNotificationResponse(NotificationResponse response) {
    stopAlarmSound();
    final payloadStr = response.payload;
    if (payloadStr == null || payloadStr.isEmpty) return;

    try {
      final payload = json.decode(payloadStr);
      if (payload is Map<String, dynamic>) {
        final type = payload['type'];
        final orderId = payload['orderId'];
        if (type == 'NEW_ORDER_ALARM' && orderId != null) {
          activeAlarm.value = {
            'orderId': orderId,
            'step': payload['step'] ?? '0',
          };
        } else {
          navigationTarget.value = {
            'screen': payload['screen'],
            'id': payload['orderId'] ?? payload['id'],
          };
        }
      }
    } catch (e) {
      debugPrint('Error parsing notification payload: $e');
    }
  }

  // Handle incoming message in foreground
  void _handleIncomingMessage(RemoteMessage message) async {
    final data = message.data;
    final type = data['type'];
    final orderId = data['orderId'];
    final step = data['step'] ?? '0';

    if (type == 'NEW_ORDER_ALARM' && orderId != null) {
      // 1. Send Ring ACK immediately
      try {
        final apiService = ApiService();
        if (apiService.isAuthenticated) {
          await apiService.ringAckOrder(orderId);
          debugPrint('Foreground Ring ACK successfully sent for order $orderId.');
        }
      } catch (e) {
        debugPrint('Error sending foreground Ring ACK: $e');
      }

      // 2. Start ringing and vibration
      _startAlarmEffects();

      // 3. Post heads-up system notification as well
      await _showOrderAlarmLocalNotification(
        orderId: orderId,
        step: step,
        title: '🚨 NEW ORDER ALARM!',
        body: 'New order #$orderId waiting for acceptance. Tap to view.',
      );

      // 4. Trigger UI full-screen alarm overlay
      activeAlarm.value = {
        'orderId': orderId,
        'step': step,
      };
    } else if (type == 'SILENCE_ALARM') {
      stopAlarm();
    } else {
      // General notification received in foreground
      final notification = message.notification;
      if (notification != null) {
        _showForegroundNotificationBanner(
          notification.title ?? 'New Notification',
          notification.body ?? '',
          message,
        );
      }
    }
  }

  // Handle click on FCM notification
  void _handleNotificationClick(RemoteMessage message) {
    stopAlarmSound();
    final data = message.data;
    final type = data['type'];
    final orderId = data['orderId'];

    if (type == 'NEW_ORDER_ALARM' && orderId != null) {
      activeAlarm.value = {
        'orderId': orderId,
        'step': data['step'] ?? '0',
      };
    } else {
      final screen = data['screen'];
      final targetId = data['orderId'] ?? data['id'];
      navigationTarget.value = {
        'screen': screen,
        'id': targetId,
      };
    }
  }

  // Stop ONLY the sound and vibration (keeps overlay visible so staff can read order details)
  void stopAlarmSound() {
    _stopAlarmEffects();
  }

  // Force stop the active alarm (when staff accepts order or silences it)
  void stopAlarm() {
    stopAlarmSound();
    activeAlarm.value = null;
    try {
      SharedPreferences.getInstance().then((prefs) {
        prefs.remove('pending_alarm_order_id');
        prefs.remove('pending_alarm_step');
      });
    } catch (_) {}
    try {
      _localNotifications.cancelAll();
    } catch (e) {
      debugPrint('Error cancelling all local notifications: $e');
    }
  }

  // Check if an alarm was initiated in background or is playing natively
  Future<void> checkPendingAlarm() async {
    try {
      final isPlaying = await AlarmController.isPlaying();
      if (isPlaying) {
        isRingingNotifier.value = true;
      }
      final prefs = await SharedPreferences.getInstance();
      final pendingOrderId = prefs.getString('pending_alarm_order_id');
      if (pendingOrderId != null && pendingOrderId.isNotEmpty) {
        final step = prefs.getString('pending_alarm_step') ?? '0';
        activeAlarm.value = {
          'orderId': pendingOrderId,
          'step': step,
        };
        await prefs.remove('pending_alarm_order_id');
        await prefs.remove('pending_alarm_step');
      }
    } catch (e) {
      debugPrint('Error checking pending alarm: $e');
    }
  }

  // Fetch the FCM token and upload to the server with retries
  Future<bool> registerDeviceToken({int maxRetries = 3}) async {
    final apiService = ApiService();
    if (!apiService.isAuthenticated) {
      debugPrint('Skipping FCM registration: staff is not authenticated yet.');
      return false;
    }

    String? token;
    for (int attempt = 1; attempt <= maxRetries; attempt++) {
      try {
        token = await _fcm.getToken();
        if (token != null && token.isNotEmpty) {
          break;
        }
      } catch (e) {
        debugPrint('Attempt $attempt: Failed to fetch FCM token: $e');
      }
      await Future.delayed(Duration(seconds: attempt));
    }

    if (token == null || token.isEmpty) {
      debugPrint('Could not retrieve FCM token after $maxRetries attempts.');
      return false;
    }

    fcmTokenNotifier.value = token;
    return await _uploadTokenToBackend(token);
  }

  Future<bool> _uploadTokenToBackend(String token) async {
    try {
      final apiService = ApiService();
      if (!apiService.isAuthenticated) {
        debugPrint('Cannot upload FCM token: Staff not authenticated.');
        return false;
      }

      debugPrint('Uploading FCM Token to backend (${token.substring(0, 15)}...)...');
      await apiService.registerDeviceToken(token);
      isTokenRegisteredNotifier.value = true;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('muciriz_registered_fcm_token', token);
      debugPrint('FCM Token registered and verified with backend successfully.');
      return true;
    } catch (e) {
      debugPrint('Failed to register FCM token with backend: $e');
      isTokenRegisteredNotifier.value = false;
      return false;
    }
  }

  // Diagnostics: Test alarm sound & vibration for 3 seconds
  Future<void> testAlarmSoundAndVibration() async {
    debugPrint('Testing alarm sound and vibration...');
    _startAlarmEffects();
    await Future.delayed(const Duration(seconds: 4));
    await _stopAlarmEffects();
    debugPrint('Test alarm stopped.');
  }

  // Diagnostics: Test local notification
  Future<void> testNotificationBanner() async {
    await _showOrderAlarmLocalNotification(
      orderId: 'test-order-preview',
      step: '0',
      title: '🚨 TEST ORDER ALARM',
      body: 'Push notification and alarm system is active and functioning properly.',
    );
  }

  // Show a foreground notification banner overlay
  void _showForegroundNotificationBanner(String title, String body, RemoteMessage message) {
    final context = navigatorKey.currentContext;
    if (context == null) return;

    OverlayState? overlayState = Overlay.of(context);
    late OverlayEntry overlayEntry;

    overlayEntry = OverlayEntry(
      builder: (context) {
        return Positioned(
          top: MediaQuery.of(context).padding.top + 10,
          left: 16,
          right: 16,
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: InkWell(
                onTap: () {
                  if (overlayEntry.mounted) {
                    overlayEntry.remove();
                  }
                  _handleNotificationClick(message);
                },
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        color: Color(0xFF00626A),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.notifications_active,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1A1C1C),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            body,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF5E5E5E),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18, color: Color(0xFF6E797A)),
                      onPressed: () {
                        if (overlayEntry.mounted) {
                          overlayEntry.remove();
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );

    overlayState.insert(overlayEntry);

    Timer(const Duration(seconds: 4), () {
      if (overlayEntry.mounted) {
        overlayEntry.remove();
      }
    });
  }
}
