import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../data/platform/native_voice_channel.dart';
import '../../data/repositories/rich_notes_repository.dart';
import '../../domain/entities/rich_note.dart';
import '../../l10n/tr.dart';
import 'alarm_editor_screen.dart';

class RichNoteEditorScreen extends ConsumerStatefulWidget {
  final RichNote? existing;
  final bool startAsChecklist;
  final bool openSketchOnLaunch;
  final String initialFolder;

  const RichNoteEditorScreen({
    super.key,
    this.existing,
    this.startAsChecklist = false,
    this.openSketchOnLaunch = false,
    this.initialFolder = 'General',
  });

  @override
  ConsumerState<RichNoteEditorScreen> createState() =>
      _RichNoteEditorScreenState();
}

class _RichNoteEditorScreenState extends ConsumerState<RichNoteEditorScreen> {
  static const _uuid = Uuid();

  late String _noteId;
  late TextEditingController _titleCtrl;
  late TextEditingController _bodyCtrl;
  late TextEditingController _checkInputCtrl;
  late TextEditingController _tagInputCtrl;

  late String _folder;
  late List<String> _tags;
  late int _colorIndex;
  late bool _isPinned;
  late bool _isLocked;
  late bool _isArchived;
  late bool _isChecklistMode;
  late List<NoteChecklistItem> _checklist;
  late List<NoteStroke> _strokes;
  late List<String> _imagePaths;
  late String _source;
  late List<String> _linkedAlarmIds;
  late DateTime _createdAtUtc;
  late DateTime _updatedAtUtc;

  List<String> _availableFolders = RichNote.defaultFolders;
  bool _dirty = false;
  bool _saving = false;
  bool _unlockedPreview = false;
  final NativeVoiceChannel _voice = NativeVoiceChannel();
  StreamSubscription<VoiceEvent>? _voiceSub;
  bool _isListening = false;
  bool _wantContinuousDictation = false;
  Timer? _restartDictationTimer;
  int _consecutiveDictationErrors = 0;
  String _lastPartialText = '';
  bool _isSpeaking = false;
  String _liveDictation = '';
  String _dictationBaseText = '';

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final now = DateTime.now().toUtc();
    _noteId = e?.id ?? _uuid.v4();
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _bodyCtrl = TextEditingController(text: e?.body ?? '');
    _checkInputCtrl = TextEditingController();
    _tagInputCtrl = TextEditingController();
    _folder = e?.folder ?? widget.initialFolder;
    _tags = [...(e?.tags ?? const <String>[])];
    _colorIndex = e?.colorIndex ?? 0;
    _isPinned = e?.isPinned ?? false;
    _isLocked = e?.isLocked ?? false;
    _isArchived = e?.isArchived ?? false;
    _isChecklistMode = e?.isChecklistMode ?? widget.startAsChecklist;
    _checklist = [...(e?.checklistItems ?? const <NoteChecklistItem>[])];
    _strokes = [...(e?.sketchStrokes ?? const <NoteStroke>[])];
    _imagePaths = [...(e?.imagePaths ?? const <String>[])];
    _source = e?.source ?? 'u3m';
    _linkedAlarmIds = [...(e?.linkedAlarmIds ?? const <String>[])];
    _createdAtUtc = e?.createdAtUtc ?? now;
    _updatedAtUtc = e?.updatedAtUtc ?? now;

    _titleCtrl.addListener(() => _dirty = true);
    _bodyCtrl.addListener(() => _dirty = true);

    ref.read(richNotesRepositoryProvider).loadFolders().then((f) {
      if (mounted) setState(() => _availableFolders = f);
    });

