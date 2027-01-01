import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/repositories/rich_notes_repository.dart';
import '../../domain/entities/rich_note.dart';
import '../../l10n/tr.dart';
import 'sticky_notes_screen.dart';

class RichNotesPrefs {
  static const keyAccentIndex = 'u3m_notes_theme_color_v1';
  static const keyDefaultView = 'u3m_notes_default_view_v1'; // 'grid' | 'list'
  static const keyDefaultSort = 'u3m_notes_default_sort_v1'; // 'updated_desc' | 'updated_asc' | 'title'
  static const keyFontScale = 'u3m_notes_font_scale_v1';
  static const keyDefaultFolder = 'u3m_notes_default_folder_v1';
  static const keyGlassBlur = 'u3m_notes_glass_blur_v1';

  final int accentIndex;
  final bool defaultGridView;
  final String defaultSort;
  final double fontScale;
  final String defaultFolder;
  final bool useGlassBlur;

  const RichNotesPrefs({
    this.accentIndex = 0,
    this.defaultGridView = true,
    this.defaultSort = 'updated_desc',
    this.fontScale = 1.0,
    this.defaultFolder = 'General',
    this.useGlassBlur = true,
  });

  Color get accentColor =>
      RichNote.glassAccentColors[accentIndex.clamp(0, RichNote.glassAccentColors.length - 1)];

  static Future<RichNotesPrefs> load() async {
    final p = await SharedPreferences.getInstance();
    return RichNotesPrefs(
      accentIndex: p.getInt(keyAccentIndex) ?? 0,
      defaultGridView: (p.getString(keyDefaultView) ?? 'grid') == 'grid',
      defaultSort: p.getString(keyDefaultSort) ?? 'updated_desc',
      fontScale: p.getDouble(keyFontScale) ?? 1.0,
      defaultFolder: p.getString(keyDefaultFolder) ?? 'General',
      useGlassBlur: p.getBool(keyGlassBlur) ?? true,
    );
  }
}

class RichNotesSettingsScreen extends ConsumerStatefulWidget {
  const RichNotesSettingsScreen({super.key});

  @override
  ConsumerState<RichNotesSettingsScreen> createState() =>
      _RichNotesSettingsScreenState();
}

