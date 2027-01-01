import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/platform/native_voice_channel.dart';
import '../../data/repositories/rich_notes_repository.dart';
import '../../domain/entities/rich_note.dart';
import '../../l10n/tr.dart';
import '../providers/app_providers.dart';
import 'alarm_editor_screen.dart';
import 'rich_note_editor_screen.dart';
import 'rich_notes_settings_screen.dart';

class RichNotesScreen extends ConsumerStatefulWidget {
  final bool pickMode;
  final String? initialImportedText;
  final String initialImportSource;

  const RichNotesScreen({
    super.key,
    this.pickMode = false,
    this.initialImportedText,
    this.initialImportSource = 'u3m',
  });

  @override
  ConsumerState<RichNotesScreen> createState() => _RichNotesScreenState();
}

class _RichNotesScreenState extends ConsumerState<RichNotesScreen> {
  List<RichNote> _notes = const [];
  List<String> _folders = RichNote.defaultFolders;
  String _selectedFilter = 'all';
  String _searchQuery = '';
  String _sortMode = 'updated_desc'; // 'updated_desc' | 'updated_asc' | 'title'
  bool _gridView = true;
  bool _fabExpanded = false;
  bool _loading = true;
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};
  RichNotesPrefs _notesPrefs = const RichNotesPrefs();
  DateTime? _lastSync;
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initLoad();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _initLoad() async {
    final prefs = await RichNotesPrefs.load();
    final repo = ref.read(richNotesRepositoryProvider);
    if (widget.initialImportedText != null &&
        widget.initialImportedText!.trim().isNotEmpty) {
      await repo.importFromContent(
        content: widget.initialImportedText!,
        source: widget.initialImportSource,
      );
    }
    if (mounted) {
      setState(() {
        _notesPrefs = prefs;
        _gridView = prefs.defaultGridView;
        _sortMode = prefs.defaultSort;
      });
    }
    await _reload();
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const RichNotesSettingsScreen()),
    );
    final prefs = await RichNotesPrefs.load();
    if (!mounted) return;
    setState(() {
      _notesPrefs = prefs;
      _gridView = prefs.defaultGridView;
      _sortMode = prefs.defaultSort;
    });
  }

  Future<void> _reload() async {
    final repo = ref.read(richNotesRepositoryProvider);
    final notes = await repo.loadAll();
    final folders = await repo.loadFolders();
    final lastSync = await repo.getLastSyncTime();
    if (!mounted) return;
    setState(() {
      _notes = notes;
      _folders = folders;
      _lastSync = lastSync;
      _loading = false;
    });
  }

  List<RichNote> get _filteredNotes {
    final q = _searchQuery.trim().toLowerCase();
    final list = _notes.where((n) {
      if (_selectedFilter == 'trash') return n.isTrashed;
      if (n.isTrashed) return false;
      if (_selectedFilter == 'archive') return n.isArchived;
      if (n.isArchived) return false;

      if (_selectedFilter == 'pinned' && !n.isPinned) return false;
      if (_selectedFilter == 'linked' && n.linkedAlarmIds.isEmpty) return false;
      if (_selectedFilter == 'samsung' && n.source != 'samsung') return false;
      if (_selectedFilter == 'xiaomi' && n.source != 'xiaomi') return false;
      if (_selectedFilter == 'checklist' &&
          !n.isChecklistMode &&
          n.checklistItems.isEmpty) {
        return false;
      }
      if (_selectedFilter == 'sketch' && !n.hasSketch) return false;
      if (_selectedFilter.startsWith('folder:')) {
        final f = _selectedFilter.substring(7);
        if (n.folder != f) return false;
      }

      if (q.isNotEmpty) {
        final hay =
            '${n.title} ${n.body} ${n.folder} ${n.tags.join(' ')} ${n.checklistItems.map((e) => e.text).join(' ')}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    list.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      switch (_sortMode) {
        case 'updated_asc':
          return a.updatedAtUtc.compareTo(b.updatedAtUtc);
        case 'title':
          return a.displayTitle.toLowerCase().compareTo(
                b.displayTitle.toLowerCase(),
              );
        default:
          return b.updatedAtUtc.compareTo(a.updatedAtUtc);
      }
    });
    return list;
  }

  Future<void> _openQuickVoiceNote() async {
    setState(() => _fabExpanded = false);
    final folder = _selectedFilter.startsWith('folder:')
        ? _selectedFilter.substring(7)
        : 'General';
    final result = await showModalBottomSheet<({String text, bool edit})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _QuickVoiceNoteSheet(),
    );
    if (result == null || result.text.trim().isEmpty || !mounted) return;
    final repo = ref.read(richNotesRepositoryProvider);
    final now = DateTime.now().toUtc();
    final newNote = RichNote(
      id: 'voice_${now.millisecondsSinceEpoch}',
      title: '',
      body: result.text.trim(),
      folder: folder,
      source: 'u3m',
      createdAtUtc: now,
      updatedAtUtc: now,
    );
    await repo.save(newNote);
    if (result.edit && mounted) {
      await _openEditor(note: newNote);
      return;
    }
    await _reload();
    if (mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            context.tr('Voice note saved!', 'تم حفظ الملاحظة الصوتية!'),
          ),
          backgroundColor: const Color(0xFF059669),
        ),
      );
      NativeVoiceChannel().speak(
        context.isAr ? 'تم حفظ الملاحظة' : 'Note saved',
        language: context.isAr ? 'ar-EG' : 'en-US',
      );
    }
  }

  Future<void> _openEditor({
    RichNote? note,
    bool checklist = false,
    bool sketch = false,
  }) async {
    setState(() => _fabExpanded = false);
    final folder = _selectedFilter.startsWith('folder:')
        ? _selectedFilter.substring(7)
        : 'General';
    final saved = await Navigator.of(context).push<RichNote?>(
      MaterialPageRoute(
        builder: (_) => RichNoteEditorScreen(
          existing: note,
          startAsChecklist: checklist,
          openSketchOnLaunch: sketch,
          initialFolder: folder,
        ),
      ),
    );
    await _reload();
    if (widget.pickMode && saved != null && mounted) {
      Navigator.pop(context, saved);
    }
  }

  static bool _isZipBinary(List<int> bytes) =>
      bytes.length >= 4 &&
      bytes[0] == 0x50 &&
      bytes[1] == 0x4B &&
      bytes[2] == 0x03 &&
      bytes[3] == 0x04;

  Future<void> _importFile({String source = 'u3m'}) async {
    try {
      // FileType.any prevents Samsung One UI from graying out .md / .txt files
      final result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: true,
      );
      if (result == null || result.files.isEmpty) return;
      final repo = ref.read(richNotesRepositoryProvider);
      const allowedExts = {'.txt', '.md', '.html', '.htm', '.json', '.sdocx'};
      var totalImported = 0;
      var skippedBinary = 0;
      for (final picked in result.files) {
        final path = picked.path;
        if (path == null) continue;
        final lowerName = picked.name.toLowerCase();
        final dot = lowerName.lastIndexOf('.');
        if (dot >= 0 && !allowedExts.contains(lowerName.substring(dot))) {
          continue;
        }
        try {
          final bytes = await File(path).readAsBytes();
          if (_isZipBinary(bytes)) {
            skippedBinary++;
            continue;
          }
          final text = utf8.decode(bytes, allowMalformed: true);
          totalImported += await repo.importFromContent(
            content: text,
            source: source,
            fileName: picked.name,
          );
        } catch (_) {
          // Skip unreadable individual files and continue batch
        }
      }
      await _reload();
      if (mounted) {
        final msg = totalImported > 0
            ? (skippedBinary > 0
                ? context.tr(
                    'Imported $totalImported note(s) (skipped $skippedBinary binary .sdocx)',
                    'تم استيراد $totalImported ملاحظة (تخطّي $skippedBinary ملف .sdocx ثنائي)',
                  )
                : context.tr(
                    'Imported $totalImported note(s) successfully',
                    'تم استيراد $totalImported ملاحظة بنجاح',
                  ))
            : (skippedBinary > 0
                ? context.tr(
                    'Export Samsung Notes as TXT (not SDOCX) to import cleanly',
                    'صدّر ملاحظات سامسونج بصيغة TXT وليس SDOCX للاستيراد السليم',
                  )
                : context.tr(
                    'No new readable notes found in selected files',
                    'لم يتم العثور على ملاحظات جديدة مقروءة في الملفات المحددة',
                  ));
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: totalImported > 0
                ? const Color(0xFF059669)
                : const Color(0xFFD97706),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Could not read this file format',
                'تعذر قراءة هذا الملف',
              ),
            ),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
      }
    }
  }

  Future<void> _importFolder({String source = 'u3m'}) async {
    try {
      const channel = MethodChannel('com.galarmenhanced/alarm');
      final batchPath = await channel.invokeMethod<String>('pickNotesFolder');
      // User pressed Cancel
      if (batchPath == null) return;
      if (batchPath.trim().isEmpty) {
        if (mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(
              content: Text(
                context.tr(
                  'Could not read selected folder',
                  'تعذر قراءة المجلد المحدد',
                ),
              ),
              backgroundColor: const Color(0xFFDC2626),
            ),
          );
        }
        return;
      }

      final batchFile = File(batchPath);
      if (!await batchFile.exists()) return;
      final rawJson = await batchFile.readAsString(encoding: utf8);
      try {
        await batchFile.delete();
      } catch (_) {}

      final rawList = jsonDecode(rawJson) as List<dynamic>;
      if (rawList.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(
              content: Text(
                context.tr(
                  'No readable note files found in selected folder',
                  'لم يتم العثور على ملفات ملاحظات مقروءة داخل المجلد المحدد',
                ),
              ),
              backgroundColor: const Color(0xFFD97706),
            ),
          );
        }
        return;
      }

      final repo = ref.read(richNotesRepositoryProvider);
      var totalImported = 0;
      for (final item in rawList) {
        if (item is! Map) continue;
        final name = item['name']?.toString() ?? '';
        final content = item['content']?.toString() ?? '';
        if (content.trim().isEmpty) continue;
        try {
          totalImported += await repo.importFromContent(
            content: content,
            source: source,
            fileName: name,
          );
        } catch (_) {
          // Skip unreadable entry and continue
        }
      }

      await _reload();
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              totalImported > 0
                  ? context.tr(
                      'Imported $totalImported new note(s) from folder',
                      'تم استيراد $totalImported ملاحظة جديدة من المجلد بنجاح',
                    )
                  : context.tr(
                      'All notes in this folder are already imported',
                      'كل ملاحظات هذا المجلد مستوردة بالفعل',
                    ),
            ),
            backgroundColor: totalImported > 0
                ? const Color(0xFF059669)
                : const Color(0xFF0EA5E9),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Could not access this folder',
                'تعذر الوصول إلى هذا المجلد',
              ),
            ),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
      }
    }
  }

  Future<void> _importFromClipboard({String source = 'u3m'}) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = data?.text?.trim() ?? '';
    if (raw.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              context.tr('Clipboard is empty', 'الحافظة فارغة'),
            ),
          ),
        );
      }
      return;
    }
    final count = await ref.read(richNotesRepositoryProvider).importFromContent(
          content: raw,
          source: source,
        );
    await _reload();
    if (mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Imported $count note from clipboard',
              'تم استيراد $count ملاحظة من الحافظة',
            ),
          ),
          backgroundColor: const Color(0xFF059669),
        ),
      );
    }
  }

  Future<void> _addFolderDialog() async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('New Folder', 'مجلد جديد')),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(
            hintText: context.tr('Folder name', 'اسم المجلد'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(context.tr('Cancel', 'إلغاء')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: Text(context.tr('Create', 'إنشاء')),
          ),
        ],
      ),
    );
    if (name != null && name.isNotEmpty) {
      await ref.read(richNotesRepositoryProvider).addFolder(name);
      await _reload();
      if (mounted) setState(() => _selectedFilter = 'folder:$name');
    }
  }

  void _showSyncCenter() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final repo = ref.read(richNotesRepositoryProvider);
    final uid = ref.read(currentUserIdProvider);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
            decoration: BoxDecoration(
              color: (isDark ? const Color(0xFF0B1220) : Colors.white)
                  .withOpacity(isDark ? 0.88 : 0.92),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border.all(
                color: Colors.white.withOpacity(isDark ? 0.22 : 0.90),
              ),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.sync_rounded, color: Color(0xFF38BDF8)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.tr(
                            'Sync, Import & Export Center',
                            'مركز المزامنة والاستيراد والتصدير',
                          ),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      if (_lastSync != null)
                        Text(
                          DateFormat('HH:mm').format(_lastSync!),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF38BDF8).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF38BDF8).withOpacity(0.35),
                      ),
                    ),
                    child: Text(
                      context.tr(
                        'Because Samsung Notes and Xiaomi Notes do not expose a public background sync API, U3m Notes syncs via direct Android Share, file import/export (.txt / .md / .html / .json / .sdocx), and smart clipboard import.',
                        'نظراً لأن Samsung Notes وXiaomi Notes لا يتيحان واجهة مزامنة خلفية عامة، تتم المزامنة بسلاسة عبر المشاركة المباشرة من التطبيقين، واستيراد/تصدير الملفات (.txt / .md / .html / .json / .sdocx)، والاستيراد الذكي من الحافظة.',
                      ),
                      style: const TextStyle(fontSize: 11.8, height: 1.45),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _SyncBridgeCard(
                    title: 'Samsung Notes',
                    subtitle: context.tr(
                      'Import exported notes or send directly to Samsung Notes',
                      'استيراد ملاحظات سامسونج أو إرسالها مباشرة لتطبيق Samsung Notes',
                    ),
                    color: const Color(0xFF2563EB),
                    icon: Icons.phone_android_rounded,
                    actions: [
                      _BridgeAction(
                        label: context.tr('Import File', 'استيراد ملف'),
                        onTap: () {
                          Navigator.pop(ctx);
                          _importFile(source: 'samsung');
                        },
                      ),
                      _BridgeAction(
                        label: context.tr('Import Folder', 'استيراد مجلد'),
                        onTap: () {
                          Navigator.pop(ctx);
                          _importFolder(source: 'samsung');
                        },
                      ),
                      _BridgeAction(
                        label: context.tr('Paste', 'من الحافظة'),
                        onTap: () {
                          Navigator.pop(ctx);
                          _importFromClipboard(source: 'samsung');
                        },
                      ),
                      _BridgeAction(
                        label: context.tr('Open App', 'فتح التطبيق'),
                        onTap: () {
                          Navigator.pop(ctx);
                          repo.openExternalApp(
                            RichNotesRepository.samsungNotesPkg,
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _SyncBridgeCard(
                    title: 'Xiaomi Notes',
                    subtitle: context.tr(
                      'Import exported notes or send directly to Xiaomi Notes',
                      'استيراد ملاحظات شاومي أو إرسالها مباشرة لتطبيق Xiaomi Notes',
                    ),
                    color: const Color(0xFFF97316),
                    icon: Icons.note_alt_outlined,
                    actions: [
                      _BridgeAction(
                        label: context.tr('Import File', 'استيراد ملف'),
                        onTap: () {
                          Navigator.pop(ctx);
                          _importFile(source: 'xiaomi');
                        },
                      ),
                      _BridgeAction(
                        label: context.tr('Import Folder', 'استيراد مجلد'),
                        onTap: () {
                          Navigator.pop(ctx);
                          _importFolder(source: 'xiaomi');
                        },
                      ),
                      _BridgeAction(
                        label: context.tr('Paste', 'من الحافظة'),
                        onTap: () {
                          Navigator.pop(ctx);
                          _importFromClipboard(source: 'xiaomi');
                        },
                      ),
                      _BridgeAction(
                        label: context.tr('Open App', 'فتح التطبيق'),
                        onTap: () {
                          Navigator.pop(ctx);
                          repo.openExternalApp(
                            RichNotesRepository.xiaomiNotesPkg,
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _SyncBridgeCard(
                    title: context.tr('U3m Backup & Cloud', 'نسخ U3m الاحتياطي والسحابة'),
                    subtitle: context.tr(
                      'Lossless JSON backup, Markdown/TXT export & Firebase sync',
                      'نسخة احتياطية كاملة JSON وتصدير Markdown/TXT ومزامنة سحابية',
                    ),
                    color: const Color(0xFF10B981),
                    icon: Icons.cloud_sync_rounded,
                    actions: [
                      _BridgeAction(
                        label: context.tr('Export JSON', 'تصدير JSON'),
                        onTap: () {
                          Navigator.pop(ctx);
                          repo.exportAllBackup(format: 'json');
                        },
                      ),
                      _BridgeAction(
                        label: context.tr('Export MD', 'تصدير MD'),
                        onTap: () {
                          Navigator.pop(ctx);
                          repo.exportAllBackup(format: 'md');
                        },
                      ),
                      _BridgeAction(
                        label: context.tr('Import', 'استيراد'),
                        onTap: () {
                          Navigator.pop(ctx);
                          _importFile(source: 'u3m');
                        },
                      ),
                      if (uid != 'local_user')
                        _BridgeAction(
                          label: context.tr('Cloud Sync', 'مزامنة سحابية'),
                          onTap: () async {
                            Navigator.pop(ctx);
                            final count = await repo.syncWithFirebase(uid);
                            await _reload();
                            if (mounted) {
                              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    count >= 0
                                        ? context.tr(
                                            'Synced $count notes with Cloud',
                                            'تمت مزامنة $count ملاحظة مع السحابة',
                                          )
                                        : context.tr(
                                            'Cloud sync unavailable right now',
                                            'المزامنة السحابية غير متاحة حالياً',
                                          ),
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showNoteActions(RichNote note) {
    final repo = ref.read(richNotesRepositoryProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            padding: EdgeInsets.fromLTRB(
              0,
              12,
              0,
              MediaQuery.of(ctx).viewPadding.bottom + 24,
            ),
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.78,
            ),
            decoration: BoxDecoration(
              color: (isDark ? const Color(0xFF0F172A) : Colors.white)
                  .withOpacity(isDark ? 0.90 : 0.95),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                ListTile(
                  leading: const Icon(
                    Icons.checklist_rtl_rounded,
                    color: Color(0xFF0EA5E9),
                  ),
                  title: Text(
                    context.tr('Select multiple', 'تحديد متعدد / الكل'),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _enterSelectionMode(note.id);
                  },
                ),
                if (note.isTrashed) ...[
                  ListTile(
                    leading: const Icon(Icons.restore_from_trash_rounded,
                        color: Color(0xFF10B981)),
                    title: Text(context.tr('Restore', 'استعادة')),
                    onTap: () async {
                      Navigator.pop(ctx);
                      await repo.restoreFromTrash(note.id);
                      await _reload();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.delete_forever_rounded,
                        color: Color(0xFFEF4444)),
                    title: Text(context.tr('Delete Forever', 'حذف نهائي')),
                    onTap: () async {
                      Navigator.pop(ctx);
                      await repo.deletePermanently(note.id);
                      await _reload();
                    },
                  ),
                ] else ...[
                  ListTile(
                    leading: Icon(
                      note.isPinned
                          ? Icons.push_pin_outlined
                          : Icons.push_pin_rounded,
                    ),
                    title: Text(
                      note.isPinned
                          ? context.tr('Unpin', 'إلغاء التثبيت')
                          : context.tr('Pin to top', 'تثبيت في الأعلى'),
                    ),
                    onTap: () async {
                      Navigator.pop(ctx);
                      await repo.save(note.copyWith(isPinned: !note.isPinned));
                      await _reload();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.alarm_add_rounded,
                        color: Color(0xFF10B981)),
                    title: Text(
                      context.tr(
                        'Create Alarm Linked to Note',
                        'إنشاء منبّه مرتبط بهذه الملاحظة',
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => AlarmEditorScreen(
                            initialLinkedNoteId: note.id,
                            initialLinkedNoteTitle: note.displayTitle,
                            initialNotesText: note.toPlainText(),
                          ),
                        ),
                      );
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.copy_rounded),
                    title: Text(context.tr('Duplicate', 'نسخ الملاحظة')),
                    onTap: () async {
                      Navigator.pop(ctx);
                      await repo.duplicate(note);
                      await _reload();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.send_to_mobile_rounded,
                        color: Color(0xFF2563EB)),
                    title: Text(
                      context.tr('Send to Samsung Notes', 'إرسال إلى Samsung Notes'),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      repo.shareTextToApp(
                        title: note.displayTitle,
                        text: note.toPlainText(),
                        targetPackage: RichNotesRepository.samsungNotesPkg,
                      );
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.send_rounded,
                        color: Color(0xFFF97316)),
                    title: Text(
                      context.tr('Send to Xiaomi Notes', 'إرسال إلى Xiaomi Notes'),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      repo.shareTextToApp(
                        title: note.displayTitle,
                        text: note.toPlainText(),
                        targetPackage: RichNotesRepository.xiaomiNotesPkg,
                      );
                    },
                  ),
                  ListTile(
                    leading: Icon(
                      note.isArchived
                          ? Icons.unarchive_outlined
                          : Icons.archive_outlined,
                    ),
                    title: Text(
                      note.isArchived
                          ? context.tr('Unarchive', 'إلغاء الأرشفة')
                          : context.tr('Archive', 'أرشفة'),
                    ),
                    onTap: () async {
                      Navigator.pop(ctx);
                      await repo.save(
                        note.copyWith(isArchived: !note.isArchived),
                      );
                      await _reload();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.delete_outline_rounded,
                        color: Color(0xFFEF4444)),
                    title: Text(context.tr('Move to Trash', 'نقل إلى السلة')),
                    onTap: () async {
                      Navigator.pop(ctx);
                      await repo.moveToTrash(note.id);
                      await _reload();
                    },
                  ),
                ],
              ],
            ),
            ),
          ),
        ),
      ),
    );
  }

  void _enterSelectionMode([String? initialId]) {
    setState(() {
      _selectionMode = true;
      _fabExpanded = false;
      if (initialId != null) _selectedIds.add(initialId);
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  void _toggleSelectNote(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        if (_selectedIds.isEmpty) _selectionMode = false;
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _toggleSelectAll(List<RichNote> visible) {
    final allSelected =
        visible.isNotEmpty && visible.every((n) => _selectedIds.contains(n.id));
    setState(() {
      if (allSelected) {
        _selectedIds.clear();
      } else {
        _selectedIds.addAll(visible.map((n) => n.id));
      }
    });
  }

  List<RichNote> _selectedNotesFrom(List<RichNote> visible) =>
      visible.where((n) => _selectedIds.contains(n.id)).toList();

  Future<void> _bulkPin(List<RichNote> selected) async {
    if (selected.isEmpty) return;
    final repo = ref.read(richNotesRepositoryProvider);
    final shouldPin = selected.any((n) => !n.isPinned);
    for (final n in selected) {
      await repo.save(n.copyWith(isPinned: shouldPin));
    }
    _exitSelectionMode();
    await _reload();
  }

  Future<void> _bulkArchive(List<RichNote> selected) async {
    if (selected.isEmpty) return;
    final repo = ref.read(richNotesRepositoryProvider);
    final shouldArchive = selected.any((n) => !n.isArchived);
    for (final n in selected) {
      await repo.save(n.copyWith(isArchived: shouldArchive));
    }
    _exitSelectionMode();
    await _reload();
  }

  Future<void> _bulkMoveToFolder(List<RichNote> selected) async {
    if (selected.isEmpty) return;
    final pickedFolder = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(context.tr('Move to Folder', 'نقل إلى مجلد')),
        children: _folders
            .map(
              (f) => SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, f),
                child: Row(
                  children: [
                    const Icon(Icons.folder_outlined, size: 18),
                    const SizedBox(width: 10),
                    Text(f, style: const TextStyle(fontSize: 14)),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
    if (pickedFolder == null) return;
    final repo = ref.read(richNotesRepositoryProvider);
    for (final n in selected) {
      await repo.save(n.copyWith(folder: pickedFolder));
    }
    _exitSelectionMode();
    await _reload();
  }

  Future<void> _bulkRestore(List<RichNote> selected) async {
    if (selected.isEmpty) return;
    final repo = ref.read(richNotesRepositoryProvider);
    for (final n in selected) {
      await repo.restoreFromTrash(n.id);
    }
    _exitSelectionMode();
    await _reload();
  }

  Future<void> _bulkDelete(List<RichNote> selected) async {
    if (selected.isEmpty) return;
    final inTrash = _selectedFilter == 'trash';
    final repo = ref.read(richNotesRepositoryProvider);
    for (final n in selected) {
      if (inTrash) {
        await repo.deletePermanently(n.id);
      } else {
        await repo.moveToTrash(n.id);
      }
    }
    _exitSelectionMode();
    await _reload();
  }

  Future<void> _bulkExport(List<RichNote> selected) async {
    if (selected.isEmpty) return;
    final repo = ref.read(richNotesRepositoryProvider);
    final combined = selected.map((n) => n.toPlainText()).join('\n\n====================\n\n');
    await repo.shareTextToApp(
      title: 'U3m Notes (${selected.length})',
      text: combined,
    );
    _exitSelectionMode();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textMuted = isDark ? Colors.white60 : const Color(0xFF475569);
    final notes = _filteredNotes;
    final pinned = notes.where((n) => n.isPinned).toList();
    final others = notes.where((n) => !n.isPinned).toList();
    final totalActive = _notes.where((n) => !n.isTrashed && !n.isArchived).length;

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF050811) : const Color(0xFFEAF1FB),
      body: Stack(
        children: [
          // Rich luminous ambient backdrop orbs
          Positioned(
            top: -100,
            right: -70,
            child: _AmbientOrb(
              size: 320,
              color: const Color(0xFF38BDF8).withOpacity(isDark ? 0.30 : 0.28),
            ),
          ),
          Positioned(
            top: 220,
            left: -90,
            child: _AmbientOrb(
              size: 280,
              color: const Color(0xFF8B5CF6).withOpacity(isDark ? 0.26 : 0.22),
            ),
          ),
          Positioned(
            bottom: -80,
            right: -40,
            child: _AmbientOrb(
              size: 260,
              color: const Color(0xFF10B981).withOpacity(isDark ? 0.24 : 0.20),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // Frosted Glass Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
                        decoration: BoxDecoration(
                          color: (isDark ? Colors.white : Colors.white)
                              .withOpacity(isDark ? 0.08 : 0.65),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: Colors.white
                                .withOpacity(isDark ? 0.20 : 0.90),
                            width: 1.3,
                          ),
                        ),
                        child: Column(
                          children: [
                            _selectionMode
                                ? Row(
                                    children: [
                                      IconButton(
                                        icon: Icon(Icons.close_rounded,
                                            color: textPrimary),
                                        onPressed: _exitSelectionMode,
                                      ),
                                      Expanded(
                                        child: Text(
                                          context.tr(
                                            '${_selectedIds.length} selected',
                                            'تم تحديد ${_selectedIds.length}',
                                          ),
                                          style: TextStyle(
                                            fontSize: 17.5,
                                            fontWeight: FontWeight.w800,
                                            color: textPrimary,
                                          ),
                                        ),
                                      ),
                                      TextButton.icon(
                                        onPressed: () =>
                                            _toggleSelectAll(notes),
                                        icon: Icon(
                                          notes.isNotEmpty &&
                                                  notes.every((n) =>
                                                      _selectedIds
                                                          .contains(n.id))
                                              ? Icons.deselect_rounded
                                              : Icons.select_all_rounded,
                                          color: const Color(0xFF0EA5E9),
                                        ),
                                        label: Text(
                                          notes.isNotEmpty &&
                                                  notes.every((n) =>
                                                      _selectedIds
                                                          .contains(n.id))
                                              ? context.tr('None', 'إلغاء الكل')
                                              : context.tr('All', 'تحديد الكل'),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF0EA5E9),
                                          ),
                                        ),
                                      ),
                                    ],
                                  )
                                : Column(
                                    children: [
                                      // Row 1: Back + Full-width Title + Settings
                                      Row(
                                        children: [
                                          IconButton(
                                            visualDensity: VisualDensity.compact,
                                            icon: Icon(
                                              Icons.arrow_back_ios_new_rounded,
                                              color: textPrimary,
                                              size: 20,
                                            ),
                                            onPressed: () =>
                                                Navigator.pop(context),
                                          ),
                                          const SizedBox(width: 2),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  widget.pickMode
                                                      ? context.tr(
                                                          'Select Note for Alarm',
                                                          'اختر ملاحظة للمنبّه',
                                                        )
                                                      : context.tr(
                                                          'U3m Notes',
                                                          'ملاحظات U3m',
                                                        ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 18,
                                                    fontWeight: FontWeight.w900,
                                                    color: textPrimary,
                                                  ),
                                                ),
                                                Text(
                                                  '$totalActive ${context.tr('notes', 'ملاحظة')}  •  Samsung & Xiaomi Bridge',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: textMuted,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          IconButton(
                                            visualDensity: VisualDensity.compact,
                                            tooltip: context.tr(
                                              'Notes Settings',
                                              'إعدادات الملاحظات',
                                            ),
                                            icon: Icon(
                                              Icons.settings_outlined,
                                              color: textPrimary,
                                            ),
                                            onPressed: _openSettings,
                                          ),
                                        ],
                                      ),
                                      // Row 2: Compact evenly-spaced action controls
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceEvenly,
                                          children: [
                                            if (!widget.pickMode &&
                                                notes.isNotEmpty)
                                              TextButton.icon(
                                                style: TextButton.styleFrom(
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  padding: const EdgeInsets
                                                      .symmetric(horizontal: 8),
                                                ),
                                                onPressed: _enterSelectionMode,
                                                icon: Icon(
                                                  Icons.checklist_rtl_rounded,
                                                  size: 18,
                                                  color: textPrimary,
                                                ),
                                                label: Text(
                                                  context.tr('Select', 'تحديد'),
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: textPrimary,
                                                  ),
                                                ),
                                              ),
                                            TextButton.icon(
                                              style: TextButton.styleFrom(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8),
                                              ),
                                              onPressed: _showSyncCenter,
                                              icon: Icon(
                                                Icons.sync_rounded,
                                                size: 18,
                                                color: _notesPrefs.accentColor,
                                              ),
                                              label: Text(
                                                context.tr('Sync', 'مزامنة'),
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                  color:
                                                      _notesPrefs.accentColor,
                                                ),
                                              ),
                                            ),
                                            TextButton.icon(
                                              style: TextButton.styleFrom(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8),
                                              ),
                                              onPressed: () => setState(
                                                  () => _gridView = !_gridView),
                                              icon: Icon(
                                                _gridView
                                                    ? Icons.view_agenda_outlined
                                                    : Icons.grid_view_rounded,
                                                size: 18,
                                                color: textPrimary,
                                              ),
                                              label: Text(
                                                _gridView
                                                    ? context.tr(
                                                        'List', 'قائمة')
                                                    : context.tr(
                                                        'Grid', 'شبكة'),
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: textPrimary,
                                                ),
                                              ),
                                            ),
                                            PopupMenuButton<String>(
                                              onSelected: (v) =>
                                                  setState(() => _sortMode = v),
                                              itemBuilder: (_) => [
                                                PopupMenuItem(
                                                  value: 'updated_desc',
                                                  child: Text(
                                                    context.tr(
                                                      'Newest first',
                                                      'الأحدث أولاً',
                                                    ),
                                                  ),
                                                ),
                                                PopupMenuItem(
                                                  value: 'updated_asc',
                                                  child: Text(
                                                    context.tr(
                                                      'Oldest first',
                                                      'الأقدم أولاً',
                                                    ),
                                                  ),
                                                ),
                                                PopupMenuItem(
                                                  value: 'title',
                                                  child: Text(
                                                    context.tr(
                                                      'Title A–Z',
                                                      'حسب العنوان',
                                                    ),
                                                  ),
                                                ),
                                              ],
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 6,
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      Icons.sort_rounded,
                                                      size: 18,
                                                      color: textPrimary,
                                                    ),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                      context.tr(
                                                          'Sort', 'ترتيب'),
                                                      style: TextStyle(
                                                        fontSize: 11.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: textPrimary,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                            const SizedBox(height: 6),
                            // Glass search bar
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 6),
                              child: Container(
                                height: 42,
                                decoration: BoxDecoration(
                                  color: (isDark ? Colors.black : Colors.white)
                                      .withOpacity(isDark ? 0.25 : 0.72),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: Colors.white
                                        .withOpacity(isDark ? 0.14 : 0.85),
                                  ),
                                ),
                                child: TextField(
                                  controller: _searchCtrl,
                                  onChanged: (v) =>
                                      setState(() => _searchQuery = v),
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: textPrimary,
                                  ),
                                  decoration: InputDecoration(
                                    prefixIcon: Icon(
                                      Icons.search_rounded,
                                      size: 20,
                                      color: textMuted,
                                    ),
                                    suffixIcon: _searchQuery.isNotEmpty
                                        ? IconButton(
                                            icon: Icon(
                                              Icons.close_rounded,
                                              size: 18,
                                              color: textMuted,
                                            ),
                                            onPressed: () {
                                              _searchCtrl.clear();
                                              setState(() => _searchQuery = '');
                                            },
                                          )
                                        : null,
                                    hintText: context.tr(
                                      'Search notes, tags, checklists...',
                                      'ابحث في الملاحظات والوسوم والقوائم...',
                                    ),
                                    hintStyle: TextStyle(
                                      fontSize: 12.5,
                                      color: textMuted,
                                    ),
                                    border: InputBorder.none,
                                    contentPadding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Smart Filters & Folders horizontal strip
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    children: [
                      _FilterGlassChip(
                        label: context.tr('All', 'الكل'),
                        selected: _selectedFilter == 'all',
                        onTap: () => setState(() => _selectedFilter = 'all'),
                      ),
                      _FilterGlassChip(
                        label: context.tr('Pinned', 'المثبّتة'),
                        icon: Icons.push_pin_rounded,
                        selected: _selectedFilter == 'pinned',
                        onTap: () => setState(() => _selectedFilter = 'pinned'),
                      ),
                      _FilterGlassChip(
                        label: context.tr('Alarms', 'مرتبطة بمنبّه'),
                        icon: Icons.alarm_rounded,
                        color: const Color(0xFF10B981),
                        selected: _selectedFilter == 'linked',
                        onTap: () => setState(() => _selectedFilter = 'linked'),
                      ),
                      _FilterGlassChip(
                        label: 'Samsung',
                        color: const Color(0xFF2563EB),
                        selected: _selectedFilter == 'samsung',
                        onTap: () => setState(() => _selectedFilter = 'samsung'),
                      ),
                      _FilterGlassChip(
                        label: 'Xiaomi',
                        color: const Color(0xFFF97316),
                        selected: _selectedFilter == 'xiaomi',
                        onTap: () => setState(() => _selectedFilter = 'xiaomi'),
                      ),
                      _FilterGlassChip(
                        label: context.tr('Checklists', 'قوائم'),
                        icon: Icons.checklist_rounded,
                        selected: _selectedFilter == 'checklist',
                        onTap: () =>
                            setState(() => _selectedFilter = 'checklist'),
                      ),
                      _FilterGlassChip(
                        label: context.tr('Sketches', 'رسومات'),
                        icon: Icons.draw_rounded,
                        selected: _selectedFilter == 'sketch',
                        onTap: () => setState(() => _selectedFilter = 'sketch'),
                      ),
                      ..._folders.map(
                        (f) => _FilterGlassChip(
                          label: f,
                          icon: Icons.folder_outlined,
                          selected: _selectedFilter == 'folder:$f',
                          onTap: () =>
                              setState(() => _selectedFilter = 'folder:$f'),
                        ),
                      ),
                      _FilterGlassChip(
                        label: context.tr('+ Folder', '+ مجلد'),
                        selected: false,
                        onTap: _addFolderDialog,
                      ),
                      _FilterGlassChip(
                        label: context.tr('Archive', 'الأرشيف'),
                        icon: Icons.archive_outlined,
                        selected: _selectedFilter == 'archive',
                        onTap: () =>
                            setState(() => _selectedFilter = 'archive'),
                      ),
                      _FilterGlassChip(
                        label: context.tr('Trash', 'السلة'),
                        icon: Icons.delete_outline_rounded,
                        color: const Color(0xFFEF4444),
                        selected: _selectedFilter == 'trash',
                        onTap: () => setState(() => _selectedFilter = 'trash'),
                      ),
                    ],
                  ),
                ),

                // Empty trash bar
                if (_selectedFilter == 'trash' && notes.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () async {
                          await ref
                              .read(richNotesRepositoryProvider)
                              .emptyTrash();
                          await _reload();
                        },
                        icon: const Icon(
                          Icons.delete_forever_rounded,
                          color: Color(0xFFEF4444),
                          size: 18,
                        ),
                        label: Text(
                          context.tr('Empty Trash', 'تفريغ السلة'),
                          style: const TextStyle(color: Color(0xFFEF4444)),
                        ),
                      ),
                    ),
                  ),

                // Notes Grid / List
                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : notes.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(28),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.auto_stories_outlined,
                                      size: 64,
                                      color: textMuted.withOpacity(0.55),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      context.tr(
                                        'No notes here yet',
                                        'لا توجد ملاحظات هنا بعد',
                                      ),
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      context.tr(
                                        'Tap + to create a rich note, checklist, or sketch — or tap Sync to import from Samsung / Xiaomi Notes.',
                                        'اضغط + لإنشاء ملاحظة أو قائمة أو رسم يدوي، أو اضغط أيقونة المزامنة للاستيراد من Samsung / Xiaomi Notes.',
                                      ),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: _reload,
                              child: ListView(
                                padding:
                                    const EdgeInsets.fromLTRB(14, 10, 14, 120),
                                children: [
                                  if (pinned.isNotEmpty) ...[
                                    Padding(
                                      padding: const EdgeInsets.only(
                                          bottom: 8, left: 4, right: 4),
                                      child: Text(
                                        context.tr('PINNED', 'المثبّتة'),
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.8,
                                          color: textMuted,
                                        ),
                                      ),
                                    ),
                                    _buildCollection(pinned, isDark),
                                    if (others.isNotEmpty) ...[
                                      const SizedBox(height: 14),
                                      Padding(
                                        padding: const EdgeInsets.only(
                                            bottom: 8, left: 4, right: 4),
                                        child: Text(
                                          context.tr('OTHERS', 'أخرى'),
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.8,
                                            color: textMuted,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                  if (others.isNotEmpty)
                                    _buildCollection(others, isDark),
                                ],
                              ),
                            ),
                ),
              ],
            ),
          ),

          // Raised Expandable Floating Action Buttons OR Multi-Select Bulk Action Bar
          if (!_selectionMode)
            Positioned(
              bottom: MediaQuery.of(context).viewPadding.bottom + 24,
              right: 18,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (_fabExpanded) ...[
                    _MiniFab(
                      icon: Icons.mic_rounded,
                      label: context.tr('Voice Note', 'ملاحظة بالصوت'),
                      color: const Color(0xFFDC2626),
                      onTap: _openQuickVoiceNote,
                    ),
                    const SizedBox(height: 10),
                    _MiniFab(
                      icon: Icons.draw_rounded,
                      label: context.tr('Sketch', 'رسم يدوي'),
                      color: const Color(0xFF8B5CF6),
                      onTap: () => _openEditor(sketch: true),
                    ),
                    const SizedBox(height: 10),
                    _MiniFab(
                      icon: Icons.checklist_rounded,
                      label: context.tr('Checklist', 'قائمة مهام'),
                      color: const Color(0xFF10B981),
                      onTap: () => _openEditor(checklist: true),
                    ),
                    const SizedBox(height: 10),
                    _MiniFab(
                      icon: Icons.edit_note_rounded,
                      label: context.tr('Text Note', 'ملاحظة نصية'),
                      color: const Color(0xFF0EA5E9),
                      onTap: () => _openEditor(),
                    ),
                    const SizedBox(height: 12),
                  ],
                  FloatingActionButton(
                    heroTag: 'u3m_notes_main_fab',
                    backgroundColor: _notesPrefs.accentColor,
                    foregroundColor: Colors.white,
                    elevation: 8,
                    onPressed: () {
                      if (widget.pickMode) {
                        _openEditor();
                      } else {
                        setState(() => _fabExpanded = !_fabExpanded);
                      }
                    },
                    child: Icon(
                      _fabExpanded ? Icons.close_rounded : Icons.add_rounded,
                      size: 30,
                    ),
                  ),
                ],
              ),
            )
          else
            Positioned(
              left: 16,
              right: 16,
              bottom: MediaQuery.of(context).viewPadding.bottom + 20,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: (isDark ? const Color(0xFF0F172A) : Colors.white)
                          .withOpacity(isDark ? 0.84 : 0.90),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: Colors.white.withOpacity(isDark ? 0.24 : 0.92),
                        width: 1.4,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(isDark ? 0.45 : 0.14),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: _selectedFilter == 'trash'
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _BulkBtn(
                                icon: Icons.restore_from_trash_rounded,
                                label: context.tr('Restore', 'استعادة'),
                                color: const Color(0xFF10B981),
                                onTap: () =>
                                    _bulkRestore(_selectedNotesFrom(notes)),
                              ),
                              _BulkBtn(
                                icon: Icons.delete_forever_rounded,
                                label: context.tr('Delete', 'حذف نهائي'),
                                color: const Color(0xFFEF4444),
                                onTap: () =>
                                    _bulkDelete(_selectedNotesFrom(notes)),
                              ),
                            ],
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _BulkBtn(
                                icon: Icons.push_pin_rounded,
                                label: context.tr('Pin', 'تثبيت'),
                                color: const Color(0xFF0EA5E9),
                                onTap: () =>
                                    _bulkPin(_selectedNotesFrom(notes)),
                              ),
                              _BulkBtn(
                                icon: Icons.drive_file_move_outlined,
                                label: context.tr('Folder', 'مجلد'),
                                color: const Color(0xFF8B5CF6),
                                onTap: () => _bulkMoveToFolder(
                                    _selectedNotesFrom(notes)),
                              ),
                              _BulkBtn(
                                icon: Icons.archive_outlined,
                                label: context.tr('Archive', 'أرشفة'),
                                color: const Color(0xFFF59E0B),
                                onTap: () =>
                                    _bulkArchive(_selectedNotesFrom(notes)),
                              ),
                              _BulkBtn(
                                icon: Icons.ios_share_rounded,
                                label: context.tr('Share', 'مشاركة'),
                                color: const Color(0xFF10B981),
                                onTap: () =>
                                    _bulkExport(_selectedNotesFrom(notes)),
                              ),
                              _BulkBtn(
                                icon: Icons.delete_outline_rounded,
                                label: context.tr('Trash', 'حذف'),
                                color: const Color(0xFFEF4444),
                                onTap: () =>
                                    _bulkDelete(_selectedNotesFrom(notes)),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCollection(List<RichNote> items, bool isDark) {
    if (_gridView) {
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 0.90,
        ),
        itemCount: items.length,
        itemBuilder: (_, i) => _buildNoteCard(items[i], isDark),
      );
    }
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _buildNoteCard(items[i], isDark, isList: true),
    );
  }

  Widget _buildNoteCard(RichNote note, bool isDark, {bool isList = false}) {
    final accent = note.accentColor;
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textMuted = isDark ? Colors.white60 : const Color(0xFF475569);
    final isSelected = _selectionMode && _selectedIds.contains(note.id);

    return GestureDetector(
      onTap: () {
        if (_selectionMode) {
          _toggleSelectNote(note.id);
        } else if (widget.pickMode) {
          Navigator.pop(context, note);
        } else {
          _openEditor(note: note);
        }
      },
      onLongPress: () {
        if (_selectionMode) {
          _toggleSelectNote(note.id);
        } else {
          _showNoteActions(note);
        }
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isSelected
                    ? [
                        const Color(0xFF0EA5E9).withOpacity(isDark ? 0.34 : 0.24),
                        const Color(0xFF0284C7).withOpacity(isDark ? 0.24 : 0.14),
                      ]
                    : (isDark
                        ? [
                            accent.withOpacity(0.18),
                            const Color(0xFF0F172A).withOpacity(0.66),
                          ]
                        : [
                            Colors.white.withOpacity(0.84),
                            accent.withOpacity(0.10),
                          ]),
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: isSelected
                    ? const Color(0xFF0EA5E9)
                    : (note.isPinned
                        ? accent.withOpacity(0.75)
                        : Colors.white.withOpacity(isDark ? 0.20 : 0.92)),
                width: isSelected ? 2.4 : (note.isPinned ? 1.8 : 1.2),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(isDark ? 0.30 : 0.07),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: isList ? MainAxisSize.min : MainAxisSize.max,
              children: [
                Row(
                  children: [
                    if (_selectionMode) ...[
                      Icon(
                        isSelected
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 18,
                        color: isSelected
                            ? const Color(0xFF0EA5E9)
                            : textMuted,
                      ),
                      const SizedBox(width: 6),
                    ] else ...[
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: Text(
                        note.folder,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: textMuted,
                        ),
                      ),
                    ),
                    if (note.source == 'samsung')
                      _SourceDot(label: 'S', color: const Color(0xFF2563EB)),
                    if (note.source == 'xiaomi')
                      _SourceDot(label: 'X', color: const Color(0xFFF97316)),
                    if (note.isLocked)
                      const Padding(
                        padding: EdgeInsets.only(left: 4),
                        child: Icon(
                          Icons.lock_rounded,
                          size: 14,
                          color: Color(0xFFF59E0B),
                        ),
                      ),
                    if (note.isPinned)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Icon(
                          Icons.push_pin_rounded,
                          size: 14,
                          color: accent,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  note.displayTitle,
                  maxLines: isList ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                if (isList)
                  Text(
                    note.previewSnippet,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: textMuted,
                    ),
                  )
                else
                  Expanded(
                    child: Text(
                      note.previewSnippet,
                      maxLines: 5,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.2,
                        height: 1.4,
                        color: textMuted,
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      DateFormat('MM/dd HH:mm')
                          .format(note.updatedAtUtc.toLocal()),
                      style: TextStyle(fontSize: 10.5, color: textMuted),
                    ),
                    const Spacer(),
                    if (note.checklistItems.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Text(
                          '☑ ${note.completedChecklistCount}/${note.checklistItems.length}',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: accent,
                          ),
                        ),
                      ),
                    if (note.hasSketch)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Icon(Icons.draw_rounded, size: 13, color: accent),
                      ),
                    if (note.imagePaths.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Icon(Icons.image_outlined,
                            size: 13, color: textMuted),
                      ),
                    if (note.linkedAlarmIds.isNotEmpty)
                      const Icon(
                        Icons.alarm_on_rounded,
                        size: 14,
                        color: Color(0xFF10B981),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AmbientOrb extends StatelessWidget {
  final double size;
  final Color color;
  const _AmbientOrb({required this.size, required this.color});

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

class _FilterGlassChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color? color;
  final bool selected;
  final VoidCallback onTap;

  const _FilterGlassChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = color ?? const Color(0xFF0EA5E9);
    return Padding(
      padding: const EdgeInsets.only(right: 6, top: 4, bottom: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? activeColor
                : (isDark ? Colors.white : Colors.white)
                    .withOpacity(isDark ? 0.10 : 0.72),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? activeColor
                  : Colors.white.withOpacity(isDark ? 0.18 : 0.90),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 14,
                  color: selected
                      ? Colors.white
                      : (isDark ? Colors.white70 : Colors.black87),
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected
                      ? Colors.white
                      : (isDark ? Colors.white70 : Colors.black87),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SourceDot extends StatelessWidget {
  final String label;
  final Color color;
  const _SourceDot({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 4),
      width: 16,
      height: 16,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w900,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _MiniFab extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _MiniFab({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(18),
      elevation: 6,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white, size: 19),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BridgeAction {
  final String label;
  final VoidCallback onTap;
  const _BridgeAction({required this.label, required this.onTap});
}

class _SyncBridgeCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color color;
  final IconData icon;
  final List<_BridgeAction> actions;

  const _SyncBridgeCard({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.icon,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withOpacity(0.38)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11.8,
              color: isDark ? Colors.white70 : const Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: actions
                .map(
                  (a) => FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      backgroundColor: color.withOpacity(0.20),
                      foregroundColor:
                          isDark ? Colors.white : const Color(0xFF0F172A),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      minimumSize: const Size(0, 34),
                    ),
                    onPressed: a.onTap,
                    child: Text(
                      a.label,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}

class _QuickVoiceNoteSheet extends StatefulWidget {
  const _QuickVoiceNoteSheet();

  @override
  State<_QuickVoiceNoteSheet> createState() => _QuickVoiceNoteSheetState();
}

class _QuickVoiceNoteSheetState extends State<_QuickVoiceNoteSheet> {
  final NativeVoiceChannel _voice = NativeVoiceChannel();
  StreamSubscription<VoiceEvent>? _sub;
  Timer? _restartTimer;
  int _consecutiveErrors = 0;
  bool _listening = false;
  bool _wantContinuous = false;
  String _committedText = '';
  String _partialText = '';
  String _status = '';

  String get _transcript {
    if (_partialText.isEmpty) return _committedText;
    if (_committedText.isEmpty) return _partialText;
    return '$_committedText $_partialText';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _wantContinuous = false;
    _restartTimer?.cancel();
    _sub?.cancel();
    if (_listening) _voice.cancelListening();
    super.dispose();
  }

  void _stopWithVoiceAlert({
    required bool isAr,
    required String arMsg,
    required String enMsg,
  }) {
    _wantContinuous = false;
    _restartTimer?.cancel();
    if (mounted) {
      setState(() {
        _listening = false;
        _status = isAr ? arMsg : enMsg;
      });
    }
    _voice.speak(isAr ? arMsg : enMsg, language: isAr ? 'ar-EG' : 'en-US');
  }

  void _scheduleRestart(String langCode, {int delayMs = 480}) {
    _restartTimer?.cancel();
    if (!_wantContinuous || !mounted) return;
    _restartTimer = Timer(Duration(milliseconds: delayMs), () async {
      if (!_wantContinuous || !mounted) return;
      try {
        await _voice.startListening(language: langCode, engine: 'online');
      } catch (_) {
        _consecutiveErrors++;
        if (_consecutiveErrors <= 5 && _wantContinuous) {
          _scheduleRestart(langCode, delayMs: 900);
        } else if (mounted && _wantContinuous) {
          _stopWithVoiceAlert(
            isAr: context.isAr,
            arMsg: 'عذراً، لا يمكن متابعة الإملاء الصوتي أو استيعاب المزيد حالياً',
            enMsg: 'Sorry, voice dictation cannot handle more right now.',
          );
        }
      }
    });
  }

  Future<void> _start() async {
    final ok = await _voice.hasRecordPermission();
    if (!ok) {
      await _voice.requestRecordPermission();
      if (mounted) {
        setState(() {
          _status = context.tr(
            'Grant microphone permission then tap the mic',
            'اسمح بإذن الميكروفون ثم اضغط على زر المايك',
          );
        });
      }
      return;
    }

    final isAr = context.isAr;
    final langCode = isAr ? 'ar-EG' : 'en-US';
    _wantContinuous = true;
    _consecutiveErrors = 0;
    _sub?.cancel();
    _sub = _voice.events.listen((ev) {
      if (!mounted) return;
      if (ev.type == 'partial' && (ev.text ?? '').trim().isNotEmpty) {
        _consecutiveErrors = 0;
        setState(() => _partialText = ev.text!.trim());
      } else if (ev.type == 'result' && (ev.text ?? '').trim().isNotEmpty) {
        _consecutiveErrors = 0;
        final phrase = ev.text!.trim();
        setState(() {
          _committedText =
              _committedText.isEmpty ? phrase : '$_committedText $phrase';
          _partialText = '';
        });
        if (_wantContinuous) {
          _scheduleRestart(langCode, delayMs: 480);
        } else {
          setState(() => _listening = false);
        }
      } else if (ev.type == 'end') {
        // Wait for onResults before restarting; fallback only if nothing arrives.
        if (_wantContinuous) {
          _scheduleRestart(langCode, delayMs: 2800);
        }
      } else if (ev.type == 'error') {
        if (_partialText.isNotEmpty) {
          _committedText = _committedText.isEmpty
              ? _partialText
              : '$_committedText $_partialText';
          _partialText = '';
        }
        final code = ev.code ?? 0;
        final isRetryable = ev.isRecoverableSilenceError ||
            code == VoiceEvent.errorRecognizerBusy ||
            code == 5 /* ERROR_CLIENT */;
        if (_wantContinuous && isRetryable) {
          if (code == VoiceEvent.errorRecognizerBusy || code == 5) {
            _consecutiveErrors++;
          }
          if (_consecutiveErrors <= 6) {
            final waitMs =
                (code == VoiceEvent.errorRecognizerBusy || code == 5)
                    ? 850
                    : 520;
            _scheduleRestart(langCode, delayMs: waitMs);
            return;
          }
        }
        if (_wantContinuous) {
          if (ev.isNetworkError) {
            _stopWithVoiceAlert(
              isAr: isAr,
              arMsg: 'انقطع الاتصال بالإنترنت، توقف الإملاء الصوتي ولا يمكن استيعاب المزيد الآن',
              enMsg: 'Internet connection lost. Voice dictation stopped.',
            );
          } else {
            _stopWithVoiceAlert(
              isAr: isAr,
              arMsg: 'عذراً، لا يمكن متابعة الإملاء الصوتي أو استيعاب المزيد حالياً',
              enMsg: 'Sorry, voice dictation cannot handle more right now.',
            );
          }
        } else {
          setState(() => _listening = false);
        }
      }
    });

    setState(() {
      _listening = true;
      _status = '';
    });
    await _voice.startListening(
      language: langCode,
      engine: 'online',
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          padding: EdgeInsets.fromLTRB(
            22,
            20,
            22,
            MediaQuery.of(context).viewPadding.bottom + 24,
          ),
          decoration: BoxDecoration(
            color: (isDark ? const Color(0xFF0B1220) : Colors.white)
                .withOpacity(isDark ? 0.88 : 0.94),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(
              color: Colors.white.withOpacity(isDark ? 0.22 : 0.90),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                context.tr('Voice Note Dictation', 'إنشاء ملاحظة بالإملاء الصوتي'),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              GestureDetector(
                onTap: () async {
                  if (_listening || _wantContinuous) {
                    _wantContinuous = false;
                    _restartTimer?.cancel();
                    await _voice.stopListening();
                    if (mounted) setState(() => _listening = false);
                  } else {
                    await _start();
                  }
                },
                child: Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _listening
                        ? const Color(0xFFDC2626)
                        : const Color(0xFF0EA5E9),
                    boxShadow: [
                      BoxShadow(
                        color: (_listening
                                ? const Color(0xFFDC2626)
                                : const Color(0xFF0EA5E9))
                            .withOpacity(0.45),
                        blurRadius: 20,
                      ),
                    ],
                  ),
                  child: Icon(
                    _listening ? Icons.stop_rounded : Icons.mic_rounded,
                    color: Colors.white,
                    size: 38,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _transcript.isNotEmpty
                    ? _transcript
                    : (_status.isNotEmpty
                        ? _status
                        : context.tr(
                            'Speak your note now...',
                            'تكلّم الآن لتحويل كلامك إلى ملاحظة...',
                          )),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.45,
                  fontWeight:
                      _transcript.isNotEmpty ? FontWeight.w700 : FontWeight.w500,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        _wantContinuous = false;
                        _restartTimer?.cancel();
                        Navigator.pop(context);
                      },
                      child: Text(context.tr('Cancel', 'إلغاء')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: _transcript.trim().isEmpty
                          ? null
                          : () {
                              _wantContinuous = false;
                              _restartTimer?.cancel();
                              Navigator.pop(
                                context,
                                (text: _transcript.trim(), edit: true),
                              );
                            },
                      icon: const Icon(Icons.edit_rounded, size: 17),
                      label: Text(context.tr('Edit', 'تعديل')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _transcript.trim().isEmpty
                          ? null
                          : () {
                              _wantContinuous = false;
                              _restartTimer?.cancel();
                              Navigator.pop(
                                context,
                                (text: _transcript.trim(), edit: false),
                              );
                            },
                      icon: const Icon(Icons.check_rounded, size: 17),
                      label: Text(context.tr('Save', 'حفظ')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BulkBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _BulkBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.8,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
