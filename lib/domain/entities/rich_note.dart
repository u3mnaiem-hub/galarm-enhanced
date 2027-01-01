import 'dart:convert';
import 'package:flutter/material.dart';

class NoteChecklistItem {
  final String id;
  final String text;
  final bool done;

  const NoteChecklistItem({
    required this.id,
    required this.text,
    this.done = false,
  });

  NoteChecklistItem copyWith({String? id, String? text, bool? done}) =>
      NoteChecklistItem(
        id: id ?? this.id,
        text: text ?? this.text,
        done: done ?? this.done,
      );

  Map<String, dynamic> toJson() => {'id': id, 'text': text, 'done': done};

  factory NoteChecklistItem.fromJson(Map<String, dynamic> json) =>
      NoteChecklistItem(
        id: (json['id'] as String?) ?? '',
        text: (json['text'] as String?) ?? '',
        done: json['done'] as bool? ?? false,
      );
}

class NoteStrokePoint {
  final double x;
  final double y;

  const NoteStrokePoint(this.x, this.y);

  List<double> toJson() => [
        double.parse(x.toStringAsFixed(1)),
        double.parse(y.toStringAsFixed(1)),
      ];

  factory NoteStrokePoint.fromJson(dynamic raw) {
    if (raw is List && raw.length >= 2) {
      return NoteStrokePoint(
        (raw[0] as num).toDouble(),
        (raw[1] as num).toDouble(),
      );
    }
    return const NoteStrokePoint(0, 0);
  }
}

class NoteStroke {
  final int colorValue;
  final double strokeWidth;
  final List<NoteStrokePoint> points;

  const NoteStroke({
    required this.colorValue,
    required this.strokeWidth,
    required this.points,
  });

  Map<String, dynamic> toJson() => {
        'c': colorValue,
        'w': double.parse(strokeWidth.toStringAsFixed(1)),
        'p': points.map((pt) => pt.toJson()).toList(),
      };

  factory NoteStroke.fromJson(Map<String, dynamic> json) => NoteStroke(
        colorValue: (json['c'] as num?)?.toInt() ?? 0xFF38BDF8,
        strokeWidth: (json['w'] as num?)?.toDouble() ?? 3.0,
        points: (json['p'] as List<dynamic>?)
                ?.map(NoteStrokePoint.fromJson)
                .toList() ??
            const [],
      );
}

/// Rich note entity modeled after Samsung Notes with checklists, folders,
/// tags, pin/lock/archive/trash, inline images, handwriting sketch strokes,
/// alarm links, and Samsung/Xiaomi import-export metadata.
class RichNote {
  final String id;
  final String title;
  final String body;
  final String folder;
  final List<String> tags;
  final int colorIndex; // 0 = Clear Glass, 1..7 = subtle tinted glass accents
  final bool isPinned;
  final bool isLocked;
  final bool isArchived;
  final bool isTrashed;
  final bool isChecklistMode;
  final List<NoteChecklistItem> checklistItems;
  final List<NoteStroke> sketchStrokes;
  final List<String> imagePaths;
  final String source; // 'u3m' | 'samsung' | 'xiaomi'
  final List<String> linkedAlarmIds;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;
  final DateTime? trashedAtUtc;

  const RichNote({
    required this.id,
    this.title = '',
    this.body = '',
    this.folder = 'General',
    this.tags = const [],
    this.colorIndex = 0,
    this.isPinned = false,
    this.isLocked = false,
    this.isArchived = false,
    this.isTrashed = false,
    this.isChecklistMode = false,
    this.checklistItems = const [],
    this.sketchStrokes = const [],
    this.imagePaths = const [],
    this.source = 'u3m',
    this.linkedAlarmIds = const [],
    required this.createdAtUtc,
    required this.updatedAtUtc,
    this.trashedAtUtc,
  });

  static const List<String> defaultFolders = [
    'General',
    'Work',
    'Personal',
    'Shopping',
    'Ideas',
    'Study',
  ];

  static const List<Color> glassAccentColors = [
    Color(0xFF38BDF8), // Clear Ice / Cyan
    Color(0xFFF59E0B), // Warm Amber
    Color(0xFF10B981), // Emerald
    Color(0xFF8B5CF6), // Royal Violet
    Color(0xFFEC4899), // Rose
    Color(0xFF3B82F6), // Cobalt Blue
    Color(0xFF14B8A6), // Teal
    Color(0xFFEF4444), // Coral Red
  ];

