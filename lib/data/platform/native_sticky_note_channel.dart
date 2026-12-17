import 'package:flutter/services.dart';

class NativeStickyNoteItem {
  final String id;
  final String text;
  final String? audioPath;
  final String colorKey;
  final bool isVisibleOnScreen;
  final double posX;
  final double posY;
  final int createdAt;
  final int updatedAt;

  const NativeStickyNoteItem({
    required this.id,
    required this.text,
    this.audioPath,
    this.colorKey = 'yellow',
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
      colorKey: map['colorKey']?.toString() ?? 'yellow',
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

  static Future<Map<String, dynamic>> getSettings() async {
    final raw =
        await _channel.invokeMethod<Map<dynamic, dynamic>>('getSettings');
    return {
      'serviceEnabled': raw?['serviceEnabled'] == true,
      'notifActionEnabled': raw?['notifActionEnabled'] != false,
      'colorMode': raw?['colorMode']?.toString() ?? 'yellow',
    };
  }

  static Future<void> updateSettings({
    bool? serviceEnabled,
    bool? notifActionEnabled,
    String? colorMode,
  }) async {
    await _channel.invokeMethod('updateSettings', {
      if (serviceEnabled != null) 'serviceEnabled': serviceEnabled,
      if (notifActionEnabled != null) 'notifActionEnabled': notifActionEnabled,
      if (colorMode != null) 'colorMode': colorMode,
    });
  }

  static Future<Map<String, bool>> checkPermissions() async {
    final raw =
        await _channel.invokeMethod<Map<dynamic, dynamic>>('checkPermissions');
    return {
      'overlayGranted': raw?['overlayGranted'] == true,
      'micGranted': raw?['micGranted'] == true,
    };
  }

  static Future<void> requestOverlayPermission() async {
    await _channel.invokeMethod('requestOverlayPermission');
  }

  static Future<void> requestMicPermission() async {
    await _channel.invokeMethod('requestMicPermission');
  }
}