    if (widget.openSketchOnLaunch) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openSketchPad());
    }
  }

  @override
  void dispose() {
    _wantContinuousDictation = false;
    _restartDictationTimer?.cancel();
    _voiceSub?.cancel();
    if (_isListening) _voice.cancelListening();
    if (_isSpeaking) _voice.stopSpeaking();
    _saveSyncIfDirty();
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    _checkInputCtrl.dispose();
    _tagInputCtrl.dispose();
    super.dispose();
  }

  void _scheduleDictationRestart(String langCode, {int delayMs = 480}) {
    _restartDictationTimer?.cancel();
    if (!_wantContinuousDictation || !mounted) return;
    _restartDictationTimer = Timer(Duration(milliseconds: delayMs), () async {
      if (!_wantContinuousDictation || !mounted) return;
      _dictationBaseText = _bodyCtrl.text;
      _lastPartialText = '';
      try {
        await _voice.startListening(language: langCode, engine: 'online');
      } catch (_) {
        _consecutiveDictationErrors++;
        if (_consecutiveDictationErrors <= 5 && _wantContinuousDictation) {
          _scheduleDictationRestart(langCode, delayMs: 900);
        } else if (mounted && _wantContinuousDictation) {
          _stopDictationWithVoiceAlert(
            isAr: context.isAr,
            arMsg: 'عذراً، لا يمكن متابعة الإملاء الصوتي ولا استيعاب المزيد حالياً',
            enMsg: 'Sorry, voice dictation cannot continue right now.',
          );
        }
      }
    });
  }

  void _stopDictationWithVoiceAlert({
    required bool isAr,
    required String arMsg,
    required String enMsg,
  }) {
    _wantContinuousDictation = false;
    _restartDictationTimer?.cancel();
    if (mounted) {
      setState(() {
        _isListening = false;
        _liveDictation = '';
      });
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(isAr ? arMsg : enMsg),
          backgroundColor: const Color(0xFFDC2626),
          duration: const Duration(seconds: 4),
        ),
      );
    }
    _voice.speak(isAr ? arMsg : enMsg, language: isAr ? 'ar-EG' : 'en-US');
  }

  Future<void> _toggleDictation() async {
    if (_isListening || _wantContinuousDictation) {
      _wantContinuousDictation = false;
      _restartDictationTimer?.cancel();
      await _voice.stopListening();
      if (mounted) {
        setState(() {
          _isListening = false;
          _liveDictation = '';
          _lastPartialText = '';
        });
      }
      return;
    }

    if (_isSpeaking) {
      await _voice.stopSpeaking();
      if (mounted) setState(() => _isSpeaking = false);
    }

    final hasPerm = await _voice.hasRecordPermission();
    if (!hasPerm) {
      await _voice.requestRecordPermission();
      return;
    }

    final isAr = context.isAr;
    final langCode = isAr ? 'ar-EG' : 'en-US';
    _wantContinuousDictation = true;
    _consecutiveDictationErrors = 0;
    _lastPartialText = '';
    _dictationBaseText = _bodyCtrl.text;
    _voiceSub?.cancel();
    _voiceSub = _voice.events.listen((ev) {
      if (!mounted) return;
      if (ev.type == 'partial' && (ev.text ?? '').trim().isNotEmpty) {
        _consecutiveDictationErrors = 0;
        final txt = ev.text!.trim();
        _lastPartialText = txt;
        setState(() => _liveDictation = txt);
        if (!_isChecklistMode) {
          final sep = _dictationBaseText.trim().isEmpty ? '' : ' ';
          _bodyCtrl.text = '$_dictationBaseText$sep$txt';
          _bodyCtrl.selection =
              TextSelection.collapsed(offset: _bodyCtrl.text.length);
          _dirty = true;
        }
      } else if (ev.type == 'result' && (ev.text ?? '').trim().isNotEmpty) {
        _consecutiveDictationErrors = 0;
        final txt = ev.text!.trim();
        _lastPartialText = '';
        setState(() {
          if (_isChecklistMode) {
            _checklist.add(NoteChecklistItem(id: _uuid.v4(), text: txt));
          } else {
            final sep = _dictationBaseText.trim().isEmpty ? '' : ' ';
            _bodyCtrl.text = '$_dictationBaseText$sep$txt';
            _dictationBaseText = _bodyCtrl.text;
            _bodyCtrl.selection =
                TextSelection.collapsed(offset: _bodyCtrl.text.length);
          }
          _dirty = true;
          _liveDictation = '';
        });
        if (_wantContinuousDictation) {
          _scheduleDictationRestart(langCode, delayMs: 480);
        } else {
          setState(() => _isListening = false);
        }
      } else if (ev.type == 'end') {
        // Do NOT restart immediately on onEndOfSpeech — onResults arrives right after!
        if (_wantContinuousDictation) {
          _scheduleDictationRestart(langCode, delayMs: 2800);
        }
      } else if (ev.type == 'error') {
        if (_lastPartialText.isNotEmpty) {
          final savedPartial = _lastPartialText;
          _lastPartialText = '';
          if (_isChecklistMode) {
            setState(() {
              _checklist.add(
                NoteChecklistItem(id: _uuid.v4(), text: savedPartial),
              );
              _dirty = true;
            });
          } else {
            _dictationBaseText = _bodyCtrl.text;
          }
        }

        final code = ev.code ?? 0;
        final isRetryable = ev.isRecoverableSilenceError ||
            code == VoiceEvent.errorRecognizerBusy ||
            code == 5 /* ERROR_CLIENT */;
        if (_wantContinuousDictation && isRetryable) {
          if (code == VoiceEvent.errorRecognizerBusy || code == 5) {
            _consecutiveDictationErrors++;
          }
          if (_consecutiveDictationErrors <= 6) {
            final waitMs =
                (code == VoiceEvent.errorRecognizerBusy || code == 5)
                    ? 850
                    : 520;
            _scheduleDictationRestart(langCode, delayMs: waitMs);
            return;
          }
        }

        if (_wantContinuousDictation) {
          if (ev.isNetworkError) {
            _stopDictationWithVoiceAlert(
              isAr: isAr,
              arMsg: 'انقطع الاتصال بالإنترنت، توقف الإملاء الصوتي ولا يمكن استيعاب المزيد الآن',
              enMsg: 'Internet connection lost. Voice dictation stopped.',
            );
          } else {
            _stopDictationWithVoiceAlert(
              isAr: isAr,
              arMsg: 'عذراً، لا يمكن متابعة الإملاء الصوتي أو استيعاب المزيد حالياً',
              enMsg: 'Sorry, voice dictation cannot handle more right now.',
            );
          }
        } else {
          setState(() {
            _isListening = false;
            _liveDictation = '';
          });
        }
      }
    });

    setState(() {
      _isListening = true;
      _liveDictation = '';
    });
    await _voice.startListening(
      language: langCode,
      engine: 'online',
    );
  }

  Future<void> _toggleReadAloud() async {
    if (_isSpeaking) {
      await _voice.stopSpeaking();
      if (mounted) setState(() => _isSpeaking = false);
      return;
    }
    final parts = <String>[
      if (_titleCtrl.text.trim().isNotEmpty) _titleCtrl.text.trim(),
      if (_bodyCtrl.text.trim().isNotEmpty) _bodyCtrl.text.trim(),
      ..._checklist.map((e) => e.text),
    ];
    final toRead = parts.join('. ').trim();
    if (toRead.isEmpty) return;

    setState(() => _isSpeaking = true);
    await _voice.speakAndWait(
      toRead,
      language: context.isAr ? 'ar-EG' : 'en-US',
    );
    if (mounted) setState(() => _isSpeaking = false);
  }

  bool get _hasContent =>
      _titleCtrl.text.trim().isNotEmpty ||
      _bodyCtrl.text.trim().isNotEmpty ||
      _checklist.isNotEmpty ||
      _strokes.isNotEmpty ||
      _imagePaths.isNotEmpty;

  RichNote _buildNote() => RichNote(
        id: _noteId,
        title: _titleCtrl.text.trim(),
        body: _bodyCtrl.text,
        folder: _folder,
        tags: _tags,
        colorIndex: _colorIndex,
        isPinned: _isPinned,
        isLocked: _isLocked,
        isArchived: _isArchived,
        isChecklistMode: _isChecklistMode,
        checklistItems: _checklist,
        sketchStrokes: _strokes,
        imagePaths: _imagePaths,
        source: _source,
        linkedAlarmIds: _linkedAlarmIds,
        createdAtUtc: _createdAtUtc,
        updatedAtUtc: DateTime.now().toUtc(),
      );

  Future<RichNote?> _persist({bool silent = true}) async {
    if (!_hasContent && widget.existing == null) return null;
    if (_saving) return _buildNote();
    _saving = true;
    final note = _buildNote();
    await ref.read(richNotesRepositoryProvider).save(note);
    _dirty = false;
    _updatedAtUtc = note.updatedAtUtc;
    _saving = false;
    if (!silent && mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(context.tr('Note saved', 'تم حفظ الملاحظة')),
          duration: const Duration(seconds: 1),
        ),
      );
    }
    return note;
  }

  void _saveSyncIfDirty() {
    if (_dirty && (_hasContent || widget.existing != null)) {
      ref.read(richNotesRepositoryProvider).save(_buildNote());
    }
  }

  Future<void> _addImage(ImageSource src) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: src, imageQuality: 82);
      if (picked != null && mounted) {
        setState(() {
          _imagePaths.add(picked.path);
          _dirty = true;
        });
      }
    } catch (_) {}
  }

  Future<void> _openSketchPad() async {
    final result = await showModalBottomSheet<List<NoteStroke>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SketchPadSheet(initialStrokes: _strokes),
    );
    if (result != null && mounted) {
      setState(() {
        _strokes = result;
        _dirty = true;
      });
    }
  }

  Future<void> _showExportSheet() async {
    final note = await _persist(silent: true) ?? _buildNote();
    if (!mounted) return;
    final repo = ref.read(richNotesRepositoryProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _GlassSheet(
        isDark: isDark,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('Export & Sync Note', 'تصدير ومشاركة الملاحظة'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _ExportChip(
                  icon: Icons.send_to_mobile_rounded,
                  label: 'Samsung Notes',
                  color: const Color(0xFF2563EB),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await repo.shareTextToApp(
                      title: note.displayTitle,
                      text: note.toPlainText(),
                      targetPackage: RichNotesRepository.samsungNotesPkg,
                    );
                  },
                ),
                _ExportChip(
                  icon: Icons.send_rounded,
                  label: 'Xiaomi Notes',
                  color: const Color(0xFFF97316),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await repo.shareTextToApp(
                      title: note.displayTitle,
                      text: note.toPlainText(),
                      targetPackage: RichNotesRepository.xiaomiNotesPkg,
                    );
                  },
                ),
                _ExportChip(
                  icon: Icons.description_outlined,
                  label: 'TXT',
                  color: const Color(0xFF0EA5E9),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await repo.exportAndShareNote(note, format: 'txt');
                  },
                ),
                _ExportChip(
                  icon: Icons.code_rounded,
                  label: 'Markdown',
                  color: const Color(0xFF8B5CF6),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await repo.exportAndShareNote(note, format: 'md');
                  },
                ),
                _ExportChip(
                  icon: Icons.html_rounded,
                  label: 'HTML',
                  color: const Color(0xFF10B981),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await repo.exportAndShareNote(note, format: 'html');
                  },
                ),
                _ExportChip(
                  icon: Icons.data_object_rounded,
                  label: 'JSON',
                  color: const Color(0xFFF59E0B),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await repo.exportAndShareNote(note, format: 'json');
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _createAlarmFromNote() async {
    final note = await _persist(silent: true) ?? _buildNote();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AlarmEditorScreen(
          initialLinkedNoteId: note.id,
          initialLinkedNoteTitle: note.displayTitle,
          initialNotesText: note.body.trim().isNotEmpty
              ? note.body.trim()
              : note.checklistItems.map((e) => e.text).join('\n'),
        ),
      ),
    );
  }

  void _addTag() {
    final t = _tagInputCtrl.text.trim().replaceAll('#', '');
    if (t.isNotEmpty && !_tags.contains(t)) {
      setState(() {
        _tags.add(t);
        _tagInputCtrl.clear();
        _dirty = true;
      });
    }
  }

  void _addChecklistItem() {
    final t = _checkInputCtrl.text.trim();
    if (t.isNotEmpty) {
      setState(() {
        _checklist.add(NoteChecklistItem(id: _uuid.v4(), text: t));
        _checkInputCtrl.clear();
        _dirty = true;
      });
    }
  }

  int get _wordCount {
    final full = '${_titleCtrl.text} ${_bodyCtrl.text}'.trim();
    if (full.isEmpty) return 0;
    return full.split(RegExp(r'\s+')).length;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = RichNote.glassAccentColors[_colorIndex.clamp(0, 7)];
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textMuted = isDark ? Colors.white60 : const Color(0xFF475569);

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _saveSyncIfDirty();
      },
      child: Scaffold(
        extendBodyBehindAppBar: true,
        backgroundColor:
            isDark ? const Color(0xFF070B14) : const Color(0xFFEEF4FF),
        body: Stack(
          children: [
            // Ambient glass background orbs
            Positioned(
              top: -90,
              left: -60,
              child: _Orb(
                size: 280,
                color: accent.withOpacity(isDark ? 0.34 : 0.25),
              ),
            ),
            Positioned(
              bottom: 60,
              right: -70,
              child: _Orb(
                size: 260,
                color: const Color(0xFF6366F1).withOpacity(isDark ? 0.26 : 0.16),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  // Frosted Glass Top Toolbar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: (isDark ? Colors.white : Colors.white)
                                .withOpacity(isDark ? 0.08 : 0.62),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white
                                  .withOpacity(isDark ? 0.20 : 0.85),
                            ),
                          ),
                          child: Row(
                            children: [
                              IconButton(
                                icon: Icon(
                                  Icons.arrow_back_ios_new_rounded,
                                  size: 20,
                                  color: textPrimary,
                                ),
                                onPressed: () async {
                                  final saved = await _persist(silent: true);
                                  if (mounted) Navigator.pop(context, saved);
                                },
                              ),
                              const Spacer(),
                              IconButton(
                                tooltip: context.tr(
                                  'Read aloud',
                                  'قراءة الملاحظة بصوت عالٍ',
                                ),
                                icon: Icon(
                                  _isSpeaking
                                      ? Icons.stop_circle_rounded
                                      : Icons.volume_up_rounded,
                                  color: _isSpeaking
                                      ? const Color(0xFFEF4444)
                                      : accent,
                                ),
                                onPressed: _toggleReadAloud,
                              ),
                              IconButton(
                                tooltip: context.tr('Pin', 'تثبيت'),
                                icon: Icon(
                                  _isPinned
                                      ? Icons.push_pin_rounded
                                      : Icons.push_pin_outlined,
                                  color: _isPinned ? accent : textMuted,
                                ),
                                onPressed: () => setState(() {
                                  _isPinned = !_isPinned;
                                  _dirty = true;
                                }),
                              ),
                              IconButton(
                                tooltip: context.tr('Lock preview', 'قفل المعاينة'),
                                icon: Icon(
                                  _isLocked
                                      ? Icons.lock_rounded
                                      : Icons.lock_open_rounded,
                                  color: _isLocked
                                      ? const Color(0xFFF59E0B)
                                      : textMuted,
                                ),
                                onPressed: () => setState(() {
                                  _isLocked = !_isLocked;
                                  _dirty = true;
                                }),
                              ),
                              IconButton(
                                tooltip: context.tr(
                                  'Create Alarm from Note',
                                  'إنشاء منبّه من الملاحظة',
                                ),
                                icon: const Icon(
                                  Icons.alarm_add_rounded,
                                  color: Color(0xFF10B981),
                                ),
                                onPressed: _createAlarmFromNote,
                              ),
                              IconButton(
                                tooltip: context.tr(
                                  'Export / Share',
                                  'تصدير ومشاركة',
                                ),
                                icon: Icon(Icons.ios_share_rounded,
                                    color: textPrimary),
                                onPressed: _showExportSheet,
                              ),
                              IconButton(
                                tooltip: context.tr('Delete', 'حذف'),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: Color(0xFFEF4444),
                                ),
                                onPressed: () async {
                                  await ref
                                      .read(richNotesRepositoryProvider)
                                      .moveToTrash(_noteId);
                                  _dirty = false;
                                  if (mounted) Navigator.pop(context);
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Scrollable editor body
                  Expanded(
                    child: (_isLocked && !_unlockedPreview)
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.lock_rounded,
                                      size: 56, color: accent),
                                  const SizedBox(height: 12),
                                  Text(
                                    context.tr(
                                      'This note is locked',
                                      'هذه الملاحظة مقفلة',
                                    ),
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  FilledButton.icon(
                                    onPressed: () => setState(
                                      () => _unlockedPreview = true,
                                    ),
                                    icon: const Icon(Icons.lock_open_rounded),
                                    label: Text(
                                      context.tr('Reveal Note', 'إظهار المحتوى'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
                            children: [
                              // Meta row: Folder + Source + Color dots
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    PopupMenuButton<String>(
                                      onSelected: (f) => setState(() {
                                        _folder = f;
                                        _dirty = true;
                                      }),
                                      itemBuilder: (_) => _availableFolders
                                          .map((f) => PopupMenuItem(
                                                value: f,
                                                child: Text(f),
                                              ))
                                          .toList(),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: accent.withOpacity(0.18),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                            color: accent.withOpacity(0.45),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.folder_outlined,
                                                size: 15, color: accent),
                                            const SizedBox(width: 6),
                                            Text(
                                              _folder,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: textPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    ...List.generate(
                                      RichNote.glassAccentColors.length,
                                      (i) {
                                        final c = RichNote.glassAccentColors[i];
                                        final sel = _colorIndex == i;
                                        return GestureDetector(
                                          onTap: () => setState(() {
                                            _colorIndex = i;
                                            _dirty = true;
                                          }),
                                          child: Container(
                                            margin: const EdgeInsets.only(
                                                right: 6),
                                            width: sel ? 24 : 20,
                                            height: sel ? 24 : 20,
                                            decoration: BoxDecoration(
                                              color: c,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: sel
                                                    ? Colors.white
                                                    : Colors.transparent,
                                                width: 2.5,
                                              ),
                                              boxShadow: sel
                                                  ? [
                                                      BoxShadow(
                                                        color:
                                                            c.withOpacity(0.55),
                                                        blurRadius: 8,
                                                      ),
                                                    ]
                                                  : null,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              // Main Frosted Glass Paper Card
                              ClipRRect(
                                borderRadius: BorderRadius.circular(24),
                                child: BackdropFilter(
                                  filter:
                                      ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                                  child: Container(
                                    padding: const EdgeInsets.all(18),
                                    decoration: BoxDecoration(
                                      color: (isDark
                                              ? const Color(0xFF0F172A)
                                              : Colors.white)
                                          .withOpacity(isDark ? 0.58 : 0.72),
                                      borderRadius: BorderRadius.circular(24),
                                      border: Border.all(
                                        color: Colors.white
                                            .withOpacity(isDark ? 0.16 : 0.90),
                                        width: 1.4,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          context.tr(
                                            'Title (optional)',
                                            'العنوان (اختياري)',
                                          ),
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: accent,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        TextField(
                                          controller: _titleCtrl,
                                          style: TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w900,
                                            color: textPrimary,
                                          ),
                                          decoration: InputDecoration(
                                            hintText: context.tr(
                                              'Note title only (optional)...',
                                              'عنوان الملاحظة فقط (اختياري)...',
                                            ),
                                            hintStyle:
                                                TextStyle(color: textMuted),
                                            border: InputBorder.none,
                                            isDense: true,
                                          ),
                                        ),
                                        Text(
                                          '${DateFormat('yyyy-MM-dd • HH:mm').format(_updatedAtUtc.toLocal())}  •  $_wordCount ${context.tr('words', 'كلمة')}',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: textMuted,
                                          ),
                                        ),
                                        Divider(
                                          color: accent.withOpacity(0.28),
                                          height: 22,
                                        ),
                                        Text(
                                          context.tr(
                                            'Note Body / Content',
                                            'محتوى / موضوع الملاحظة',
                                          ),
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: textMuted,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        TextField(
                                          controller: _bodyCtrl,
                                          maxLines: null,
                                          minLines: _checklist.isEmpty ? 9 : 3,
                                          style: TextStyle(
                                            fontSize: 15.5,
                                            height: 1.55,
                                            color: textPrimary,
                                          ),
                                          decoration: InputDecoration(
                                            hintText: context.tr(
                                              'Start writing your note...',
                                              'ابدأ بكتابة ملاحظتك هنا...',
                                            ),
                                            hintStyle:
                                                TextStyle(color: textMuted),
                                            border: InputBorder.none,
                                          ),
                                        ),
                                        if (_isChecklistMode ||
                                            _checklist.isNotEmpty) ...[
                                          const SizedBox(height: 12),
                                          ..._checklist.asMap().entries.map(
                                            (entry) {
                                              final i = entry.key;
                                              final item = entry.value;
                                              return Row(
                                                children: [
                                                  Checkbox(
                                                    value: item.done,
                                                    activeColor: accent,
                                                    onChanged: (v) =>
                                                        setState(() {
                                                      _checklist[i] = item
                                                          .copyWith(
                                                              done: v ?? false);
                                                      _dirty = true;
                                                    }),
                                                  ),
                                                  Expanded(
                                                    child: Text(
                                                      item.text,
                                                      style: TextStyle(
                                                        fontSize: 14.5,
                                                        decoration: item.done
                                                            ? TextDecoration
                                                                .lineThrough
                                                            : null,
                                                        color: item.done
                                                            ? textMuted
                                                            : textPrimary,
                                                      ),
                                                    ),
                                                  ),
                                                  IconButton(
                                                    icon: Icon(
                                                      Icons.close_rounded,
                                                      size: 18,
                                                      color: textMuted,
                                                    ),
                                                    onPressed: () =>
                                                        setState(() {
                                                      _checklist.removeAt(i);
                                                      _dirty = true;
                                                    }),
                                                  ),
                                                ],
                                              );
                                            },
                                          ),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: TextField(
                                                  controller: _checkInputCtrl,
                                                  style: TextStyle(
                                                    fontSize: 14,
                                                    color: textPrimary,
                                                  ),
                                                  decoration: InputDecoration(
                                                    hintText: context.tr(
                                                      'Add checklist item...',
                                                      'أضف بنداً للقائمة...',
                                                    ),
                                                    hintStyle: TextStyle(
                                                      color: textMuted,
                                                    ),
                                                    isDense: true,
                                                  ),
                                                  onSubmitted: (_) =>
                                                      _addChecklistItem(),
                                                ),
                                              ),
                                              IconButton(
                                                icon: Icon(
                                                  Icons.add_circle_rounded,
                                                  color: accent,
                                                ),
                                                onPressed: _addChecklistItem,
                                              ),
                                            ],
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),

                              // Sketch preview card
                              if (_strokes.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                GestureDetector(
                                  onTap: _openSketchPad,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(20),
                                    child: Container(
                                      height: 170,
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? const Color(0xFF0F172A)
                                                .withOpacity(0.75)
                                            : Colors.white.withOpacity(0.85),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: accent.withOpacity(0.45),
                                        ),
                                      ),
                                      child: Stack(
                                        children: [
                                          Positioned.fill(
                                            child: CustomPaint(
                                              painter: _NoteSketchPainter(
                                                _strokes,
                                              ),
                                            ),
                                          ),
                                          Positioned(
                                            top: 8,
                                            right: 10,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Colors.black45,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                context.tr(
                                                  'Tap to edit sketch',
                                                  'اضغط لتعديل الرسم',
                                                ),
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],

                              // Attached Images grid
                              if (_imagePaths.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                SizedBox(
                                  height: 110,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: _imagePaths.length,
                                    separatorBuilder: (_, __) =>
                                        const SizedBox(width: 8),
                                    itemBuilder: (_, i) {
                                      final path = _imagePaths[i];
                                      return Stack(
                                        children: [
                                          ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(16),
                                            child: Image.file(
                                              File(path),
                                              width: 110,
                                              height: 110,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  Container(
                                                width: 110,
                                                height: 110,
                                                color: Colors.black26,
                                                child: const Icon(
                                                  Icons.broken_image_outlined,
                                                ),
                                              ),
                                            ),
                                          ),
                                          Positioned(
                                            top: 4,
                                            right: 4,
                                            child: GestureDetector(
                                              onTap: () => setState(() {
                                                _imagePaths.removeAt(i);
                                                _dirty = true;
                                              }),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.all(4),
                                                decoration: const BoxDecoration(
                                                  color: Colors.black54,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: const Icon(
                                                  Icons.close_rounded,
                                                  size: 14,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ),
                              ],

                              // Tags section
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  ..._tags.map(
                                    (t) => Chip(
                                      label: Text('#$t',
                                          style: const TextStyle(fontSize: 12)),
                                      onDeleted: () => setState(() {
                                        _tags.remove(t);
                                        _dirty = true;
                                      }),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 130,
                                    child: TextField(
                                      controller: _tagInputCtrl,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: textPrimary,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: context.tr(
                                          '+ Add tag',
                                          '+ إضافة وسم',
                                        ),
                                        hintStyle: TextStyle(
                                          color: textMuted,
                                          fontSize: 12,
                                        ),
                                        isDense: true,
                                        border: InputBorder.none,
                                      ),
                                      onSubmitted: (_) => _addTag(),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),

            // Floating Glass Bottom Toolbar (Samsung Notes style, raised above Android nav bar)
            Positioned(
              left: 16,
              right: 16,
              bottom: MediaQuery.of(context).viewPadding.bottom + 22,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: (isDark ? const Color(0xFF0F172A) : Colors.white)
                          .withOpacity(isDark ? 0.78 : 0.86),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: Colors.white.withOpacity(isDark ? 0.24 : 0.94),
                        width: 1.4,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(isDark ? 0.48 : 0.14),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _DockBtn(
                          icon: _isListening
                              ? Icons.stop_circle_rounded
                              : Icons.mic_rounded,
                          label: _isListening
                              ? context.tr('Stop', 'إيقاف')
                              : context.tr('Voice', 'إملاء'),
                          active: true,
                          color: _isListening
                              ? const Color(0xFFEF4444)
                              : const Color(0xFFDC2626),
                          onTap: _toggleDictation,
                        ),
                        _DockBtn(
                          icon: Icons.checklist_rounded,
                          label: context.tr('List', 'قائمة'),
                          active: _isChecklistMode,
                          color: accent,
                          onTap: () => setState(() {
                            _isChecklistMode = !_isChecklistMode;
                            _dirty = true;
                          }),
                        ),
                        _DockBtn(
                          icon: Icons.draw_rounded,
                          label: context.tr('Draw', 'رسم'),
                          active: _strokes.isNotEmpty,
                          color: accent,
                          onTap: _openSketchPad,
                        ),
                        _DockBtn(
                          icon: Icons.image_outlined,
                          label: context.tr('Photo', 'صورة'),
                          color: accent,
                          onTap: () => _addImage(ImageSource.gallery),
                        ),
                        _DockBtn(
                          icon: Icons.camera_alt_outlined,
                          label: context.tr('Camera', 'كاميرا'),
                          color: accent,
                          onTap: () => _addImage(ImageSource.camera),
                        ),
                        _DockBtn(
                          icon: Icons.check_circle_rounded,
                          label: context.tr('Save', 'حفظ'),
                          active: true,
                          color: const Color(0xFF10B981),
                          onTap: () => _persist(silent: false),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_isListening)
              Positioned(
                left: 24,
                right: 24,
                bottom: MediaQuery.of(context).viewPadding.bottom + 98,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDC2626).withOpacity(0.92),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFDC2626).withOpacity(0.45),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.mic_rounded,
                          color: Colors.white, size: 19),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _liveDictation.isNotEmpty
                              ? _liveDictation
                              : context.tr(
                                  'Listening... speak now',
                                  'جاري الاستماع... تكلّم الآن',
                                ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DockBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final Color color;
  final VoidCallback onTap;

  const _DockBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = active ? color : (isDark ? Colors.white70 : Colors.black87);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: fg),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SketchPadSheet extends StatefulWidget {
  final List<NoteStroke> initialStrokes;
  const _SketchPadSheet({required this.initialStrokes});

  @override
  State<_SketchPadSheet> createState() => _SketchPadSheetState();
}

class _SketchPadSheetState extends State<_SketchPadSheet> {
  late List<NoteStroke> _strokes;
  NoteStroke? _current;
  int _penColor = 0xFF38BDF8;
  double _penWidth = 3.5;

  static const _penColors = [
    0xFF38BDF8,
    0xFFFFFFFF,
    0xFF0F172A,
    0xFF10B981,
    0xFFF59E0B,
    0xFFEC4899,
    0xFF8B5CF6,
    0xFFEF4444,
  ];

  @override
  void initState() {
    super.initState();
    _strokes = widget.initialStrokes.toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0B1220) : const Color(0xFFF8FAFC),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
            child: Row(
              children: [
                Text(
                  context.tr('Handwriting & Sketch', 'الرسم والكتابة اليدوية'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.undo_rounded),
                  onPressed: _strokes.isEmpty
                      ? null
                      : () => setState(() => _strokes.removeLast()),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_sweep_rounded),
                  onPressed: _strokes.isEmpty
                      ? null
                      : () => setState(() => _strokes.clear()),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, _strokes),
                  child: Text(context.tr('Done', 'تم')),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                ..._penColors.map((c) {
                  final sel = _penColor == c;
                  return GestureDetector(
                    onTap: () => setState(() => _penColor = c),
                    child: Container(
                      margin: const EdgeInsets.only(right: 8),
                      width: sel ? 30 : 24,
                      height: sel ? 30 : 24,
                      decoration: BoxDecoration(
                        color: Color(c),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: sel ? Colors.blueAccent : Colors.grey.shade400,
                          width: sel ? 3 : 1,
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(width: 8),
                SizedBox(
                  width: 110,
                  child: Slider(
                    min: 1.5,
                    max: 14.0,
                    value: _penWidth,
                    onChanged: (v) => setState(() => _penWidth = v),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F172A) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.blueGrey.withOpacity(0.3)),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: GestureDetector(
                  onPanStart: (d) {
                    setState(() {
                      _current = NoteStroke(
                        colorValue: _penColor,
                        strokeWidth: _penWidth,
                        points: [
                          NoteStrokePoint(d.localPosition.dx, d.localPosition.dy),
                        ],
                      );
                    });
                  },
                  onPanUpdate: (d) {
                    if (_current == null) return;
                    setState(() {
                      _current = NoteStroke(
                        colorValue: _current!.colorValue,
                        strokeWidth: _current!.strokeWidth,
                        points: [
                          ..._current!.points,
                          NoteStrokePoint(d.localPosition.dx, d.localPosition.dy),
                        ],
                      );
                    });
                  },
                  onPanEnd: (_) {
                    if (_current != null) {
                      setState(() {
                        _strokes.add(_current!);
                        _current = null;
                      });
                    }
                  },
                  child: CustomPaint(
                    painter: _NoteSketchPainter([
                      ..._strokes,
                      if (_current != null) _current!,
                    ]),
                    size: Size.infinite,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoteSketchPainter extends CustomPainter {
  final List<NoteStroke> strokes;
  _NoteSketchPainter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      if (s.points.isEmpty) continue;
      final paint = Paint()
        ..color = Color(s.colorValue)
        ..strokeWidth = s.strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      if (s.points.length == 1) {
        canvas.drawCircle(
          Offset(s.points.first.x, s.points.first.y),
          s.strokeWidth / 2,
          paint..style = PaintingStyle.fill,
        );
        continue;
      }
      final path = Path()..moveTo(s.points.first.x, s.points.first.y);
      for (var i = 1; i < s.points.length; i++) {
        path.lineTo(s.points[i].x, s.points[i].y);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _NoteSketchPainter oldDelegate) => true;
}

class _Orb extends StatelessWidget {
  final double size;
  final Color color;
  const _Orb({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, color.withOpacity(0.0)],
        ),
      ),
    );
  }
}

class _GlassSheet extends StatelessWidget {
  final bool isDark;
  final Widget child;
  const _GlassSheet({required this.isDark, required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
          decoration: BoxDecoration(
            color: (isDark ? const Color(0xFF0F172A) : Colors.white)
                .withOpacity(isDark ? 0.84 : 0.90),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(
              color: Colors.white.withOpacity(isDark ? 0.22 : 0.90),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _ExportChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ExportChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, size: 17, color: Colors.white),
      label: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
      backgroundColor: color,
      side: BorderSide.none,
      onPressed: onTap,
    );
  }
}
