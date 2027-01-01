import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/platform/native_voice_channel.dart';
import '../../domain/entities/alarm.dart';
import '../../domain/services/prayer_times_calculator.dart';
import '../../l10n/tr.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import 'help_screen.dart';
import 'phone_auth_screen.dart';
import 'rich_notes_settings_screen.dart';
import 'saved_places_screen.dart';
import 'sticky_notes_screen.dart';

class SettingsTab extends ConsumerStatefulWidget {
  const SettingsTab({super.key});

  @override
  ConsumerState<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends ConsumerState<SettingsTab> {
  final AudioPlayer _previewPlayer = AudioPlayer();
  bool _isPreviewing = false;

  // Offline voice mode state
  StreamSubscription<VoiceEvent>? _voiceSub;
  OfflineVoiceStatus _offlineStatus = const OfflineVoiceStatus();
  bool _voskWifiOnly = true;
  bool _isDownloadingOnDevice = false;
  int _onDeviceProgress = 0;
  bool _isDownloadingVosk = false;
  int _voskProgress = 0;
  String? _offlineProgressMsg;

  // Prayer alerts & Adhan sound state (Egypt regions + online sync + per-prayer offsets + 4 Adhan sounds)
  String _prayerCityId = 'cairo';
  bool _prayerAutoOnline = true;
  bool _isSyncingPrayerOnline = false;
  Map<PrayerName, DateTime>? _todayOnlinePrayerTimes;
  final Map<PrayerName, int> _prayerOffsets = {
    PrayerName.fajr: 0,
    PrayerName.dhuhr: 0,
    PrayerName.asr: 0,
    PrayerName.maghrib: 0,
    PrayerName.isha: 0,
  };
  String _selectedAdhanSound = 'adhan_1';
  // Optional per-prayer custom Adhan sound ('' = use global _selectedAdhanSound)
  final Map<PrayerName, String> _perPrayerAdhanSounds = {
    PrayerName.fajr: '',
    PrayerName.dhuhr: '',
    PrayerName.asr: '',
    PrayerName.maghrib: '',
    PrayerName.isha: '',
  };
  bool _prayerMuteWhenSilent = true;
  String? _previewingAdhanKey;
  static const List<Map<String, String>> _adhanSoundOptions = [
    {'key': 'adhan_1', 'ar': 'صوت الأذان 1', 'en': 'Adhan Sound 1'},
    {'key': 'adhan_2', 'ar': 'صوت الأذان 2', 'en': 'Adhan Sound 2'},
    {'key': 'adhan_3', 'ar': 'صوت الأذان 3', 'en': 'Adhan Sound 3'},
    {'key': 'adhan_4', 'ar': 'صوت الأذان 4', 'en': 'Adhan Sound 4'},
  ];
  final Map<PrayerName, bool> _enabledPrayers = {
    PrayerName.fajr: true,
    PrayerName.dhuhr: true,
    PrayerName.asr: true,
    PrayerName.maghrib: true,
    PrayerName.isha: true,
  };

  // Collapsible settings sections (all closed by default; open on tap)
  static const List<String> _allSectionKeys = <String>[
    'account',
    'appearance',
    'sounds',
    'prayer',
    'voice',
    'backup',
    'system',
  ];
  final Set<String> _openSections = <String>{};

  @override
  void initState() {
    super.initState();
    Future.microtask(_initOfflineStatus);
    Future.microtask(_loadPrayerSettings);
  }

  Future<void> _loadPrayerSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final savedSound = prefs.getString('prayer_adhan_sound') ?? 'adhan_1';
    final legacyOffset = prefs.getInt('prayer_offset_min') ?? 0;
    final cityId = prefs.getString('prayer_city_id') ?? 'cairo';
    final autoOnline = prefs.getBool('prayer_auto_online') ?? true;
    final loadedOffsets = <PrayerName, int>{
      for (final p in _prayerOffsets.keys)
        p: prefs.getInt('prayer_offset_${p.name}') ?? legacyOffset,
    };
    final city = PrayerTimesCalculator.cityById(cityId);
    final cachedOnline = autoOnline
        ? PrayerTimesCalculator.loadCachedOnlineTimesForDate(
            prefs,
            DateTime.now(),
            city: city,
            perPrayerOffsets: loadedOffsets,
          )
        : null;
    setState(() {
      _prayerCityId = cityId;
      _prayerAutoOnline = autoOnline;
      _prayerOffsets
        ..clear()
        ..addAll(loadedOffsets);
      _todayOnlinePrayerTimes = cachedOnline;
      _prayerMuteWhenSilent = prefs.getBool('prayer_mute_when_silent') ?? true;
      _selectedAdhanSound = const ['adhan_1', 'adhan_2', 'adhan_3', 'adhan_4']
              .contains(savedSound)
          ? savedSound
          : 'adhan_1';
      for (final p in _enabledPrayers.keys) {
        _enabledPrayers[p] = prefs.getBool('prayer_enabled_${p.name}') ?? true;
        final ps = prefs.getString('prayer_sound_${p.name}') ?? '';
        _perPrayerAdhanSounds[p] =
            const ['adhan_1', 'adhan_2', 'adhan_3', 'adhan_4'].contains(ps)
                ? ps
                : '';
      }
    });
    if (autoOnline && cachedOnline == null) {
      unawaited(_syncPrayerTimesOnline(showSnack: false));
    }
  }

