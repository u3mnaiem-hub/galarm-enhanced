import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/alarm.dart';
import '../../domain/services/hijri_helper.dart';
import '../../domain/services/recurrence_calculator.dart';
import '../../l10n/tr.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import 'alarm_editor_screen.dart';

/// Monthly visual calendar screen showing Gregorian + Hijri dates and colored dots
/// for days with scheduled alarms, plus the full day schedule below.
class CalendarAlarmsScreen extends ConsumerStatefulWidget {
  const CalendarAlarmsScreen({super.key});

  @override
  ConsumerState<CalendarAlarmsScreen> createState() =>
      _CalendarAlarmsScreenState();
}

class _CalendarAlarmsScreenState extends ConsumerState<CalendarAlarmsScreen> {
  late DateTime _focusedMonth;
  late DateTime _selectedDay;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedMonth = DateTime(now.year, now.month, 1);
    _selectedDay = DateTime(now.year, now.month, now.day);
  }

  bool _alarmMatchesDay(Alarm alarm, DateTime day) {
    final nextUtc = RecurrenceCalculator.computeNextFireUtc(alarm) ?? alarm.startAtUtc;
    final startLocal = nextUtc.toLocal();
    if (startLocal.year == day.year &&
        startLocal.month == day.month &&
        startLocal.day == day.day) {
      return true;
    }
    if (!alarm.isEnabled) return false;
    final rule = alarm.repeatRule;
    if (rule.frequency == RepeatFrequency.daily) return true;
    if (rule.frequency == RepeatFrequency.weekly) {
      if (rule.weekdays.isEmpty) return day.weekday == startLocal.weekday;
      return rule.weekdays.contains(day.weekday);
    }
    if (rule.frequency == RepeatFrequency.monthly) {
      return day.day == (rule.dayOfMonth ?? startLocal.day);
    }
    if (rule.frequency == RepeatFrequency.yearly) {
      return day.month == startLocal.month && day.day == startLocal.day;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final alarmsAsync = ref.watch(alarmsStreamProvider);
    final use24h = ref.watch(use24HourFormatProvider);
    final cs = Theme.of(context).colorScheme;
    final selectedHijri = HijriDate.fromGregorian(_selectedDay);

    final daysInMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final firstWeekdayOffset = _focusedMonth.weekday % 7; // Sunday = 0 .. Saturday = 6
    const dayNamesEn = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    const dayNamesAr = ['ح', 'ن', 'ث', 'ر', 'خ', 'ج', 'س'];

    return Scaffold(
      appBar: AppBar(
        flexibleSpace: AppTheme.appBarFlexibleSpaceOf(context),
        title: Text(context.tr('Alarms Calendar', 'تقويم المنبّهات')),
        actions: [
          IconButton(
            icon: const Icon(Icons.today_rounded),
            tooltip: context.tr('Today', 'اليوم'),
            onPressed: () {
              final now = DateTime.now();
              setState(() {
                _focusedMonth = DateTime(now.year, now.month, 1);
                _selectedDay = DateTime(now.year, now.month, now.day);
              });
            },
          ),
        ],
      ),
      body: AppTheme.wrapBodyWithGradient(
        context,
        alarmsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (allAlarms) {
          final dayAlarms =
              allAlarms.where((a) => _alarmMatchesDay(a, _selectedDay)).toList();

          return Column(
            children: [
              // Month header
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left_rounded),
                      onPressed: () => setState(() {
                        _focusedMonth = DateTime(
                          _focusedMonth.year,
                          _focusedMonth.month - 1,
                          1,
                        );
                      }),
                    ),
                    Column(
                      children: [
                        Text(
                          context.df('MMMM yyyy').format(_focusedMonth),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          context.isAr
                              ? selectedHijri.formatAr()
                              : selectedHijri.formatEn(),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: cs.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right_rounded),
                      onPressed: () => setState(() {
                        _focusedMonth = DateTime(
                          _focusedMonth.year,
                          _focusedMonth.month + 1,
                          1,
                        );
                      }),
                    ),
                  ],
                ),
              ),
              // Weekday row (English day letters above Arabic day letters)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: List.generate(
                    7,
                    (i) => Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            dayNamesEn[i],
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: cs.primary,
                            ),
                          ),
                          Text(
                            dayNamesAr[i],
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              // Calendar grid
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: firstWeekdayOffset + daysInMonth,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                    childAspectRatio: 1.15,
                  ),
                  itemBuilder: (context, idx) {
                    if (idx < firstWeekdayOffset) return const SizedBox.shrink();
                    final dayNum = idx - firstWeekdayOffset + 1;
                    final dayDt = DateTime(
                      _focusedMonth.year,
                      _focusedMonth.month,
                      dayNum,
                    );
                    final isSelected = dayDt.year == _selectedDay.year &&
                        dayDt.month == _selectedDay.month &&
                        dayDt.day == _selectedDay.day;
                    final now = DateTime.now();
                    final isToday = dayDt.year == now.year &&
                        dayDt.month == now.month &&
                        dayDt.day == now.day;
                    final matches =
                        allAlarms.where((a) => _alarmMatchesDay(a, dayDt)).toList();

                    return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() => _selectedDay = dayDt),
                      child: Container(
                        decoration: BoxDecoration(
                          color: isSelected
                              ? cs.primary
                              : (isToday ? cs.primary.withOpacity(0.14) : null),
                          borderRadius: BorderRadius.circular(10),
                          border: isToday && !isSelected
                              ? Border.all(color: cs.primary, width: 1.2)
                              : null,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '$dayNum',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isSelected || isToday
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: isSelected ? Colors.white : null,
                              ),
                            ),
                            if (matches.isNotEmpty)
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: matches.take(3).map((m) {
                                  final dotColor = isSelected
                                      ? Colors.amberAccent
                                      : (m.type == AlarmType.buddy
                                          ? AppTheme.buddyPurple
                                          : (m.type == AlarmType.group
                                              ? AppTheme.groupTeal
                                              : cs.primary));
                                  return Container(
                                    width: 5,
                                    height: 5,
                                    margin: const EdgeInsets.symmetric(horizontal: 1),
                                    decoration: BoxDecoration(
                                      color: dotColor,
                                      shape: BoxShape.circle,
                                    ),
                                  );
                                }).toList(),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const Divider(height: 16),
              // Selected day list header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                child: Row(
                  children: [
                    Text(
                      context.df('EEE, d MMMM').format(_selectedDay),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      context.tr(
                        '${dayAlarms.length} alarms',
                        '${dayAlarms.length} منبّه',
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: dayAlarms.isEmpty
                    ? Center(
                        child: Text(
                          context.tr(
                            'No alarms scheduled for this day.',
                            'لا توجد منبّهات في هذا اليوم.',
                          ),
                          style: TextStyle(color: cs.onSurfaceVariant),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
                        itemCount: dayAlarms.length,
                        itemBuilder: (context, i) {
                          final a = dayAlarms[i];
                          final t = (RecurrenceCalculator.computeNextFireUtc(a) ??
                                  a.startAtUtc)
                              .toLocal();
                          final fmt = context.df(use24h ? 'HH:mm' : 'hh:mm a');
                          return Card(
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: cs.primary.withOpacity(0.14),
                                child: Icon(
                                  Icons.alarm_rounded,
                                  color: cs.primary,
                                  size: 20,
                                ),
                              ),
                              title: Text(
                                a.title,
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text(fmt.format(t)),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => AlarmEditorScreen(existing: a),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
      ),
    );
  }
}
