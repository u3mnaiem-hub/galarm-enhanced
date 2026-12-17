import 'package:flutter/services.dart';

class NativeStickyNoteItem {
  final String id;
  final String text;
  final String? audioPath;
  final bool isVisibleOnScreen;
  final double posX;
  final double posY;
  final int createdAt;
  final int updatedAt;

  const NativeStickyNoteItem({
    required this.id,
    required this.text,
    this.audioPath,
    required this.isVisibleOnScreen,
    required this.posX,
    required this.posY,
    required this.createdAt,
    required this.updatedAt,
  });

  factory NativeStickyNoteItem.fromMap(Map<dynamic, dynamic> map) {
    return NativeStickyNoteItem(
      id: map['id']?.toString() ?? '',
      text: map['text']?.toString() ?? '',
      audioPath: map['audioPath']?.toString(),
      isVisibleOnScreen: map['isVisibleOnScreen'] == true,
      posX: (map['posX'] as num?)?.toDouble() ?? 80,
      posY: (map['posY'] as num?)?.toDouble() ?? 280,
      createdAt: (map['createdAt'] as num?)?.toInt() ?? 0,
      updatedAt: (map['updatedAt'] as num?)?.toInt() ?? 0,
    );
  }
}

class NativeStickyNoteChannel {
  static const MethodChannel _channel =
      MethodChannel('com.galarmenhanced/sticky_note');

  static Future<List<NativeStickyNoteItem>> getNotes() async {
    final raw = await _channel.invokeMethod<List<dynamic>>('getNotes');
    if (raw == null) return const [];
    return raw
        .whereType<Map<dynamic, dynamic>>()
        .map(NativeStickyNoteItem.fromMap)
        .toList();
  }

  static Future<void> setNoteVisible(String id, bool visible) async {
    await _channel.invokeMethod('setNoteVisible', {
      'id': id,
      'visible': visible,
    });
  }

  static Future<void> deleteNote(String id) async {
    await _channel.invokeMethod('deleteNote', {'id': id});
  }

  static Future<void> openCapture() async {
    await _channel.invokeMethod('openCapture');
  }

  static Future<void> openFullNote(String id) async {
    await _channel.invokeMethod('openFullNote', {'id': id});
  }

  static Future<Map<String, bool>> getSettings() async {
    final raw =
        await _channel.invokeMethod<Map<dynamic, dynamic>>('getSettings');
    return {
      'serviceEnabled': raw?['serviceEnabled'] == true,
      'tripleTapEnabled': raw?['tripleTapEnabled'] != false,
      'homeScreenOnly': raw?['homeScreenOnly'] != false,
      'edgeTriggerEnabled': raw?['edgeTriggerEnabled'] != false,
      'notifActionEnabled': raw?['notifActionEnabled'] != false,
    };
  }

  static Future<void> updateSettings({
    bool? serviceEnabled,
    bool? tripleTapEnabled,
    bool? homeScreenOnly,
    bool? edgeTriggerEnabled,
    bool? notifActionEnabled,
  }) async {
    await _channel.invokeMethod('updateSettings', {
      if (serviceEnabled != null) 'serviceEnabled': serviceEnabled,
      if (tripleTapEnabled != null) 'tripleTapEnabled': tripleTapEnabled,
      if (homeScreenOnly != null) 'homeScreenOnly': homeScreenOnly,
      if (edgeTriggerEnabled != null) 'edgeTriggerEnabled': edgeTriggerEnabled,
      if (notifActionEnabled != null) 'notifActionEnabled': notifActionEnabled,
    });
  }

  static Future<Map<String, bool>> checkPermissions() async {
    final raw =
        await _channel.invokeMethod<Map<dynamic, dynamic>>('checkPermissions');
    return {
      'overlayGranted': raw?['overlayGranted'] == true,
      'micGranted': raw?['micGranted'] == true,
      'accessibilityEnabled': raw?['accessibilityEnabled'] == true,
    };
  }

  static Future<void> requestOverlayPermission() async {
    await _channel.invokeMethod('requestOverlayPermission');
  }

  static Future<void> requestMicPermission() async {
    await _channel.invokeMethod('requestMicPermission');
  }

  static Future<void> openAccessibilitySettings() async {
    await _channel.invokeMethod('openAccessibilitySettings');
  }
}
