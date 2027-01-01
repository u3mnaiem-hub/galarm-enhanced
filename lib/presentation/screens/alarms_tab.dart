import 'dart:async';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../../l10n/tr.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/platform/native_sticky_note_channel.dart';
import '../../domain/entities/alarm.dart';
import '../../domain/services/recurrence_calculator.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import 'alarm_chat_screen.dart';
import 'alarm_editor_screen.dart';
import 'alarm_history_screen.dart';
import 'calendar_alarms_screen.dart';
import 'rich_notes_screen.dart';
import 'sticky_notes_screen.dart';
import 'help_screen.dart';

class AlarmsTab extends ConsumerStatefulWidget {
  const AlarmsTab({super.key});

  @override
  ConsumerState<AlarmsTab> createState() => _AlarmsTabState();
}

class _AlarmsTabState extends ConsumerState<AlarmsTab>
    with WidgetsBindingObserver {
  AlarmType? _filterType; // null = All
  String _filterTag = ''; // '' = All tags
  bool _showSearch = false;
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  Timer? _countdownTimer;
  final ScrollController _filterScrollCtrl = ScrollController();
  Timer? _filterAutoScrollTimer;
  Timer? _filterResumeTimer;
  bool _filterUserInteracting = false;
  bool _filterScrollForward = true;
  bool _fullScreenOk = true;
  bool _overlayOk = true;
  bool _bannerDismissed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(_checkDisplayPermissions);
    _countdownTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
    _filterAutoScrollTimer = Timer.periodic(const Duration(milliseconds: 45), (_) {
      if (!mounted ||
          _filterUserInteracting ||
          !_filterScrollCtrl.hasClients ||
          !ref.read(filterAutoScrollEnabledProvider)) {
        return;
      }
      final maxScroll = _filterScrollCtrl.position.maxScrollExtent;
      if (maxScroll <= 4) return;
      final current = _filterScrollCtrl.offset;
      if (_filterScrollForward) {
        if (current + 1.0 >= maxScroll) {
          _filterScrollForward = false;
          _filterScrollCtrl.jumpTo(maxScroll);
        } else {
          _filterScrollCtrl.jumpTo(current + 1.0);
        }
      } else {
        if (current - 1.0 <= 0) {
          _filterScrollForward = true;
          _filterScrollCtrl.jumpTo(0);
        } else {
          _filterScrollCtrl.jumpTo(current - 1.0);
        }
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _filterAutoScrollTimer?.cancel();
    _filterResumeTimer?.cancel();
    _filterScrollCtrl.dispose();
    _searchCtrl.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _toggleQuickLanguage() async {
    final nextCode = context.isAr ? 'en' : 'ar';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('locale_code', nextCode);
    ref.read(localeProvider.notifier).state = Locale(nextCode);
  }

  Future<void> _toggleQuickDarkMode() async {
    final isCurrentlyDark = Theme.of(context).brightness == Brightness.dark;
    final nextMode = isCurrentlyDark ? ThemeMode.light : ThemeMode.dark;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_mode', nextMode == ThemeMode.dark ? 'dark' : 'light');
    ref.read(themeModeProvider.notifier).state = nextMode;
  }

  String _formatCountdown(BuildContext context, DateTime nextUtc) {
    final nowUtc = DateTime.now().toUtc();
    final diff = nextUtc.difference(nowUtc);
    if (diff.isNegative) return '';
    final totalMin = diff.inMinutes < 1 ? 1 : diff.inMinutes;
    final days = totalMin ~/ (60 * 24);
    final hours = (totalMin % (60 * 24)) ~/ 60;
    final mins = totalMin % 60;
    if (context.isAr) {
      if (days > 0) return 'يرن بعد $days يوم و $hours س';
      if (hours > 0 && mins > 0) return 'يرن بعد $hours س و $mins د';
      if (hours > 0) return 'يرن بعد $hours ساعة';
      return 'يرن بعد $mins دقيقة';
    } else {
      if (days > 0) return 'In ${days}d ${hours}h';
      if (hours > 0 && mins > 0) return 'In ${hours}h ${mins}m';
      if (hours > 0) return 'In ${hours}h';
      return 'In ${mins}m';
    }
  }

  String _labelForTag(BuildContext context, String tag) {
    switch (tag) {
      case 'medicine':
        return context.tr('Medicine', 'دواء');
      case 'work':
        return context.tr('Work', 'عمل');
      case 'worship':
        return context.tr('Worship', 'عبادات');
      case 'appointments':
        return context.tr('Appointments', 'مواعيد');
      default:
        return '';
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkDisplayPermissions();
    }
  }

  Future<void> _checkDisplayPermissions() async {
    try {
      final native = ref.read(nativeAlarmChannelProvider);
      final fs = await native.canUseFullScreenIntent();
      final ov = await native.canDrawOverlays();
      if (mounted) {
        setState(() {
          _fullScreenOk = fs;
          _overlayOk = ov;
        });
      }
    } catch (_) {}
  }

  Future<void> _showQuickTimerSheet(BuildContext context) async {
    Future<void> startTimer(int mins) async {
      final nowLocal = DateTime.now();
      final target = nowLocal.add(Duration(minutes: mins));
      String tzId = 'Africa/Cairo';
      try {
        tzId = await FlutterTimezone.getLocalTimezone();
      } catch (_) {}
      final alarm = Alarm(
        id: 'quick_timer_${const Uuid().v4()}',
        ownerId: ref.read(currentUserIdProvider),
        title: context.tr('Quick Timer ($mins min)', 'مؤقّت سريع ($mins دقيقة)'),
        startAtUtc: target.toUtc(),
        creatorTimezoneId: tzId,
        ringtoneUri: ref.read(defaultRingtoneUriProvider),
        type: AlarmType.personal,
        state: AlarmState.upcoming,
        isEnabled: true,
        updatedAtUtc: DateTime.now().toUtc(),
      );
      await ref.read(alarmRepositoryProvider).saveAlarm(alarm);
      if (context.mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Timer set for $mins minutes ✓',
                'تم ضبط مؤقّت سريع بعد $mins دقيقة ✓',
              ),
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }

    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.tr('Quick Timers (1-Tap)', 'المؤقّت السريع (بلمسة واحدة)'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [5, 10, 15, 30, 45, 60]
                    .map(
                      (m) => FilledButton.tonalIcon(
                        onPressed: () => startTimer(m),
                        icon: const Icon(Icons.timer_outlined, size: 18),
                        label: Text(
                          context.tr('$m min', '$m دقيقة'),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    Alarm alarm,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('Delete Alarm', 'حذف المنبه')),
        content: Text(
          context.tr(
            'Are you sure you want to delete "${alarm.title}"?',
            'هل أنت متأكد من حذف المنبه "${alarm.title}"؟',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(context.tr('Cancel', 'إلغاء')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(context.tr('Delete', 'حذف')),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(alarmRepositoryProvider).deleteAlarm(alarm.id);
    }
  }

  Future<void> _askDeleteAfterStopOrDone(
    BuildContext context,
    Alarm alarm, {
    required bool isDoneAction,
  }) async {
    final isQuickTimer = alarm.id.startsWith('quick_timer_') ||
        alarm.title.startsWith('Quick Timer (') ||
        alarm.title.startsWith('مؤقّت سريع (');
    if (isQuickTimer && !alarm.repeatRule.isRecurring) {
      // Quick timers already auto-delete on Done
      return;
    }
    if (!context.mounted) return;
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('Delete Alarm?', 'هل تريد حذف المنبّه؟')),
        content: Text(
          isDoneAction
              ? context.tr(
                  'Marked "${alarm.title}" as Done. Do you want to delete it from the list?',
                  'تم إنهاء المنبّه «${alarm.title}». هل تريد حذفه من القائمة أم الإبقاء عليه؟',
                )
              : context.tr(
                  'Turned off "${alarm.title}". Do you want to delete it from the list?',
                  'تم إغلاق المنبّه «${alarm.title}». هل تريد حذفه من القائمة أم الإبقاء عليه؟',
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(context.tr('Keep', 'الإبقاء عليه')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(context.tr('Delete', 'حذف المنبّه')),
          ),
        ],
      ),
    );
    if (shouldDelete == true) {
      await ref.read(alarmRepositoryProvider).deleteAlarm(alarm.id);
    }
  }

  /// Shown when turning off a daily-repeating alarm: offers 3 clear choices:
  /// 1) Pause for 1 day (skip next occurrence, auto-resumes tomorrow)
  /// 2) Keep off until turned back on manually ("استكمال بعد الإيقاف")
  /// 3) Delete permanently ("حذف دائم")
  Future<void> _handleDailyAlarmTurnOff(
    BuildContext context,
    Alarm alarm,
  ) async {
    if (!context.mounted) return;
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        titlePadding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
        contentPadding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
        title: Text(
          context.tr('Turn Off Repeating Alarm', 'إيقاف المنبّه المتكرر'),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr(
                'Choose how to stop "${alarm.title}":',
                'اختر طريقة إيقاف المنبّه «${alarm.title}»:',
              ),
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: () => Navigator.of(ctx).pop('pause_one_day'),
              icon: const Icon(Icons.skip_next_rounded, size: 19),
              label: Text(
                context.tr('Pause for 1 Day', 'إيقاف ليوم'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(ctx).pop('resume_after_off'),
              icon: const Icon(Icons.pause_circle_outline_rounded, size: 19),
              label: Text(
                context.tr('Resume After Turning On', 'استكمال بعد الإيقاف'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(ctx).pop('delete_forever'),
              icon: const Icon(Icons.delete_forever_rounded, size: 19),
              label: Text(
                context.tr('Delete Permanently', 'حذف دائم'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );

    if (choice == null) return;
    final repo = ref.read(alarmRepositoryProvider);
    if (choice == 'pause_one_day') {
      await repo.skipNextOccurrence(alarm);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Paused "${alarm.title}" for today (will resume on next scheduled day) ✓',
                'تم إيقاف «${alarm.title}» لهذا اليوم وسيعمل تلقائياً في الموعد القادم ✓',
              ),
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } else if (choice == 'resume_after_off') {
      await repo.saveAlarm(
        alarm.copyWith(
          isEnabled: false,
          state: AlarmState.archived,
        ),
      );
    } else if (choice == 'delete_forever') {
      await repo.deleteAlarm(alarm.id);
    }
  }

  Color _accentForAlarm(Alarm alarm, ColorScheme cs, bool isMissed) {
    if (isMissed) return const Color(0xFFDC2626);
    if (!alarm.isEnabled) return cs.outline;
    switch (alarm.type) {
      case AlarmType.group:
        return AppTheme.groupTeal;
      case AlarmType.buddy:
        return AppTheme.buddyPurple;
      case AlarmType.personal:
        return cs.primary;
    }
  }

  IconData _iconForType(AlarmType type) {
    switch (type) {
      case AlarmType.group:
        return Icons.groups_rounded;
      case AlarmType.buddy:
        return Icons.people_alt_rounded;
      case AlarmType.personal:
        return Icons.person_rounded;
    }
  }

  String _labelForType(BuildContext context, AlarmType type) {
    switch (type) {
      case AlarmType.group:
        return context.tr('GROUP', 'مجموعة');
      case AlarmType.buddy:
        return context.tr('BUDDY', 'صديق');
      case AlarmType.personal:
        return context.tr('PERSONAL', 'شخصي');
    }
  }

  @override
  Widget build(BuildContext context) {
    final alarmsAsync = ref.watch(alarmsStreamProvider);
    final use24h = ref.watch(use24HourFormatProvider);
    final vacationMode = ref.watch(vacationModeProvider);
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        flexibleSpace: AppTheme.appBarFlexibleSpaceOf(context),
        toolbarHeight: 96,
        automaticallyImplyLeading: false,
        titleSpacing: 0,
        title: Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Right Column: [Timer, Calendar] on top, [Language] on bottom
                SizedBox(
                  width: 96,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(minWidth: 38, minHeight: 36),
                            padding: EdgeInsets.zero,
                            icon: const Icon(Icons.timer_outlined, size: 22),
                            tooltip: context.tr('Quick Timers', 'المؤقّت السريع'),
                            onPressed: () => _showQuickTimerSheet(context),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(minWidth: 38, minHeight: 36),
                            padding: EdgeInsets.zero,
                            icon: const Icon(Icons.calendar_month_rounded, size: 22),
                            tooltip: context.tr('Calendar View', 'تقويم المنبّهات'),
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const CalendarAlarmsScreen(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(minWidth: 38, minHeight: 34),
                        padding: EdgeInsets.zero,
                        tooltip: context.tr('Switch Language (AR / EN)', 'تبديل اللغة (عربي / إنجليزي)'),
                        onPressed: _toggleQuickLanguage,
                        icon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.language_rounded, size: 19),
                            const SizedBox(width: 3),
                            Text(
                              context.isAr ? 'EN' : 'ع',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Theme.of(context).appBarTheme.foregroundColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                // Center: Original full-size 74x74 Logo centered BOTH horizontally & vertically
                Expanded(
                  child: Center(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: const Color(0xFFFDE047).withOpacity(0.65),
                          width: 1.4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.75),
                            blurRadius: 16,
                            spreadRadius: 2.0,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(
                          'assets/images/u3m_header_logo.png',
                          width: 74,
                          height: 74,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                ),
                // Left Column: [Search, Help] on top, [Dark Mode] on bottom
                SizedBox(
                  width: 96,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(minWidth: 38, minHeight: 36),
                            padding: EdgeInsets.zero,
                            icon: Icon(
                              _showSearch
                                  ? Icons.search_off_rounded
                                  : Icons.search_rounded,
                              size: 22,
                            ),
                            tooltip: context.tr('Search alarms', 'بحث في المنبهات'),
                            onPressed: () {
                              setState(() {
                                _showSearch = !_showSearch;
                                if (!_showSearch) {
                                  _searchCtrl.clear();
                                  _searchQuery = '';
                                }
                              });
                            },
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(minWidth: 38, minHeight: 36),
                            padding: EdgeInsets.zero,
                            icon: const Icon(Icons.help_outline_rounded, size: 22),
                            tooltip: context.tr(
                              'Help & Features Guide',
                              'المساعدة ودليل المميزات',
                            ),
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => const HelpScreen()),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(minWidth: 38, minHeight: 34),
                        padding: EdgeInsets.zero,
                        tooltip: context.tr('Toggle Dark Mode', 'الوضع الليلي / النهاري'),
                        onPressed: _toggleQuickDarkMode,
                        icon: Icon(
                          isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: AppTheme.wrapBodyWithGradient(
        context,
        Column(
          children: [
          // Dedicated prominent row for U3m Notes & Sticky Notes
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const RichNotesScreen(),
                          ),
                        );
                      },
                      child: Ink(
                        height: 58,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFF0284C7),
                              Color(0xFF0EA5E9),
                              Color(0xFF2563EB),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.55),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0284C7).withOpacity(0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.22),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.auto_stories_rounded,
                                color: Colors.white,
                                size: 17,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: AlignmentDirectional.centerStart,
                                    child: Text(
                                      'U3m Notes',
                                      maxLines: 1,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: AlignmentDirectional.centerStart,
                                    child: Text(
                                      context.tr(
                                        'Notes & Lists',
                                        'ملاحظات وقوائم',
                                      ),
                                      maxLines: 1,
                                      style: TextStyle(
                                        color: Colors.white.withOpacity(0.92),
                                        fontSize: 9.8,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const StickyNotesScreen(),
                          ),
                        );
                      },
                      child: Ink(
                        height: 58,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFFD97706),
                              Color(0xFFF59E0B),
                              Color(0xFFEAB308),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: const Color(0xFFFFF8C4).withOpacity(0.92),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFD97706).withOpacity(0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.45),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.sticky_note_2_rounded,
                                color: Color(0xFF3B2800),
                                size: 17,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: AlignmentDirectional.centerStart,
                                    child: Text(
                                      'Sticky Notes',
                                      maxLines: 1,
                                      style: TextStyle(
                                        color: Color(0xFF1F1600),
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: AlignmentDirectional.centerStart,
                                    child: Text(
                                      context.tr(
                                        'Notes & Settings',
                                        'الملاحظات والإعدادات',
                                      ),
                                      maxLines: 1,
                                      style: TextStyle(
                                        color: const Color(0xFF1F1600)
                                            .withOpacity(0.85),
                                        fontSize: 9.8,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (vacationMode)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD97706)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.beach_access_rounded, color: Color(0xFFB45309), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.tr(
                        'Vacation Mode is ON — all alarms are paused.',
                        'وضع الإجازة مفعّل — جميع المنبّهات متوقفة مؤقتاً.',
                      ),
                      style: const TextStyle(
                        color: Color(0xFF78350F),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      backgroundColor: const Color(0xFFD97706),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () async {
                      await ref.read(alarmRepositoryProvider).setVacationMode(false);
                      ref.read(vacationModeProvider.notifier).state = false;
                    },
                    child: Text(
                      context.tr('Resume', 'استئناف'),
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          if (_showSearch)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: TextField(
                controller: _searchCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: context.tr('Search by alarm name or note...', 'ابحث باسم المنبّه أو الملاحظة...'),
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                ),
                onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
              ),
            ),
          if (!_bannerDismissed && (!_fullScreenOk || !_overlayOk))
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFF59E0B)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.fullscreen_rounded,
                    color: Color(0xFFB45309),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      !_fullScreenOk
                          ? context.tr(
                              'Enable Full-Screen Alerts so alarms show over lock screen.',
                              'فعّل إذن «إشعارات ملء الشاشة» ليظهر المنبّه كاملاً فوق شاشة القفل.',
                            )
                          : context.tr(
                              'Enable "Appear on top" for reliable full-screen alarm display.',
                              'فعّل إذن «الظهور فوق التطبيقات» لضمان فتح شاشة المنبّه الكاملة.',
                            ),
                      style: const TextStyle(
                        color: Color(0xFF78350F),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  TextButton(
                    style: TextButton.styleFrom(
                      backgroundColor: const Color(0xFFD97706),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () {
                      final native = ref.read(nativeAlarmChannelProvider);
                      if (!_fullScreenOk) {
                        native.openFullScreenIntentSettings();
                      } else {
                        native.openOverlaySettings();
                      }
                    },
                    child: Text(
                      context.tr('Enable', 'تفعيل'),
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 16, color: Color(0xFF92400E)),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => setState(() => _bannerDismissed = true),
                  ),
                ],
              ),
            ),
          // Filter bar (optional ping-pong auto-scroll controllable from Settings)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: Listener(
              onPointerDown: (_) {
                _filterUserInteracting = true;
                _filterResumeTimer?.cancel();
              },
              onPointerUp: (_) {
                _filterResumeTimer?.cancel();
                _filterResumeTimer = Timer(const Duration(milliseconds: 2200), () {
                  _filterUserInteracting = false;
                });
              },
              onPointerCancel: (_) {
                _filterResumeTimer?.cancel();
                _filterResumeTimer = Timer(const Duration(milliseconds: 2200), () {
                  _filterUserInteracting = false;
                });
              },
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: SingleChildScrollView(
                  controller: _filterScrollCtrl,
                  scrollDirection: Axis.horizontal,
                  child: Row(
                  children: [
                        _FilterPill(
                          label: context.tr('All', 'الكل'),
                          selected: _filterType == null && _filterTag.isEmpty,
                          color: cs.primary,
                          fixedBgColor: Colors.black,
                          onTap: () => setState(() {
                            _filterType = null;
                            _filterTag = '';
                          }),
                        ),
                        const SizedBox(width: 8),
                        _FilterPill(
                          label: context.tr('Personal', 'شخصي'),
                          icon: Icons.person_outline,
                          selected: _filterType == AlarmType.personal,
                          color: cs.primary,
                          onTap: () =>
                              setState(() => _filterType = AlarmType.personal),
                        ),
                        const SizedBox(width: 8),
                        _FilterPill(
                          label: context.tr('Groups', 'مجموعات'),
                          icon: Icons.groups_outlined,
                          selected: _filterType == AlarmType.group,
                          color: AppTheme.groupTeal,
                          onTap: () => setState(() => _filterType = AlarmType.group),
                        ),
                        const SizedBox(width: 8),
                        _FilterPill(
                          label: context.tr('Buddy', 'صديق'),
                          icon: Icons.people_outline,
                          selected: _filterType == AlarmType.buddy,
                          color: AppTheme.buddyPurple,
                          onTap: () => setState(() => _filterType = AlarmType.buddy),
                        ),
                        const SizedBox(width: 8),
                        for (final tag in const [
                          ('medicine', 'Medicine', 'دواء'),
                          ('work', 'Work', 'عمل'),
                          ('worship', 'Worship', 'عبادات'),
                          ('appointments', 'Appointments', 'مواعيد'),
                        ]) ...[
                          _FilterPill(
                            label: context.tr(tag.$2, tag.$3),
                            icon: Icons.label_outline_rounded,
                            selected: _filterTag == tag.$1,
                            color: cs.secondary,
                          onTap: () => setState(
                            () => _filterTag = _filterTag == tag.$1 ? '' : tag.$1,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                  ],
                ),
              ),
            ),
          ),
          ),
          Expanded(
            child: alarmsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(': $e')),
              data: (allAlarms) {
                final alarms = allAlarms.where((a) {
                  // Hide Adhan/prayer alarms from "All" and other tabs; show them ONLY in "Worship" (عبادات)
                  final isPrayerAlarm = a.id.startsWith('prayer_');
                  if (isPrayerAlarm && _filterTag != 'worship' && _searchQuery.isEmpty) {
                    return false;
                  }
                  if (_filterType != null && a.type != _filterType) return false;
                  if (_filterTag.isNotEmpty &&
                      a.snoozeConfig.categoryTag != _filterTag) {
                    return false;
                  }
                  if (_searchQuery.isNotEmpty) {
                    final hay = '${a.title} ${a.notes}'.toLowerCase();
                    if (!hay.contains(_searchQuery)) return false;
                  }
                  return true;
                }).toList();

                if (alarms.isEmpty) {
                  final hasActiveFilter = _filterType != null ||
                      _filterTag.isNotEmpty ||
                      _searchQuery.isNotEmpty;
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            hasActiveFilter
                                ? Icons.filter_alt_off_rounded
                                : Icons.alarm_add_rounded,
                            size: 56,
                            color: cs.primary.withOpacity(0.45),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            hasActiveFilter && allAlarms.isNotEmpty
                                ? context.tr(
                                    'No alarms match this filter (${allAlarms.length} alarms hidden).',
                                    'لا توجد منبهات في هذا التصنيف (لديك ${allAlarms.length} منبّه مخفي بالفلتر).',
                                  )
                                : context.tr(
                                    'No alarms yet. Tap + to create one.',
                                    'لا توجد منبهات بعد. اضغط + لإضافة منبه.',
                                  ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                          if (hasActiveFilter && allAlarms.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            FilledButton.tonalIcon(
                              onPressed: () {
                                setState(() {
                                  _filterType = null;
                                  _filterTag = '';
                                  _searchCtrl.clear();
                                  _searchQuery = '';
                                  _showSearch = false;
                                });
                              },
                              icon: const Icon(Icons.visibility_rounded, size: 18),
                              label: Text(
                                context.tr(
                                  'Show All Alarms',
                                  'إلغاء الفلتر وإظهار كل المنبهات',
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 118),
                  itemCount: alarms.length,
                  itemBuilder: (context, index) {
                    final alarm = alarms[index];
                    final nextUtc =
                        RecurrenceCalculator.computeNextFireUtc(alarm) ??
                            alarm.startAtUtc;
                    final localTime = nextUtc.toLocal();
                    final isHourly =
                        alarm.repeatRule.frequency == RepeatFrequency.hourly ||
                            (alarm.repeatRule.frequency ==
                                    RepeatFrequency.custom &&
                                alarm.repeatRule.customUnit ==
                                    CustomRepeatUnit.hours);
                    final displayTime =
                        isHourly ? localTime : alarm.startAtUtc.toLocal();
                    final fmt = context.df(use24h ? 'HH:mm' : 'hh:mm a');
                    final dayNameFmt = context.df(context.isAr ? 'EEEE' : 'EEE');
                    final compactDateStr =
                        '${dayNameFmt.format(localTime)} ${localTime.year % 100}/${localTime.month}/${localTime.day}';
                    final isMissed = alarm.state == AlarmState.missed;
                    final accent = _accentForAlarm(alarm, cs, isMissed);

                    final titleLen = alarm.title.trim().length;
                    final double dynamicTitleSize = titleLen <= 20
                        ? 14.0
                        : (titleLen <= 34 ? 12.6 : 11.4);
                    final cardGrad = AppTheme.cardGradientOf(context);
                    final isGlass = AppTheme.isGlassOf(context);
                    final glassDeco = AppTheme.glassCardDecorationOf(
                      context,
                      radius: 20.0,
                    );

                    final cardContent = Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(20.0),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20.0),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => AlarmEditorScreen(existing: alarm),
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(19.0),
                          child: Container(
                            decoration: BoxDecoration(
                              border: isGlass
                                  ? null
                                  : BorderDirectional(
                                      start: BorderSide(
                                        color: accent,
                                        width: 4.5,
                                      ),
                                    ),
                            ),
                            padding: isGlass
                                ? const EdgeInsets.symmetric(
                                    horizontal: 16.0,
                                    vertical: 14.0,
                                  )
                                : const EdgeInsets.fromLTRB(10, 8, 10, 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Row 1: Time pill + Full-width Alarm Title (uses the entire width!)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: isGlass
                                          ? BoxDecoration(
                                              color: isDark
                                                  ? Colors.white.withOpacity(0.08)
                                                  : const Color(0xFFE2ECF7).withOpacity(0.65),
                                              borderRadius: BorderRadius.circular(10),
                                              border: Border.all(
                                                color: isDark
                                                    ? const Color(0xFFBAE6FD).withOpacity(0.45)
                                                    : const Color(0xFF94A3B8).withOpacity(0.55),
                                                width: 1.2,
                                              ),
                                            )
                                          : BoxDecoration(
                                              gradient: alarm.isEnabled
                                                  ? LinearGradient(
                                                      colors: [
                                                        accent.withOpacity(
                                                            isDark ? 0.35 : 0.16),
                                                        accent.withOpacity(
                                                            isDark ? 0.20 : 0.08),
                                                      ],
                                                      begin: Alignment.topLeft,
                                                      end: Alignment.bottomRight,
                                                    )
                                                  : null,
                                              color: alarm.isEnabled
                                                  ? null
                                                  : cs.surfaceContainerHighest,
                                              borderRadius:
                                                  BorderRadius.circular(9),
                                            ),
                                        child: Text(
                                          fmt.format(displayTime),
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                            color: isGlass
                                                ? (isDark
                                                    ? Colors.black
                                                    : const Color(0xFF111827))
                                                : (isMissed
                                                    ? const Color(0xFFDC2626)
                                                    : (alarm.isEnabled
                                                        ? (isDark
                                                            ? Colors.white
                                                            : accent)
                                                        : cs.outline)),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.only(top: 2),
                                          child: Text(
                                            alarm.title,
                                            softWrap: true,
                                            style: TextStyle(
                                              fontSize: dynamicTitleSize,
                                              height: 1.25,
                                              fontWeight: FontWeight.w700,
                                              color: isDark
                                                  ? Colors.white
                                                  : (isGlass
                                                      ? const Color(0xFF111827)
                                                      : (alarm.isEnabled
                                                          ? cs.onSurface
                                                          : cs.onSurfaceVariant)),
                                              shadows: isDark
                                                  ? [
                                                      Shadow(
                                                        color: Colors.black
                                                            .withOpacity(0.85),
                                                        offset: const Offset(0, 1.5),
                                                        blurRadius: 4,
                                                      ),
                                                    ]
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  // Row 2: Compact Date on Right (under Time, above Type) + Notes + Done + Switch
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      Text(
                                        compactDateStr,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: isGlass
                                              ? (isDark
                                                  ? Colors.black87
                                                  : const Color(0xFF374151))
                                              : cs.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: alarm.notes.isNotEmpty
                                            ? Text(
                                                alarm.notes,
                                                softWrap: true,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  height: 1.25,
                                                  color: isGlass
                                                      ? (isDark
                                                          ? Colors.black87
                                                          : const Color(0xFF374151))
                                                      : cs.onSurfaceVariant,
                                                ),
                                              )
                                            : const SizedBox.shrink(),
                                      ),
                                      const SizedBox(width: 6),
                                      _ActionChipButton(
                                        icon: Icons.check_circle_outline,
                                        label: context.tr('Done', 'تم'),
                                        color: const Color(0xFF059669),
                                        bold: true,
                                        onTap: () async {
                                          await ref
                                              .read(alarmRepositoryProvider)
                                              .markOccurrenceDone(alarm);
                                          if (context.mounted) {
                                            await _askDeleteAfterStopOrDone(
                                              context,
                                              alarm,
                                              isDoneAction: true,
                                            );
                                          }
                                        },
                                      ),
                                      SizedBox(
                                        height: 24,
                                        width: 42,
                                        child: Transform.scale(
                                          scale: 0.72,
                                          child: Switch(
                                            value: alarm.isEnabled,
                                            activeColor: Colors.white,
                                            activeTrackColor:
                                                const Color(0xFF16A34A),
                                            inactiveThumbColor: Colors.white,
                                            inactiveTrackColor:
                                                const Color(0xFF94A3B8),
                                            onChanged: (val) async {
                                              if (!val &&
                                                  alarm.repeatRule.isRecurring) {
                                                await _handleDailyAlarmTurnOff(
                                                  context,
                                                  alarm,
                                                );
                                                return;
                                              }
                                              await ref
                                                  .read(alarmRepositoryProvider)
                                                  .saveAlarm(
                                                    alarm.copyWith(
                                                      isEnabled: val,
                                                      state: val
                                                          ? AlarmState.upcoming
                                                          : AlarmState.archived,
                                                    ),
                                                  );
                                              if (!val && context.mounted) {
                                                await _askDeleteAfterStopOrDone(
                                                  context,
                                                  alarm,
                                                  isDoneAction: false,
                                                );
                                              }
                                            },
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  // Row 3+: Dynamic Wrap so ALL badges & action buttons fit without clipping!
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 5,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: accent.withOpacity(
                                              isDark ? 0.25 : 0.13),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              _iconForType(alarm.type),
                                              size: 12,
                                              color: isDark
                                                  ? Colors.white
                                                  : accent,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              _labelForType(
                                                  context, alarm.type),
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                                color: isDark
                                                    ? Colors.white
                                                    : accent,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (alarm.type != AlarmType.personal &&
                                          alarm.participants.isNotEmpty)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: cs.surfaceContainerHighest
                                                .withOpacity(0.8),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            alarm.participants
                                                .map((p) => p.displayName)
                                                .take(2)
                                                .join(', ') +
                                                (alarm.participants.length > 2
                                                    ? ' +${alarm.participants.length - 2}'
                                                    : ''),
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                              color: cs.onSurfaceVariant,
                                            ),
                                          ),
                                        ),
                                      if (alarm.repeatRule.isRecurring)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: cs.secondaryContainer
                                                .withOpacity(0.75),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            context.trLabel(
                                              alarm.repeatRule.displayLabel,
                                            ),
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                              color: cs.onSecondaryContainer,
                                            ),
                                          ),
                                        ),
                                      if (alarm.snoozeConfig.categoryTag.isNotEmpty)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: cs.secondaryContainer,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            _labelForTag(context, alarm.snoozeConfig.categoryTag),
                                            style: TextStyle(
                                              color: cs.onSecondaryContainer,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      if (alarm.snoozeConfig.preAlarmMinutes > 0)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.teal.withOpacity(0.14),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            context.tr(
                                              '-${alarm.snoozeConfig.preAlarmMinutes}m',
                                              'قبل ${alarm.snoozeConfig.preAlarmMinutes}د',
                                            ),
                                            style: const TextStyle(
                                              color: Color(0xFF0F766E),
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      if (alarm.snoozeConfig.wakeChallenge != 'none')
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.amber.withOpacity(0.20),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            alarm.snoozeConfig.wakeChallenge == 'math'
                                                ? context.tr('Math', 'حساب')
                                                : context.tr('Shake', 'هزّ'),
                                            style: const TextStyle(
                                              color: Color(0xFF92400E),
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      if (isMissed)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.red.withOpacity(0.14),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            context.tr('MISSED', 'فائت'),
                                            style: const TextStyle(
                                              color: Color(0xFFDC2626),
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      // Action chips raised directly into the compact row (Edit removed; tap card to edit)
                                      _ActionChipButton(
                                        icon: Icons.delete_outline,
                                        label: context.tr('Delete', 'حذف'),
                                        color: const Color(0xFFDC2626),
                                        onTap: () =>
                                            _confirmDelete(context, alarm),
                                      ),
                                      _ActionChipButton(
                                        icon: Icons.history,
                                        label: context.tr('History', 'السجل'),
                                        color: cs.secondary,
                                        onTap: () => Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => AlarmHistoryScreen(
                                              alarm: alarm,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (alarm.type != AlarmType.personal)
                                        _ActionChipButton(
                                          icon: Icons.chat_bubble_outline,
                                          label: context.tr('Chat', 'محادثة'),
                                          color: alarm.type == AlarmType.buddy
                                              ? AppTheme.buddyPurple
                                              : AppTheme.groupTeal,
                                          onTap: () =>
                                              Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) => AlarmChatScreen(
                                                alarm: alarm,
                                              ),
                                            ),
                                          ),
                                        ),
                                      if (alarm.isEnabled)
                                        _ActionChipButton(
                                          icon: Icons.more_time_rounded,
                                          label: context.tr('+15m', '+15د'),
                                          color: const Color(0xFFD97706),
                                          onTap: () async {
                                            await ref
                                                .read(alarmRepositoryProvider)
                                                .delayAlarmByMinutes(alarm, 15);
                                            if (context.mounted) {
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    context.tr(
                                                      'Delayed "${alarm.title}" by 15 min',
                                                      'تم تأجيل "${alarm.title}" 15 دقيقة',
                                                    ),
                                                  ),
                                                  duration: const Duration(seconds: 2),
                                                ),
                                              );
                                            }
                                          },
                                        ),
                                      if (alarm.isEnabled &&
                                          alarm.repeatRule.isRecurring)
                                        _ActionChipButton(
                                          icon: Icons.skip_next_rounded,
                                          label: context.tr('Skip', 'تخطي'),
                                          color: const Color(0xFF6366F1),
                                          onTap: () async {
                                            await ref
                                                .read(alarmRepositoryProvider)
                                                .skipNextOccurrence(alarm);
                                            if (context.mounted) {
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    context.tr(
                                                      'Skipped next occurrence of "${alarm.title}"',
                                                      'تم تخطي الموعد القادم لمنبّه "${alarm.title}"',
                                                    ),
                                                  ),
                                                  duration: const Duration(seconds: 2),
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
                      );

                    return RepaintBoundary(
                      child: Container(
                        margin: EdgeInsets.only(bottom: isGlass ? 12.0 : 9.0),
                        decoration: (isGlass && glassDeco != null)
                            ? glassDeco
                            : BoxDecoration(
                              color: (alarm.isEnabled && cardGrad != null)
                                  ? null
                                  : (isDark
                                      ? (alarm.isEnabled
                                          ? const Color(0xFF16223A)
                                          : const Color(0xFF11192B))
                                      : (alarm.isEnabled
                                          ? Colors.white
                                          : const Color(0xFFF8FAFC))),
                              gradient: alarm.isEnabled ? cardGrad : null,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: alarm.isEnabled
                                    ? accent.withOpacity(isDark ? 0.45 : 0.30)
                                    : cs.outlineVariant.withOpacity(0.55),
                                width: 1.1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: isDark
                                      ? Colors.black.withOpacity(0.75)
                                      : const Color(0xFF0F172A).withOpacity(0.24),
                                  blurRadius: 12,
                                  spreadRadius: 1,
                                  offset: const Offset(0, 5),
                                ),
                                BoxShadow(
                                  color: isDark
                                      ? Colors.black.withOpacity(0.50)
                                      : accent.withOpacity(0.14),
                                  blurRadius: 6,
                                  spreadRadius: 0,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                      child: (isGlass && glassDeco != null)
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(20.0),
                              child: AppTheme.glassCardInnerOverlay(
                                context,
                                radius: 20.0,
                                child: cardContent,
                              ),
                            )
                          : cardContent,
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final Color color;
  final Color? fixedBgColor;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    this.icon,
    required this.selected,
    required this.color,
    this.fixedBgColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final appBarBg =
        theme.appBarTheme.backgroundColor ?? theme.colorScheme.primary;
    final isLightAppBar = !isDark && appBarBg.computeLuminance() > 0.45;
    final gradExt = theme.extension<U3mGradientTheme>();
    final isGlass = gradExt?.isGlass ?? false;
    final fgColor = isGlass
        ? (selected
            ? Colors.white
            : (isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A)))
        : (fixedBgColor != null
            ? Colors.white
            : (theme.appBarTheme.foregroundColor ?? Colors.white));

    final Color pillBaseColor = fixedBgColor ??
        (isLightAppBar
            ? (Color.lerp(appBarBg, theme.colorScheme.primary, 0.10) ?? appBarBg)
            : (Color.lerp(
                  appBarBg,
                  Colors.white,
                  isDark ? 0.14 : 0.18,
                ) ??
                appBarBg));
    final Color pillSelectedColor = fixedBgColor ??
        (isLightAppBar
            ? (Color.lerp(appBarBg, theme.colorScheme.primary, 0.24) ?? appBarBg)
            : (Color.lerp(
                  appBarBg,
                  Colors.white,
                  isDark ? 0.28 : 0.04,
                ) ??
                color));

    LinearGradient? pillGradient;
    if (fixedBgColor == null && gradExt?.appBarGradient != null) {
      final barGrad = gradExt!.appBarGradient!;
      final mixTarget = isLightAppBar ? theme.colorScheme.primary : Colors.white;
      final t = selected
          ? (isLightAppBar ? 0.24 : (isDark ? 0.26 : 0.06))
          : (isLightAppBar ? 0.08 : (isDark ? 0.14 : 0.18));
      pillGradient = LinearGradient(
        colors: barGrad.colors
            .map((c) => Color.lerp(c, mixTarget, t) ?? c)
            .toList(),
        stops: barGrad.stops,
        begin: barGrad.begin,
        end: barGrad.end,
      );
    }

    if (isGlass) {
      return Container(
        decoration: BoxDecoration(
          gradient: selected
              ? LinearGradient(
                  colors: isDark
                      ? [const Color(0xFF16556E), const Color(0xFF0A283C)]
                      : [const Color(0xFF334155), const Color(0xFF0F172A)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                )
              : LinearGradient(
                  colors: isDark
                      ? [
                          const Color(0xFF2C4460).withOpacity(0.55),
                          const Color(0xFF0E1A28).withOpacity(0.68),
                        ]
                      : [
                          Colors.white.withOpacity(0.76),
                          const Color(0xFFE2EBF5).withOpacity(0.50),
                        ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? (isDark
                    ? const Color(0xFF7DD3FC)
                    : Colors.white.withOpacity(0.92))
                : (isDark
                    ? const Color(0xFFBAE6FD).withOpacity(0.52)
                    : const Color(0xFF64748B).withOpacity(0.50)),
            width: selected ? 1.7 : 1.4,
          ),
          boxShadow: [
            if (selected && isDark)
              BoxShadow(
                color: const Color(0xFF38BDF8).withOpacity(0.45),
                blurRadius: 14,
              )
            else
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.38 : 0.08),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 15, color: fgColor),
                    const SizedBox(width: 5),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                      color: fgColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: pillGradient == null
            ? (selected ? pillSelectedColor : pillBaseColor)
            : null,
        gradient: pillGradient,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selected
              ? fgColor.withOpacity(0.88)
              : fgColor.withOpacity(0.28),
          width: selected ? 1.4 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.42 : (selected ? 0.20 : 0.12)),
            blurRadius: selected ? 6 : 3,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: 15,
                    color: fgColor,
                  ),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                    color: fgColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionChipButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool bold;
  final VoidCallback onTap;

  const _ActionChipButton({
    required this.icon,
    required this.label,
    required this.color,
    this.bold = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.5, color: color),
            const SizedBox(width: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
