import 'dart:async';
import 'dart:io';
import '../../l10n/tr.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../../domain/entities/alarm.dart';
import '../../domain/entities/buddy_group.dart';
import '../../domain/entities/rich_note.dart';
import '../../domain/entities/saved_place.dart';
import '../../data/repositories/rich_notes_repository.dart';
import '../../domain/services/hijri_helper.dart';
import '../../domain/services/prayer_times_calculator.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import 'buddies_screen.dart';
import 'groups_screen.dart';
import 'custom_repeat_screen.dart';
import 'rich_notes_screen.dart';
import 'saved_places_screen.dart';

class AlarmEditorScreen extends ConsumerStatefulWidget {
  final Alarm? existing;
  final AlarmType? initialType;
  final String? initialLinkedNoteId;
  final String? initialLinkedNoteTitle;
  final String? initialNotesText;
  const AlarmEditorScreen({
    super.key,
    this.existing,
    this.initialType,
    this.initialLinkedNoteId,
    this.initialLinkedNoteTitle,
    this.initialNotesText,
  });

  @override
  ConsumerState<AlarmEditorScreen> createState() => _AlarmEditorScreenState();
}

class _AlarmEditorScreenState extends ConsumerState<AlarmEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _notesCtrl;

  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  late RepeatFrequency _repeatFreq;
  late int _customInterval;
  late CustomRepeatUnit _customUnit;
  late List<int> _weekdays;
  late bool _lastDayOfMonth;
  int? _nthWeekday;
  String? _customPreset;
  DateTime? _repeatEndDateUtc;

  late int _snoozeMinutes;
  late int _maxSnoozeCount;
  late int _ringDurationSec;
  late bool _autoSnooze;
  late String _categoryTag;
  late int _preAlarmMinutes;
  late String _wakeChallenge;
  late bool _speakTitleOnRing;
  late List<String> _checklistItems;
  late bool _useDate;
  late bool _useTime;
  late bool _useLocation;
  List<SavedPlace> _savedPlaces = const [];
  String _selectedPlaceId = '';
  String _selectedPlaceName = '';
  double? _selectedLat;
  double? _selectedLng;
  int _selectedRadiusMeters = 150;
  late int _locationDelayMinutes;
  late String _locationTimeMode;
  late int _locationStartMinutes;
  late int _locationEndMinutes;
  String _linkedNoteId = '';
  String _linkedNoteTitle = '';
  final TextEditingController _checklistInputCtrl = TextEditingController();
  bool _isRecordingMemo = false;

  late String _ringtoneUri;
  late double _volume;
  late bool _gradualVolume;
  late bool _vibrate;
  late bool _ringOnVibrateSilent;

  late AlarmType _alarmType;
  late List<AlarmParticipant> _participants;
  String? _selectedBuddyId;
  String? _selectedGroupId;

  final AudioPlayer _previewPlayer = AudioPlayer();
  bool _isPreviewing = false;
  int _titleBlinkTicks = 0;
  Timer? _titleBlinkTimer;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final initialLocal =
        (e?.startAtUtc ?? DateTime.now().add(const Duration(minutes: 5)))
            .toLocal();

    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
    _selectedDate =
        DateTime(initialLocal.year, initialLocal.month, initialLocal.day);
    _selectedTime =
        TimeOfDay(hour: initialLocal.hour, minute: initialLocal.minute);
    _repeatFreq = e?.repeatRule.frequency ?? RepeatFrequency.none;
    _customInterval = e?.repeatRule.interval ?? 2;
    _customUnit = e?.repeatRule.customUnit ?? CustomRepeatUnit.days;
    _weekdays = [...(e?.repeatRule.weekdays ?? const <int>[])];
    _lastDayOfMonth = e?.repeatRule.lastDayOfMonth ?? false;
    _nthWeekday = e?.repeatRule.nthWeekday;
    _customPreset = e?.repeatRule.customPreset ?? 'alternate_days';
    _repeatEndDateUtc = e?.repeatRule.endDateUtc;

    _snoozeMinutes = e?.snoozeConfig.snoozeDurationMinutes ?? 5;
    _maxSnoozeCount = e?.snoozeConfig.maxSnoozeCount ?? 3;
    _ringDurationSec = e?.snoozeConfig.ringDurationSeconds ?? 0;
    _autoSnooze = e?.snoozeConfig.autoSnooze ?? true;
    _categoryTag = e?.snoozeConfig.categoryTag ?? '';
    _preAlarmMinutes = e?.snoozeConfig.preAlarmMinutes ?? 0;
    _wakeChallenge = e?.snoozeConfig.wakeChallenge ?? 'none';
    _speakTitleOnRing = e?.snoozeConfig.speakTitleOnRing ?? false;
    _checklistItems = [...(e?.snoozeConfig.checklistItems ?? const <String>[])];
    _useDate = e?.snoozeConfig.useDate ?? true;
    _useTime = e?.snoozeConfig.useTime ?? true;
    _useLocation = e?.snoozeConfig.useLocation ?? false;
    _selectedPlaceId = e?.snoozeConfig.locationPlaceId ?? '';
    _selectedPlaceName = e?.snoozeConfig.locationPlaceName ?? '';
    _selectedLat = e?.snoozeConfig.locationLat;
    _selectedLng = e?.snoozeConfig.locationLng;
    _selectedRadiusMeters = e?.snoozeConfig.locationRadiusMeters ?? 150;
    _locationDelayMinutes = e?.snoozeConfig.locationDelayMinutes ?? 25;
    _locationTimeMode = e?.snoozeConfig.locationTimeMode ?? 'any';
    _locationStartMinutes = e?.snoozeConfig.locationStartMinutes ?? 480;
    _locationEndMinutes = e?.snoozeConfig.locationEndMinutes ?? 1080;
    _linkedNoteId =
        e?.snoozeConfig.linkedNoteId ?? widget.initialLinkedNoteId ?? '';
    _linkedNoteTitle =
        e?.snoozeConfig.linkedNoteTitle ?? widget.initialLinkedNoteTitle ?? '';
    if (e == null &&
        widget.initialLinkedNoteTitle != null &&
        _titleCtrl.text.trim().isEmpty) {
      _titleCtrl.text = widget.initialLinkedNoteTitle!;
    }
    if (e == null &&
        widget.initialNotesText != null &&
        _notesCtrl.text.trim().isEmpty) {
      _notesCtrl.text = widget.initialNotesText!;
    }
    _loadSavedPlaces();

    final mainDefaultUri = ref.read(defaultRingtoneUriProvider);
    _ringtoneUri = e?.ringtoneUri ?? mainDefaultUri;
    _volume = e?.volume ?? 0.85;
    _gradualVolume = e?.gradualVolume ?? true;
    _vibrate = e?.vibrate ?? true;
    _ringOnVibrateSilent = e?.ringOnVibrateSilent ?? true;

    _alarmType = e?.type ?? widget.initialType ?? AlarmType.personal;
    _participants = [...(e?.participants ?? const <AlarmParticipant>[])];
    if (_alarmType == AlarmType.buddy && _participants.isNotEmpty) {
      _selectedBuddyId = _participants.first.uid;
    }

    _titleBlinkTimer = Timer.periodic(const Duration(milliseconds: 260), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_titleBlinkTicks >= 10) {
        t.cancel();
        return;
      }
      setState(() => _titleBlinkTicks++);
    });
  }

  @override
  void dispose() {
    _titleBlinkTimer?.cancel();
    _titleCtrl.dispose();
    _notesCtrl.dispose();
    _checklistInputCtrl.dispose();
    _previewPlayer.dispose();
    super.dispose();
  }

  Future<void> _toggleVoiceMemoRecording() async {
    final native = ref.read(nativeAlarmChannelProvider);
    if (_isRecordingMemo) {
      final path = await native.stopVoiceMemoRecord();
      if (mounted) {
        setState(() {
          _isRecordingMemo = false;
          if (path != null && path.isNotEmpty) {
            _ringtoneUri = path;
          }
        });
        if (path != null && path.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                context.tr(
                  'Voice ringtone recorded and selected!',
                  'تم تسجيل نغمتك الصوتية وتعيينها للمنبّه ✓',
                ),
              ),
            ),
          );
        }
      }
    } else {
      final ok = await native.startVoiceMemoRecord();
      if (mounted) {
        setState(() => _isRecordingMemo = ok);
        if (!ok) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                context.tr(
                  'Grant Microphone permission and tap again to record.',
                  'اسمح بإذن الميكروفون ثم اضغط مرة أخرى لبدء التسجيل.',
                ),
              ),
            ),
          );
        }
      }
    }
  }

  Future<void> _showHijriPickerDialog() async {
    final currentH = HijriDate.fromGregorian(_selectedDate);
    int pickedMonth = currentH.month;
    int pickedDay = currentH.day;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(context.tr('Hijri Date Alarm', 'ضبط موعد بالتاريخ الهجري')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ActionChip(
                    label: Text(context.tr('White Days (13th)', 'الأيام البيض (13 هـ)')),
                    onPressed: () {
                      final dt = HijriDate.nextGregorianForHijri(hijriDay: 13);
                      setState(() {
                        _selectedDate = dt;
                        _categoryTag = 'worship';
                        if (_titleCtrl.text.trim().isEmpty) {
                          _titleCtrl.text = context.tr('White Days Fasting', 'صيام الأيام البيض');
                        }
                      });
                      Navigator.of(ctx).pop();
                    },
                  ),
                  ActionChip(
                    label: Text(context.tr('1st of Hijri Month', 'أول الشهر الهجري')),
                    onPressed: () {
                      final dt = HijriDate.nextGregorianForHijri(hijriDay: 1);
                      setState(() => _selectedDate = dt);
                      Navigator.of(ctx).pop();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: pickedDay,
                      decoration: InputDecoration(
                        labelText: context.tr('Day', 'اليوم'),
                      ),
                      items: List.generate(
                        30,
                        (i) => DropdownMenuItem(value: i + 1, child: Text('${i + 1}')),
                      ),
                      onChanged: (v) {
                        if (v != null) setLocal(() => pickedDay = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<int>(
                      value: pickedMonth,
                      decoration: InputDecoration(
                        labelText: context.tr('Hijri Month', 'الشهر الهجري'),
                      ),
                      items: List.generate(
                        12,
                        (i) => DropdownMenuItem(
                          value: i + 1,
                          child: Text(
                            context.isAr
                                ? HijriDate.monthsAr[i]
                                : HijriDate.monthsEn[i],
                          ),
                        ),
                      ),
                      onChanged: (v) {
                        if (v != null) setLocal(() => pickedMonth = v);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(context.tr('Cancel', 'إلغاء')),
            ),
            FilledButton(
              onPressed: () {
                final dt = HijriDate.nextGregorianForHijri(
                  hijriDay: pickedDay,
                  hijriMonth: pickedMonth,
                );
                setState(() => _selectedDate = dt);
                Navigator.of(ctx).pop();
              },
              child: Text(context.tr('Apply', 'تعيين')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showPrayerTimePickerDialog() async {
    PrayerCity selectedCity = PrayerTimesCalculator.cities.first;
    PrayerName selectedPrayer = PrayerName.fajr;
    int offsetMinutes = 0;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final times = PrayerTimesCalculator.computeForDate(
            _selectedDate,
            city: selectedCity,
          );
          final basePrayerDt = times[selectedPrayer]!;
          final targetDt = basePrayerDt.add(Duration(minutes: offsetMinutes));
          final targetTime = TimeOfDay(hour: targetDt.hour, minute: targetDt.minute);

          return AlertDialog(
            title: Text(context.tr('Prayer Time Alarm', 'منبّه بمواقيت الصلاة')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedCity.id,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: context.tr('City', 'المدينة')),
                  items: PrayerTimesCalculator.cities
                      .map(
                        (c) => DropdownMenuItem(
                          value: c.id,
                          child: Text(
                            context.isAr ? c.nameAr : c.nameEn,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (id) {
                    if (id == null) return;
                    setLocal(() {
                      selectedCity = PrayerTimesCalculator.cities
                          .firstWhere((c) => c.id == id);
                    });
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<PrayerName>(
                  value: selectedPrayer,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: context.tr('Prayer', 'الصلاة')),
                  items: PrayerName.values
                      .map(
                        (p) => DropdownMenuItem(
                          value: p,
                          child: Text(
                            context.isAr
                                ? PrayerTimesCalculator.labelAr(p)
                                : PrayerTimesCalculator.labelEn(p),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (p) {
                    if (p != null) setLocal(() => selectedPrayer = p);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  value: offsetMinutes,
                  decoration: InputDecoration(labelText: context.tr('Offset', 'التوقيت')),
                  items: [
                    DropdownMenuItem(value: -15, child: Text(context.tr('15 min before', 'قبل بـ 15 دقيقة'))),
                    DropdownMenuItem(value: -10, child: Text(context.tr('10 min before', 'قبل بـ 10 دقائق'))),
                    DropdownMenuItem(value: 0, child: Text(context.tr('At prayer time', 'في موعد الصلاة'))),
                    DropdownMenuItem(value: 10, child: Text(context.tr('10 min after', 'بعد بـ 10 دقائق'))),
                    DropdownMenuItem(value: 15, child: Text(context.tr('15 min after', 'بعد بـ 15 دقيقة'))),
                  ],
                  onChanged: (v) {
                    if (v != null) setLocal(() => offsetMinutes = v);
                  },
                ),
                const SizedBox(height: 12),
                Text(
                  '${context.tr("Calculated time:", "الوقت المحسوب:")} ${targetTime.format(ctx)}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Theme.of(ctx).colorScheme.primary,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(context.tr('Cancel', 'إلغاء')),
              ),
              FilledButton(
                onPressed: () {
                  final pLabel = context.isAr
                      ? PrayerTimesCalculator.labelAr(selectedPrayer)
                      : PrayerTimesCalculator.labelEn(selectedPrayer);
                  setState(() {
                    _selectedDate = DateTime(targetDt.year, targetDt.month, targetDt.day);
                    _selectedTime = targetTime;
                    _categoryTag = 'worship';
                    if (_titleCtrl.text.trim().isEmpty) {
                      _titleCtrl.text = offsetMinutes < 0
                          ? context.tr(
                              '${offsetMinutes.abs()}m before $pLabel',
                              'قبل صلاة $pLabel بـ ${offsetMinutes.abs()} دقيقة',
                            )
                          : (offsetMinutes > 0
                              ? context.tr(
                                  '${offsetMinutes}m after $pLabel',
                                  'بعد صلاة $pLabel بـ $offsetMinutes دقيقة',
                                )
                              : context.tr('$pLabel Prayer', 'صلاة $pLabel'));
                    }
                  });
                  Navigator.of(ctx).pop();
                },
                child: Text(context.tr('Apply', 'تعيين')),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _pickCustomAudio() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.audio);
    if (result != null && result.files.single.path != null) {
      final pickedPath = result.files.single.path!;
      try {
        final docsDir = await getApplicationDocumentsDirectory();
        final ringtonesDir = Directory(p.join(docsDir.path, 'ringtones'));
        if (!await ringtonesDir.exists()) {
          await ringtonesDir.create(recursive: true);
        }
        final fileName = p.basename(pickedPath);
        final savedPath = p.join(ringtonesDir.path, fileName);
        if (pickedPath != savedPath) {
          await File(pickedPath).copy(savedPath);
        }
        if (mounted) {
          setState(() => _ringtoneUri = savedPath);
        }
      } catch (_) {
        if (mounted) {
          setState(() => _ringtoneUri = pickedPath);
        }
      }
    }
  }

  Future<void> _togglePreview() async {
    if (_isPreviewing) {
      await _previewPlayer.stop();
      setState(() => _isPreviewing = false);
      return;
    }
    if (_ringtoneUri.startsWith('/')) {
      await _previewPlayer.setVolume(_volume);
      await _previewPlayer.play(DeviceFileSource(_ringtoneUri));
      setState(() => _isPreviewing = true);
    }
  }

  String _ringtoneDisplayLabel(BuildContext context, String mainDefaultUri, String mainDefaultName) {
    if (_ringtoneUri == 'default' || _ringtoneUri.isEmpty) {
      return context.tr('System Default Ringtone', 'نغمة النظام الافتراضية');
    }
    final name = p.basename(_ringtoneUri);
    if (_ringtoneUri == mainDefaultUri) {
      final display = mainDefaultName.isNotEmpty ? mainDefaultName : name;
      return context.tr(
        'Main Ringtone: $display',
        'النغمة الرئيسية: $display',
      );
    }
    return context.tr(
      'Custom for this alarm: $name',
      'نغمة مخصصة لهذا المنبه: $name',
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final localDt = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );
    String tzId = 'UTC';
    try {
      tzId = await FlutterTimezone.getLocalTimezone();
    } catch (_) {}

    final nowUtc = DateTime.now().toUtc();
    final alarm = Alarm(
      id: widget.existing?.id ?? const Uuid().v4(),
      ownerId: widget.existing?.ownerId ?? ref.read(currentUserIdProvider),
      title: _titleCtrl.text.trim(),
      notes: _notesCtrl.text.trim(),
      startAtUtc: localDt.toUtc(),
      creatorTimezoneId: widget.existing?.creatorTimezoneId ?? tzId,
      repeatRule: RepeatRule(
        frequency: _repeatFreq,
        interval: _repeatFreq == RepeatFrequency.custom ? _customInterval : 1,
        customUnit: _customUnit,
        weekdays: _weekdays,
        dayOfMonth: _selectedDate.day,
        lastDayOfMonth: _lastDayOfMonth,
        nthWeekday: _nthWeekday,
        endDateUtc: _repeatFreq == RepeatFrequency.none ? null : _repeatEndDateUtc,
        customPreset:
            _repeatFreq == RepeatFrequency.custom ? _customPreset : null,
      ),
      snoozeConfig: SnoozeConfig(
        snoozeDurationMinutes: _snoozeMinutes,
        maxSnoozeCount: _maxSnoozeCount,
        autoSnooze: _autoSnooze,
        ringDurationSeconds: _ringDurationSec,
        categoryTag: _categoryTag,
        preAlarmMinutes: _preAlarmMinutes,
        wakeChallenge: _wakeChallenge,
        speakTitleOnRing: _speakTitleOnRing,
        checklistItems: _checklistItems,
        useDate: _useDate,
        useTime: _useTime,
        useLocation: _useLocation,
        locationPlaceId: _selectedPlaceId,
        locationPlaceName: _selectedPlaceName,
        locationLat: _selectedLat,
        locationLng: _selectedLng,
        locationRadiusMeters: _selectedRadiusMeters,
        locationDelayMinutes: _locationDelayMinutes,
        locationTimeoutMinutes: 60,
        locationTimeMode: _locationTimeMode,
        locationStartMinutes: _locationStartMinutes,
        locationEndMinutes: _locationEndMinutes,
        linkedNoteId: _linkedNoteId,
        linkedNoteTitle: _linkedNoteTitle,
      ),
      ringtoneUri: _ringtoneUri,
      volume: _volume,
      gradualVolume: _gradualVolume,
      vibrate: _vibrate,
      ringOnVibrateSilent: _ringOnVibrateSilent,
      type: _alarmType,
      state: AlarmState.upcoming,
      isEnabled: true,
      updatedAtUtc: nowUtc,
      participants:
          _alarmType == AlarmType.personal ? const [] : _participants,
    );

    await ref.read(alarmRepositoryProvider).saveAlarm(alarm);
    if (_linkedNoteId.isNotEmpty) {
      await ref
          .read(richNotesRepositoryProvider)
          .linkAlarmToNote(_linkedNoteId, alarm.id);
    }
    if (mounted) {
      if (alarm.type != AlarmType.personal) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              alarm.type == AlarmType.buddy
                  ? context.tr(
                      'Buddy alarm sent! Make sure your buddy has the latest app update.',
                      'تم إرسال منبّه الصديق ✓ (تأكد أن الصديق يستخدم آخر إصدار من التطبيق)',
                    )
                  : context.tr(
                      'Group alarm sent to all members!',
                      'تم إرسال منبّه المجموعة لجميع الأعضاء ✓',
                    ),
            ),
            duration: const Duration(seconds: 4),
          ),
        );
      }
      Navigator.of(context).pop();
    }
  }

  Future<void> _addParticipantManually() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final added = await showDialog<AlarmParticipant>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          _alarmType == AlarmType.buddy
              ? context.tr('Add Buddy', 'إضافة صديق')
              : context.tr('Add Group Member', 'إضافة عضو للمجموعة'),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: InputDecoration(
                labelText: context.tr('Name', 'الاسم'),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                labelText: context.tr('Phone (optional)', 'رقم الهاتف (اختياري)'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(context.tr('Cancel', 'إلغاء')),
          ),
          FilledButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              final phone = phoneCtrl.text.trim();
              Navigator.of(ctx).pop(
                AlarmParticipant(
                  uid: phone.isNotEmpty
                      ? 'phone_${phone.replaceAll(RegExp(r'\s+'), '')}'
                      : const Uuid().v4(),
                  displayName: phone.isNotEmpty ? '$name ($phone)' : name,
                  status: ParticipantStatus.pending,
                  updatedAtUtc: DateTime.now().toUtc(),
                ),
              );
            },
            child: Text(context.tr('Add', 'إضافة')),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();

    if (added != null && mounted) {
      setState(() {
        if (_alarmType == AlarmType.buddy) {
          _participants = [added];
        } else if (!_participants.any((p) => p.uid == added.uid)) {
          _participants.add(added);
        }
      });
    }
  }

  Future<void> _pickParticipantFromContacts() async {
    try {
      final granted = await FlutterContacts.requestPermission(readonly: true);
      if (!granted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                context.tr(
                  'Contacts permission is needed to pick from contacts.',
                  'مطلوب إذن جهات الاتصال للاختيار من الهاتف.',
                ),
              ),
            ),
          );
        }
        return;
      }
      final contact = await FlutterContacts.openExternalPick();
      if (contact == null) return;
      final full = await FlutterContacts.getContact(contact.id) ?? contact;
      final phone = full.phones.isNotEmpty ? full.phones.first.number : '';
      final name = full.displayName.isNotEmpty
          ? full.displayName
          : (phone.isNotEmpty ? phone : context.tr('Contact', 'جهة اتصال'));
      final participant = AlarmParticipant(
        uid: phone.isNotEmpty
            ? 'phone_${phone.replaceAll(RegExp(r'\s+'), '')}'
            : 'contact_${full.id}',
        displayName: name,
        status: ParticipantStatus.pending,
        updatedAtUtc: DateTime.now().toUtc(),
      );
      if (mounted) {
        setState(() {
          if (_alarmType == AlarmType.buddy) {
            _participants = [participant];
          } else if (!_participants.any((p) => p.uid == participant.uid)) {
            _participants.add(participant);
          }
        });
      }
    } catch (_) {
      await _addParticipantManually();
    }
  }

  Future<void> _openCustomRepeatScreen() async {
    final currentRule = RepeatRule(
      frequency: RepeatFrequency.custom,
      interval: _customInterval,
      customUnit: _customUnit,
      weekdays: _weekdays,
      lastDayOfMonth: _lastDayOfMonth,
      nthWeekday: _nthWeekday,
      customPreset: _customPreset,
    );
    final picked = await Navigator.of(context).push<RepeatRule>(
      MaterialPageRoute(
        builder: (_) => CustomRepeatScreen(initialRule: currentRule),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _repeatFreq = picked.frequency;
        _customInterval = picked.interval;
        _customUnit = picked.customUnit;
        _weekdays = [...picked.weekdays];
        _lastDayOfMonth = picked.lastDayOfMonth;
        _nthWeekday = picked.nthWeekday;
        _customPreset = picked.customPreset;
      });
    }
  }

  Future<DateTime?> _showBilingualDatePickerDialog(DateTime initialDate) async {
    DateTime focusedMonth = DateTime(initialDate.year, initialDate.month, 1);
    DateTime selected = DateTime(initialDate.year, initialDate.month, initialDate.day);
    const dayNamesEn = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    const dayNamesAr = ['ح', 'ن', 'ث', 'ر', 'خ', 'ج', 'س'];

    return showDialog<DateTime>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final cs = Theme.of(ctx).colorScheme;
          final daysInMonth =
              DateTime(focusedMonth.year, focusedMonth.month + 1, 0).day;
          final firstOffset = focusedMonth.weekday % 7; // Sunday = 0 .. Saturday = 6
          final today = DateTime.now();

          return AlertDialog(
            contentPadding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            titlePadding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: () => setLocal(() {
                    focusedMonth = DateTime(focusedMonth.year, focusedMonth.month - 1, 1);
                  }),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.df('MMMM yyyy').format(focusedMonth),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      HijriDate.fromGregorian(selected).formatAr(),
                      style: TextStyle(fontSize: 11, color: cs.primary, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: () => setLocal(() {
                    focusedMonth = DateTime(focusedMonth.year, focusedMonth.month + 1, 1);
                  }),
                ),
              ],
            ),
            content: SizedBox(
              width: 310,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Weekday header: English letter ABOVE Arabic letter
                  Row(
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
                  const SizedBox(height: 6),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: firstOffset + daysInMonth,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 4,
                    ),
                    itemBuilder: (_, idx) {
                      if (idx < firstOffset) return const SizedBox.shrink();
                      final dayNum = idx - firstOffset + 1;
                      final cellDate = DateTime(focusedMonth.year, focusedMonth.month, dayNum);
                      final isSel = cellDate.year == selected.year &&
                          cellDate.month == selected.month &&
                          cellDate.day == selected.day;
                      final isToday = cellDate.year == today.year &&
                          cellDate.month == today.month &&
                          cellDate.day == today.day;

                      return InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setLocal(() => selected = cellDate),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isSel ? cs.primary : null,
                            borderRadius: BorderRadius.circular(10),
                            border: isToday && !isSel
                                ? Border.all(color: cs.primary, width: 1.4)
                                : null,
                          ),
                          child: Text(
                            '$dayNum',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isSel || isToday ? FontWeight.w800 : FontWeight.w500,
                              color: isSel ? cs.onPrimary : null,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  final now = DateTime.now();
                  Navigator.of(ctx).pop(DateTime(now.year, now.month, now.day));
                },
                child: Text(context.tr('Today', 'اليوم')),
              ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(null),
                child: Text(context.tr('Cancel', 'إلغاء')),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(selected),
                child: Text(context.tr('Select', 'اختيار')),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _loadSavedPlaces() async {
    final places = await SavedPlacesService.loadPlaces();
    if (!mounted) return;
    setState(() {
      _savedPlaces = places;
      if (_useLocation &&
          _selectedPlaceId.isNotEmpty &&
          _selectedLat == null) {
        final match = places.where((p) => p.id == _selectedPlaceId).firstOrNull;
        if (match != null) {
          _selectedPlaceName = match.name;
          _selectedLat = match.lat;
          _selectedLng = match.lng;
          _selectedRadiusMeters = match.radiusMeters;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewPadding.bottom;
    final mainDefaultUri = ref.watch(defaultRingtoneUriProvider);
    final mainDefaultName = ref.watch(defaultRingtoneNameProvider);
    final savedBuddies = ref.watch(buddiesStreamProvider).valueOrNull ?? const <SavedBuddy>[];
    final savedGroups = ref.watch(groupsStreamProvider).valueOrNull ?? const <SavedGroup>[];
    final buddyMap = {for (final b in savedBuddies) b.id: b};

    return Scaffold(
      appBar: AppBar(
        flexibleSpace: AppTheme.appBarFlexibleSpaceOf(context),
        title: Text(
          widget.existing == null
              ? context.tr('New Alarm', 'منبه جديد')
              : context.tr('Edit Alarm', 'تعديل المنبه'),
        ),
        actions: [
          if (widget.existing != null)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                await ref
                    .read(alarmRepositoryProvider)
                    .deleteAlarm(widget.existing!.id);
                if (mounted) Navigator.of(context).pop();
              },
            ),
        ],
      ),
      body: AppTheme.wrapBodyWithGradient(
        context,
        SafeArea(
          top: false,
          child: Form(
          key: _formKey,
          child: Builder(
            builder: (context) {
              final useEditorGlass = AppTheme.isGlassOf(context) &&
                  ref.watch(glassEditorEnabledProvider);
              Widget editorCard({
                required Widget child,
                EdgeInsetsGeometry margin = EdgeInsets.zero,
              }) {
                if (!useEditorGlass) {
                  return Card(margin: margin, child: child);
                }
                return RepaintBoundary(
                  child: Container(
                    margin: margin,
                    decoration: AppTheme.glassCardDecorationOf(
                      context,
                      radius: 20.0,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20.0),
                      child: AppTheme.glassCardInnerOverlay(
                        context,
                        radius: 20.0,
                        child: child,
                      ),
                    ),
                  ),
                );
              }

              final isBlinking = _titleBlinkTicks > 0 && _titleBlinkTicks < 10;
              final titleVisible = _titleBlinkTicks % 2 == 0;

              return ListView(
            padding: EdgeInsets.fromLTRB(14, 12, 14, 28 + bottomInset),
            children: [
              TextFormField(
                controller: _titleCtrl,
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  floatingLabelAlignment: FloatingLabelAlignment.center,
                  label: Center(
                    child: AnimatedOpacity(
                      opacity: titleVisible ? 1.0 : 0.15,
                      duration: const Duration(milliseconds: 140),
                      child: Text(
                        context.tr('Alarm Title', 'عنوان المنبه'),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: isBlinking
                              ? Theme.of(context).colorScheme.primary
                              : null,
                        ),
                      ),
                    ),
                  ),
                  hintText: context.tr('Alarm Title', 'عنوان المنبه'),
                  border: const OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? context.tr('Title is required', 'العنوان مطلوب')
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: context.tr('Notes (optional)', 'ملاحظات (اختياري)'),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    context.tr('Alarm For', 'المنبه لـ'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: _save,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: Text(
                      context.tr('Save', 'حفظ'),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SegmentedButton<AlarmType>(
                segments: [
                  ButtonSegment(
                    value: AlarmType.personal,
                    icon: const Icon(Icons.person_outline, size: 18),
                    label: Text(context.tr('Myself', 'لنفسي')),
                  ),
                  ButtonSegment(
                    value: AlarmType.buddy,
                    icon: const Icon(Icons.people_outline, size: 18),
                    label: Text(context.tr('Buddy', 'صديق')),
                  ),
                  ButtonSegment(
                    value: AlarmType.group,
                    icon: const Icon(Icons.groups_outlined, size: 18),
                    label: Text(context.tr('Group', 'مجموعة')),
                  ),
                ],
                selected: {_alarmType},
                onSelectionChanged: (sel) {
                  setState(() {
                    _alarmType = sel.first;
                    if (_alarmType == AlarmType.personal) {
                      _participants = [];
                      _selectedBuddyId = null;
                      _selectedGroupId = null;
                    } else if (_alarmType == AlarmType.buddy) {
                      _selectedGroupId = null;
                      if (_selectedBuddyId == null && savedBuddies.isNotEmpty) {
                        _selectedBuddyId = savedBuddies.first.id;
                        _participants = [savedBuddies.first.toAlarmParticipant()];
                      } else if (_selectedBuddyId != null && buddyMap[_selectedBuddyId] != null) {
                        _participants = [buddyMap[_selectedBuddyId]!.toAlarmParticipant()];
                      } else {
                        _participants = [];
                      }
                    } else if (_alarmType == AlarmType.group) {
                      _selectedBuddyId = null;
                      if (_selectedGroupId == null && savedGroups.isNotEmpty) {
                        final g = savedGroups.first;
                        _selectedGroupId = g.id;
                        _participants = g.members
                            .map((m) => m.toAlarmParticipant())
                            .toList();
                      }
                    }
                  });
                },
              ),
              if (_alarmType == AlarmType.buddy) ...[
                const SizedBox(height: 12),
                editorCard(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.people_alt_rounded,
                              color: AppTheme.buddyPurple,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                context.tr('Choose a Saved Buddy', 'اختر صديقاً من المحفوظين'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const BuddiesScreen(),
                                ),
                              ),
                              child: Text(context.tr('Manage', 'إدارة')),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (savedBuddies.isEmpty)
                          Text(
                            context.tr(
                              'No saved buddies yet. Tap "Manage" to add buddies first.',
                              'لا يوجد أصدقاء محفوظون بعد. اضغط «إدارة» لإضافة أصدقاء أولاً.',
                            ),
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                          )
                        else
                          ...savedBuddies.map(
                            (b) => RadioListTile<String>(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              value: b.id,
                              groupValue: _selectedBuddyId,
                              title: Text(
                                b.name,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              subtitle: b.phone.isNotEmpty ? Text(b.phone) : null,
                              onChanged: (val) {
                                if (val == null) return;
                                setState(() {
                                  _selectedBuddyId = val;
                                  _participants = [b.toAlarmParticipant()];
                                });
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
              if (_alarmType == AlarmType.group) ...[
                const SizedBox(height: 12),
                editorCard(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.groups_rounded,
                              color: AppTheme.groupTeal,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                context.tr('Choose a Saved Group', 'اختر مجموعة من المحفوظات'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const GroupsScreen(),
                                ),
                              ),
                              child: Text(context.tr('Manage', 'إدارة')),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (savedGroups.isEmpty)
                          Text(
                            context.tr(
                              'No saved groups yet. Tap "Manage" to create a group first.',
                              'لا توجد مجموعات محفوظة بعد. اضغط «إدارة» لإنشاء مجموعة أولاً.',
                            ),
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                          )
                        else
                          ...savedGroups.map((g) {
                            final members =
                                g.members.map((m) => m.name).toList();
                            return RadioListTile<String>(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              value: g.id,
                              groupValue: _selectedGroupId,
                              title: Text(
                                g.name,
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text(
                                members.isNotEmpty
                                    ? '${members.length} • ${members.join('، ')}'
                                    : context.tr('No members', 'لا يوجد أعضاء'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onChanged: (val) {
                                if (val == null) return;
                                setState(() {
                                  _selectedGroupId = val;
                                  _participants = g.members
                                      .map((m) => m.toAlarmParticipant())
                                      .toList();
                                });
                              },
                            );
                          }),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              // Linked Note from U3m Notes (optional)
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.auto_stories_rounded,
                        color: Color(0xFF0EA5E9),
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr(
                                'Linked Note (U3m Notes)',
                                'ملاحظة مرتبطة (ملاحظات U3m)',
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              _linkedNoteTitle.isNotEmpty
                                  ? _linkedNoteTitle
                                  : context.tr(
                                      'Optional — attach a note to this alarm',
                                      'اختياري — اربط ملاحظة بهذا المنبّه',
                                    ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: _linkedNoteTitle.isNotEmpty
                                    ? const Color(0xFF0EA5E9)
                                    : Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_linkedNoteId.isNotEmpty)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: context.tr('Unlink note', 'إلغاء الربط'),
                          icon: const Icon(
                            Icons.link_off_rounded,
                            size: 19,
                            color: Color(0xFFEF4444),
                          ),
                          onPressed: () => setState(() {
                            _linkedNoteId = '';
                            _linkedNoteTitle = '';
                          }),
                        ),
                      TextButton(
                        onPressed: () async {
                          final picked = await Navigator.of(context).push<RichNote>(
                            MaterialPageRoute(
                              builder: (_) =>
                                  const RichNotesScreen(pickMode: true),
                            ),
                          );
                          if (picked != null && mounted) {
                            setState(() {
                              _linkedNoteId = picked.id;
                              _linkedNoteTitle = picked.displayTitle;
                              if (_titleCtrl.text.trim().isEmpty) {
                                _titleCtrl.text = picked.displayTitle;
                              }
                              if (_notesCtrl.text.trim().isEmpty) {
                                _notesCtrl.text = picked.toPlainText();
                              }
                              if (_checklistItems.isEmpty &&
                                  picked.checklistItems.isNotEmpty) {
                                _checklistItems = picked.checklistItems
                                    .where((e) => !e.done)
                                    .map((e) => e.text)
                                    .toList();
                              }
                            });
                          }
                        },
                        child: Text(
                          _linkedNoteId.isNotEmpty
                              ? context.tr('Change', 'تغيير')
                              : context.tr('Link', 'ربط'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Trigger Conditions: Date / Time / Location (any 1, 2, or all 3)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('Trigger Conditions', 'شروط إطلاق المنبّه'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          FilterChip(
                            avatar: Icon(
                              Icons.calendar_today_rounded,
                              size: 16,
                              color: _useDate
                                  ? Colors.white
                                  : Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                            label: Text(
                              context.tr('Date', 'التاريخ'),
                              style: TextStyle(
                                fontWeight:
                                    _useDate ? FontWeight.w800 : FontWeight.w600,
                                color: _useDate
                                    ? Colors.white
                                    : Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                            selected: _useDate,
                            checkmarkColor: Colors.white,
                            selectedColor: const Color(0xFF2563EB),
                            backgroundColor:
                                Theme.of(context).brightness == Brightness.dark
                                    ? const Color(0xFF2B3038)
                                    : const Color(0xFFE5E7EB),
                            side: BorderSide(
                              color: _useDate
                                  ? const Color(0xFF1D4ED8)
                                  : const Color(0xFF9CA3AF),
                              width: _useDate ? 1.6 : 1.0,
                            ),
                            onSelected: (v) {
                              if (!v && !_useTime && !_useLocation) return;
                              setState(() => _useDate = v);
                            },
                          ),
                          FilterChip(
                            avatar: Icon(
                              Icons.schedule_rounded,
                              size: 16,
                              color: _useTime
                                  ? Colors.white
                                  : Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                            label: Text(
                              context.tr('Time', 'الساعة'),
                              style: TextStyle(
                                fontWeight:
                                    _useTime ? FontWeight.w800 : FontWeight.w600,
                                color: _useTime
                                    ? Colors.white
                                    : Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                            selected: _useTime,
                            checkmarkColor: Colors.white,
                            selectedColor: const Color(0xFF7C3AED),
                            backgroundColor:
                                Theme.of(context).brightness == Brightness.dark
                                    ? const Color(0xFF2B3038)
                                    : const Color(0xFFE5E7EB),
                            side: BorderSide(
                              color: _useTime
                                  ? const Color(0xFF6D28D9)
                                  : const Color(0xFF9CA3AF),
                              width: _useTime ? 1.6 : 1.0,
                            ),
                            onSelected: (v) {
                              if (!v && !_useDate && !_useLocation) return;
                              setState(() {
                                _useTime = v;
                                if (v) _locationTimeMode = 'any';
                              });
                            },
                          ),
                          FilterChip(
                            avatar: Icon(
                              Icons.location_on_rounded,
                              size: 16,
                              color: _useLocation
                                  ? Colors.white
                                  : Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                            label: Text(
                              context.tr('Location', 'المكان'),
                              style: TextStyle(
                                fontWeight:
                                    _useLocation ? FontWeight.w800 : FontWeight.w600,
                                color: _useLocation
                                    ? Colors.white
                                    : Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                            selected: _useLocation,
                            checkmarkColor: Colors.white,
                            selectedColor: const Color(0xFF059669),
                            backgroundColor:
                                Theme.of(context).brightness == Brightness.dark
                                    ? const Color(0xFF2B3038)
                                    : const Color(0xFFE5E7EB),
                            side: BorderSide(
                              color: _useLocation
                                  ? const Color(0xFF047857)
                                  : const Color(0xFF9CA3AF),
                              width: _useLocation ? 1.6 : 1.0,
                            ),
                            onSelected: (v) {
                              if (!v && !_useDate && !_useTime) return;
                              setState(() {
                                _useLocation = v;
                                if (v) {
                                  // Disable standalone Time picker when Location is selected
                                  // so it never conflicts with location time window.
                                  _useTime = false;
                                } else {
                                  _locationTimeMode = 'any';
                                }
                              });
                              if (v) {
                                ref
                                    .read(nativeAlarmChannelProvider)
                                    .requestLocationPermission();
                              }
                            },
                          ),
                        ],
                      ),
                      if (_useLocation) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _selectedPlaceName.isNotEmpty
                                    ? '📍 $_selectedPlaceName (${_selectedRadiusMeters}${context.tr('m', 'م')})'
                                    : context.tr(
                                        'No place selected yet',
                                        'لم يتم اختيار مكان بعد',
                                      ),
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: _selectedPlaceName.isNotEmpty
                                      ? Theme.of(context).colorScheme.primary
                                      : const Color(0xFFDC2626),
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () async {
                                final picked = await Navigator.of(context)
                                    .push<SavedPlace>(
                                  MaterialPageRoute(
                                    builder: (_) => const SavedPlacesScreen(
                                      pickMode: true,
                                    ),
                                  ),
                                );
                                await _loadSavedPlaces();
                                if (picked != null && mounted) {
                                  setState(() {
                                    _selectedPlaceId = picked.id;
                                    _selectedPlaceName = picked.name;
                                    _selectedLat = picked.lat;
                                    _selectedLng = picked.lng;
                                    _selectedRadiusMeters = picked.radiusMeters;
                                  });
                                }
                              },
                              icon: const Icon(Icons.add_location_alt_rounded,
                                  size: 18),
                              label: Text(context.tr('Choose', 'اختيار / إضافة')),
                            ),
                          ],
                        ),
                        if (_savedPlaces.isNotEmpty)
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: _savedPlaces
                                .map(
                                  (p) => ChoiceChip(
                                    label: Text(p.name),
                                    selected: _selectedPlaceId == p.id,
                                    onSelected: (_) => setState(() {
                                      _selectedPlaceId = p.id;
                                      _selectedPlaceName = p.name;
                                      _selectedLat = p.lat;
                                      _selectedLng = p.lng;
                                      _selectedRadiusMeters = p.radiusMeters;
                                    }),
                                  ),
                                )
                                .toList(),
                          ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                context.tr(
                                  'Delay after arrival: $_locationDelayMinutes min',
                                  'التأخير بعد الوصول: $_locationDelayMinutes دقيقة',
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () => setState(() {
                                _locationDelayMinutes =
                                    (_locationDelayMinutes - 5).clamp(0, 180);
                              }),
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () => setState(() {
                                _locationDelayMinutes =
                                    (_locationDelayMinutes + 5).clamp(0, 180);
                              }),
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [0, 10, 15, 25, 30, 45, 60]
                              .map(
                                (m) => ChoiceChip(
                                  label: Text('$m ${context.tr('m', 'د')}'),
                                  selected: _locationDelayMinutes == m,
                                  onSelected: (_) =>
                                      setState(() => _locationDelayMinutes = m),
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          context.tr(
                            'Allowed arrival time window',
                            'نطاق الوقت المسموح لتفعيل المنبّه عند الوصول',
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            ('any', context.tr('Any time', 'أي وقت')),
                            ('between', context.tr('Between', 'من .. إلى ..')),
                            ('after', context.tr('After (>)', 'أكبر من')),
                            ('before', context.tr('Before (<)', 'أصغر من')),
                          ].map((entry) {
                            final mode = entry.$1;
                            final label = entry.$2;
                            final isSelected = _locationTimeMode == mode;
                            return ChoiceChip(
                              label: Text(
                                label,
                                style: TextStyle(
                                  fontWeight: isSelected
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: isSelected
                                      ? Colors.white
                                      : Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                ),
                              ),
                              selected: isSelected,
                              selectedColor: const Color(0xFF059669),
                              backgroundColor: Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? const Color(0xFF2B3038)
                                  : const Color(0xFFE5E7EB),
                              onSelected: (_) => setState(() {
                                _locationTimeMode = mode;
                                if (mode != 'any') {
                                  // Keep standalone clock picker disabled so there's no conflict
                                  _useTime = false;
                                }
                              }),
                            );
                          }).toList(),
                        ),
                        if (_locationTimeMode == 'between' ||
                            _locationTimeMode == 'after' ||
                            _locationTimeMode == 'before') ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              if (_locationTimeMode == 'between' ||
                                  _locationTimeMode == 'after')
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () async {
                                      final init = TimeOfDay(
                                        hour: (_locationStartMinutes ~/ 60) % 24,
                                        minute: _locationStartMinutes % 60,
                                      );
                                      final picked = await showTimePicker(
                                        context: context,
                                        initialTime: init,
                                      );
                                      if (picked != null && mounted) {
                                        setState(() {
                                          _locationStartMinutes =
                                              picked.hour * 60 + picked.minute;
                                        });
                                      }
                                    },
                                    icon: const Icon(
                                      Icons.schedule_rounded,
                                      size: 16,
                                    ),
                                    label: Text(
                                      '${_locationTimeMode == 'between' ? context.tr('From', 'من') : context.tr('After', 'أكبر من')}: '
                                      '${TimeOfDay(hour: (_locationStartMinutes ~/ 60) % 24, minute: _locationStartMinutes % 60).format(context)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              if (_locationTimeMode == 'between')
                                const SizedBox(width: 8),
                              if (_locationTimeMode == 'between' ||
                                  _locationTimeMode == 'before')
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () async {
                                      final init = TimeOfDay(
                                        hour: (_locationEndMinutes ~/ 60) % 24,
                                        minute: _locationEndMinutes % 60,
                                      );
                                      final picked = await showTimePicker(
                                        context: context,
                                        initialTime: init,
                                      );
                                      if (picked != null && mounted) {
                                        setState(() {
                                          _locationEndMinutes =
                                              picked.hour * 60 + picked.minute;
                                        });
                                      }
                                    },
                                    icon: const Icon(
                                      Icons.schedule_rounded,
                                      size: 16,
                                    ),
                                    label: Text(
                                      '${_locationTimeMode == 'between' ? context.tr('To', 'إلى') : context.tr('Before', 'أصغر من')}: '
                                      '${TimeOfDay(hour: (_locationEndMinutes ~/ 60) % 24, minute: _locationEndMinutes % 60).format(context)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                        if (_useTime) ...[
                          const SizedBox(height: 6),
                          Text(
                            context.tr(
                              'If you are not at this place at the set time, the alarm waits up to 1 hour then skips silently without ringing.',
                              'إذا لم تكن في المكان عند الساعة المحددة، ينتظر التطبيق ساعة واحدة ثم يتجاهل المنبّه بدون رنين ويسجل ذلك في الإشعارات.',
                            ),
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Doubled Date card + Doubled Circular Clock-style Time picker
              Builder(
                builder: (context) {
                  final cs = Theme.of(context).colorScheme;
                  final dayLabel = context.df('EEEE').format(_selectedDate);
                  final dateLabel =
                      '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Doubled Date Card
                      Expanded(
                        child: Material(
                          color: cs.primaryContainer.withOpacity(0.32),
                          borderRadius: BorderRadius.circular(18),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () async {
                              final picked = await _showBilingualDatePickerDialog(_selectedDate);
                              if (picked != null) {
                                setState(() => _selectedDate = picked);
                              }
                            },
                            child: Container(
                              height: 112,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: cs.primary.withOpacity(0.65),
                                  width: 1.6,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.calendar_month_rounded, size: 28, color: cs.primary),
                                  const SizedBox(height: 6),
                                  Text(
                                    dayLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: cs.primary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    dateLabel,
                                    maxLines: 1,
                                    softWrap: false,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      color: cs.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      // Doubled Circular Clock-Face Time Picker (disabled ONLY when _useTime is false)
                      Opacity(
                        opacity: _useTime ? 1.0 : 0.42,
                        child: IgnorePointer(
                          ignoring: !_useTime,
                          child: Material(
                            color: _useTime
                                ? cs.primaryContainer.withOpacity(0.45)
                                : cs.surfaceContainerHighest.withOpacity(0.55),
                            shape: const CircleBorder(),
                            elevation: _useTime ? 4 : 0,
                            shadowColor: cs.primary.withOpacity(0.35),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: _useTime
                                  ? () async {
                                      final picked = await showTimePicker(
                                        context: context,
                                        initialTime: _selectedTime,
                                      );
                                      if (picked != null) {
                                        setState(() => _selectedTime = picked);
                                      }
                                    }
                                  : null,
                              child: Container(
                                width: 116,
                                height: 116,
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: _useTime
                                        ? cs.primary
                                        : cs.outline.withOpacity(0.6),
                                    width: _useTime ? 3.0 : 1.8,
                                  ),
                                ),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    // Subtle clock-face markers at 12, 3, 6, 9
                                    Align(
                                      alignment: Alignment.topCenter,
                                      child: Container(
                                        width: 4,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          color: (_useTime
                                                  ? cs.primary
                                                  : cs.outline)
                                              .withOpacity(0.75),
                                          borderRadius: BorderRadius.circular(2),
                                        ),
                                      ),
                                    ),
                                    Align(
                                      alignment: Alignment.bottomCenter,
                                      child: Container(
                                        width: 4,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          color: (_useTime
                                                  ? cs.primary
                                                  : cs.outline)
                                              .withOpacity(0.75),
                                          borderRadius: BorderRadius.circular(2),
                                        ),
                                      ),
                                    ),
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: Container(
                                        width: 6,
                                        height: 4,
                                        decoration: BoxDecoration(
                                          color: (_useTime
                                                  ? cs.primary
                                                  : cs.outline)
                                              .withOpacity(0.75),
                                          borderRadius: BorderRadius.circular(2),
                                        ),
                                      ),
                                    ),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: Container(
                                        width: 6,
                                        height: 4,
                                        decoration: BoxDecoration(
                                          color: (_useTime
                                                  ? cs.primary
                                                  : cs.outline)
                                              .withOpacity(0.75),
                                          borderRadius: BorderRadius.circular(2),
                                        ),
                                      ),
                                    ),
                                    Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          _useTime
                                              ? Icons.access_time_filled_rounded
                                              : Icons.timer_off_outlined,
                                          size: 20,
                                          color: _useTime
                                              ? cs.primary
                                              : cs.onSurfaceVariant,
                                        ),
                                        const SizedBox(height: 3),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10),
                                            child: Text(
                                              _useTime
                                                  ? _selectedTime.format(context)
                                                  : context.tr(
                                                      'Disabled',
                                                      'معطّل',
                                                    ),
                                              maxLines: 1,
                                              style: TextStyle(
                                                fontSize: _useTime ? 16.5 : 13.5,
                                                fontWeight: FontWeight.w900,
                                                color: _useTime
                                                    ? cs.onSurface
                                                    : cs.onSurfaceVariant,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _showHijriPickerDialog,
                      icon: const Icon(Icons.nights_stay_outlined, size: 18),
                      label: Text(
                        context.isAr
                            ? HijriDate.fromGregorian(_selectedDate).formatAr()
                            : HijriDate.fromGregorian(_selectedDate).formatEn(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _showPrayerTimePickerDialog,
                      icon: const Icon(Icons.mosque_outlined, size: 18),
                      label: Text(
                        context.tr('Prayer Times', 'مواقيت الصلاة'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<RepeatFrequency>(
                value: _repeatFreq,
                decoration: InputDecoration(
                  labelText: context.tr('Repeat', 'التكرار'),
                  border: const OutlineInputBorder(),
                ),
                items: RepeatFrequency.values
                    .map(
                      (f) => DropdownMenuItem(
                        value: f,
                        child: Text(
                          f == RepeatFrequency.custom
                              ? 'CUSTOM / تخصيص'
                              : context.trLabel(
                                  f.name == 'none' ? 'NONE' : f.name.toUpperCase(),
                                ),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) async {
                  if (v == null) return;
                  setState(() => _repeatFreq = v);
                  if (v == RepeatFrequency.custom) {
                    await _openCustomRepeatScreen();
                  }
                },
              ),
              if (_repeatFreq == RepeatFrequency.custom) ...[
                const SizedBox(height: 8),
                editorCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const Icon(
                      Icons.check_box,
                      color: Color(0xFF00C853),
                    ),
                    title: Text(
                      context.trLabel(
                        RepeatRule(
                          frequency: RepeatFrequency.custom,
                          interval: _customInterval,
                          customUnit: _customUnit,
                          weekdays: _weekdays,
                          lastDayOfMonth: _lastDayOfMonth,
                          nthWeekday: _nthWeekday,
                          customPreset: _customPreset,
                        ).displayLabel,
                      ),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    trailing: TextButton(
                      onPressed: _openCustomRepeatScreen,
                      child: Text(context.tr('Change', 'تغيير')),
                    ),
                    onTap: _openCustomRepeatScreen,
                  ),
                ),
              ],
              if (_repeatFreq == RepeatFrequency.weekly) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: List.generate(7, (i) {
                    final day = i + 1;
                    const labelsAr = ['إ', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'];
                    const labelsEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
                    final selected = _weekdays.contains(day);
                    return FilterChip(
                      visualDensity: VisualDensity.compact,
                      labelPadding: const EdgeInsets.symmetric(horizontal: 2),
                      label: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            labelsAr[i],
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                            ),
                          ),
                          Text(
                            labelsEn[i],
                            style: const TextStyle(
                              fontSize: 8,
                              fontWeight: FontWeight.w600,
                              height: 1.0,
                            ),
                          ),
                        ],
                      ),
                      selected: selected,
                      onSelected: (v) {
                        setState(() {
                          if (v) {
                            _weekdays.add(day);
                          } else {
                            _weekdays.remove(day);
                          }
                        });
                      },
                    );
                  }),
                ),
              ],
              if (_repeatFreq != RepeatFrequency.none) ...[
                const SizedBox(height: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () async {
                    final initial = _repeatEndDateUtc?.toLocal() ??
                        _selectedDate.add(const Duration(days: 30));
                    final picked = await _showBilingualDatePickerDialog(initial);
                    if (picked != null) {
                      setState(() {
                        _repeatEndDateUtc = DateTime(
                          picked.year,
                          picked.month,
                          picked.day,
                          23,
                          59,
                          59,
                        ).toUtc();
                      });
                    }
                  },
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: context.tr(
                        'Alarm End Date (Optional)',
                        'تاريخ انتهاء المنبّه (اختياري)',
                      ),
                      prefixIcon: const Icon(Icons.event_busy_rounded, size: 20),
                      suffixIcon: _repeatEndDateUtc != null
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18),
                              tooltip: context.tr('Clear end date', 'مسح تاريخ الانتهاء'),
                              onPressed: () =>
                                  setState(() => _repeatEndDateUtc = null),
                            )
                          : null,
                      border: const OutlineInputBorder(),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    child: Text(
                      _repeatEndDateUtc == null
                          ? context.tr(
                              'No end date (repeats forever)',
                              'بدون تاريخ انتهاء (يتكرر باستمرار)',
                            )
                          : () {
                              final d = _repeatEndDateUtc!.toLocal();
                              return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
                            }(),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: _repeatEndDateUtc != null
                            ? FontWeight.w700
                            : FontWeight.w400,
                        color: _repeatEndDateUtc != null
                            ? null
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ],
              const Divider(height: 32),
              Text(
                context.tr('Snooze & Ringing', 'الغفوة والرنين'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              SwitchListTile(
                title: Text(
                  context.tr(
                    'Ring even on Vibrate / Silent',
                    'الرنين حتى في وضع الصامت والاهتزاز',
                  ),
                ),
                value: _ringOnVibrateSilent,
                onChanged: (v) => setState(() => _ringOnVibrateSilent = v),
              ),
              SwitchListTile(
                title: Text(
                  context.tr(
                    'Gradual volume increase',
                    'رفع الصوت تدريجياً',
                  ),
                ),
                value: _gradualVolume,
                onChanged: (v) => setState(() => _gradualVolume = v),
              ),
              SwitchListTile(
                title: Text(context.tr('Vibrate', 'اهتزاز')),
                value: _vibrate,
                onChanged: (v) => setState(() => _vibrate = v),
              ),
              SwitchListTile(
                title: Text(
                  context.tr(
                    'Auto-snooze after ring duration',
                    'غفوة تلقائية بعد انتهاء مدة الرنين',
                  ),
                ),
                value: _autoSnooze,
                onChanged: (v) => setState(() => _autoSnooze = v),
              ),
              ListTile(
                title: Text(
                  context.tr(
                    'Ring Duration: $_ringDurationSec sec (0 = continuous)',
                    'مدة الرنين: $_ringDurationSec ثانية (0 = مستمر)',
                  ),
                ),
                subtitle: Slider(
                  value: _ringDurationSec.toDouble(),
                  min: 0,
                  max: 60,
                  divisions: 12,
                  onChanged: (v) =>
                      setState(() => _ringDurationSec = v.round()),
                ),
              ),
              ListTile(
                title: Text(
                  '${context.tr('Volume', 'مستوى الصوت')}: ${(_volume * 100).round()}%',
                ),
                subtitle: Slider(
                  value: _volume,
                  min: 0.1,
                  max: 1.0,
                  onChanged: (v) => setState(() => _volume = v),
                ),
              ),
              editorCard(
                margin: const EdgeInsets.symmetric(vertical: 6),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.music_note),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _ringtoneDisplayLabel(
                                context,
                                mainDefaultUri,
                                mainDefaultName,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          if (_ringtoneUri.startsWith('/'))
                            IconButton.filledTonal(
                              onPressed: _togglePreview,
                              icon: Icon(
                                _isPreviewing ? Icons.stop : Icons.play_arrow,
                              ),
                              tooltip: context.tr('Preview', 'معاينة'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _pickCustomAudio,
                            icon: const Icon(Icons.audio_file_outlined, size: 18),
                            label: Text(
                              context.tr(
                                'Choose Ringtone for this Alarm',
                                'اختيار نغمة خاصة لهذا المنبه',
                              ),
                            ),
                          ),
                          FilledButton.tonalIcon(
                            style: _isRecordingMemo
                                ? FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFFDC2626),
                                    foregroundColor: Colors.white,
                                  )
                                : null,
                            onPressed: _toggleVoiceMemoRecording,
                            icon: Icon(
                              _isRecordingMemo ? Icons.stop_circle : Icons.mic_rounded,
                              size: 18,
                            ),
                            label: Text(
                              _isRecordingMemo
                                  ? context.tr('Stop Recording', 'إيقاف التسجيل')
                                  : context.tr('Record Voice Tone', 'تسجيل نغمة بصوتك'),
                            ),
                          ),
                          if (_ringtoneUri != mainDefaultUri)
                            TextButton.icon(
                              onPressed: () async {
                                if (_isPreviewing) {
                                  await _previewPlayer.stop();
                                }
                                setState(() {
                                  _isPreviewing = false;
                                  _ringtoneUri = mainDefaultUri;
                                });
                              },
                              icon: const Icon(Icons.restore, size: 18),
                              label: Text(
                                context.tr(
                                  'Use Main Default Ringtone',
                                  'استخدام النغمة الرئيسية الافتراضية',
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              // Category Tag, Pre-Alarm Reminder & Wake-up Challenge
              editorCard(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('Category Tag', 'تصنيف المنبّه (وسم)'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ('', context.tr('None', 'بدون')),
                          ('medicine', context.tr('Medicine', 'دواء')),
                          ('work', context.tr('Work', 'عمل')),
                          ('worship', context.tr('Worship', 'عبادات')),
                          ('appointments', context.tr('Appointments', 'مواعيد')),
                        ].map((entry) {
                          final selected = _categoryTag == entry.$1;
                          return ChoiceChip(
                            label: Text(entry.$2, style: const TextStyle(fontSize: 12)),
                            selected: selected,
                            onSelected: (_) => setState(() => _categoryTag = entry.$1),
                          );
                        }).toList(),
                      ),
                      const Divider(height: 20),
                      Row(
                        children: [
                          const Icon(Icons.notifications_paused_rounded, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              context.tr(
                                'Pre-Alarm Early Reminder',
                                'تذكير هادئ قبل المنبّه',
                              ),
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            ),
                          ),
                          DropdownButton<int>(
                            underline: const SizedBox.shrink(),
                            value: _preAlarmMinutes,
                            items: [
                              DropdownMenuItem(value: 0, child: Text(context.tr('Off', 'إيقاف'))),
                              DropdownMenuItem(value: 5, child: Text(context.tr('5 min before', 'قبل 5 دقائق'))),
                              DropdownMenuItem(value: 10, child: Text(context.tr('10 min before', 'قبل 10 دقائق'))),
                              DropdownMenuItem(value: 15, child: Text(context.tr('15 min before', 'قبل 15 دقيقة'))),
                              DropdownMenuItem(value: 30, child: Text(context.tr('30 min before', 'قبل 30 دقيقة'))),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => _preAlarmMinutes = v);
                            },
                          ),
                        ],
                      ),
                      const Divider(height: 16),
                      Row(
                        children: [
                          const Icon(Icons.psychology_rounded, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              context.tr(
                                'Wake-up Challenge',
                                'تحدّي الاستيقاظ لإغلاق المنبّه',
                              ),
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            ),
                          ),
                          DropdownButton<String>(
                            underline: const SizedBox.shrink(),
                            value: _wakeChallenge,
                            items: [
                              DropdownMenuItem(value: 'none', child: Text(context.tr('None', 'بدون تحدّي'))),
                              DropdownMenuItem(value: 'math', child: Text(context.tr('Math Problem', 'مسألة حسابية'))),
                              DropdownMenuItem(value: 'shake', child: Text(context.tr('Shake Phone', 'هزّ الهاتف'))),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => _wakeChallenge = v);
                            },
                          ),
                        ],
                      ),
                      const Divider(height: 16),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(Icons.record_voice_over_rounded, size: 20),
                        title: Text(
                          context.tr(
                            'Speaking Alarm (Read Title Aloud)',
                            'المنبّه الناطق (قراءة اسم المنبّه بصوت عالٍ)',
                          ),
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                        value: _speakTitleOnRing,
                        onChanged: (v) => setState(() => _speakTitleOnRing = v),
                      ),
                      const Divider(height: 16),
                      Text(
                        context.tr(
                          'Alarm Checklist (shown when ringing)',
                          'قائمة مهام داخل المنبّه (تظهر عند الرنين)',
                        ),
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _checklistInputCtrl,
                              decoration: InputDecoration(
                                hintText: context.tr(
                                  'e.g. Keys, Wallet, Charger...',
                                  'مثلاً: المفاتيح، المحفظة، الشاحن...',
                                ),
                                isDense: true,
                              ),
                              onSubmitted: (v) {
                                final t = v.trim();
                                if (t.isEmpty) return;
                                setState(() {
                                  _checklistItems.add(t);
                                  _checklistInputCtrl.clear();
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton.filledTonal(
                            icon: const Icon(Icons.add),
                            onPressed: () {
                              final t = _checklistInputCtrl.text.trim();
                              if (t.isEmpty) return;
                              setState(() {
                                _checklistItems.add(t);
                                _checklistInputCtrl.clear();
                              });
                            },
                          ),
                        ],
                      ),
                      if (_checklistItems.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: _checklistItems
                              .map(
                                (item) => Chip(
                                  label: Text(item, style: const TextStyle(fontSize: 12)),
                                  deleteIcon: const Icon(Icons.close, size: 16),
                                  onDeleted: () => setState(() {
                                    _checklistItems.remove(item);
                                  }),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _save,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(context.tr('Save Alarm', 'حفظ المنبه')),
                ),
              ),
            ],
          );
          },
          ),
        ),
      ),
      ),
    );
  }
}