  Color get accentColor =>
      glassAccentColors[colorIndex.clamp(0, glassAccentColors.length - 1)];

  bool get hasSketch => sketchStrokes.isNotEmpty;

  int get completedChecklistCount =>
      checklistItems.where((e) => e.done).length;

  String get displayTitle {
    if (title.trim().isNotEmpty) return title.trim();
    if (body.trim().isNotEmpty) {
      final firstLine = body.trim().split('\n').first.trim();
      return firstLine.length > 48
          ? '${firstLine.substring(0, 48)}…'
          : firstLine;
    }
    if (checklistItems.isNotEmpty) return checklistItems.first.text;
    if (hasSketch) return 'Handwritten Note';
    return 'Untitled Note';
  }

  String get previewSnippet {
    if (isLocked) return '••••••••••••';
    if (checklistItems.isNotEmpty) {
      return checklistItems
          .take(3)
          .map((e) => '${e.done ? "☑" : "☐"} ${e.text}')
          .join('\n');
    }
    final cleaned = body.trim();
    if (cleaned.isNotEmpty) return cleaned;
    if (hasSketch) return '✎ Sketch drawing';
    return '';
  }

  RichNote copyWith({
    String? id,
    String? title,
    String? body,
    String? folder,
    List<String>? tags,
    int? colorIndex,
    bool? isPinned,
    bool? isLocked,
    bool? isArchived,
    bool? isTrashed,
    bool? isChecklistMode,
    List<NoteChecklistItem>? checklistItems,
    List<NoteStroke>? sketchStrokes,
    List<String>? imagePaths,
    String? source,
    List<String>? linkedAlarmIds,
    DateTime? createdAtUtc,
    DateTime? updatedAtUtc,
    DateTime? trashedAtUtc,
    bool clearTrashedAt = false,
  }) =>
      RichNote(
        id: id ?? this.id,
        title: title ?? this.title,
        body: body ?? this.body,
        folder: folder ?? this.folder,
        tags: tags ?? this.tags,
        colorIndex: colorIndex ?? this.colorIndex,
        isPinned: isPinned ?? this.isPinned,
        isLocked: isLocked ?? this.isLocked,
        isArchived: isArchived ?? this.isArchived,
        isTrashed: isTrashed ?? this.isTrashed,
        isChecklistMode: isChecklistMode ?? this.isChecklistMode,
        checklistItems: checklistItems ?? this.checklistItems,
        sketchStrokes: sketchStrokes ?? this.sketchStrokes,
        imagePaths: imagePaths ?? this.imagePaths,
        source: source ?? this.source,
        linkedAlarmIds: linkedAlarmIds ?? this.linkedAlarmIds,
        createdAtUtc: createdAtUtc ?? this.createdAtUtc,
        updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
        trashedAtUtc:
            clearTrashedAt ? null : (trashedAtUtc ?? this.trashedAtUtc),
      );

  /// Plain text export compatible with direct Share to Samsung Notes / Xiaomi Notes.
  String toPlainText() {
    final buf = StringBuffer();
    if (title.trim().isNotEmpty) buf.writeln(title.trim());
    if (body.trim().isNotEmpty) {
      if (buf.isNotEmpty) buf.writeln();
      buf.writeln(body.trim());
    }
    if (checklistItems.isNotEmpty) {
      if (buf.isNotEmpty) buf.writeln();
      for (final item in checklistItems) {
        buf.writeln('${item.done ? "[x]" : "[ ]"} ${item.text}');
      }
    }
    if (tags.isNotEmpty) {
      if (buf.isNotEmpty) buf.writeln();
      buf.writeln(tags.map((t) => '#$t').join(' '));
    }
    return buf.toString().trim();
  }

  /// Markdown export preserving title, checklists, and tags.
  String toMarkdown() {
    final buf = StringBuffer();
    if (title.trim().isNotEmpty) buf.writeln('# ${title.trim()}');
    buf.writeln('_Folder: $folder • Updated: ${updatedAtUtc.toLocal().toIso8601String().substring(0, 16)}_');
    if (body.trim().isNotEmpty) {
      buf.writeln();
      buf.writeln(body.trim());
    }
    if (checklistItems.isNotEmpty) {
      buf.writeln();
      for (final item in checklistItems) {
        buf.writeln('- [${item.done ? "x" : " "}] ${item.text}');
      }
    }
    if (tags.isNotEmpty) {
      buf.writeln();
      buf.writeln(tags.map((t) => '#$t').join(' '));
    }
    return buf.toString().trim();
  }