class _RichNotesSettingsScreenState
    extends ConsumerState<RichNotesSettingsScreen> {
  RichNotesPrefs _prefs = const RichNotesPrefs();
  List<String> _folders = RichNote.defaultFolders;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await RichNotesPrefs.load();
    final folders = await ref.read(richNotesRepositoryProvider).loadFolders();
    if (!mounted) return;
    setState(() {
      _prefs = prefs;
      _folders = folders;
      _loading = false;
    });
  }

  Future<void> _update({
    int? accentIndex,
    bool? defaultGridView,
    String? defaultSort,
    double? fontScale,
    String? defaultFolder,
    bool? useGlassBlur,
  }) async {
    final sp = await SharedPreferences.getInstance();
    if (accentIndex != null) {
      await sp.setInt(RichNotesPrefs.keyAccentIndex, accentIndex);
    }
    if (defaultGridView != null) {
      await sp.setString(
        RichNotesPrefs.keyDefaultView,
        defaultGridView ? 'grid' : 'list',
      );
    }
    if (defaultSort != null) {
      await sp.setString(RichNotesPrefs.keyDefaultSort, defaultSort);
    }
    if (fontScale != null) {
      await sp.setDouble(RichNotesPrefs.keyFontScale, fontScale);
    }
    if (defaultFolder != null) {
      await sp.setString(RichNotesPrefs.keyDefaultFolder, defaultFolder);
    }
    if (useGlassBlur != null) {
      await sp.setBool(RichNotesPrefs.keyGlassBlur, useGlassBlur);
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = _prefs.accentColor;
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textMuted = isDark ? Colors.white60 : const Color(0xFF475569);

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF050811) : const Color(0xFFEAF1FB),
      body: Stack(
        children: [
          Positioned(
            top: -80,
            right: -60,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [accent.withOpacity(0.32), accent.withOpacity(0)],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(isDark ? 0.08 : 0.72),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: Colors.white
                                .withOpacity(isDark ? 0.20 : 0.90),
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
                              onPressed: () => Navigator.pop(context),
                            ),
                            Expanded(
                              child: Text(
                                context.tr(
                                  'U3m Notes Settings',
                                  'إعدادات ملاحظات U3m',
                                ),
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  color: textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : ListView(
                          padding: EdgeInsets.fromLTRB(
                            14,
                            8,
                            14,
                            MediaQuery.of(context).viewPadding.bottom + 24,
                          ),
                          children: [
                            _GlassCard(
                              isDark: isDark,
                              accent: accent,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    context.tr(
                                      'Theme Accent Color',
                                      'لون الثيم المميّز للملاحظات',
                                    ),
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      color: textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 10,
                                    children: List.generate(
                                      RichNote.glassAccentColors.length,
                                      (i) {
                                        final c = RichNote.glassAccentColors[i];
                                        final sel = _prefs.accentIndex == i;
                                        return GestureDetector(
                                          onTap: () => _update(accentIndex: i),
                                          child: Container(
                                            width: 38,
                                            height: 38,
                                            decoration: BoxDecoration(
                                              color: c,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: sel
                                                    ? Colors.white
                                                    : Colors.transparent,
                                                width: 3,
                                              ),
                                              boxShadow: sel
                                                  ? [
                                                      BoxShadow(
                                                        color:
                                                            c.withOpacity(0.60),
                                                        blurRadius: 12,
                                                      ),
                                                    ]
                                                  : null,
                                            ),
                                            child: sel
                                                ? const Icon(
                                                    Icons.check_rounded,
                                                    color: Colors.white,
                                                    size: 20,
                                                  )
                                                : null,
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            _GlassCard(
                              isDark: isDark,
                              accent: accent,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    context.tr(
                                      'Default Layout',
                                      'طريقة العرض الافتراضية',
                                    ),
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      color: textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: ChoiceChip(
                                          avatar: const Icon(
                                            Icons.grid_view_rounded,
                                            size: 16,
                                          ),
                                          label: Text(
                                            context.tr('Grid', 'شبكة'),
                                          ),
                                          selected: _prefs.defaultGridView,
                                          selectedColor: accent,
                                          onSelected: (_) =>
                                              _update(defaultGridView: true),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: ChoiceChip(
                                          avatar: const Icon(
                                            Icons.view_agenda_outlined,
                                            size: 16,
                                          ),
                                          label: Text(
                                            context.tr('List', 'قائمة'),
                                          ),
                                          selected: !_prefs.defaultGridView,
                                          selectedColor: accent,
                                          onSelected: (_) =>
                                              _update(defaultGridView: false),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    context.tr(
                                      'Default Sort Order',
                                      'الترتيب الافتراضي',
                                    ),
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      color: textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    children: [
                                      (
                                        'updated_desc',
                                        context.tr('Newest', 'الأحدث')
                                      ),
                                      (
                                        'updated_asc',
                                        context.tr('Oldest', 'الأقدم')
                                      ),
                                      (
                                        'title',
                                        context.tr('Title A–Z', 'العنوان')
                                      ),
                                    ].map((e) {
                                      return ChoiceChip(
                                        label: Text(e.$2),
                                        selected: _prefs.defaultSort == e.$1,
                                        selectedColor: accent,
                                        onSelected: (_) =>
                                            _update(defaultSort: e.$1),
                                      );
                                    }).toList(),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            _GlassCard(
                              isDark: isDark,
                              accent: accent,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    context.tr(
                                      'Card Font Size',
                                      'حجم الخط في بطاقات الملاحظات',
                                    ),
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      color: textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    children: [
                                      (0.9, context.tr('Small', 'صغير')),
                                      (1.0, context.tr('Normal', 'عادي')),
                                      (1.15, context.tr('Large', 'كبير')),
                                      (1.3, context.tr('X-Large', 'كبير جداً')),
                                    ].map((e) {
                                      return ChoiceChip(
                                        label: Text(e.$2),
                                        selected:
                                            (_prefs.fontScale - e.$1).abs() <
                                                0.04,
                                        selectedColor: accent,
                                        onSelected: (_) =>
                                            _update(fontScale: e.$1),
                                      );
                                    }).toList(),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    context.tr(
                                      'Default Folder for New Notes',
                                      'المجلد الافتراضي للملاحظات الجديدة',
                                    ),
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      color: textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: _folders.map((f) {
                                      return ChoiceChip(
                                        label: Text(f),
                                        selected: _prefs.defaultFolder == f,
                                        selectedColor: accent,
                                        onSelected: (_) =>
                                            _update(defaultFolder: f),
                                      );
                                    }).toList(),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            _GlassCard(
                              isDark: isDark,
                              accent: accent,
                              child: SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                value: _prefs.useGlassBlur,
                                activeColor: accent,
                                title: Text(
                                  context.tr(
                                    'Frosted Glass Blur',
                                    'تأثير التعتيم الزجاجي (Blur)',
                                  ),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: textPrimary,
                                  ),
                                ),
                                subtitle: Text(
                                  context.tr(
                                    'Turn off for maximum smoothness on older devices',
                                    'أوقفه لأقصى سلاسة وتوفير بطارية على الأجهزة الأقدم',
                                  ),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: textMuted,
                                  ),
                                ),
                                onChanged: (v) => _update(useGlassBlur: v),
                              ),
                            ),
                            const SizedBox(height: 10),
                            _GlassCard(
                              isDark: isDark,
                              accent: const Color(0xFFF59E0B),
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF08A),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(
                                    Icons.sticky_note_2_rounded,
                                    color: Color(0xFFD97706),
                                  ),
                                ),
                                title: Text(
                                  context.tr(
                                    'Sticky Notes Settings',
                                    'إعدادات Sticky Notes',
                                  ),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: textPrimary,
                                  ),
                                ),
                                subtitle: Text(
                                  context.tr(
                                    'Colors, permissions & floating yellow notes',
                                    'الألوان والصلاحيات والأوراق اللاصقة العائمة',
                                  ),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: textMuted,
                                  ),
                                ),
                                trailing: Icon(
                                  Icons.chevron_right_rounded,
                                  color: textMuted,
                                ),
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const StickyNotesScreen(),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassCard extends StatelessWidget {
  final bool isDark;
  final Color accent;
  final Widget child;
  const _GlassCard({
    required this.isDark,
    required this.accent,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: (isDark ? const Color(0xFF0F172A) : Colors.white)
                .withOpacity(isDark ? 0.62 : 0.78),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: Colors.white.withOpacity(isDark ? 0.18 : 0.92),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
