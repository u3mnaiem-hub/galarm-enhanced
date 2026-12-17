import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/platform/native_sticky_note_channel.dart';
import '../../l10n/tr.dart';
import '../theme/app_theme.dart';

class StickyNotesScreen extends StatefulWidget {
  const StickyNotesScreen({super.key});

  @override
  State<StickyNotesScreen> createState() => _StickyNotesScreenState();
}

class _StickyNotesScreenState extends State<StickyNotesScreen>
    with WidgetsBindingObserver {
  List<NativeStickyNoteItem> _notes = const [];
  bool _serviceEnabled = false;
  bool _notifActionEnabled = true;
  String _colorMode = 'yellow';
  bool _overlayGranted = false;
  bool _micGranted = false;
  String _filter = 'all'; // 'all' | 'visible' | 'hidden'
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshAll();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshAll();
    }
  }

  Future<void> _refreshAll() async {
    try {
      final results = await Future.wait([
        NativeStickyNoteChannel.getNotes(),
        NativeStickyNoteChannel.getSettings(),
        NativeStickyNoteChannel.checkPermissions(),
      ]);
      if (!mounted) return;
      final notes = results[0] as List<NativeStickyNoteItem>;
      final settings = results[1] as Map<String, dynamic>;
      final perms = results[2] as Map<String, bool>;
      setState(() {
        _notes = notes;
        _serviceEnabled = settings['serviceEnabled'] == true;
        _notifActionEnabled = settings['notifActionEnabled'] != false;
        _colorMode = settings['colorMode']?.toString() ?? 'yellow';
        _overlayGranted = perms['overlayGranted'] ?? false;
        _micGranted = perms['micGranted'] ?? false;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visibleCount = _notes.where((n) => n.isVisibleOnScreen).length;
    final hiddenCount = _notes.length - visibleCount;
    final filtered = _notes.where((n) {
      if (_filter == 'visible') return n.isVisibleOnScreen;
      if (_filter == 'hidden') return !n.isVisibleOnScreen;
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Sticky Note Control', 'لوحة تحكم Sticky Note')),
        flexibleSpace: AppTheme.appBarFlexibleSpaceOf(context),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: context.tr('Refresh', 'تحديث'),
            onPressed: _refreshAll,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await NativeStickyNoteChannel.openCapture();
          Future.delayed(const Duration(milliseconds: 500), _refreshAll);
        },
        backgroundColor: const Color(0xFFFACC15),
        foregroundColor: const Color(0xFF1E293B),
        icon: const Icon(Icons.sticky_note_2_rounded),
        label: Text(context.tr('New Sticky Note', 'ملاحظة سريعة جديدة')),
      ),
      body: AppTheme.wrapBodyWithGradient(
        context,
        _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _refreshAll,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 96),
                  children: [
                    _buildPermissionsCard(context),
                    const SizedBox(height: 10),
                    _buildSettingsCard(context),
                    const SizedBox(height: 12),
                    _buildFilterRow(context, visibleCount, hiddenCount),
                    const SizedBox(height: 10),
                    if (filtered.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 36),
                        child: Column(
                          children: [
                            Icon(
                              Icons.sticky_note_2_outlined,
                              size: 48,
                              color: Theme.of(context).colorScheme.outline,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              context.tr(
                                'No sticky notes here yet. Tap the yellow Sticky Note button on the home widget or + New Sticky Note below.',
                                'لا توجد ملاحظات هنا بعد. اضغط زر Sticky Note الأصفر في الويدجت أو زر الإضافة بالأسفل.',
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      )
                    else
                      ...filtered.map((note) => _buildNoteCard(context, note)),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildPermissionsCard(BuildContext context) {
    final allReady = _overlayGranted && _micGranted;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  allReady ? Icons.verified_rounded : Icons.security_rounded,
                  color: allReady ? Colors.green : Colors.amber.shade700,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.tr(
                      'Required Permissions',
                      'الصلاحيات المطلوبة',
                    ),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _permTile(
              context,
              title: context.tr('Display over other apps (Floating Note)',
                  'الظهور فوق التطبيقات (للأيقونة العائمة)'),
              granted: _overlayGranted,
              onTap: () => NativeStickyNoteChannel.requestOverlayPermission(),
            ),
            _permTile(
              context,
              title: context.tr('Microphone (Voice Sticky Note)',
                  'الميكروفون (لتسجيل الملاحظة الصوتية)'),
              granted: _micGranted,
              onTap: () async {
                await NativeStickyNoteChannel.requestMicPermission();
                Future.delayed(const Duration(milliseconds: 500), _refreshAll);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _permTile(
    BuildContext context, {
    required String title,
    required bool granted,
    required VoidCallback onTap,
  }) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        granted ? Icons.check_circle_rounded : Icons.error_outline_rounded,
        color: granted ? Colors.green : Colors.orange,
      ),
      title: Text(title, style: const TextStyle(fontSize: 13)),
      trailing: granted
          ? Text(
              context.tr('Active', 'مفعّل'),
              style: const TextStyle(
                color: Colors.green,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            )
          : FilledButton.tonal(
              onPressed: onTap,
              child: Text(context.tr('Enable', 'تفعيل')),
            ),
    );
  }

  Widget _buildSettingsCard(BuildContext context) {
    return Card(
      child: Column(
        children: [
          SwitchListTile(
            value: _serviceEnabled,
            title: Text(context.tr(
                'Show Mini Sticky Notes on Screen', 'إظهار الأيقونات العائمة')),
            subtitle: Text(context.tr(
              'Keeps tiny yellow sticky notes floating on your screen',
              'يُبقي الأوراق الصفراء الصغيرة عائمة على الشاشة',
            )),
            onChanged: (val) async {
              if (val && !_overlayGranted) {
                await NativeStickyNoteChannel.requestOverlayPermission();
                return;
              }
              await NativeStickyNoteChannel.updateSettings(serviceEnabled: val);
              _refreshAll();
            },
          ),
          SwitchListTile(
            value: _notifActionEnabled,
            title: Text(context.tr('Notification & Quick Tile Shortcut',
                'زر الإشعار والاختصار العلوي')),
            subtitle: Text(context.tr(
              'Adds a 1-tap "New Note" button inside the persistent notification and Quick Settings tile',
              'يضيف زر «ملاحظة سريعة» في الإشعار الدائم ولوحة الاختصارات العلوية',
            )),
            onChanged: (val) async {
              await NativeStickyNoteChannel.updateSettings(
                  notifActionEnabled: val);
              _refreshAll();
            },
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('Sticky Note Colors', 'ألوان الملاحظات (Sticky Note)'),
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      avatar: const CircleAvatar(
                        backgroundColor: Color(0xFFFFE854),
                        radius: 8,
                      ),
                      label: Text(context.tr('Yellow Only', 'صفراء فقط')),
                      selected: _colorMode == 'yellow',
                      onSelected: (_) async {
                        await NativeStickyNoteChannel.updateSettings(
                            colorMode: 'yellow');
                        _refreshAll();
                      },
                    ),
                    ChoiceChip(
                      avatar: const Icon(Icons.palette_rounded, size: 17),
                      label: Text(context.tr(
                        'Random (Red, Light Blue, Green, Pink)',
                        'لون عشوائي (أحمر • أزرق فاتح • أخضر • بمبي)',
                      )),
                      selected: _colorMode == 'random',
                      onSelected: (_) async {
                        await NativeStickyNoteChannel.updateSettings(
                            colorMode: 'random');
                        _refreshAll();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterRow(
      BuildContext context, int visibleCount, int hiddenCount) {
    return Row(
      children: [
        Expanded(
          child: ChoiceChip(
            label: Text(context.tr('All (${_notes.length})', 'الكل (${_notes.length})')),
            selected: _filter == 'all',
            onSelected: (_) => setState(() => _filter = 'all'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ChoiceChip(
            label: Text(context.tr('On Screen ($visibleCount)', 'على الشاشة ($visibleCount)')),
            selected: _filter == 'visible',
            onSelected: (_) => setState(() => _filter = 'visible'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ChoiceChip(
            label: Text(context.tr('Hidden ($hiddenCount)', 'مخفية ($hiddenCount)')),
            selected: _filter == 'hidden',
            onSelected: (_) => setState(() => _filter = 'hidden'),
          ),
        ),
      ],
    );
  }

  Widget _buildNoteCard(BuildContext context, NativeStickyNoteItem note) {
    final dateStr = DateFormat('MMM d, hh:mm a')
        .format(DateTime.fromMillisecondsSinceEpoch(note.createdAt));

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: note.isVisibleOnScreen
                        ? Colors.green.withOpacity(0.16)
                        : Colors.red.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    note.isVisibleOnScreen
                        ? context.tr('On Screen', 'ظاهرة على الشاشة')
                        : context.tr('Closed with ✕', 'مغلقة بـ ✕'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: note.isVisibleOnScreen ? Colors.green : Colors.red,
                    ),
                  ),
                ),
                if (note.audioPath != null && note.audioPath!.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  const Icon(Icons.mic_rounded, size: 16, color: Colors.amber),
                ],
                const Spacer(),
                Text(
                  dateStr,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              note.text,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                if (!note.isVisibleOnScreen)
                  FilledButton.icon(
                    onPressed: () async {
                      await NativeStickyNoteChannel.setNoteVisible(
                          note.id, true);
                      _refreshAll();
                    },
                    icon: const Icon(Icons.visibility_rounded, size: 17),
                    label: Text(context.tr('Restore to Screen', 'إظهار على الشاشة')),
                  )
                else
                  OutlinedButton.icon(
                    onPressed: () async {
                      await NativeStickyNoteChannel.setNoteVisible(
                          note.id, false);
                      _refreshAll();
                    },
                    icon: const Icon(Icons.visibility_off_rounded, size: 17),
                    label: Text(context.tr('Hide', 'إخفاء')),
                  ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    await NativeStickyNoteChannel.openFullNote(note.id);
                    Future.delayed(
                        const Duration(milliseconds: 400), _refreshAll);
                  },
                  icon: const Icon(Icons.open_in_new_rounded, size: 17),
                  label: Text(context.tr('Open', 'عرض')),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: Colors.redAccent),
                  tooltip: context.tr('Delete permanently', 'حذف نهائي'),
                  onPressed: () async {
                    await NativeStickyNoteChannel.deleteNote(note.id);
                    _refreshAll();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