  Future<void> _syncPrayerTimesOnline({bool showSnack = true}) async {
    if (_isSyncingPrayerOnline) return;
    if (mounted) setState(() => _isSyncingPrayerOnline = true);
    try {
      final city = PrayerTimesCalculator.cityById(_prayerCityId);
      final now = DateTime.now();
      final today = await PrayerTimesCalculator.fetchOnlineTimesForDate(
        now,
        city: city,
        perPrayerOffsets: _prayerOffsets,
      );
      await PrayerTimesCalculator.fetchOnlineTimesForDate(
        now.add(const Duration(days: 1)),
        city: city,
        perPrayerOffsets: _prayerOffsets,
      );
      if (mounted) {
        setState(() {
          _todayOnlinePrayerTimes = today;
          _isSyncingPrayerOnline = false;
        });
      }
      if (today != null) {
        await _applyPrayerAlerts(showSnack: false);
        if (showSnack && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                context.tr(
                  'Synced official online prayer times for ${city.nameEn} ✓',
                  'تم تحديث مواقيت الصلاة الرسمية من الإنترنت لمنطقة ${city.nameAr} ✓',
                ),
              ),
            ),
          );
        }
      } else if (showSnack && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'No internet connection — using offline astronomical times',
                'لا يوجد اتصال بالإنترنت — تم استخدام الحساب الفلكي المحلي',
              ),
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _isSyncingPrayerOnline = false);
    }
  }

  Future<void> _togglePreviewAdhan(String soundKey) async {
    final native = ref.read(nativeAlarmChannelProvider);
    if (_previewingAdhanKey == soundKey) {
      await native.stopAdhanPreview();
      if (mounted) setState(() => _previewingAdhanKey = null);
      return;
    }
    final ok = await native.previewAdhanSound(soundKey);
    if (mounted) {
      setState(() => _previewingAdhanKey = ok ? soundKey : null);
    }
  }

  Future<void> _applyPrayerAlerts({bool showSnack = true}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('prayer_city_id', _prayerCityId);
    await prefs.setBool('prayer_auto_online', _prayerAutoOnline);
    for (final entry in _prayerOffsets.entries) {
      await prefs.setInt('prayer_offset_${entry.key.name}', entry.value);
    }
    await prefs.setString('prayer_adhan_sound', _selectedAdhanSound);
    await prefs.setBool('prayer_mute_when_silent', _prayerMuteWhenSilent);
    for (final entry in _enabledPrayers.entries) {
      await prefs.setBool('prayer_enabled_${entry.key.name}', entry.value);
    }
    for (final entry in _perPrayerAdhanSounds.entries) {
      await prefs.setString('prayer_sound_${entry.key.name}', entry.value);
    }

    final repo = ref.read(alarmRepositoryProvider);
    final uid = ref.read(currentUserIdProvider);
    final city = PrayerTimesCalculator.cityById(_prayerCityId);
    final nowLocal = DateTime.now();
    final todayTimes = await PrayerTimesCalculator.getBestTimesForDate(
      nowLocal,
      city: city,
      perPrayerOffsets: _prayerOffsets,
      useOnline: _prayerAutoOnline,
    );
    final tomorrowTimes = await PrayerTimesCalculator.getBestTimesForDate(
      nowLocal.add(const Duration(days: 1)),
      city: city,
      perPrayerOffsets: _prayerOffsets,
      useOnline: _prayerAutoOnline,
    );
    if (_prayerAutoOnline && mounted) {
      final cachedToday = PrayerTimesCalculator.loadCachedOnlineTimesForDate(
        prefs,
        nowLocal,
        city: city,
        perPrayerOffsets: _prayerOffsets,
      );
      if (cachedToday != null) {
        setState(() => _todayOnlinePrayerTimes = cachedToday);
      }
    }

    int scheduled = 0;
    for (final p in _enabledPrayers.keys) {
      final alarmId = 'prayer_${p.name}';
      final isOn = _enabledPrayers[p] ?? false;
      if (!isOn) {
        await repo.deleteAlarm(alarmId);
        continue;
      }
      var target = todayTimes[p]!;
      if (!target.isAfter(nowLocal)) {
        target = tomorrowTimes[p]!;
      }
      final customSound = _perPrayerAdhanSounds[p] ?? '';
      final effectiveSound =
          const ['adhan_1', 'adhan_2', 'adhan_3', 'adhan_4'].contains(customSound)
              ? customSound
              : _selectedAdhanSound;
      final titleAr = 'أذان ${PrayerTimesCalculator.labelAr(p)}';
      final alarm = Alarm(
        id: alarmId,
        ownerId: uid,
        title: titleAr,
        notes: city.nameAr,
        startAtUtc: target.toUtc(),
        creatorTimezoneId: 'Africa/Cairo',
        repeatRule: const RepeatRule(frequency: RepeatFrequency.daily),
        snoozeConfig: SnoozeConfig(
          snoozeDurationMinutes: 5,
          maxSnoozeCount: 1,
          ringDurationSeconds: 0,
          categoryTag: 'worship',
        ),
        ringtoneUri: effectiveSound,
        volume: 1.0,
        gradualVolume: false,
        vibrate: true,
        ringOnVibrateSilent: !_prayerMuteWhenSilent,
        type: AlarmType.personal,
        state: AlarmState.upcoming,
        isEnabled: true,
        updatedAtUtc: DateTime.now().toUtc(),
      );
      await repo.saveAlarm(alarm, syncToRemote: false);
      scheduled++;
    }

    if (showSnack && mounted) {
      final soundObj = _adhanSoundOptions.firstWhere(
        (s) => s['key'] == _selectedAdhanSound,
        orElse: () => _adhanSoundOptions.first,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Scheduled $scheduled prayer alerts (${soundObj['en']}) for ${city.nameEn} ✓',
              'تم تثبيت «${soundObj['ar']}» وجدولة $scheduled تنبيه صلاة لمنطقة ${city.nameAr} ✓',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _initOfflineStatus() async {
    final voice = ref.read(nativeVoiceChannelProvider);
    _voiceSub = voice.events.listen(_onVoiceProgressEvent);
    await _refreshOfflineStatus();
  }

  Future<void> _refreshOfflineStatus() async {
    final voice = ref.read(nativeVoiceChannelProvider);
    final st = await voice.getOfflineStatus(language: 'ar-EG');
    if (mounted) {
      setState(() {
        _offlineStatus = st;
        _isDownloadingVosk = st.voskDownloading;
        if (st.voskDownloading) _voskProgress = st.voskProgress;
        _isDownloadingOnDevice = st.onDeviceStatus == 'downloading';
      });
    }
  }

  void _onVoiceProgressEvent(VoiceEvent e) {
    if (!mounted) return;
    if (e.type == 'vosk_progress') {
      final phase = e.phase ?? '';
      setState(() {
        _voskProgress = e.percent ?? _voskProgress;
        _offlineProgressMsg = e.message;
        _isDownloadingVosk = phase == 'downloading' || phase == 'extracting';
      });
      if (phase == 'ready' || phase == 'deleted' || phase == 'error' || phase == 'cancelled') {
        _refreshOfflineStatus();
      }
    } else if (e.type == 'on_device_progress') {
      final phase = e.phase ?? '';
      setState(() {
        _onDeviceProgress = e.percent ?? _onDeviceProgress;
        _offlineProgressMsg = e.message;
        _isDownloadingOnDevice = phase == 'downloading';
      });
      if (phase == 'ready' || phase == 'error') {
        _refreshOfflineStatus();
      }
    }
  }

  @override
  void dispose() {
    _voiceSub?.cancel();
    _previewPlayer.dispose();
    ref.read(nativeAlarmChannelProvider).stopAdhanPreview();
    super.dispose();
  }

  Future<void> _pickDefaultRingtone() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.audio);
    if (result != null && result.files.single.path != null) {
      final pickedPath = result.files.single.path!;
      final fileName = p.basename(pickedPath);
      String finalPath = pickedPath;
      try {
        final docsDir = await getApplicationDocumentsDirectory();
        final ringtonesDir = Directory(p.join(docsDir.path, 'ringtones'));
        if (!await ringtonesDir.exists()) {
          await ringtonesDir.create(recursive: true);
        }
        final destPath = p.join(ringtonesDir.path, fileName);
        if (pickedPath != destPath) {
          await File(pickedPath).copy(destPath);
        }
        finalPath = destPath;
      } catch (_) {}

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('default_ringtone_uri', finalPath);
      await prefs.setString('default_ringtone_name', fileName);

      ref.read(defaultRingtoneUriProvider.notifier).state = finalPath;
      ref.read(defaultRingtoneNameProvider.notifier).state = fileName;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Main default ringtone set to: $fileName',
                'تم تعيين نغمة المنبه الرئيسية: $fileName',
              ),
            ),
          ),
        );
      }
    }
  }

  Future<void> _resetDefaultRingtone() async {
    if (_isPreviewing) {
      await _previewPlayer.stop();
      setState(() => _isPreviewing = false);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('default_ringtone_uri', 'default');
    await prefs.setString('default_ringtone_name', '');
    ref.read(defaultRingtoneUriProvider.notifier).state = 'default';
    ref.read(defaultRingtoneNameProvider.notifier).state = '';
  }

  Future<void> _togglePreview(String ringtoneUri) async {
    if (_isPreviewing) {
      await _previewPlayer.stop();
      setState(() => _isPreviewing = false);
      return;
    }
    if (ringtoneUri.startsWith('/')) {
      await _previewPlayer.setVolume(0.9);
      await _previewPlayer.play(DeviceFileSource(ringtoneUri));
      setState(() => _isPreviewing = true);
    }
  }

  String _generateBackupFileName() {
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    return 'u3m_alarms_backup_$stamp.json';
  }

  Future<void> _saveBackupToPhone() async {
    try {
      final repo = ref.read(alarmRepositoryProvider);
      final native = ref.read(nativeAlarmChannelProvider);
      final defaultUri = ref.read(defaultRingtoneUriProvider);
      final defaultName = ref.read(defaultRingtoneNameProvider);
      final jsonStr = await repo.exportAlarmsBackupJson(
        defaultRingtoneUri: defaultUri,
        defaultRingtoneName: defaultName,
      );
      final fileName = _generateBackupFileName();

      // Save directly to Downloads and also let user pick a folder if desired
      final savedInDownloads = await native.saveBackupToDownloads(
        fileName: fileName,
        content: jsonStr,
      );

      if (!mounted) return;
      if (savedInDownloads != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Backup saved to phone: $savedInDownloads',
                'تم حفظ النسخة الاحتياطية على الهاتف في: $savedInDownloads',
              ),
            ),
            action: SnackBarAction(
              label: context.tr('Choose Folder', 'اختيار مجلد آخر'),
              onPressed: () {
                native.saveBackupWithPicker(
                  fileName: fileName,
                  content: jsonStr,
                );
              },
            ),
          ),
        );
      } else {
        final ok = await native.saveBackupWithPicker(
          fileName: fileName,
          content: jsonStr,
        );
        if (mounted && ok) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                context.tr(
                  'Backup saved successfully!',
                  'تم حفظ النسخة الاحتياطية بنجاح!',
                ),
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr('Backup error: $e', 'خطأ أثناء حفظ النسخة: $e'),
            ),
          ),
        );
      }
    }
  }

  Future<void> _shareBackupOutsidePhone() async {
    try {
      final repo = ref.read(alarmRepositoryProvider);
      final native = ref.read(nativeAlarmChannelProvider);
      final defaultUri = ref.read(defaultRingtoneUriProvider);
      final defaultName = ref.read(defaultRingtoneNameProvider);
      final jsonStr = await repo.exportAlarmsBackupJson(
        defaultRingtoneUri: defaultUri,
        defaultRingtoneName: defaultName,
      );
      final fileName = _generateBackupFileName();
      await native.shareBackupFile(
        fileName: fileName,
        content: jsonStr,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr('Share error: $e', 'خطأ أثناء المشاركة: $e'),
            ),
          ),
        );
      }
    }
  }

  Future<void> _restoreBackup() async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.any);
      if (result == null || result.files.single.path == null) return;

      final file = File(result.files.single.path!);
      final rawJson = await file.readAsString();
      final repo = ref.read(alarmRepositoryProvider);
      final restoreRes = await repo.importAlarmsBackupDetailed(rawJson);

      if (restoreRes.defaultRingtoneUri != null &&
          restoreRes.defaultRingtoneUri!.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          'default_ringtone_uri',
          restoreRes.defaultRingtoneUri!,
        );
        await prefs.setString(
          'default_ringtone_name',
          restoreRes.defaultRingtoneName ?? '',
        );
        ref.read(defaultRingtoneUriProvider.notifier).state =
            restoreRes.defaultRingtoneUri!;
        ref.read(defaultRingtoneNameProvider.notifier).state =
            restoreRes.defaultRingtoneName ?? '';
      }

      if (!mounted) return;
      if (restoreRes.missingRingtones.isNotEmpty) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: Colors.orange),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.tr(
                      'Missing Custom Ringtones',
                      'نغمات مخصصة غير موجودة',
                    ),
                  ),
                ),
              ],
            ),
            content: Text(
              context.tr(
                'Restored ${restoreRes.restoredCount} alarms, but these custom ringtone files were not found on this phone:\n\n• ${restoreRes.missingRingtones.join("\n• ")}\n\nThe phone\'s default notification tone will be played instead.',
                'تم استعادة ${restoreRes.restoredCount} منبه بنجاح، ولكن لم يتم العثور على ملفات النغمات المخصصة التالية على هذا الهاتف:\n\n• ${restoreRes.missingRingtones.join("\n• ")}\n\nسيتم تشغيل النغمة الافتراضية لإشعارات الهاتف بدلاً منها.',
              ),
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(context.tr('OK', 'حسناً')),
              ),
            ],
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Successfully restored ${restoreRes.restoredCount} alarms and ringtones!',
                'تم استعادة ${restoreRes.restoredCount} منبه والنغمات بنجاح!',
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Invalid backup file or restore error: $e',
                'ملف النسخة الاحتياطية غير صالح أو حدث خطأ: $e',
              ),
            ),
          ),
        );
      }
    }
  }

  Widget _buildThemeSwatchChip(
    BuildContext context,
    AppColorTheme t,
    AppColorTheme selectedTheme,
    AppThemeStyle themeStyle,
  ) {
    final palette = AppTheme.paletteOf(t);
    final isSelected = selectedTheme == t;
    final swatchStart = palette.isLightTheme ? palette.appBarLight : palette.primaryLight;
    final swatchMid = palette.isLightTheme
        ? (palette.gradientMidLight ??
            Color.lerp(swatchStart, palette.gradientEndLight, 0.5) ??
            swatchStart)
        : (Color.lerp(swatchStart, palette.gradientEndLight, 0.5) ?? swatchStart);
    final swatchEnd = palette.gradientEndLight;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isDarkMode ? palette.primaryDark : palette.primaryLight;
    final useGrad = themeStyle != AppThemeStyle.solid;
    final isDiag = themeStyle == AppThemeStyle.gradientDiagonal;
    final checkColor = swatchStart.computeLuminance() > 0.45
        ? palette.appBarForegroundLight
        : Colors.white;

    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () async {
        ref.read(colorThemeProvider.notifier).state = t;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('color_theme', t.name);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(
          horizontal: 9,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? accentColor.withOpacity(0.16)
              : Theme.of(context)
                  .colorScheme
                  .surfaceContainerHighest
                  .withOpacity(0.35),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isSelected
                ? accentColor
                : Theme.of(context)
                    .colorScheme
                    .outlineVariant
                    .withOpacity(0.6),
            width: isSelected ? 1.8 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: useGrad ? null : swatchStart,
                gradient: useGrad
                    ? LinearGradient(
                        colors: [swatchStart, swatchMid, swatchEnd],
                        stops: const [0.0, 0.5, 1.0],
                        begin: isDiag ? Alignment.topLeft : Alignment.centerLeft,
                        end: isDiag ? Alignment.bottomRight : Alignment.centerRight,
                      )
                    : null,
                shape: BoxShape.circle,
                border: palette.isLightTheme
                    ? Border.all(color: palette.primaryLight.withOpacity(0.45), width: 1)
                    : null,
                boxShadow: [
                  BoxShadow(
                    color: accentColor.withOpacity(0.35),
                    blurRadius: 4,
                  ),
                ],
              ),
              child: isSelected
                  ? Icon(
                      Icons.check,
                      size: 12,
                      color: checkColor,
                    )
                  : null,
            ),
            const SizedBox(width: 6),
            Text(
              context.tr(palette.nameEn, palette.nameAr),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                color: isSelected ? accentColor : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsAccordion({
    required BuildContext context,
    required String sectionKey,
    required IconData icon,
    required Color accentColor,
    required String title,
    required String subtitle,
    String? badgeText,
    Color? badgeColor,
    required List<Widget> children,
  }) {
    final isOpen = _openSections.contains(sectionKey);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final cardGrad = AppTheme.cardGradientOf(context);
    final Color cardBg = isDark
        ? (Theme.of(context).cardTheme.color ?? cs.surface)
        : Colors.white;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: cardGrad != null ? null : cardBg,
        gradient: cardGrad,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isOpen
              ? accentColor.withOpacity(isDark ? 0.55 : 0.42)
              : cs.outlineVariant.withOpacity(0.65),
          width: isOpen ? 1.4 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withOpacity(0.45)
                : const Color(0xFF0F172A).withOpacity(isOpen ? 0.14 : 0.08),
            blurRadius: isOpen ? 12 : 7,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  setState(() {
                    if (isOpen) {
                      _openSections.remove(sectionKey);
                    } else {
                      _openSections.add(sectionKey);
                    }
                  });
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: accentColor.withOpacity(isDark ? 0.22 : 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          icon,
                          size: 21,
                          color: isDark ? Colors.white : accentColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    title,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: cs.onSurface,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (badgeText != null && badgeText.isNotEmpty) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: (badgeColor ?? accentColor)
                                          .withOpacity(isDark ? 0.25 : 0.14),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      badgeText,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: badgeColor ?? accentColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: cs.onSurfaceVariant,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedRotation(
                        turns: isOpen ? 0.5 : 0.0,
                        duration: const Duration(milliseconds: 220),
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: isOpen ? accentColor : cs.onSurfaceVariant,
                          size: 24,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeInOut,
              alignment: Alignment.topCenter,
              child: isOpen
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: cs.outlineVariant.withOpacity(0.45),
                        ),
                        ...children,
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final colorTheme = ref.watch(colorThemeProvider);
    final themeStyle = ref.watch(themeStyleProvider);
    final glassEnabled = ref.watch(glassThemeEnabledProvider);
    final filterAutoScroll = ref.watch(filterAutoScrollEnabledProvider);
    final glassEditorEnabled = ref.watch(glassEditorEnabledProvider);
    final use24h = ref.watch(use24HourFormatProvider);
    final locale = ref.watch(localeProvider);
    final defaultRingtoneUri = ref.watch(defaultRingtoneUriProvider);
    final defaultRingtoneName = ref.watch(defaultRingtoneNameProvider);
    final skipVoiceConfirm = ref.watch(skipVoiceConfirmationProvider);
    final offlineVoiceMode = ref.watch(offlineVoiceModeProvider);
    final micOpacity = ref.watch(micButtonOpacityProvider);
    final micBlinkCount = ref.watch(micButtonBlinkCountProvider);
    final widgetOpacity = ref.watch(widgetOpacityProvider);
    final vacationMode = ref.watch(vacationModeProvider);
    final currentUid = ref.watch(currentUserIdProvider);
    final currentPhone = ref.watch(currentUserPhoneProvider);
    final currentName = ref.watch(currentUserNameProvider);
    final isSignedIn = currentUid != 'local_user' && Firebase.apps.isNotEmpty;
    final native = ref.watch(nativeAlarmChannelProvider);
    final voice = ref.watch(nativeVoiceChannelProvider);

    final overallOfflineStatusText = (_isDownloadingOnDevice ||
            _isDownloadingVosk ||
            _offlineStatus.isAnyDownloading)
        ? context.tr('Downloading...', 'جاري التحميل')
        : (_offlineStatus.isAnyOfflineReady
            ? context.tr('Ready', 'جاهز')
            : context.tr('Not installed', 'غير مثبّت'));

    final overallOfflineStatusColor = (_isDownloadingOnDevice ||
            _isDownloadingVosk ||
            _offlineStatus.isAnyDownloading)
        ? Colors.orange
        : (_offlineStatus.isAnyOfflineReady ? const Color(0xFF059669) : Colors.grey);

    final voskSizeMb = _offlineStatus.voskSizeBytes > 0
        ? (_offlineStatus.voskSizeBytes / (1024 * 1024)).toStringAsFixed(0)
        : '${_offlineStatus.voskApproxDownloadMb}';

    final isCustomDefault = defaultRingtoneUri != 'default' &&
        defaultRingtoneUri != 'phone_notification' &&
        defaultRingtoneUri.isNotEmpty;
    final displayRingtoneName = defaultRingtoneUri == 'phone_notification'
        ? context.tr(
            'Phone Default Notification Tone',
            'النغمة الافتراضية لإشعارات الهاتف',
          )
        : (isCustomDefault
            ? (defaultRingtoneName.isNotEmpty
                ? defaultRingtoneName
                : p.basename(defaultRingtoneUri))
            : context.tr('System Default Ringtone', 'نغمة النظام الافتراضية'));

    final allOpen = _openSections.length == _allSectionKeys.length;
    final activePalette = AppTheme.paletteOf(colorTheme);
    final styleShortLabel = themeStyle == AppThemeStyle.solid
        ? context.tr('Solid', 'ثابت')
        : (themeStyle == AppThemeStyle.gradientLinear
            ? context.tr('Gradient', 'متدرج')
            : context.tr('Diagonal ↘', 'متدرج مائل ↘'));
    final prayerCity = PrayerTimesCalculator.cityById(_prayerCityId);
    final enabledPrayerCount = _enabledPrayers.values.where((v) => v).length;

    return Scaffold(
      appBar: AppBar(
        flexibleSpace: AppTheme.appBarFlexibleSpaceOf(context),
        title: Text(context.tr('Settings', 'الإعدادات')),
        actions: [
          IconButton(
            icon: Icon(
              allOpen ? Icons.unfold_less_rounded : Icons.unfold_more_rounded,
            ),
            tooltip: allOpen
                ? context.tr('Collapse All', 'إغلاق الكل')
                : context.tr('Expand All', 'فتح الكل'),
            onPressed: () {
              setState(() {
                if (allOpen) {
                  _openSections.clear();
                } else {
                  _openSections.addAll(_allSectionKeys);
                }
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.help_outline_rounded),
            tooltip: context.tr('Help & Features Guide', 'المساعدة ودليل المميزات'),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const HelpScreen()),
              );
            },
          ),
        ],
      ),
      body: AppTheme.wrapBodyWithGradient(
        context,
        ListView(
        padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
        children: [
          // Sticky Notes Control Center Card
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
            child: Card(
              elevation: 1,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: Colors.amber.withOpacity(0.45),
                  width: 1.2,
                ),
              ),
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                leading: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFACC15).withOpacity(0.22),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.sticky_note_2_rounded,
                    color: Color(0xFFD97706),
                    size: 24,
                  ),
                ),
                title: Text(
                  context.tr(
                      'Sticky Notes Settings', 'إعدادات الملاحظات السريعة Sticky Note'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  context.tr(
                    'Manage floating yellow notes, permissions & restore closed notes',
                    'إدارة الأوراق الصفراء العائمة والصلاحيات وإعادة إظهار الملاحظات المغلقة',
                  ),
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const StickyNotesScreen()),
                  );
                },
              ),
            ),
          ),
          // U3m Notes Settings Card
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Card(
              elevation: 1,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: const Color(0xFF0EA5E9).withOpacity(0.55),
                  width: 1.2,
                ),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0F2FE),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.auto_stories_rounded,
                    color: Color(0xFF0284C7),
                    size: 24,
                  ),
                ),
                title: Text(
                  context.tr(
                    'U3m Notes Settings',
                    'إعدادات ملاحظات U3m Notes',
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  context.tr(
                    'Theme color, layout, sort order, font size & glass blur',
                    'لون الثيم وطريقة العرض والترتيب وحجم الخط والتعتيم الزجاجي',
                  ),
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const RichNotesSettingsScreen(),
                    ),
                  );
                },
              ),
            ),
          ),
          // Saved Places (for location-based alarms, no API keys needed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: ListTile(
                leading: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0EA5E9).withOpacity(0.18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.location_on_rounded,
                    color: Color(0xFF0284C7),
                    size: 24,
                  ),
                ),
                title: Text(
                  context.tr('Saved Places', 'الأماكن المحفوظة'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  context.tr(
                    'Home, Work, Sporting… for location & voice alarms (no API key needed)',
                    'البيت، العمل، سبورتنج… لمنبهات المكان والمساعد الصوتي (بدون API key)',
                  ),
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const SavedPlacesScreen(),
                    ),
                  );
                },
              ),
            ),
          ),
          // 1. Account & Vacation Mode (collapsed by default)
          _buildSettingsAccordion(
            context: context,
            sectionKey: 'account',
            icon: Icons.account_circle_rounded,
            accentColor: isSignedIn
                ? const Color(0xFF059669)
                : Theme.of(context).colorScheme.primary,
            title: context.tr('Account & Vacation Mode', 'الحساب ووضع الإجازة'),
            subtitle: isSignedIn
                ? '$currentName ($currentPhone)'
                : context.tr(
                    'Sign in with phone & Vacation Mode',
                    'تسجيل الدخول برقم الهاتف ووضع الإجازة',
                  ),
            badgeText: vacationMode
                ? context.tr('Vacation ON', 'الإجازة مفعّلة')
                : null,
            badgeColor: const Color(0xFFD97706),
            children: [
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: isSignedIn
                      ? const Color(0xFF059669).withOpacity(0.16)
                      : Theme.of(context).colorScheme.primaryContainer,
                  child: Icon(
                    isSignedIn ? Icons.verified_user_rounded : Icons.phone_android_rounded,
                    color: isSignedIn
                        ? const Color(0xFF059669)
                        : Theme.of(context).colorScheme.primary,
                  ),
                ),
                title: Text(
                  isSignedIn
                      ? '$currentName ($currentPhone)'
                      : context.tr('Sign in with Phone Number', 'تسجيل الدخول برقم الهاتف'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  isSignedIn
                      ? context.tr(
                          'Connected to Firebase — Buddy & Group alarms ring on phones',
                          'متصل بفايربيز — منبهات الأصدقاء والمجموعات ترن على هواتفهم',
                        )
                      : context.tr(
                          'Sign in to send & receive Buddy and Group alarms via FCM',
                          'سجل دخولك لإرسال واستقبال منبهات الأصدقاء والمجموعات',
                        ),
                ),
                trailing: isSignedIn
                    ? TextButton(
                        onPressed: () async {
                          try {
                            await FirebaseAuth.instance.signOut();
                          } catch (_) {}
                          ref.read(currentUserIdProvider.notifier).state = 'local_user';
                          ref.read(currentUserPhoneProvider.notifier).state = '';
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.remove('user_uid');
                          await prefs.remove('user_phone');
                        },
                        child: Text(context.tr('Sign out', 'خروج')),
                      )
                    : FilledButton.tonal(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => PhoneAuthScreen(
                                onAuthenticated: () => Navigator.of(context).pop(),
                              ),
                            ),
                          );
                        },
                        child: Text(context.tr('Sign in', 'دخول')),
                      ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: Icon(
                  Icons.beach_access_rounded,
                  color: vacationMode
                      ? const Color(0xFFD97706)
                      : Theme.of(context).colorScheme.primary,
                ),
                title: Text(
                  context.tr('Vacation Mode (Pause All Alarms)', 'وضع الإجازة (إيقاف مؤقت لكل المنبّهات)'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  vacationMode
                      ? context.tr(
                          'All alarms are paused. Toggle off to restore them.',
                          'كل المنبّهات متوقفة مؤقتاً. أغلقه لإعادة تشغيلها بضغطة واحدة.',
                        )
                      : context.tr(
                          'Temporarily pause all enabled alarms without losing them',
                          'إيقاف كل المنبّهات المفعّلة مؤقتاً أثناء الإجازة ثم استعادتها لاحقاً',
                        ),
                ),
                value: vacationMode,
                onChanged: (v) async {
                  final count = await ref
                      .read(alarmRepositoryProvider)
                      .setVacationMode(v);
                  ref.read(vacationModeProvider.notifier).state = v;
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          v
                              ? context.tr(
                                  'Vacation Mode ON — paused $count alarms.',
                                  'تم تفعيل وضع الإجازة — تم إيقاف $count منبّه مؤقتاً.',
                                )
                              : context.tr(
                                  'Vacation Mode OFF — resumed $count alarms.',
                                  'تم إنهاء وضع الإجازة — تم إعادة تشغيل $count منبّه.',
                                ),
                        ),
                      ),
                    );
                  }
                },
              ),
            ],
          ),

          // 2. Appearance, Themes & Language (collapsed by default)
          _buildSettingsAccordion(
            context: context,
            sectionKey: 'appearance',
            icon: Icons.palette_rounded,
            accentColor: Theme.of(context).colorScheme.primary,
            title: context.tr(
              'Appearance, Themes & Language',
              'المظهر والألوان واللغة والويدجت',
            ),
            subtitle: '${context.tr(activePalette.nameEn, activePalette.nameAr)} • $styleShortLabel',
            children: [
              ListTile(
                leading: const Icon(Icons.brightness_6),
                title: Text(context.tr('Theme Mode', 'المظهر / النظام')),
                trailing: DropdownButton<ThemeMode>(
                  underline: const SizedBox.shrink(),
                  value: themeMode,
                  items: [
                    DropdownMenuItem(
                      value: ThemeMode.system,
                      child: Text(context.tr('System', 'النظام')),
                    ),
                    DropdownMenuItem(
                      value: ThemeMode.light,
                      child: Text(context.tr('Light', 'فاتح')),
                    ),
                    DropdownMenuItem(
                      value: ThemeMode.dark,
                      child: Text(context.tr('Dark', 'داكن')),
                    ),
                  ],
                  onChanged: (v) async {
                    if (v != null) {
                      ref.read(themeModeProvider.notifier).state = v;
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setString('theme_mode', v.name);
                    }
                  },
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: const Icon(Icons.auto_awesome_outlined),
                title: Text(
                  context.tr(
                    'Crystal Glass Theme',
                    'الثيم الزجاجي الكريستالي',
                  ),
                ),
                subtitle: Text(
                  context.tr(
                    'Frosted Pearl in Day mode • Smoked Midnight Glass in Night mode',
                    'لؤلؤي زجاجي في الوضع النهاري • زجاجي مدخن في الوضع الليلي',
                  ),
                ),
                value: glassEnabled,
                onChanged: (v) async {
                  ref.read(glassThemeEnabledProvider.notifier).state = v;
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool('glass_theme_enabled', v);
                },
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: const Icon(Icons.auto_awesome_motion_outlined),
                title: Text(
                  context.tr(
                    'Glass Theme in Alarm Editor',
                    'الثيم الزجاجي في شاشة المنبّه',
                  ),
                ),
                subtitle: Text(
                  context.tr(
                    'Apply Clear 3D Glass cards on Add/Edit Alarm screen',
                    'تطبيق الكروت الزجاجية في شاشة إضافة وتعديل المنبّه',
                  ),
                ),
                value: glassEditorEnabled,
                onChanged: (v) async {
                  ref.read(glassEditorEnabledProvider.notifier).state = v;
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool('glass_editor_enabled', v);
                },
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: const Icon(Icons.swap_horiz_rounded),
                title: Text(
                  context.tr(
                    'Auto-scroll Filter Bar',
                    'حركة شريط الفلاتر التلقائية',
                  ),
                ),
                subtitle: Text(
                  context.tr(
                    'Slowly scroll top filter pills back and forth',
                    'تحريك شريط الفلاتر العلوي من اليمين لليسار وبالعكس',
                  ),
                ),
                value: filterAutoScroll,
                onChanged: (v) async {
                  ref.read(filterAutoScrollEnabledProvider.notifier).state = v;
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool('filter_auto_scroll_enabled', v);
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.language),
                title: Text(context.tr('Language', 'اللغة')),
                trailing: DropdownButton<String>(
                  underline: const SizedBox.shrink(),
                  value: locale?.languageCode ?? 'system',
                  items: [
                    DropdownMenuItem(
                      value: 'system',
                      child: Text(context.tr('System', 'النظام')),
                    ),
                    const DropdownMenuItem(value: 'en', child: Text('English')),
                    const DropdownMenuItem(value: 'ar', child: Text('العربية')),
                  ],
                  onChanged: (v) async {
                    final prefs = await SharedPreferences.getInstance();
                    if (v == 'system') {
                      ref.read(localeProvider.notifier).state = null;
                      await prefs.remove('locale_code');
                    } else if (v != null) {
                      ref.read(localeProvider.notifier).state = Locale(v);
                      await prefs.setString('locale_code', v);
                    }
                  },
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: const Icon(Icons.schedule),
                title: Text(context.tr('24-Hour Time Format', 'نظام 24 ساعة')),
                value: use24h,
                onChanged: (v) async {
                  ref.read(use24HourFormatProvider.notifier).state = v;
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool('use_24h_format', v);
                },
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                child: Row(
                  children: [
                    const Icon(Icons.color_lens_outlined, size: 20),
                    const SizedBox(width: 10),
                    Text(
                      context.tr('App Color Theme', 'ثيم ألوان التطبيق'),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    context.tr(
                      'Light & Pastel Themes (${AppColorTheme.values.where((t) => AppTheme.paletteOf(t).isLightTheme).length})',
                      'ألوان فاتحة ومشرقة (${AppColorTheme.values.where((t) => AppTheme.paletteOf(t).isLightTheme).length})',
                    ),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
                child: Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: AppColorTheme.values
                      .where((t) => AppTheme.paletteOf(t).isLightTheme)
                      .map((t) => _buildThemeSwatchChip(context, t, colorTheme, themeStyle))
                      .toList(),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 4),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    context.tr(
                      'Rich & Deep Themes (${AppColorTheme.values.where((t) => !AppTheme.paletteOf(t).isLightTheme).length})',
                      'ألوان غنية وداكنة (${AppColorTheme.values.where((t) => !AppTheme.paletteOf(t).isLightTheme).length})',
                    ),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
                child: Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: AppColorTheme.values
                      .where((t) => !AppTheme.paletteOf(t).isLightTheme)
                      .map((t) => _buildThemeSwatchChip(context, t, colorTheme, themeStyle))
                      .toList(),
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                child: Row(
                  children: [
                    const Icon(Icons.gradient_rounded, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        context.tr(
                          'Theme Style (Solid / Gradient / Diagonal)',
                          'نمط الثيم (ثابت / متدرج / متدرج مائل)',
                        ),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<AppThemeStyle>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment<AppThemeStyle>(
                        value: AppThemeStyle.solid,
                        icon: const Icon(Icons.square_rounded, size: 15),
                        label: Text(
                          context.tr('Solid', 'ثابت'),
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                      ButtonSegment<AppThemeStyle>(
                        value: AppThemeStyle.gradientLinear,
                        icon: const Icon(Icons.view_stream_rounded, size: 15),
                        label: Text(
                          context.tr('Gradient', 'متدرج'),
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                      ButtonSegment<AppThemeStyle>(
                        value: AppThemeStyle.gradientDiagonal,
                        icon: const Icon(Icons.south_east_rounded, size: 15),
                        label: Text(
                          context.tr('Diagonal ↘', 'متدرج مائل ↘'),
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                    selected: {themeStyle},
                    onSelectionChanged: (sel) async {
                      final next = sel.first;
                      ref.read(themeStyleProvider.notifier).state = next;
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setString('theme_style', next.name);
                    },
                  ),
                ),
              ),
              Builder(
                builder: (ctx) {
                  final previewPalette = AppTheme.paletteOf(colorTheme);
                  final isDarkTheme = Theme.of(ctx).brightness == Brightness.dark;
                  final activeExt = Theme.of(ctx).extension<U3mGradientTheme>();
                  final activeGrad = activeExt?.appBarGradient;
                  final previewFg = isDarkTheme
                      ? Colors.white
                      : previewPalette.appBarForegroundLight;

                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    height: 62,
                    margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: activeGrad == null
                          ? (isDarkTheme
                              ? previewPalette.appBarDark
                              : previewPalette.appBarLight)
                          : null,
                      gradient: activeGrad,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: (isDarkTheme
                                ? previewPalette.primaryDark
                                : previewPalette.primaryLight)
                            .withOpacity(0.35),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(isDarkTheme ? 0.35 : 0.12),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: previewFg.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            themeStyle == AppThemeStyle.gradientDiagonal
                                ? Icons.south_east_rounded
                                : (themeStyle == AppThemeStyle.gradientLinear
                                    ? Icons.gradient_rounded
                                    : Icons.palette_rounded),
                            size: 18,
                            color: previewFg,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${context.tr(previewPalette.nameEn, previewPalette.nameAr)} • $styleShortLabel',
                            style: TextStyle(
                              color: previewFg,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: previewFg.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            context.tr('Live Preview', 'معاينة مباشرة'),
                            style: TextStyle(
                              color: previewFg,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 2),
                child: Row(
                  children: [
                    Icon(
                      Icons.widgets_outlined,
                      size: 20,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        context.tr(
                          'Home Widget Background Opacity',
                          'شفافية خلفية ويدجت الساعة والمنبّه',
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    Text(
                      '${(widgetOpacity * 100).round()}%',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
              Slider(
                value: widgetOpacity.clamp(0.0, 1.0),
                min: 0.0,
                max: 1.0,
                divisions: 20,
                onChanged: (val) {
                  ref.read(widgetOpacityProvider.notifier).state = val;
                },
                onChangeEnd: (val) async {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setDouble('widget_opacity', val);
                  await native.setWidgetOpacity(val);
                },
              ),
            ],
          ),

          // 3. Alarm Ringtones & Sounds (collapsed by default)
          _buildSettingsAccordion(
            context: context,
            sectionKey: 'sounds',
            icon: Icons.music_note_rounded,
            accentColor: const Color(0xFF7C3AED),
            title: context.tr('Alarm Ringtones & Sounds', 'النغمات والأصوات'),
            subtitle: displayRingtoneName,
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.music_note),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayRingtoneName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                context.tr(
                                  'Applied automatically to all new alarms',
                                  'تُطبق تلقائياً كافتراضية لكل المنبهات الجديدة',
                                ),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isCustomDefault && defaultRingtoneUri.startsWith('/'))
                          IconButton.filledTonal(
                            onPressed: () => _togglePreview(defaultRingtoneUri),
                            icon: Icon(
                              _isPreviewing ? Icons.stop : Icons.play_arrow,
                            ),
                            tooltip: context.tr('Preview', 'معاينة'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: _pickDefaultRingtone,
                          icon: const Icon(Icons.library_music_outlined, size: 18),
                          label: Text(
                            context.tr(
                              'Choose Main Ringtone',
                              'اختيار نغمة رئيسية من الهاتف',
                            ),
                          ),
                        ),
                        if (isCustomDefault)
                          TextButton.icon(
                            onPressed: _resetDefaultRingtone,
                            icon: const Icon(Icons.restore, size: 18),
                            label: Text(
                              context.tr(
                                'Reset to System Tone',
                                'استعادة نغمة النظام',
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          // 4. Prayer Times & Adhan (collapsed by default)
          _buildSettingsAccordion(
            context: context,
            sectionKey: 'prayer',
            icon: Icons.mosque_rounded,
            accentColor: const Color(0xFF0D9488),
            title: context.tr('Prayer Times & Adhan', 'مواقيت الصلاة وتكبيرة الأذان'),
            subtitle:
                '${context.isAr ? prayerCity.nameAr : prayerCity.nameEn} • $enabledPrayerCount/5 ${context.tr('active', 'مفعّلة')}',
            children: [
              Builder(
                builder: (context) {
                  final city = PrayerTimesCalculator.cityById(_prayerCityId);
                  final todayPrayerTimes = (_prayerAutoOnline && _todayOnlinePrayerTimes != null)
                      ? _todayOnlinePrayerTimes!
                      : PrayerTimesCalculator.computeForDate(
                          DateTime.now(),
                          city: city,
                          perPrayerOffsets: _prayerOffsets,
                        );
                  final timeFmt = DateFormat(use24h ? 'HH:mm' : 'hh:mm a');
                  return Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                      DropdownButtonFormField<String>(
                        value: _prayerCityId,
                        decoration: InputDecoration(
                          labelText: context.tr(
                            'Region / Governorate (Egypt)',
                            'المنطقة / المحافظة (لحساب المواقيت)',
                          ),
                          prefixIcon: const Icon(Icons.location_on_outlined),
                        ),
                        items: PrayerTimesCalculator.cities
                            .map(
                              (c) => DropdownMenuItem(
                                value: c.id,
                                child: Text(context.isAr ? c.nameAr : c.nameEn),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setState(() {
                              _prayerCityId = v;
                              _todayOnlinePrayerTimes = null;
                            });
                            if (_prayerAutoOnline) {
                              _syncPrayerTimesOnline(showSnack: false);
                            } else {
                              _applyPrayerAlerts(showSnack: false);
                            }
                          }
                        },
                      ),
                      const SizedBox(height: 6),
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(Icons.cloud_sync_rounded),
                        title: Text(
                          context.tr(
                            'Auto-Sync Official Prayer Times Online',
                            'مزامنة المواقيت تلقائياً من الإنترنت (الهيئة المصرية / جوجل)',
                          ),
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          context.tr(
                            'Fetches exact official daily timings online with offline fallback',
                            'يجلب المواقيت الرسمية الدقيقة يومياً مع عمل الحساب الفلكي عند انقطاع الإنترنت',
                          ),
                          style: const TextStyle(fontSize: 11),
                        ),
                        value: _prayerAutoOnline,
                        onChanged: (v) {
                          setState(() => _prayerAutoOnline = v);
                          if (v) {
                            _syncPrayerTimesOnline(showSnack: true);
                          } else {
                            setState(() => _todayOnlinePrayerTimes = null);
                            _applyPrayerAlerts(showSnack: false);
                          }
                        },
                      ),
                      if (_prayerAutoOnline)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            onPressed: _isSyncingPrayerOnline
                                ? null
                                : () => _syncPrayerTimesOnline(showSnack: true),
                            icon: _isSyncingPrayerOnline
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.refresh_rounded, size: 17),
                            label: Text(
                              context.tr(
                                'Refresh Online Times Now',
                                'تحديث المواقيت الآن من الإنترنت 🌐',
                              ),
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      const Divider(height: 12),
                      Text(
                        context.tr(
                          'Choose & Fix Adhan Sound:',
                          'اختر صوت الأذان وثبّته للتنبيه (استمع ثم اختر):',
                        ),
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      for (final opt in _adhanSoundOptions)
                        Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            color: _selectedAdhanSound == opt['key']
                                ? Theme.of(context)
                                    .colorScheme
                                    .primaryContainer
                                    .withOpacity(0.45)
                                : null,
                            border: Border.all(
                              color: _selectedAdhanSound == opt['key']
                                  ? Theme.of(context).colorScheme.primary
                                  : Theme.of(context)
                                      .colorScheme
                                      .outlineVariant
                                      .withOpacity(0.6),
                              width: _selectedAdhanSound == opt['key'] ? 1.4 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: RadioListTile<String>(
                                  dense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  value: opt['key']!,
                                  groupValue: _selectedAdhanSound,
                                  title: Text(
                                    context.isAr ? opt['ar']! : opt['en']!,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: _selectedAdhanSound == opt['key']
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                    ),
                                  ),
                                  onChanged: (v) {
                                    if (v != null) {
                                      setState(() => _selectedAdhanSound = v);
                                      _applyPrayerAlerts(showSnack: true);
                                    }
                                  },
                                ),
                              ),
                              IconButton(
                                tooltip: _previewingAdhanKey == opt['key']
                                    ? context.tr('Stop', 'إيقاف')
                                    : context.tr('Listen', 'استماع'),
                                icon: Icon(
                                  _previewingAdhanKey == opt['key']
                                      ? Icons.stop_circle_rounded
                                      : Icons.play_circle_fill_rounded,
                                  color: _previewingAdhanKey == opt['key']
                                      ? Colors.red
                                      : Theme.of(context).colorScheme.primary,
                                  size: 28,
                                ),
                                onPressed: () => _togglePreviewAdhan(opt['key']!),
                              ),
                            ],
                          ),
                        ),
                      const Divider(height: 12),
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(Icons.volume_off_rounded),
                        title: Text(
                          context.tr(
                            'Mute Adhan when Phone is Silent / Vibrate',
                            'إغلاق صوت الأذان عند وضع الموبايل صامت (Mute)',
                          ),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          context.tr(
                            'Silences the Adhan audio automatically if your phone is muted',
                            'لا يصدر صوت للأذان تلقائياً إذا كان الهاتف على وضع الصامت أو الاهتزاز',
                          ),
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        value: _prayerMuteWhenSilent,
                        onChanged: (v) {
                          setState(() => _prayerMuteWhenSilent = v);
                          _applyPrayerAlerts(showSnack: false);
                        },
                      ),
                      const Divider(height: 12),
                      Text(
                        context.tr(
                          'Enable / Adjust Each Prayer Individually:',
                          'تفعيل وتعديل الدقائق لكل صلاة منفردة:',
                        ),
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      for (final p in const [
                        PrayerName.fajr,
                        PrayerName.dhuhr,
                        PrayerName.asr,
                        PrayerName.maghrib,
                        PrayerName.isha,
                      ])
                        Builder(
                          builder: (context) {
                            final off = _prayerOffsets[p] ?? 0;
                            final offLabel = off == 0
                                ? '0'
                                : (off > 0 ? '+$off' : '$off');
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          context.isAr
                                              ? PrayerTimesCalculator.labelAr(p)
                                              : PrayerTimesCalculator.labelEn(p),
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          timeFmt.format(todayPrayerTimes[p]!),
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        DropdownButtonHideUnderline(
                                          child: DropdownButton<String>(
                                            isDense: true,
                                            value: _perPrayerAdhanSounds[p] ?? '',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .primary,
                                            ),
                                            items: [
                                              DropdownMenuItem(
                                                value: '',
                                                child: Text(
                                                  context.tr(
                                                    'Default Adhan',
                                                    'الأذان الافتراضي',
                                                  ),
                                                ),
                                              ),
                                              for (final opt in _adhanSoundOptions)
                                                DropdownMenuItem(
                                                  value: opt['key']!,
                                                  child: Text(
                                                    context.isAr
                                                        ? opt['ar']!
                                                        : opt['en']!,
                                                  ),
                                                ),
                                            ],
                                            onChanged: (v) {
                                              if (v != null) {
                                                setState(() =>
                                                    _perPrayerAdhanSounds[p] = v);
                                                _applyPrayerAlerts(showSnack: false);
                                              }
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .outlineVariant,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        InkWell(
                                          onTap: () {
                                            final next = (off - 1).clamp(-20, 20);
                                            setState(() => _prayerOffsets[p] = next);
                                            _applyPrayerAlerts(showSnack: false);
                                          },
                                          child: const Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 5,
                                            ),
                                            child: Icon(Icons.remove, size: 15),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 34,
                                          child: Text(
                                            context.isAr ? '$offLabelد' : '${offLabel}m',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                              color: off == 0
                                                  ? Theme.of(context)
                                                      .colorScheme
                                                      .onSurfaceVariant
                                                  : Theme.of(context)
                                                      .colorScheme
                                                      .primary,
                                            ),
                                          ),
                                        ),
                                        InkWell(
                                          onTap: () {
                                            final next = (off + 1).clamp(-20, 20);
                                            setState(() => _prayerOffsets[p] = next);
                                            _applyPrayerAlerts(showSnack: false);
                                          },
                                          child: const Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 5,
                                            ),
                                            child: Icon(Icons.add, size: 15),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Switch(
                                    value: _enabledPrayers[p] ?? true,
                                    onChanged: (v) {
                                      setState(() => _enabledPrayers[p] = v);
                                      _applyPrayerAlerts(showSnack: false);
                                    },
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => _applyPrayerAlerts(showSnack: true),
                              icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                              label: Text(
                                context.tr(
                                  'Save & Schedule',
                                  'تثبيت وجدولة الأذان',
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: () async {
                              await ref
                                  .read(nativeAlarmChannelProvider)
                                  .testAdhanTakbir(
                                    soundKey: _selectedAdhanSound,
                                    ringOnVibrateSilent: !_prayerMuteWhenSilent,
                                  );
                            },
                            icon: const Icon(Icons.volume_up_rounded, size: 18),
                            label: Text(
                              context.tr('Test Alarm', 'تجربة التنبيه'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
                },
              ),
            ],
          ),

          // 5. Voice Assistant, Mic & Offline Mode (collapsed by default)
          _buildSettingsAccordion(
            context: context,
            sectionKey: 'voice',
            icon: Icons.mic_rounded,
            accentColor: const Color(0xFFDC2626),
            title: context.tr(
              'Voice Assistant, Mic & Offline',
              'المساعد الصوتي والمايك والأوفلاين',
            ),
            subtitle:
                '${context.tr('Mic opacity', 'شفافية المايك')}: ${(micOpacity * 100).round()}% • ${context.tr('Offline', 'أوفلاين')}: $overallOfflineStatusText',
            badgeText: overallOfflineStatusText,
            badgeColor: overallOfflineStatusColor,
            children: [
                SwitchListTile(
                  secondary: const Icon(Icons.bolt_rounded),
                  title: Text(
                    context.tr(
                      'Skip Voice Confirmation',
                      'حفظ المنبه الصوتي مباشرة بدون تأكيد',
                    ),
                  ),
                  subtitle: Text(
                    context.tr(
                      'Save parsed alarms immediately without asking first',
                      'حفظ المنبه فور فهمه بدون السؤال للتأكيد',
                    ),
                  ),
                  value: skipVoiceConfirm,
                  onChanged: (v) async {
                    ref.read(skipVoiceConfirmationProvider.notifier).state = v;
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('skip_voice_confirmation', v);
                  },
                ),
                const Divider(height: 1),
                // Mic Button Opacity Control
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 2),
                  child: Row(
                    children: [
                      const Icon(Icons.opacity_rounded, size: 20, color: Color(0xFFDC2626)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          context.tr(
                            'Mic Button Opacity',
                            'شفافية زر المايك الدائري',
                          ),
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                        ),
                      ),
                      Text(
                        '${(micOpacity * 100).round()}%',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFDC2626),
                        ),
                      ),
                    ],
                  ),
                ),
                Slider(
                  value: micOpacity.clamp(0.25, 1.0),
                  min: 0.25,
                  max: 1.0,
                  divisions: 15,
                  activeColor: const Color(0xFFDC2626),
                  onChanged: (val) async {
                    ref.read(micButtonOpacityProvider.notifier).state = val;
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setDouble('mic_button_opacity', val);
                  },
                ),
                const Divider(height: 1),
                // Mic Button Blink Count Control
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 2),
                  child: Row(
                    children: [
                      const Icon(Icons.flare_rounded, size: 20, color: Color(0xFFDC2626)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          context.tr(
                            'Mic Button Blink Count',
                            'عدد مرات وميض زر المايك عند الفتح',
                          ),
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                        ),
                      ),
                      Text(
                        micBlinkCount == 0
                            ? context.tr('Off', 'بدون وميض')
                            : context.tr('$micBlinkCount×', '$micBlinkCount مرة'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFDC2626),
                        ),
                      ),
                    ],
                  ),
                ),
                Slider(
                  value: micBlinkCount.toDouble().clamp(0, 20),
                  min: 0,
                  max: 20,
                  divisions: 20,
                  activeColor: const Color(0xFFDC2626),
                  onChanged: (val) async {
                    final count = val.round();
                    ref.read(micButtonBlinkCountProvider.notifier).state = count;
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setInt('mic_button_blink_count', count);
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.record_voice_over_rounded),
                  title: Text(
                    context.tr(
                      'Install Arabic Speech Voice (TTS)',
                      'تثبيت صوت النطق العربي (TTS)',
                    ),
                  ),
                  subtitle: Text(
                    context.tr(
                      'Install Arabic voice data if confirmations do not speak in Arabic',
                      'ثبّت حزمة الصوت العربي إذا لم ينطق الهاتف التأكيد باللغة العربية',
                    ),
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => voice.installArabicTtsVoice(),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        context.tr('Offline Mode', 'الوضع الأوفلاين'),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.refresh, size: 20),
                        tooltip: context.tr('Refresh status', 'تحديث الحالة'),
                        onPressed: _refreshOfflineStatus,
                      ),
                    ],
                  ),
                ),
                  SwitchListTile(
                    secondary: const Icon(Icons.cloud_off_rounded),
                    title: Text(
                      context.tr(
                        'Offline Speech Recognition',
                        'التعرف على الصوت بدون إنترنت',
                      ),
                    ),
                    subtitle: Row(
                      children: [
                        Text(context.tr('Status: ', 'الحالة: ')),
                        Text(
                          overallOfflineStatusText,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: overallOfflineStatusColor,
                          ),
                        ),
                      ],
                    ),
                    value: offlineVoiceMode,
                    onChanged: (v) async {
                      ref.read(offlineVoiceModeProvider.notifier).state = v;
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool('offline_voice_mode', v);
                      if (v) {
                        await _refreshOfflineStatus();
                      }
                    },
                  ),
                  if (_offlineProgressMsg != null &&
                      _offlineProgressMsg!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Text(
                        _offlineProgressMsg!,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                  const Divider(height: 1),

                  // Engine A: Android On-Device SpeechRecognizer
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.android_rounded, size: 18),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                context.tr(
                                  'Engine 1: Android On-Device (Primary)',
                                  'المحرك الأساسي: التعرف الصوتي المدمج بأندرويد',
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _offlineStatus.isOnDeviceReady
                              ? context.tr(
                                  'Arabic offline pack is ready on this device.',
                                  'حزمة اللغة العربية جاهزة للعمل بدون إنترنت على جهازك.',
                                )
                              : (_offlineStatus.onDeviceSupported
                                  ? context.tr(
                                      'Supported — tap below to download the Arabic (Egypt) pack.',
                                      'مدعوم — اضغط بالأسفل لتحميل حزمة العربية (مصر) للعمل بدون إنترنت.',
                                    )
                                  : context.tr(
                                      'Not supported automatically on this Android version. Open phone speech settings to install Arabic (Egypt) offline pack manually.',
                                      'التحميل التلقائي غير مدعوم على هذا الإصدار. افتح إعدادات الصوت في الهاتف لتحميل حزمة العربية (مصر) يدوياً.',
                                    )),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                        if (_isDownloadingOnDevice) ...[
                          const SizedBox(height: 8),
                          LinearProgressIndicator(
                            value: _onDeviceProgress > 0
                                ? _onDeviceProgress / 100.0
                                : null,
                          ),
                        ],
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (!_offlineStatus.isOnDeviceReady &&
                                _offlineStatus.onDeviceSupported)
                              FilledButton.tonalIcon(
                                onPressed: _isDownloadingOnDevice
                                    ? null
                                    : () async {
                                        setState(() {
                                          _isDownloadingOnDevice = true;
                                          _offlineProgressMsg =
                                              'جاري طلب تحميل حزمة العربية...';
                                        });
                                        await voice.downloadOnDevicePack(
                                          language: 'ar-EG',
                                        );
                                        await _refreshOfflineStatus();
                                      },
                                icon: const Icon(Icons.download_rounded, size: 18),
                                label: Text(
                                  context.tr(
                                    'Download Arabic Pack',
                                    'تحميل حزمة العربية',
                                  ),
                                ),
                              ),
                            OutlinedButton.icon(
                              onPressed: () => voice.openSpeechSettings(),
                              icon: const Icon(Icons.settings_voice, size: 18),
                              label: Text(
                                context.tr(
                                  'Phone Speech Settings',
                                  'إعدادات الصوت في الهاتف',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const Divider(height: 18),

                  // Engine B: Vosk Fallback (Apache-2.0, on-demand download)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.memory_rounded, size: 18),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                context.tr(
                                  'Engine 2: Vosk Local Model (Fallback)',
                                  'المحرك البديل: نموذج Vosk المحلي (مجاني ومفتوح المصدر)',
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _offlineStatus.voskInstalled
                              ? context.tr(
                                  'Installed in app storage ($voskSizeMb MB).',
                                  'مثبّت في ذاكرة التطبيق ($voskSizeMb ميجابايت).',
                                )
                              : context.tr(
                                  'Not installed (download size ~$voskSizeMb MB, stored privately in app).',
                                  'غير مثبّت (حجم التحميل ~$voskSizeMb ميجابايت، يُحفظ داخل التطبيق فقط).',
                                ),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.amber.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: Colors.amber.withOpacity(0.45),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                size: 16,
                                color: Colors.amber,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  context.tr(
                                    'Note: Vosk accuracy with Egyptian Arabic dialect may be lower than Google online speech recognition.',
                                    'تنبيه: دقة نموذج Vosk مع اللهجة المصرية قد تكون أقل من التعرف الصوتي أونلاين من جوجل.',
                                  ),
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(
                            context.tr(
                              'Download over Wi-Fi only',
                              'التحميل عبر Wi-Fi فقط',
                            ),
                            style: const TextStyle(fontSize: 12.5),
                          ),
                          value: _voskWifiOnly,
                          onChanged: (v) => setState(() => _voskWifiOnly = v),
                        ),
                        if (_isDownloadingVosk) ...[
                          LinearProgressIndicator(
                            value: _voskProgress > 0
                                ? _voskProgress / 100.0
                                : null,
                          ),
                          const SizedBox(height: 6),
                        ],
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (!_offlineStatus.voskInstalled &&
                                !_isDownloadingVosk)
                              FilledButton.tonalIcon(
                                onPressed: () async {
                                  setState(() {
                                    _isDownloadingVosk = true;
                                    _voskProgress = 0;
                                    _offlineProgressMsg =
                                        'جاري بدء تحميل نموذج Vosk...';
                                  });
                                  await voice.downloadVoskModel(
                                    wifiOnly: _voskWifiOnly,
                                  );
                                },
                                icon: const Icon(Icons.cloud_download_outlined,
                                    size: 18),
                                label: Text(
                                  context.tr(
                                    'Download Model (~$voskSizeMb MB)',
                                    'تحميل النموذج (~$voskSizeMb م.ب)',
                                  ),
                                ),
                              ),
                            if (_isDownloadingVosk)
                              OutlinedButton.icon(
                                onPressed: () => voice.cancelVoskDownload(),
                                icon: const Icon(Icons.pause_circle_outline,
                                    size: 18),
                                label: Text(
                                  context.tr('Pause / Cancel', 'إيقاف مؤقت'),
                                ),
                              ),
                            if (_offlineStatus.voskInstalled)
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.red,
                                ),
                                onPressed: () async {
                                  await voice.deleteVoskModel();
                                  await _refreshOfflineStatus();
                                },
                                icon: const Icon(Icons.delete_outline, size: 18),
                                label: Text(
                                  context.tr('Delete Model', 'حذف النموذج'),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
            ],
          ),

          // 6. Backup & Restore (collapsed by default)
          _buildSettingsAccordion(
            context: context,
            sectionKey: 'backup',
            icon: Icons.cloud_done_rounded,
            accentColor: const Color(0xFF0284C7),
            title: context.tr(
              'Backup & Restore',
              'النسخ الاحتياطي والاستعادة',
            ),
            subtitle: context.tr(
              'Save, share or restore all alarms',
              'حفظ ومشاركة واستعادة جميع المنبهات',
            ),
            children: [
                ListTile(
                  leading: const Icon(Icons.save_alt),
                  title: Text(
                    context.tr(
                      'Save Backup to Phone',
                      'حفظ نسخة احتياطية على الموبايل',
                    ),
                  ),
                  subtitle: Text(
                    context.tr(
                      'Store a backup file of all alarms in Downloads or a folder',
                      'تخزين ملف نسخة احتياطية لكل المنبهات على الهاتف',
                    ),
                  ),
                  onTap: _saveBackupToPhone,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.share_outlined),
                  title: Text(
                    context.tr(
                      'Share / Send Backup Outside Phone',
                      'إرسال ومشاركة النسخة الاحتياطية خارج الموبايل',
                    ),
                  ),
                  subtitle: Text(
                    context.tr(
                      'Send backup via WhatsApp, Telegram, Drive, Email, or Bluetooth',
                      'مشاركة وإرسال النسخة عبر واتساب أو تيليجرام أو درايف أو بلوتوث',
                    ),
                  ),
                  onTap: _shareBackupOutsidePhone,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.settings_backup_restore),
                  title: Text(
                    context.tr(
                      'Restore Backup',
                      'استعادة النسخة الاحتياطية',
                    ),
                  ),
                  subtitle: Text(
                    context.tr(
                      'Import alarms from a saved backup file',
                      'استرجاع كل المنبهات من ملف نسخة احتياطية محفوظ',
                    ),
                  ),
                  onTap: _restoreBackup,
                ),
            ],
          ),

          // 7. Permissions, Help & About (collapsed by default)
          _buildSettingsAccordion(
            context: context,
            sectionKey: 'system',
            icon: Icons.shield_rounded,
            accentColor: const Color(0xFFD97706),
            title: context.tr(
              'Permissions, Help & About',
              'الصلاحيات والمساعدة وعن التطبيق',
            ),
            subtitle: context.tr(
              'Lock-screen alerts, battery guide & app info',
              'أذونات القفل والبطارية ودليل الاستخدام وعن التطبيق',
            ),
            children: [
                ListTile(
                  leading: Icon(
                    Icons.help_center_rounded,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: Text(
                    context.tr(
                      'Help & Features Guide',
                      'المساعدة ودليل مميزات البرنامج',
                    ),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    context.tr(
                      'Full explanation of all U3m Alarm features and tips',
                      'شرح كامل لجميع مميزات التطبيق وكيفية استخدامها',
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const HelpScreen()),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.fullscreen_rounded),
                  title: Text(
                    context.tr(
                      'Full-Screen Lock-Screen Alerts',
                      'إذن إظهار شاشة المنبّه فوق القفل',
                    ),
                  ),
                  subtitle: Text(
                    context.tr(
                      'Required on Android 14/15 so alarms open full-screen instead of a small banner',
                      'مطلوب على أندرويد 14/15 لفتح شاشة المنبّه الكاملة بدلاً من إشعار صغير',
                    ),
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => native.openFullScreenIntentSettings(),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.layers_rounded),
                  title: Text(
                    context.tr(
                      'Appear on Top (Overlay Permission)',
                      'الظهور فوق التطبيقات الأخرى',
                    ),
                  ),
                  subtitle: Text(
                    context.tr(
                      'Ensures full-screen ringing opens reliably on Samsung/Xiaomi/Oppo',
                      'يضمن فتح شاشة المنبّه الكاملة دائماً على سامسونج وشاومي وأوبو',
                    ),
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => native.openOverlaySettings(),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.battery_saver),
                  title: Text(
                    context.tr(
                      'Battery & OEM Autostart Help',
                      'مساعدة البطارية والتشغيل التلقائي',
                    ),
                  ),
                  subtitle: Text(
                    context.tr(
                      'Xiaomi, Oppo, Samsung & Huawei reliability guide',
                      'دليل الاعتمادية لأجهزة شاومي وأوبو وسامسونج وهواوي',
                    ),
                  ),
                  onTap: () => showDialog(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: Text(
                        context.tr(
                          'OEM Battery & Autostart Guide',
                          'دليل البطارية والتشغيل التلقائي',
                        ),
                      ),
                      content: SingleChildScrollView(
                        child: Text(
                          context.isAr
                              ? '• شاومي (MIUI/HyperOS): فعّل التشغيل التلقائي واضبط توفير البطارية على "بدون قيود".\n• سامسونج: أضف منبه U3m إلى "التطبيقات التي لا تنام أبداً" في العناية بالجهاز.\n• أوبو/ريلمي: اسمح بالنشاط في الخلفية والتشغيل التلقائي من معلومات التطبيق.\n• هواوي: عطّل "الإدارة التلقائية" في تشغيل التطبيقات وفعّل التشغيل التلقائي والعمل في الخلفية.'
                              : '• Xiaomi (MIUI/HyperOS): Enable Autostart + set Battery Saver to "No restrictions".\n'
                                  '• Samsung: Add U3m Alarm to "Never sleeping apps" in Device Care.\n'
                                  '• Oppo/Realme: Allow Background Activity & Auto-launch in App Info.\n'
                                  '• Huawei: Disable "Manage automatically" in App Launch and enable Auto-launch + Run in background.',
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () =>
                              native.requestIgnoreBatteryOptimizations(),
                          child: Text(
                            context.tr(
                              'Disable Battery Optimization',
                              'تعطيل تحسين البطارية',
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(context.tr('Close', 'إغلاق')),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),

          // About App — standalone card (separate from Permissions & Help)
          Container(
                  margin: const EdgeInsets.fromLTRB(12, 5, 12, 5),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0A1F4D), Color(0xFF10347A)],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.18),
                      width: 1.1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF051230).withOpacity(0.75),
                        blurRadius: 24,
                        spreadRadius: 2.5,
                        offset: const Offset(0, 10),
                      ),
                      BoxShadow(
                        color: Colors.black.withOpacity(0.45),
                        blurRadius: 12,
                        spreadRadius: 0,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.16),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.alarm_on_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            context.tr('About App', 'عن التطبيق'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        context.tr(
                          'U3m Alarm — a flexible, fully customizable alarm app designed to fit all your daily scheduling and reminder needs.',
                          'تطبيق U3m alarm — تطبيق منبه مرن يسمح بكل التخصيصات لتناسب جميع احتياجاتك اليومية.',
                        ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          height: 1.65,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.code_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                context.tr(
                                  'Developed by: Yousry Mahmoud Naiem',
                                  'تطوير/ Yousry Mahmoud Naiem',
                                ),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.email_outlined,
                              color: Colors.white,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            const Flexible(
                              child: SelectableText(
                                'u3mnaiem@gmail.com',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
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
          const SizedBox(height: 16),
        ],
      ),
    ),
  );
  }
}
