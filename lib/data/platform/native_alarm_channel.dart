import 'dart:convert';
import 'package:flutter/services.dart';

class NativeAlarmChannel {
  static const _channel = MethodChannel('com.galarmenhanced/alarm');

  Future<bool> scheduleExactAlarm({
    required int alarmRequestCode,
    required String alarmId,
    required String title,
    required String notes,
    required int triggerAtMillisUtc,
    required String ringtoneUri,
    required double volume,
    required bool gradualVolume,
    required bool vibrate,
    required bool ringOnVibrateSilent,
    required int ringDurationSeconds,
    required int snoozeDurationMinutes,
    required int maxSnoozeCount,
    required int currentSnoozeCount,
    required String repeatRuleJson,
    required String creatorTimezoneId,
    required int startAtMillis,
    required int occurrenceCount,
    int preAlarmMinutes = 0,
    String wakeChallenge = 'none',
    bool speakTitleOnRing = false,
    String checklistItemsJson = '[]',
    bool useDate = true,
    bool useTime = true,
    bool useLocation = false,
    String locationPlaceName = '',
    double? locationLat,
    double? locationLng,
    int locationRadiusMeters = 150,
    int locationDelayMinutes = 25,
    int locationTimeoutMinutes = 60,
    String locationTimeMode = 'any',
    int locationStartMinutes = 480,
    int locationEndMinutes = 1080,
  }) async {
    final result = await _channel.invokeMethod<bool>('scheduleExactAlarm', {
      'requestCode': alarmRequestCode,
      'alarmId': alarmId,
      'title': title,
      'notes': notes,
      'triggerAtMillis': triggerAtMillisUtc,
      'ringtoneUri': ringtoneUri,
      'volume': volume,
      'gradualVolume': gradualVolume,
      'vibrate': vibrate,
      'ringOnVibrateSilent': ringOnVibrateSilent,
      'ringDurationSeconds': ringDurationSeconds,
      'snoozeDurationMinutes': snoozeDurationMinutes,
      'maxSnoozeCount': maxSnoozeCount,
      'currentSnoozeCount': currentSnoozeCount,
      'repeatRuleJson': repeatRuleJson,
      'creatorTimezoneId': creatorTimezoneId,
      'startAtMillis': startAtMillis,
      'occurrenceCount': occurrenceCount,
      'preAlarmMinutes': preAlarmMinutes,
      'wakeChallenge': wakeChallenge,
      'speakTitleOnRing': speakTitleOnRing,
      'checklistItemsJson': checklistItemsJson,
      'useDate': useDate,
      'useTime': useTime,
      'useLocation': useLocation,
      'locationPlaceName': locationPlaceName,
      if (locationLat != null) 'locationLat': locationLat,
      if (locationLng != null) 'locationLng': locationLng,
      'locationRadiusMeters': locationRadiusMeters,
      'locationDelayMinutes': locationDelayMinutes,
      'locationTimeoutMinutes': locationTimeoutMinutes,
      'locationTimeMode': locationTimeMode,
      'locationStartMinutes': locationStartMinutes,
      'locationEndMinutes': locationEndMinutes,
    });
    return result ?? false;
  }

