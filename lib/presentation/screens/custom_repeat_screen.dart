import '../../l10n/tr.dart';
import 'package:flutter/material.dart';
import '../../domain/entities/alarm.dart';
import '../theme/app_theme.dart';

class CustomRepeatPreset {
  final String id;
  final String title;
  final RepeatRule rule;

  const CustomRepeatPreset({
    required this.id,
    required this.title,
    required this.rule,
  });
}

class CustomRepeatScreen extends StatefulWidget {
  final RepeatRule initialRule;

  const CustomRepeatScreen({super.key, required this.initialRule});

  static const List<CustomRepeatPreset> presets = [
    CustomRepeatPreset(
      id: 'alternate_days',
      title: 'Repeat on alternate days',
      rule: RepeatRule(
        frequency: RepeatFrequency.custom,
        interval: 2,
        customUnit: CustomRepeatUnit.days,
        customPreset: 'alternate_days',
      ),
    ),
    CustomRepeatPreset(
      id: 'every_3_days',
      title: 'Repeat every 3 days',
      rule: RepeatRule(
        frequency: RepeatFrequency.custom,
        interval: 3,
        customUnit: CustomRepeatUnit.days,
        customPreset: 'every_3_days',
      ),
    ),
    CustomRepeatPreset(
      id: 'every_2_weeks',
      title: 'Repeat every 2 weeks',
      rule: RepeatRule(
        frequency: RepeatFrequency.custom,
        interval: 2,
        customUnit: CustomRepeatUnit.weeks,
        customPreset: 'every_2_weeks',
      ),
    ),
    CustomRepeatPreset(
      id: 'quarterly',
      title: 'Repeat every 3 months (quarterly)',
      rule: RepeatRule(
        frequency: RepeatFrequency.custom,
        interval: 3,
        customUnit: CustomRepeatUnit.months,
        customPreset: 'quarterly',
      ),
    ),
    CustomRepeatPreset(
      id: 'last_day_of_month',
      title: 'Repeat last day of every month',
      rule: RepeatRule(
        frequency: RepeatFrequency.custom,
        interval: 1,
        customUnit: CustomRepeatUnit.months,
        lastDayOfMonth: true,
        customPreset: 'last_day_of_month',
      ),
    ),
    CustomRepeatPreset(
      id: '2nd_saturday_of_month',
      title: 'Repeat on 2nd Saturday of every month',
      rule: RepeatRule(
        frequency: RepeatFrequency.custom,
        interval: 1,
        customUnit: CustomRepeatUnit.months,
        weekdays: [DateTime.saturday],
        nthWeekday: 2,
        customPreset: '2nd_saturday_of_month',
      ),
    ),
  ];

  @override
  State<CustomRepeatScreen> createState() => _CustomRepeatScreenState();
}

class _CustomRepeatScreenState extends State<CustomRepeatScreen> {
  late String _selectedPresetId;
  late int _customInterval;
  late CustomRepeatUnit _customUnit;
  late Set<int> _selectedWeekdays;

  static const List<(int, String, String)> _allWeekdaysOrdered = [
    (DateTime.saturday, 'السبت', 'Sat'),
    (DateTime.sunday, 'الأحد', 'Sun'),
    (DateTime.monday, 'الإثنين', 'Mon'),
    (DateTime.tuesday, 'الثلاثاء', 'Tue'),
    (DateTime.wednesday, 'الأربعاء', 'Wed'),
    (DateTime.thursday, 'الخميس', 'Thu'),
    (DateTime.friday, 'الجمعة', 'Fri'),
  ];