  /// Styled HTML export compatible with Samsung Notes HTML import & browsers.
  String toHtml() {
    String esc(String s) => s
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;');
    final buf = StringBuffer();
    buf.writeln('<!DOCTYPE html><html><head><meta charset="utf-8">');
    buf.writeln('<title>${esc(displayTitle)}</title>');
    buf.writeln(
      '<style>body{font-family:sans-serif;max-width:720px;margin:24px auto;padding:16px;line-height:1.6;color:#111}'
      'h1{margin-bottom:4px}.meta{color:#666;font-size:12px;margin-bottom:16px}'
      '.done{text-decoration:line-through;color:#888}.tag{display:inline-block;background:#e0f2fe;color:#0369a1;padding:2px 8px;border-radius:10px;font-size:12px;margin-right:4px}</style>',
    );
    buf.writeln('</head><body>');
    buf.writeln('<h1>${esc(displayTitle)}</h1>');
    buf.writeln('<div class="meta">Folder: ${esc(folder)} • Source: ${esc(source)}</div>');
    if (body.trim().isNotEmpty) {
      buf.writeln('<p>${esc(body.trim()).replaceAll('\n', '<br>')}</p>');
    }
    if (checklistItems.isNotEmpty) {
      buf.writeln('<ul>');
      for (final item in checklistItems) {
        final cls = item.done ? ' class="done"' : '';
        buf.writeln(
          '<li$cls>${item.done ? "&#9745;" : "&#9744;"} ${esc(item.text)}</li>',
        );
      }
      buf.writeln('</ul>');
    }
    if (tags.isNotEmpty) {
      buf.writeln('<div style="margin-top:16px">');
      for (final t in tags) {
        buf.writeln('<span class="tag">#${esc(t)}</span>');
      }
      buf.writeln('</div>');
    }
    buf.writeln('</body></html>');
    return buf.toString();
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'folder': folder,
        'tags': tags,
        'colorIndex': colorIndex,
        'isPinned': isPinned,
        'isLocked': isLocked,
        'isArchived': isArchived,
        'isTrashed': isTrashed,
        'isChecklistMode': isChecklistMode,
        'checklistItems': checklistItems.map((e) => e.toJson()).toList(),
        'sketchStrokes': sketchStrokes.map((e) => e.toJson()).toList(),
        'imagePaths': imagePaths,
        'source': source,
        'linkedAlarmIds': linkedAlarmIds,
        'createdAtUtc': createdAtUtc.toUtc().toIso8601String(),
        'updatedAtUtc': updatedAtUtc.toUtc().toIso8601String(),
        if (trashedAtUtc != null)
          'trashedAtUtc': trashedAtUtc!.toUtc().toIso8601String(),
      };