  Future<bool> startVoiceMemoRecord() async {
    try {
      return await _channel.invokeMethod<bool>('startVoiceMemoRecord') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<String?> stopVoiceMemoRecord() async {
    try {
      return await _channel.invokeMethod<String>('stopVoiceMemoRecord');
    } catch (_) {
      return null;
    }
  }

  Future<bool> consumeOpenVoiceFlag() async {
    try {
      return await _channel.invokeMethod<bool>('consumeOpenVoiceFlag') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<String?> consumeSharedLocationText() async {
    try {
      final raw =
          await _channel.invokeMethod<String>('consumeSharedLocationText');
      if (raw == null || raw.trim().isEmpty) return null;
      return raw.trim();
    } catch (_) {
      return null;
    }
  }

  Future<({bool foreground, bool background})> hasLocationPermission() async {
    try {
      final res = await _channel
          .invokeMethod<Map<dynamic, dynamic>>('hasLocationPermission');
      return (
        foreground: res?['foreground'] as bool? ?? false,
        background: res?['background'] as bool? ?? false,
      );
    } catch (_) {
      return (foreground: false, background: false);
    }
  }

  Future<void> requestLocationPermission({bool background = false}) async {
    try {
      await _channel.invokeMethod('requestLocationPermission', {
        'background': background,
      });
    } catch (_) {}
  }

  Future<({double lat, double lng, double accuracy})?>
      getCurrentLocation() async {
    try {
      final res =
          await _channel.invokeMethod<Map<dynamic, dynamic>>('getCurrentLocation');
      if (res == null) return null;
      final lat = (res['lat'] as num?)?.toDouble();
      final lng = (res['lng'] as num?)?.toDouble();
      final acc = (res['accuracy'] as num?)?.toDouble() ?? 0.0;
      if (lat == null || lng == null) return null;
      return (lat: lat, lng: lng, accuracy: acc);
    } catch (_) {
      return null;
    }
  }

  Future<void> showStatusNotification({
    required String title,
    required String body,
    int? id,
  }) async {
    try {
      await _channel.invokeMethod('showStatusNotification', {
        'title': title,
        'body': body,
        if (id != null) 'id': id,
      });
    } catch (_) {}
  }

  Future<void> setWidgetOpacity(double opacity) async {
    try {
      await _channel.invokeMethod('setWidgetOpacity', {'opacity': opacity});
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> consumeHistoryEvents() async {
    try {
      final raw = await _channel.invokeMethod<String>('consumeHistoryEvents');
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<Map<String, dynamic>>().toList();
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  Future<void> cancelAlarm(int alarmRequestCode, String alarmId) async {
    await _channel.invokeMethod('cancelAlarm', {
      'requestCode': alarmRequestCode,
      'alarmId': alarmId,
    });
  }

  Future<void> stopRinging() async {
    await _channel.invokeMethod('stopRinging');
  }

  Future<bool> testAdhanTakbir({
    String soundKey = 'adhan_1',
    bool ringOnVibrateSilent = true,
  }) async {
    try {
      return await _channel.invokeMethod<bool>('testAdhanTakbir', {
            'soundKey': soundKey,
            'ringOnVibrateSilent': ringOnVibrateSilent,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> previewAdhanSound(String soundKey) async {
    try {
      return await _channel.invokeMethod<bool>('previewAdhanSound', {
            'soundKey': soundKey,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<void> stopAdhanPreview() async {
    try {
      await _channel.invokeMethod('stopAdhanPreview');
    } catch (_) {}
  }

  Future<void> finishAndRemoveTask() async {
    try {
      await _channel.invokeMethod('finishAndRemoveTask');
    } catch (_) {}
  }

  Future<void> startSharedAlarmSync({
    required String projectId,
    required String uid,
    required String phone,
    String name = '',
    String idToken = '',
  }) async {
    try {
      await _channel.invokeMethod('startSharedAlarmSync', {
        'projectId': projectId,
        'uid': uid,
        'phone': phone,
        'name': name,
        'idToken': idToken,
      });
    } catch (_) {}
  }

  Future<bool> canScheduleExactAlarms() async {
    return await _channel.invokeMethod<bool>('canScheduleExactAlarms') ?? false;
  }

  Future<void> openExactAlarmSettings() async {
    await _channel.invokeMethod('openExactAlarmSettings');
  }

  Future<bool> canUseFullScreenIntent() async {
    return await _channel.invokeMethod<bool>('canUseFullScreenIntent') ?? true;
  }

  Future<void> openFullScreenIntentSettings() async {
    await _channel.invokeMethod('openFullScreenIntentSettings');
  }

  Future<bool> canDrawOverlays() async {
    return await _channel.invokeMethod<bool>('canDrawOverlays') ?? true;
  }

  Future<void> openOverlaySettings() async {
    await _channel.invokeMethod('openOverlaySettings');
  }

  Future<bool> isIgnoringBatteryOptimizations() async {
    return await _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations') ?? false;
  }

  Future<void> requestIgnoreBatteryOptimizations() async {
    await _channel.invokeMethod('requestIgnoreBatteryOptimizations');
  }

  Future<void> openAppNotificationSettings() async {
    await _channel.invokeMethod('openAppNotificationSettings');
  }

  Future<bool> isNotificationPolicyAccessGranted() async {
    return await _channel.invokeMethod<bool>('isNotificationPolicyAccessGranted') ?? false;
  }

  Future<void> openNotificationPolicySettings() async {
    await _channel.invokeMethod('openNotificationPolicySettings');
  }

  Future<String?> saveBackupToDownloads({
    required String fileName,
    required String content,
  }) async {
    return await _channel.invokeMethod<String>('saveBackupToDownloads', {
      'fileName': fileName,
      'content': content,
    });
  }

  Future<bool> saveBackupWithPicker({
    required String fileName,
    required String content,
  }) async {
    return await _channel.invokeMethod<bool>('saveBackupWithPicker', {
          'fileName': fileName,
          'content': content,
        }) ??
        false;
  }

  Future<bool> shareBackupFile({
    required String fileName,
    required String content,
  }) async {
    return await _channel.invokeMethod<bool>('shareBackupFile', {
          'fileName': fileName,
          'content': content,
        }) ??
        false;
  }
}
