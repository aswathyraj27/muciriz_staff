import 'dart:async';
import 'package:flutter/services.dart';

class AlarmController {
  static const MethodChannel _channel = MethodChannel('com.muciriz.staff/alarm');

  /// Play the looping alarm sound and vibration.
  static Future<void> play() async {
    try {
      await _channel.invokeMethod('playAlarm');
    } catch (e) {
      // Ignore channel exceptions if native platform is not ready
    }
  }

  /// Immediately stop the looping alarm sound and vibration.
  static Future<void> stop() async {
    try {
      await _channel.invokeMethod('stopAlarm');
    } catch (e) {
      // Ignore channel exceptions
    }
  }

  /// Check if the alarm is currently ringing or vibrating.
  static Future<bool> isPlaying() async {
    try {
      final res = await _channel.invokeMethod<bool>('isPlaying');
      return res ?? false;
    } catch (e) {
      return false;
    }
  }
}