  factory RichNote.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    return RichNote(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      body: (json['body'] as String?) ?? '',
      folder: (json['folder'] as String?) ?? 'General',
      tags: (json['tags'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .where((s) => s.trim().isNotEmpty)
              .toList() ??
          const [],
      colorIndex: (json['colorIndex'] as num?)?.toInt() ?? 0,
      isPinned: json['isPinned'] as bool? ?? false,
      isLocked: json['isLocked'] as bool? ?? false,
      isArchived: json['isArchived'] as bool? ?? false,
      isTrashed: json['isTrashed'] as bool? ?? false,
      isChecklistMode: json['isChecklistMode'] as bool? ?? false,
      checklistItems: (json['checklistItems'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(NoteChecklistItem.fromJson)
              .toList() ??
          const [],
      sketchStrokes: (json['sketchStrokes'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(NoteStroke.fromJson)
              .toList() ??
          const [],
      imagePaths: (json['imagePaths'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .where((s) => s.trim().isNotEmpty)
              .toList() ??
          const [],
      source: (json['source'] as String?) ?? 'u3m',
      linkedAlarmIds: (json['linkedAlarmIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .where((s) => s.trim().isNotEmpty)
              .toList() ??
          const [],
      createdAtUtc: DateTime.tryParse(json['createdAtUtc'] as String? ?? '')
              ?.toUtc() ??
          now,
      updatedAtUtc: DateTime.tryParse(json['updatedAtUtc'] as String? ?? '')
              ?.toUtc() ??
          now,
      trashedAtUtc: json['trashedAtUtc'] != null
          ? DateTime.tryParse(json['trashedAtUtc'] as String)?.toUtc()
          : null,
    );
  }

  String toJsonString() => jsonEncode(toJson());

  /// Smart parser for imported TXT/MD/Shared notes from Samsung Notes or Xiaomi Notes.
  factory RichNote.fromImportedText({
    required String id,
    required String rawText,
    String source = 'u3m',
    String fallbackTitle = '',
    String folder = 'General',
  }) {
    final now = DateTime.now().toUtc();
    var cleaned = rawText
        .replaceFirst('\uFEFF', '')
        .replaceAll('\r\n', '\n')
        .trim();
    // Strip basic HTML tags if user imported .html / .htm content
    if (cleaned.contains('<body') || cleaned.contains('<p>') || cleaned.contains('<br')) {
      cleaned = cleaned
          .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
          .replaceAll(RegExp(r'</(p|div|li|h[1-6])>', caseSensitive: false), '\n')
          .replaceAll(RegExp(r'<style[\s\S]*?</style>', caseSensitive: false), '')
          .replaceAll(RegExp(r'<script[\s\S]*?</script>', caseSensitive: false), '')
          .replaceAll(RegExp(r'<[^>]+>'), '')
          .replaceAll('&amp;', '&')
          .replaceAll('&lt;', '<')
          .replaceAll('&gt;', '>')
          .replaceAll('&quot;', '"')
          .replaceAll('&#9745;', '☑')
          .replaceAll('&#9744;', '☐')
          .trim();
    }

    final lines = cleaned.split('\n');
    final rawFallback = fallbackTitle.trim();
    final isGenericFallback = rawFallback.isEmpty ||
        RegExp(
          r'^(note|untitled|memo|document|txt|file|img|screenshot|samsung|xiaomi|ملاحظة)?[\s_\-0-9()]*$',
          caseSensitive: false,
        ).hasMatch(rawFallback);
    String title = isGenericFallback ? '' : rawFallback;
    final bodyLines = <String>[];
    final checklist = <NoteChecklistItem>[];
    final tags = <String>{};

    final checkRe = RegExp(r'^(?:[-*]\s*)?(\[[ xX]\]|☐|☑)\s*(.+)$');
    final tagRe = RegExp(r'(?:^|\s)#([\p{L}\p{N}_-]+)', unicode: true);

    var idx = 0;
    var skippedDuplicateTitleLine = false;
    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) {
        if (bodyLines.isNotEmpty) bodyLines.add('');
        continue;
      }
      final cleanLineHeading = line.replaceFirst(RegExp(r'^#{1,6}\s*'), '').trim();
      if (title.isEmpty && !checkRe.hasMatch(line)) {
        title = cleanLineHeading.length > 80
            ? '${cleanLineHeading.substring(0, 80)}…'
            : cleanLineHeading;
        // Keep long first lines inside body too so nothing is lost
        if (cleanLineHeading.length <= 80) continue;
      } else if (!skippedDuplicateTitleLine &&
          bodyLines.isEmpty &&
          checklist.isEmpty &&
          cleanLineHeading.toLowerCase() == title.toLowerCase()) {
        skippedDuplicateTitleLine = true;
        continue;
      }
      final cm = checkRe.firstMatch(line);
      if (cm != null) {
        final marker = cm.group(1) ?? '';
        final done = marker.toLowerCase().contains('x') || marker == '☑';
        checklist.add(
          NoteChecklistItem(
            id: '${id}_$idx',
            text: (cm.group(2) ?? '').trim(),
            done: done,
          ),
        );
        idx++;
        continue;
      }
      for (final tm in tagRe.allMatches(line)) {
        final tag = tm.group(1)?.trim() ?? '';
        if (tag.isNotEmpty) tags.add(tag);
      }
      bodyLines.add(rawLine);
    }

    if (title.isEmpty && rawFallback.isNotEmpty) {
      title = rawFallback;
    }

    return RichNote(
      id: id,
      title: title,
      body: bodyLines.join('\n').trim(),
      folder: folder,
      tags: tags.toList(),
      source: source,
      isChecklistMode: checklist.isNotEmpty && bodyLines.isEmpty,
      checklistItems: checklist,
      createdAtUtc: now,
      updatedAtUtc: now,
    );
  }
}
