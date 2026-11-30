import 'dart:async';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:uuid/uuid.dart';
import '../../l10n/tr.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/alarm.dart';
import '../../domain/services/recurrence_calculator.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import 'alarm_chat_screen.dart';
import 'alarm_editor_screen.dart';
import 'alarm_history_screen.dart';
import 'calendar_alarms_screen.dart';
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
  bool _fullScreenOk = true;
  bool _overlayOk = true;
  bool _bannerDismissed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(_checkDisplayPermissions);
    _countdownTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _searchCtrl.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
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
        id: const Uuid().v4(),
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
        toolbarHeight: 88,
        automaticallyImplyLeading: false,
        titleSpacing: 8,
        title: Row(
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: const Color(0xFFFDE047).withOpacity(0.65),
                  width: 1.4,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.78),
                    blurRadius: 18,
                    spreadRadius: 2.5,
                    offset: const Offset(0, 6),
                  ),
                  BoxShadow(
                    color: Colors.black.withOpacity(0.55),
                    blurRadius: 8,
                    spreadRadius: 0.5,
                    offset: const Offset(0, 3),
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
            Expanded(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 14),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.white.withOpacity(0.20),
                          Colors.white.withOpacity(0.07),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFFFDE047).withOpacity(0.80),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.45),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Text(
                      'منبه U3M',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        shadows: [
                          Shadow(
                            color: Colors.black54,
                            blurRadius: 4,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.timer_outlined, size: 22),
            tooltip: context.tr('Quick Timers', 'المؤقّت السريع'),
            onPressed: () => _showQuickTimerSheet(context),
          ),
          IconButton(
            icon: const Icon(Icons.calendar_month_rounded, size: 22),
            tooltip: context.tr('Calendar View', 'تقويم المنبّهات'),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CalendarAlarmsScreen()),
              );
            },
          ),
          IconButton(
            icon: Icon(_showSearch ? Icons.search_off_rounded : Icons.search_rounded, size: 22),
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
          IconButton(
            icon: const Icon(Icons.help_outline_rounded, size: 23),
            tooltip: context.tr('Help & Features Guide', 'المساعدة ودليل المميزات'),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const HelpScreen()),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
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
          // Modern filter bar for Personal / Groups / Buddy
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterPill(
                    label: context.tr('All', 'الكل'),
                    selected: _filterType == null,
                    color: cs.primary,
                    onTap: () => setState(() => _filterType = null),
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
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
          ),
          Expanded(
            child: alarmsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(': $e')),
              data: (allAlarms) {
                final alarms = allAlarms.where((a) {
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
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.alarm_add_rounded,
                            size: 56,
                            color: cs.primary.withOpacity(0.45),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _filterType == null
                                ? context.tr(
                                    'No alarms yet. Tap + to create one.',
                                    'لا توجد منبهات بعد. اضغط + لإضافة منبه.',
                                  )
                                : context.tr(
                                    'No alarms in this category yet.',
                                    'لا توجد منبهات في هذا القسم بعد.',
                                  ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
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
                    final fmt = context.df(use24h ? 'HH:mm' : 'hh:mm a');
                    final dateFmt = context.df('EEE, d MMM');
                    final isMissed = alarm.state == AlarmState.missed;
                    final accent = _accentForAlarm(alarm, cs, isMissed);

                    final titleLen = alarm.title.trim().length;
                    final double dynamicTitleSize = titleLen <= 20
                        ? 14.0
                        : (titleLen <= 34 ? 12.6 : 11.4);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: isDark
                            ? (alarm.isEnabled
                                ? const Color(0xFF16223A)
                                : const Color(0xFF11192B))
                            : (alarm.isEnabled
                                ? Colors.white
                                : const Color(0xFFF8FAFC)),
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
                      child: Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  AlarmEditorScreen(existing: alarm),
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(13),
                            child: Container(
                              decoration: BoxDecoration(
                                border: BorderDirectional(
                                  start: BorderSide(
                                    color: accent,
                                    width: 4.5,
                                  ),
                                ),
                              ),
                              padding: const EdgeInsets.fromLTRB(9, 7, 9, 6),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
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
                                          fmt.format(localTime),
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                            color: isMissed
                                                ? const Color(0xFFDC2626)
                                                : (alarm.isEnabled
                                                    ? (isDark
                                                        ? Colors.white
                                                        : accent)
                                                    : cs.outline),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              alarm.title,
                                              softWrap: true,
                                              style: TextStyle(
                                                fontSize: dynamicTitleSize,
                                                height: 1.25,
                                                fontWeight: FontWeight.w700,
                                                color: alarm.isEnabled
                                                    ? cs.onSurface
                                                    : cs.onSurfaceVariant,
                                              ),
                                            ),
                                            const SizedBox(height: 1),
                                            Text(
                                              '${dateFmt.format(localTime)}${alarm.notes.isNotEmpty ? " • ${alarm.notes}" : ""}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                color: cs.onSurfaceVariant,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      _ActionChipButton(
                                        icon: Icons.check_circle_outline,
                                        label: context.tr('Done', 'تم'),
                                        color: const Color(0xFF059669),
                                        bold: true,
                                        onTap: () => ref
                                            .read(alarmRepositoryProvider)
                                            .markOccurrenceDone(alarm),
                                      ),
                                      SizedBox(
                                        height: 24,
                                        width: 42,
                                        child: Transform.scale(
                                          scale: 0.72,
                                          child: Switch(
                                            value: alarm.isEnabled,
                                            activeColor: accent,
                                            onChanged: (val) {
                                              ref
                                                  .read(alarmRepositoryProvider)
                                                  .saveAlarm(
                                                    alarm.copyWith(
                                                      isEnabled: val,
                                                      state: val
                                                          ? AlarmState.upcoming
                                                          : AlarmState.archived,
                                                    ),
                                                  );
                                            },
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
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
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    this.icon,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: selected
          ? color
          : (isDark ? const Color(0xFF152036) : Colors.white),
      borderRadius: BorderRadius.circular(20),
      elevation: selected ? 4 : 2,
      shadowColor: Colors.black.withOpacity(isDark ? 0.5 : 0.16),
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
                  color: selected
                      ? Colors.white
                      : (isDark ? Colors.white70 : color),
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? Colors.white
                      : Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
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