  @override
  void initState() {
    super.initState();
    _selectedPresetId = widget.initialRule.customPreset ?? 'alternate_days';
    _customInterval = widget.initialRule.interval < 1 ? 2 : widget.initialRule.interval;
    _customUnit = widget.initialRule.customUnit;
    // Default to ALL 7 days selected so user can simply tap any day(s) to exclude them
    _selectedWeekdays = widget.initialRule.weekdays.isNotEmpty
        ? widget.initialRule.weekdays.toSet()
        : {
            DateTime.saturday,
            DateTime.sunday,
            DateTime.monday,
            DateTime.tuesday,
            DateTime.wednesday,
            DateTime.thursday,
            DateTime.friday,
          };
  }

  void _selectPreset(CustomRepeatPreset preset) {
    setState(() => _selectedPresetId = preset.id);
    Navigator.of(context).pop(preset.rule);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewPadding.bottom;
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: AppTheme.appBarFlexibleSpaceOf(context),
        title: Text(context.tr('Custom Repeat Options', 'خيارات التكرار المخصص')),
      ),
      body: AppTheme.wrapBodyWithGradient(
        context,
        SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(12, 8, 12, 24 + bottomInset),
          children: [
            // All 7 days of the week selector (tap any day to exclude it)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.date_range_rounded,
                          size: 19,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            context.tr(
                              'Every Day (Tap any day to exclude)',
                              'أيام الأسبوع (اضغط على أي يوم لاستثنائه)',
                            ),
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _allWeekdaysOrdered.map((entry) {
                        final dayNum = entry.$1;
                        final isOn = _selectedWeekdays.contains(dayNum);
                        return FilterChip(
                          label: Text(
                            context.isAr ? entry.$2 : entry.$3,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          selected: isOn,
                          onSelected: (sel) {
                            setState(() {
                              if (sel) {
                                _selectedWeekdays.add(dayNum);
                              } else if (_selectedWeekdays.length > 1) {
                                _selectedWeekdays.remove(dayNum);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: () {
                        final sorted = _selectedWeekdays.toList()..sort();
                        Navigator.of(context).pop(
                          RepeatRule(
                            frequency: sorted.length == 7
                                ? RepeatFrequency.daily
                                : RepeatFrequency.weekly,
                            interval: 1,
                            weekdays: sorted,
                          ),
                        );
                      },
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: Text(
                        context.tr(
                          'Apply Selected Days (${_selectedWeekdays.length}/7)',
                          'تطبيق الأيام المختارة (${_selectedWeekdays.length}/7)',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            ...CustomRepeatScreen.presets.map((preset) {
              final isSelected = _selectedPresetId == preset.id;
              return Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  onTap: () => _selectPreset(preset),
                  leading: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFF00C853)
                          : Colors.grey.withOpacity(0.25),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      Icons.check,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                  title: Text(
                    context.trLabel(preset.title),
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              );
            }),
            const Divider(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text(
                context.tr('Or set a custom interval:', 'أو حدد فترة مخصصة:'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Text(context.tr('Repeat every:', 'كرر كل:')),
                        const SizedBox(width: 12),
                        DropdownButton<int>(
                          value: _customInterval.clamp(1, 30),
                          items: List.generate(
                            30,
                            (i) => DropdownMenuItem(
                              value: i + 1,
                              child: Text('${i + 1}'),
                            ),
                          ),
                          onChanged: (v) {
                            if (v != null) setState(() => _customInterval = v);
                          },
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButton<CustomRepeatUnit>(
                            isExpanded: true,
                            value: _customUnit,
                            items: CustomRepeatUnit.values
                                .map(
                                  (u) => DropdownMenuItem(
                                    value: u,
                                    child: Text(context.trUnit(u.name)),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _customUnit = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonal(
                        onPressed: () {
                          Navigator.of(context).pop(
                            RepeatRule(
                              frequency: RepeatFrequency.custom,
                              interval: _customInterval,
                              customUnit: _customUnit,
                              customPreset: 'custom_interval',
                            ),
                          );
                        },
                        child: Text(context.tr('Apply Every $_customInterval ${_customUnit.name}', 'تطبيق كل $_customInterval ${context.trUnit(_customUnit.name)}')),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
