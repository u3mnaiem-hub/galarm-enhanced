import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../domain/entities/rich_note.dart';

class RichNotesRepository {
  static const _notesKey = 'u3m_rich_notes_v1';
  static const _foldersKey = 'u3m_note_folders_v1';
  static const _lastSyncKey = 'u3m_notes_last_sync_v1';
  static const _channel = MethodChannel('com.galarmenhanced/alarm');
  static const samsungNotesPkg = 'com.samsung.android.app.notes';
  static const xiaomiNotesPkg = 'com.miui.notes';

  static final _uuid = const Uuid();

  Future<List<RichNote>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_notesKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(RichNote.fromJson)
          .toList()
        ..sort((a, b) {
          if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
          return b.updatedAtUtc.compareTo(a.updatedAtUtc);
        });
    } catch (_) {
      return const [];
    }
  }

  Future<void> _persist(List<RichNote> notes) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _notesKey,
      jsonEncode(notes.map((n) => n.toJson()).toList()),
    );
  }

  Future<List<RichNote>> save(RichNote note) async {
    final notes = (await loadAll()).toList();
    final idx = notes.indexWhere((n) => n.id == note.id);
    final updated = note.copyWith(updatedAtUtc: DateTime.now().toUtc());
    if (idx >= 0) {
      notes[idx] = updated;
    } else {
      notes.insert(0, updated);
    }
    await _persist(notes);
    return loadAll();
  }

  Future<List<RichNote>> moveToTrash(String id) async {
    final notes = (await loadAll()).toList();
    final idx = notes.indexWhere((n) => n.id == id);
    if (idx >= 0) {
      notes[idx] = notes[idx].copyWith(
        isTrashed: true,
        isPinned: false,
        trashedAtUtc: DateTime.now().toUtc(),
      );
      await _persist(notes);
    }
    return loadAll();
  }

  Future<List<RichNote>> restoreFromTrash(String id) async {
    final notes = (await loadAll()).toList();
    final idx = notes.indexWhere((n) => n.id == id);
    if (idx >= 0) {
      notes[idx] = notes[idx].copyWith(
        isTrashed: false,
        clearTrashedAt: true,
      );
      await _persist(notes);
    }
    return loadAll();
  }

  Future<List<RichNote>> deletePermanently(String id) async {
    final notes = (await loadAll()).where((n) => n.id != id).toList();
    await _persist(notes);
    return loadAll();
  }

  Future<List<RichNote>> emptyTrash() async {
    final notes = (await loadAll()).where((n) => !n.isTrashed).toList();
    await _persist(notes);
    return loadAll();
  }

  Future<List<RichNote>> duplicate(RichNote note) async {
    final now = DateTime.now().toUtc();
    return save(
      note.copyWith(
        id: _uuid.v4(),
        title: note.title.isEmpty ? '' : '${note.title} (Copy)',
        isPinned: false,
        linkedAlarmIds: const [],
        createdAtUtc: now,
        updatedAtUtc: now,
      ),
    );
  }

  Future<void> linkAlarmToNote(String noteId, String alarmId) async {
    if (noteId.isEmpty || alarmId.isEmpty) return;
    final notes = await loadAll();
    final idx = notes.indexWhere((n) => n.id == noteId);
    if (idx < 0) return;
    final n = notes[idx];
    if (n.linkedAlarmIds.contains(alarmId)) return;
    await save(n.copyWith(linkedAlarmIds: [...n.linkedAlarmIds, alarmId]));
  }

  Future<List<String>> loadFolders() async {
    final prefs = await SharedPreferences.getInstance();
    final custom = prefs.getStringList(_foldersKey) ?? const [];
    final all = <String>{...RichNote.defaultFolders, ...custom};
    return all.toList();
  }

  Future<List<String>> addFolder(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return loadFolders();
    final prefs = await SharedPreferences.getInstance();
    final custom = (prefs.getStringList(_foldersKey) ?? const []).toList();
    if (!custom.contains(trimmed) &&
        !RichNote.defaultFolders.contains(trimmed)) {
      custom.add(trimmed);
      await prefs.setStringList(_foldersKey, custom);
    }
    return loadFolders();
  }

  Future<DateTime?> getLastSyncTime() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_lastSyncKey);
    return raw != null ? DateTime.tryParse(raw)?.toLocal() : null;
  }

  Future<void> markSyncedNow() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastSyncKey, DateTime.now().toUtc().toIso8601String());
  }

  /// Export a single note or all notes into a local file and open Android Share Sheet
  /// (optionally targeting Samsung Notes or Xiaomi Notes directly).
  Future<bool> exportAndShareNote(
    RichNote note, {
    String format = 'txt', // 'txt' | 'md' | 'html' | 'json'
    String? targetPackage,
  }) async {
    final dir = await getTemporaryDirectory();
    final safeName = note.displayTitle
        .replaceAll(RegExp(r'[^\w\u0600-\u06FF-]+'), '_')
        .take(32);
    final ext = format;
    final String content;
    final String mime;
    switch (format) {
      case 'md':
        content = note.toMarkdown();
        mime = 'text/markdown';
        break;
      case 'html':
        content = note.toHtml();
        mime = 'text/html';
        break;
      case 'json':
        content = jsonEncode({
          'app': 'u3m_notes',
          'version': 1,
          'exportedAt': DateTime.now().toUtc().toIso8601String(),
          'notes': [note.toJson()],
        });
        mime = 'application/json';
        break;
      default:
        content = note.toPlainText();
        mime = 'text/plain';
    }

    final file = File('${dir.path}/${safeName.isEmpty ? "u3m_note" : safeName}.$ext');
    await file.writeAsString(content, encoding: utf8);
    try {
      final ok = await _channel.invokeMethod<bool>('shareFile', {
        'path': file.path,
        'mimeType': mime,
        'title': note.displayTitle,
        if (targetPackage != null) 'packageName': targetPackage,
      });
      if (ok == true) await markSyncedNow();
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> shareTextToApp({
    required String title,
    required String text,
    String? targetPackage,
  }) async {
    try {
      final ok = await _channel.invokeMethod<bool>('shareTextToApp', {
        'title': title,
        'text': text,
        if (targetPackage != null) 'packageName': targetPackage,
      });
      if (ok == true) await markSyncedNow();
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openExternalApp(String packageName) async {
    try {
      return await _channel.invokeMethod<bool>('openExternalApp', {
            'packageName': packageName,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> exportAllBackup({String format = 'json'}) async {
    final notes = await loadAll();
    final active = notes.where((n) => !n.isTrashed).toList();
    final dir = await getTemporaryDirectory();
    final ts = DateTime.now().toIso8601String().substring(0, 10);
    final String content;
    final String mime;
    if (format == 'md') {
      content = active.map((n) => n.toMarkdown()).join('\n\n---\n\n');
      mime = 'text/markdown';
    } else if (format == 'txt') {
      content = active.map((n) => n.toPlainText()).join('\n\n====================\n\n');
      mime = 'text/plain';
    } else {
      content = const JsonEncoder.withIndent('  ').convert({
        'app': 'u3m_notes',
        'version': 1,
        'exportedAt': DateTime.now().toUtc().toIso8601String(),
        'notes': active.map((n) => n.toJson()).toList(),
      });
      mime = 'application/json';
    }
    final file = File('${dir.path}/u3m_notes_backup_$ts.$format');
    await file.writeAsString(content, encoding: utf8);
    try {
      final ok = await _channel.invokeMethod<bool>('shareFile', {
        'path': file.path,
        'mimeType': mime,
        'title': 'U3m Notes Backup ($ts)',
      });
      if (ok == true) await markSyncedNow();
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Imports JSON backup, TXT, MD, or HTML string into local notes.
  /// Returns number of imported notes.
  Future<int> importFromContent({
    required String content,
    String source = 'u3m',
    String fileName = '',
  }) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return 0;
    final existing = (await loadAll()).toList();
    final byId = {for (final n in existing) n.id: n};
    var count = 0;

    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      try {
        final decoded = jsonDecode(trimmed);
        final List<dynamic> items = decoded is List
            ? decoded
            : (decoded is Map<String, dynamic> && decoded['notes'] is List)
                ? decoded['notes'] as List<dynamic>
                : <dynamic>[];
        if (items.isNotEmpty) {
          for (final raw in items.whereType<Map<String, dynamic>>()) {
            var n = RichNote.fromJson(raw);
            if (n.id.isEmpty) n = n.copyWith(id: _uuid.v4());
            if (source != 'u3m' && n.source == 'u3m') {
              n = n.copyWith(source: source);
            }
            byId[n.id] = n;
            count++;
          }
          await _persist(byId.values.toList());
          await markSyncedNow();
          return count;
        }
      } catch (_) {
        // Fall through to plain-text smart import
      }
    }

    final fallback = fileName
        .replaceAll(RegExp(r'\.(txt|md|html|htm|sdocx|json)$', caseSensitive: false), '')
        .replaceAll('_', ' ')
        .trim();
    final folder = source == 'samsung'
        ? 'Samsung'
        : (source == 'xiaomi' ? 'Xiaomi' : 'General');
    final note = RichNote.fromImportedText(
      id: _uuid.v4(),
      rawText: trimmed,
      source: source,
      fallbackTitle: fallback,
      folder: folder,
    );
    final dupKeyTitle = note.displayTitle.trim().toLowerCase();
    final dupKeyBody = note.body.trim();
    final alreadyExists = existing.any(
      (n) =>
          !n.isTrashed &&
          n.displayTitle.trim().toLowerCase() == dupKeyTitle &&
          n.body.trim() == dupKeyBody,
    );
    if (alreadyExists) return 0;
    existing.insert(0, note);
    await _persist(existing);
    await markSyncedNow();
    return 1;
  }

  /// Optional two-way Firestore sync when user is signed into Firebase.
  Future<int> syncWithFirebase(String uid) async {
    if (uid.isEmpty || uid == 'local_user') return -1;
    try {
      final col = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('u3m_notes');
      final local = await loadAll();
      final localMap = {for (final n in local) n.id: n};

      final snap = await col.get();
      final merged = Map<String, RichNote>.from(localMap);
      for (final doc in snap.docs) {
        final remote = RichNote.fromJson(doc.data());
        final existing = merged[remote.id];
        if (existing == null ||
            remote.updatedAtUtc.isAfter(existing.updatedAtUtc)) {
          merged[remote.id] = remote;
        }
      }

      for (final note in merged.values) {
        await col.doc(note.id).set(note.toJson(), SetOptions(merge: true));
      }
      await _persist(merged.values.toList());
      await markSyncedNow();
      return merged.length;
    } catch (_) {
      return -1;
    }
  }
}

extension _SafeTake on String {
  String take(int maxLen) => length <= maxLen ? this : substring(0, maxLen);
}

final richNotesRepositoryProvider = Provider<RichNotesRepository>(
  (ref) => RichNotesRepository(),
);
