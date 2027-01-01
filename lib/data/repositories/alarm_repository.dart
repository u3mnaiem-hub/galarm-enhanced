import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/entities/alarm.dart';
import '../../domain/entities/buddy_group.dart';
import '../../domain/services/prayer_times_calculator.dart';
import '../../domain/services/recurrence_calculator.dart';
import '../local/app_database.dart';
import '../platform/native_alarm_channel.dart';
import '../remote/firestore_service.dart';

class BackupRestoreResult {
  final int restoredCount;
  final String? defaultRingtoneUri;
  final String? defaultRingtoneName;
  final List<String> missingRingtones;

  const BackupRestoreResult({
    required this.restoredCount,
    this.defaultRingtoneUri,
    this.defaultRingtoneName,
    this.missingRingtones = const [],
  });
}

class AlarmRepository {
  final AppDatabase _db;
  final NativeAlarmChannel _native;
  final FirestoreService? _remote;
  final String Function()? _getCurrentUid;
  final String Function()? _getCurrentName;

  AlarmRepository(
    this._db,
    this._native, [
    this._remote,
    this._getCurrentUid,
    this._getCurrentName,
  ]);

  Stream<List<Alarm>> watchAlarms() {
    return _db.watchActiveAlarms().asyncMap((rows) async {
      final result = <Alarm>[];
      for (final r in rows) {
        final participantsRows = await _db.getParticipantsForAlarm(r.id);
        result.add(_mapRowToAlarm(r, participantsRows));
      }
      return result;
    });
  }

  Future<void> saveAlarm(
    Alarm alarm, {
    bool isOnline = false,
    bool syncToRemote = true,
  }) async {
    final nowUtc = DateTime.now().toUtc();
    final prevRow = (syncToRemote && alarm.type == AlarmType.personal)
        ? await _db.getAlarmById(alarm.id)
        : null;
    final updated = alarm.copyWith(
      updatedAtUtc: nowUtc,
    );

    await _db.upsertAlarm(
      AlarmsTableCompanion(
        id: Value(updated.id),
        ownerId: Value(updated.ownerId),
        title: Value(updated.title),
        notes: Value(updated.notes),
        startAtUtc: Value(updated.startAtUtc.toUtc()),
        creatorTimezoneId: Value(updated.creatorTimezoneId),
        repeatRuleJson: Value(updated.repeatRule.toJsonString()),
        snoozeConfigJson: Value(updated.snoozeConfig.toJsonString()),
        ringtoneUri: Value(updated.ringtoneUri),
        volume: Value(updated.volume),
        gradualVolume: Value(updated.gradualVolume),
        vibrate: Value(updated.vibrate),
        ringOnVibrateSilent: Value(updated.ringOnVibrateSilent),
        alarmType: Value(updated.type.name),
        state: Value(updated.state.name),
        isEnabled: Value(updated.isEnabled),
        occurrenceCount: Value(updated.occurrenceCount),
        currentSnoozeCount: Value(updated.currentSnoozeCount),
        snoozedUntilUtc: Value(updated.snoozedUntilUtc),
        updatedAtUtc: Value(updated.updatedAtUtc),
        isDeleted: const Value(false),
      ),
    );

    await _db.deleteParticipantsForAlarm(updated.id);
    for (final p in updated.participants) {
      await _db.upsertParticipant(
        AlarmParticipantsTableCompanion(
          alarmId: Value(updated.id),
          uid: Value(p.uid),
          displayName: Value(p.displayName),
          photoUrl: Value(p.photoUrl),
          timezoneId: Value(p.timezoneId),
          status: Value(p.status.name),
          updatedAtUtc: Value(p.updatedAtUtc ?? nowUtc),
        ),
      );
    }

    if (syncToRemote && updated.type != AlarmType.personal) {
      bool syncedOk = false;
      if (_remote != null) {
        try {
          final allBuddies = await _db.getAllBuddies();
          final buddyPhoneById = {for (final b in allBuddies) b.id: b.phone};
          final recipientPhones = updated.participants
              .map((p) => buddyPhoneById[p.uid] ?? '')
              .where((ph) => ph.isNotEmpty)
              .toList();
          await _remote!.syncAlarm(updated, recipientPhones: recipientPhones);
          syncedOk = true;
        } catch (_) {
          await _db.enqueueSync('alarm', updated.id, '{}');
        }
      }

      // Record status notification for the creator in the Notifications tab
      final names = updated.participants.map((p) => p.displayName).join(', ');
      final isBuddy = updated.type == AlarmType.buddy;
      final localDt = updated.startAtUtc.toLocal();
      final hh = localDt.hour % 12 == 0 ? 12 : localDt.hour % 12;
      final mm = localDt.minute.toString().padLeft(2, '0');
      final ampm = localDt.hour >= 12 ? 'م' : 'ص';
      final timeLabel = '$hh:$mm $ampm';

      await _db.upsertNotification(
        NotificationsTableCompanion(
          id: Value('sent_${updated.id}_${nowUtc.millisecondsSinceEpoch}'),
          title: Value(
            isBuddy
                ? (syncedOk
                    ? 'تم إرسال منبّه صديق ✓ • ${updated.title}'
                    : 'منبّه صديق (بانتظار الإنترنت) • ${updated.title}')
                : (syncedOk
                    ? 'تم إرسال منبّه مجموعة ✓ • ${updated.title}'
                    : 'منبّه مجموعة (بانتظار الإنترنت) • ${updated.title}'),
          ),
          body: Value(
            names.isNotEmpty
                ? 'إلى: $names • الموعد: $timeLabel'
                : 'الموعد: $timeLabel',
          ),
          kind: Value(isBuddy ? 'buddy_sent' : 'group_sent'),
          alarmId: Value(updated.id),
          createdAtUtc: Value(nowUtc),
          isRead: const Value(false),
        ),
      );
    } else if (syncToRemote && updated.type == AlarmType.personal) {
      final isPrayer = updated.id.startsWith('prayer_');
      if (!isPrayer) {
        final actionTime = _formatLocalTime(nowUtc);
        final schedLabel = _formatLocalDateTime(updated.startAtUtc);
        if (prevRow == null || prevRow.isDeleted) {
          await _logPersonalNotification(
            idPrefix: 'p_created',
            alarmId: updated.id,
            title: 'تم إنشاء منبّه شخصي • ${updated.title}',
            body: 'أُضيف الساعة $actionTime • الموعد: $schedLabel',
            kind: 'personal_created',
            atUtc: nowUtc,
          );
        } else if (prevRow.isEnabled && !updated.isEnabled) {
          await _logPersonalNotification(
            idPrefix: 'p_paused',
            alarmId: updated.id,
            title: 'تم إيقاف منبّه شخصي • ${updated.title}',
            body: 'أُوقف الساعة $actionTime',
            kind: 'personal_paused',
            atUtc: nowUtc,
          );
        } else if (!prevRow.isEnabled && updated.isEnabled) {
          await _logPersonalNotification(
            idPrefix: 'p_enabled',
            alarmId: updated.id,
            title: 'تم تفعيل منبّه شخصي • ${updated.title}',
            body: 'فُعّل الساعة $actionTime • الموعد: $schedLabel',
            kind: 'personal_enabled',
            atUtc: nowUtc,
          );
        } else if (prevRow.title != updated.title ||
            prevRow.startAtUtc.toUtc() != updated.startAtUtc.toUtc() ||
            prevRow.repeatRuleJson != updated.repeatRule.toJsonString()) {
          await _logPersonalNotification(
            idPrefix: 'p_edited',
            alarmId: updated.id,
            title: 'تم تعديل منبّه شخصي • ${updated.title}',
            body: 'عُدّل الساعة $actionTime • الموعد: $schedLabel',
            kind: 'personal_enabled',
            atUtc: nowUtc,
          );
        }
      }
    }

    await _scheduleOrCancelNative(updated);
  }

  /// Saves an incoming buddy/group alarm received via FCM or Firestore into local SQLite
  /// and schedules it natively so it rings on this device without re-pushing to Firestore.
  Future<void> saveIncomingSharedAlarm(Alarm incoming) async {
    final nowUtc = DateTime.now().toUtc();
    final existing = await _db.getAlarmById(incoming.id);
    if (existing != null &&
        !existing.isDeleted &&
        existing.startAtUtc.toUtc() == incoming.startAtUtc.toUtc() &&
        (existing.state == AlarmState.done.name ||
            existing.state == AlarmState.missed.name)) {
      // Recipient already dismissed or missed this exact occurrence locally.
      return;
    }

    var effectiveStartUtc = incoming.startAtUtc.toUtc();
    // Handle minor clock skew or network delay (up to 90s) between sender and recipient phones
    if (incoming.isEnabled &&
        !incoming.repeatRule.isRecurring &&
        effectiveStartUtc.isBefore(nowUtc) &&
        nowUtc.difference(effectiveStartUtc).inSeconds <= 90) {
      effectiveStartUtc = nowUtc.add(const Duration(seconds: 2));
    }

    final effectiveAlarm = incoming.copyWith(
      startAtUtc: effectiveStartUtc,
      state: incoming.isEnabled ? AlarmState.upcoming : incoming.state,
    );

    final isNewIncoming = existing == null || existing.isDeleted;
    await _db.upsertAlarm(
      AlarmsTableCompanion(
        id: Value(effectiveAlarm.id),
        ownerId: Value(effectiveAlarm.ownerId),
        title: Value(effectiveAlarm.title),
        notes: Value(effectiveAlarm.notes),
        startAtUtc: Value(effectiveAlarm.startAtUtc.toUtc()),
        creatorTimezoneId: Value(effectiveAlarm.creatorTimezoneId),
        repeatRuleJson: Value(effectiveAlarm.repeatRule.toJsonString()),
        snoozeConfigJson: Value(effectiveAlarm.snoozeConfig.toJsonString()),
        ringtoneUri: Value(effectiveAlarm.ringtoneUri),
        volume: Value(effectiveAlarm.volume),
        gradualVolume: Value(effectiveAlarm.gradualVolume),
        vibrate: Value(effectiveAlarm.vibrate),
        ringOnVibrateSilent: Value(effectiveAlarm.ringOnVibrateSilent),
        alarmType: Value(effectiveAlarm.type.name),
        state: Value(effectiveAlarm.state.name),
        isEnabled: Value(effectiveAlarm.isEnabled),
        occurrenceCount: Value(effectiveAlarm.occurrenceCount),
        currentSnoozeCount: Value(effectiveAlarm.currentSnoozeCount),
        snoozedUntilUtc: Value(effectiveAlarm.snoozedUntilUtc),
        updatedAtUtc: Value(effectiveAlarm.updatedAtUtc.toUtc()),
        isDeleted: const Value(false),
      ),
    );
    if (isNewIncoming && effectiveAlarm.isEnabled) {
      final localDt = effectiveAlarm.startAtUtc.toLocal();
      final hh = localDt.hour % 12 == 0 ? 12 : localDt.hour % 12;
      final mm = localDt.minute.toString().padLeft(2, '0');
      final ampm = localDt.hour >= 12 ? 'م' : 'ص';
      final isBuddy = effectiveAlarm.type == AlarmType.buddy;
      await _db.upsertNotification(
        NotificationsTableCompanion(
          id: Value('recv_${effectiveAlarm.id}'),
          title: Value(
            isBuddy
                ? 'وصل منبّه صديق جديد • ${effectiveAlarm.title}'
                : 'وصل منبّه مجموعة جديد • ${effectiveAlarm.title}',
          ),
          body: Value('الموعد: $hh:$mm $ampm • تم الجدولة تلقائياً على هاتفك'),
          kind: Value(isBuddy ? 'buddy_received' : 'group_received'),
          alarmId: Value(effectiveAlarm.id),
          createdAtUtc: Value(nowUtc),
          isRead: const Value(false),
        ),
      );
    }
    await _scheduleOrCancelNative(effectiveAlarm);
  }

  Future<void> deleteAlarm(
    String alarmId, {
    bool isOnline = false,
    bool logNotification = true,
  }) async {
    final nowUtc = DateTime.now().toUtc();
    final existing = logNotification ? await _db.getAlarmById(alarmId) : null;
    await _db.softDeleteAlarm(alarmId, nowUtc);
    await _db.deleteParticipantsForAlarm(alarmId);
    await _native.cancelAlarm(alarmId.hashCode, alarmId);
    if (logNotification &&
        existing != null &&
        !existing.isDeleted &&
        existing.alarmType == AlarmType.personal.name &&
        !existing.id.startsWith('prayer_')) {
      await _logPersonalNotification(
        idPrefix: 'p_deleted',
        alarmId: existing.id,
        title: 'تم حذف منبّه شخصي • ${existing.title}',
        body: 'حُذف الساعة ${_formatLocalTime(nowUtc)}',
        kind: 'personal_deleted',
        atUtc: nowUtc,
      );
    }
    if (_remote != null) {
      try {
        await _remote!.deleteAlarm(alarmId);
      } catch (_) {
        await _db.enqueueSync('delete_alarm', alarmId, '{}');
      }
    }
  }

  // --- Saved Buddies & Groups CRUD ---
  Stream<List<SavedBuddy>> watchBuddies() {
    return _db.watchBuddies().map(
          (rows) => rows
              .map(
                (r) => SavedBuddy(
                  id: r.id,
                  name: r.name,
                  phone: r.phone,
                  createdAtUtc: r.createdAtUtc.toUtc(),
                ),
              )
              .toList(),
        );
  }

  Future<void> saveBuddy(SavedBuddy buddy) async {
    await _db.upsertBuddy(
      BuddiesTableCompanion(
        id: Value(buddy.id),
        name: Value(buddy.name),
        phone: Value(buddy.phone),
        createdAtUtc: Value(buddy.createdAtUtc.toUtc()),
      ),
    );
  }

  Future<void> deleteBuddy(String id) async {
    // Buddies and Groups are completely independent — deleting a buddy never affects any group.
    await _db.deleteBuddy(id);
  }

  Stream<List<SavedGroup>> watchGroups() {
    return _db.watchGroups().map(
          (rows) => rows
              .map(
                (r) => SavedGroup(
                  id: r.id,
                  name: r.name,
                  members: SavedGroup.decodeMembers(r.memberIdsJson),
                  createdAtUtc: r.createdAtUtc.toUtc(),
                ),
              )
              .toList(),
        );
  }

  Future<void> saveGroup(SavedGroup group) async {
    await _db.upsertGroup(
      GroupsTableCompanion(
        id: Value(group.id),
        name: Value(group.name),
        memberIdsJson: Value(group.membersJson),
        createdAtUtc: Value(group.createdAtUtc.toUtc()),
      ),
    );
  }

  Future<void> deleteGroup(String id) async {
    await _db.deleteGroup(id);
  }

  Future<String> exportAlarmsBackupJson({
    String defaultRingtoneUri = 'default',
    String defaultRingtoneName = '',
  }) async {
    final rows = await _db.getActiveAlarms();
    final alarms = <Map<String, dynamic>>[];
    for (final r in rows) {
      final participantsRows = await _db.getParticipantsForAlarm(r.id);
      final alarm = _mapRowToAlarm(r, participantsRows);
      alarms.add(alarm.toBackupMap());
    }
    final buddyRows = await _db.getAllBuddies();
    final buddies = buddyRows
        .map(
          (b) => SavedBuddy(
            id: b.id,
            name: b.name,
            phone: b.phone,
            createdAtUtc: b.createdAtUtc.toUtc(),
          ).toJson(),
        )
        .toList();
    final groupRows = await _db.getAllGroups();
    final groups = groupRows
        .map(
          (g) => SavedGroup(
            id: g.id,
            name: g.name,
            members: SavedGroup.decodeMembers(g.memberIdsJson),
            createdAtUtc: g.createdAtUtc.toUtc(),
          ).toJson(),
        )
        .toList();

    final prefs = await SharedPreferences.getInstance();
    List<dynamic> richNotes = const [];
    final rawNotes = prefs.getString('u3m_rich_notes_v1');
    if (rawNotes != null && rawNotes.isNotEmpty) {
      try {
        final decodedNotes = jsonDecode(rawNotes);
        if (decodedNotes is List) richNotes = decodedNotes;
      } catch (_) {}
    }
    final noteFolders = prefs.getStringList('u3m_note_folders_v1') ?? const [];

    final payload = <String, dynamic>{
      'app': 'U3m Alarm',
      'version': 3,
      'exportedAtUtc': DateTime.now().toUtc().toIso8601String(),
      'defaultRingtoneUri': defaultRingtoneUri,
      'defaultRingtoneName': defaultRingtoneName,
      'alarms': alarms,
      'buddies': buddies,
      'groups': groups,
      'u3mNotes': richNotes,
      'u3mNoteFolders': noteFolders,
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<int> importAlarmsBackupJson(String rawJson) async {
    final res = await importAlarmsBackupDetailed(rawJson);
    return res.restoredCount;
  }

  /// Imports alarms, buddies, groups, and default/custom ringtones from backup JSON.
  /// Checks if custom ringtone files exist on this device; any missing custom ringtone
  /// is reported in [BackupRestoreResult.missingRingtones] and safely falls back to
  /// `'phone_notification'` (the phone's default notification tone).
  Future<BackupRestoreResult> importAlarmsBackupDetailed(String rawJson) async {
    final decoded = jsonDecode(rawJson);
    List<dynamic> alarmsList;
    List<dynamic> buddiesList = const [];
    List<dynamic> groupsList = const [];
    List<dynamic> u3mNotesList = const [];
    List<dynamic> u3mNoteFoldersList = const [];
    String? backupDefaultUri;
    String? backupDefaultName;

    if (decoded is Map<String, dynamic> && decoded['alarms'] is List) {
      alarmsList = decoded['alarms'] as List<dynamic>;
      if (decoded['buddies'] is List) {
        buddiesList = decoded['buddies'] as List<dynamic>;
      }
      if (decoded['groups'] is List) {
        groupsList = decoded['groups'] as List<dynamic>;
      }
      if (decoded['u3mNotes'] is List) {
        u3mNotesList = decoded['u3mNotes'] as List<dynamic>;
      }
      if (decoded['u3mNoteFolders'] is List) {
        u3mNoteFoldersList = decoded['u3mNoteFolders'] as List<dynamic>;
      }
      backupDefaultUri = decoded['defaultRingtoneUri'] as String?;
      backupDefaultName = decoded['defaultRingtoneName'] as String?;
    } else if (decoded is List) {
      alarmsList = decoded;
    } else {
      throw const FormatException('Invalid backup file format');
    }

    final missingRingtones = <String>{};

    // Resolve the app's permanent internal ringtones directory so we can automatically
    // re-link ringtones by filename even if the backup referenced an old cache/external path.
    Directory? ringtonesDir;
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      final dir = Directory(p.join(docsDir.path, 'ringtones'));
      if (await dir.exists()) ringtonesDir = dir;
    } catch (_) {}

    String? tryFindPermanentRingtone(String originalPath) {
      if (File(originalPath).existsSync()) return originalPath;
      if (ringtonesDir != null) {
        final candidate = p.join(ringtonesDir.path, p.basename(originalPath));
        if (File(candidate).existsSync()) return candidate;
      }
      return null;
    }

    String? resolvedDefaultUri = backupDefaultUri;
    String? resolvedDefaultName = backupDefaultName;
    if (backupDefaultUri != null && backupDefaultUri.startsWith('/')) {
      final found = tryFindPermanentRingtone(backupDefaultUri);
      if (found != null) {
        resolvedDefaultUri = found;
      } else {
        final label = (backupDefaultName != null && backupDefaultName.isNotEmpty)
            ? backupDefaultName
            : p.basename(backupDefaultUri);
        missingRingtones.add(label);
        resolvedDefaultUri = 'phone_notification';
        resolvedDefaultName = '';
      }
    }

    for (final item in buddiesList) {
      if (item is Map<String, dynamic>) {
        await saveBuddy(SavedBuddy.fromJson(item));
      }
    }
    for (final item in groupsList) {
      if (item is Map<String, dynamic>) {
        await saveGroup(SavedGroup.fromJson(item));
      }
    }

    // Restore & merge U3m Notes and custom folders (never overwrite newer local notes)
    if (u3mNotesList.isNotEmpty || u3mNoteFoldersList.isNotEmpty) {
      final prefs = await SharedPreferences.getInstance();
      if (u3mNoteFoldersList.isNotEmpty) {
        final mergedFolders = <String>{
          ...(prefs.getStringList('u3m_note_folders_v1') ?? const []),
          ...u3mNoteFoldersList
              .map((e) => e.toString().trim())
              .where((s) => s.isNotEmpty),
        };
        await prefs.setStringList('u3m_note_folders_v1', mergedFolders.toList());
      }
      if (u3mNotesList.isNotEmpty) {
        final mergedById = <String, Map<String, dynamic>>{};
        final existingRaw = prefs.getString('u3m_rich_notes_v1');
        if (existingRaw != null && existingRaw.isNotEmpty) {
          try {
            final existingList = jsonDecode(existingRaw) as List<dynamic>;
            for (final n in existingList.whereType<Map<String, dynamic>>()) {
              final id = n['id']?.toString() ?? '';
              if (id.isNotEmpty) mergedById[id] = n;
            }
          } catch (_) {}
        }
        for (final item in u3mNotesList.whereType<Map<String, dynamic>>()) {
          final id = item['id']?.toString() ?? '';
          if (id.isEmpty) continue;
          final existing = mergedById[id];
          if (existing == null) {
            mergedById[id] = item;
          } else {
            final remoteDt =
                DateTime.tryParse(item['updatedAtUtc']?.toString() ?? '');
            final localDt =
                DateTime.tryParse(existing['updatedAtUtc']?.toString() ?? '');
            if (remoteDt != null &&
                (localDt == null || remoteDt.isAfter(localDt))) {
              mergedById[id] = item;
            }
          }
        }
        await prefs.setString(
          'u3m_rich_notes_v1',
          jsonEncode(mergedById.values.toList()),
        );
      }
    }

    int count = 0;
    for (final item in alarmsList) {
      if (item is Map<String, dynamic>) {
        var alarm = Alarm.fromBackupMap(item);
        if (alarm.ringtoneUri.startsWith('/')) {
          final found = tryFindPermanentRingtone(alarm.ringtoneUri);
          if (found != null) {
            if (found != alarm.ringtoneUri) {
              alarm = alarm.copyWith(ringtoneUri: found);
            }
          } else {
            missingRingtones.add(p.basename(alarm.ringtoneUri));
            alarm = alarm.copyWith(ringtoneUri: 'phone_notification');
          }
        }
        await saveAlarm(alarm);
        count++;
      }
    }
    return BackupRestoreResult(
      restoredCount: count,
      defaultRingtoneUri: resolvedDefaultUri,
      defaultRingtoneName: resolvedDefaultName,
      missingRingtones: missingRingtones.toList(),
    );
  }

  Future<void> markOccurrenceDone(Alarm alarm) async {
    final nowUtc = DateTime.now().toUtc();
    final isQuickTimer = alarm.id.startsWith('quick_timer_') ||
        alarm.title.startsWith('Quick Timer (') ||
        alarm.title.startsWith('مؤقّت سريع (');
    if (isQuickTimer && !alarm.repeatRule.isRecurring) {
      if (alarm.type == AlarmType.personal) {
        await _logPersonalNotification(
          idPrefix: 'p_done',
          alarmId: alarm.id,
          title: 'تم إنهاء مؤقّت/منبّه شخصي ✓ • ${alarm.title}',
          body: 'تم الإنهاء الساعة ${_formatLocalTime(nowUtc)}',
          kind: 'personal_done',
          atUtc: nowUtc,
        );
      }
      await deleteAlarm(alarm.id, logNotification: false);
      return;
    }
    await _db.insertOccurrence(
      AlarmOccurrencesTableCompanion.insert(
        alarmId: alarm.id,
        occurrenceIndex: alarm.occurrenceCount + 1,
        scheduledAtUtc: alarm.snoozedUntilUtc ?? alarm.startAtUtc,
        state: AlarmState.done.name,
        snoozeCount: Value(alarm.currentSnoozeCount),
        acknowledgedAtUtc: Value(nowUtc),
      ),
    );

    final nextFire = RecurrenceCalculator.computeNextFireUtc(
      alarm.copyWith(clearSnooze: true),
      referenceUtc: nowUtc,
    );
    final keepRecurring = alarm.repeatRule.isRecurring && nextFire != null;
    final nextState = keepRecurring
        ? AlarmState.upcoming
        : AlarmState.done;
    final nextAlarm = alarm.copyWith(
      state: nextState,
      isEnabled: keepRecurring,
      occurrenceCount: alarm.occurrenceCount + 1,
      currentSnoozeCount: 0,
      clearSnooze: true,
      updatedAtUtc: nowUtc,
    );
    await saveAlarm(nextAlarm, syncToRemote: false);
    if (alarm.type == AlarmType.personal) {
      await _logPersonalNotification(
        idPrefix: 'p_done',
        alarmId: alarm.id,
        title: 'تم إنهاء منبّه شخصي ✓ • ${alarm.title}',
        body: 'تم الإنهاء الساعة ${_formatLocalTime(nowUtc)}',
        kind: 'personal_done',
        atUtc: nowUtc,
      );
    } else if (alarm.type == AlarmType.buddy || alarm.type == AlarmType.group) {
      await _db.upsertNotification(
        NotificationsTableCompanion(
          id: Value('done_${alarm.id}_${nowUtc.millisecondsSinceEpoch}'),
          title: Value(
            alarm.type == AlarmType.buddy
                ? 'تم إنهاء منبّه صديق ✓ • ${alarm.title}'
                : 'تم إنهاء منبّه مجموعة ✓ • ${alarm.title}',
          ),
          body: Value(
            alarm.participants.isNotEmpty
                ? 'المشاركون: ${alarm.participants.map((p) => p.displayName).join(", ")}'
                : 'تم التأكيد كمكتمل.',
          ),
          kind: Value(
            alarm.type == AlarmType.buddy ? 'buddy_done' : 'group_change',
          ),
          alarmId: Value(alarm.id),
          createdAtUtc: Value(nowUtc),
          isRead: const Value(false),
        ),
      );
      await _publishStatusSafe(alarm, 'done');
    }
    await _native.stopRinging();
  }

  Future<void> snoozeAlarm(Alarm alarm) async {
    final nowUtc = DateTime.now().toUtc();
    final nextSnoozeCount = alarm.currentSnoozeCount + 1;
    if (nextSnoozeCount > alarm.snoozeConfig.maxSnoozeCount) {
      await markOccurrenceMissed(alarm);
      return;
    }

    final snoozeTarget = nowUtc.add(
      Duration(minutes: alarm.snoozeConfig.snoozeDurationMinutes),
    );
    final updated = alarm.copyWith(
      state: AlarmState.upcoming,
      currentSnoozeCount: nextSnoozeCount,
      snoozedUntilUtc: snoozeTarget,
      updatedAtUtc: nowUtc,
    );
    await saveAlarm(updated, syncToRemote: false);
    if (alarm.type == AlarmType.personal) {
      await _logPersonalNotification(
        idPrefix: 'p_snoozed',
        alarmId: alarm.id,
        title: 'تم تأجيل (غفوة) منبّه شخصي • ${alarm.title}',
        body:
            'تمت الغفوة الساعة ${_formatLocalTime(nowUtc)} • سيرن الساعة ${_formatLocalTime(snoozeTarget)} (مرة $nextSnoozeCount)',
        kind: 'personal_snoozed',
        atUtc: nowUtc,
      );
    }
    await _native.stopRinging();
  }

  /// Pre-snooze: delays an upcoming alarm by [minutes] (e.g. +15m) before it even rings.
  Future<void> delayAlarmByMinutes(Alarm alarm, int minutes) async {
    final nowUtc = DateTime.now().toUtc();
    final baseUtc = RecurrenceCalculator.computeNextFireUtc(alarm, referenceUtc: nowUtc) ??
        alarm.startAtUtc.toUtc();
    final effectiveBase = baseUtc.isAfter(nowUtc) ? baseUtc : nowUtc;
    final delayedTarget = effectiveBase.add(Duration(minutes: minutes));
    final updated = alarm.copyWith(
      state: AlarmState.upcoming,
      isEnabled: true,
      snoozedUntilUtc: delayedTarget,
      updatedAtUtc: nowUtc,
    );
    await saveAlarm(updated, syncToRemote: false);
    if (alarm.type == AlarmType.personal) {
      await _logPersonalNotification(
        idPrefix: 'p_delayed',
        alarmId: alarm.id,
        title: 'تم تأجيل منبّه شخصي +$minutes دقيقة • ${alarm.title}',
        body:
            'تم التأجيل الساعة ${_formatLocalTime(nowUtc)} • الموعد الجديد: ${_formatLocalDateTime(delayedTarget)}',
        kind: 'personal_delayed',
        atUtc: nowUtc,
      );
    }
  }

  /// Skips only the next upcoming occurrence of a recurring alarm while keeping future repeats active.
  Future<void> skipNextOccurrence(Alarm alarm) async {
    if (!alarm.repeatRule.isRecurring) return;
    final nowUtc = DateTime.now().toUtc();
    final nextUtc = RecurrenceCalculator.computeNextFireUtc(
      alarm.copyWith(clearSnooze: true),
      referenceUtc: nowUtc,
    );
    if (nextUtc == null) return;
    final afterNext = RecurrenceCalculator.computeNextFireUtc(
      alarm.copyWith(clearSnooze: true),
      referenceUtc: nextUtc.add(const Duration(seconds: 1)),
    );
    if (afterNext == null) return;
    final updated = alarm.copyWith(
      startAtUtc: afterNext,
      state: AlarmState.upcoming,
      isEnabled: true,
      clearSnooze: true,
      updatedAtUtc: nowUtc,
    );
    await saveAlarm(updated, syncToRemote: false);
    if (alarm.type == AlarmType.personal) {
      await _logPersonalNotification(
        idPrefix: 'p_skipped',
        alarmId: alarm.id,
        title: 'تم تخطي منبّه شخصي • ${alarm.title}',
        body:
            'تم التخطي الساعة ${_formatLocalTime(nowUtc)} • الموعد المتخطى: ${_formatLocalDateTime(nextUtc)} • القادم: ${_formatLocalDateTime(afterNext)}',
        kind: 'personal_skipped',
        atUtc: nowUtc,
      );
    }
  }

  /// Vacation Mode: pauses all currently enabled alarms (saving their IDs) or resumes them in 1 tap.
  Future<int> setVacationMode(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('vacation_mode', enabled);
    final rows = await _db.getActiveAlarms();

    if (enabled) {
      final pausedIds = <String>[];
      for (final r in rows) {
        if (!r.isEnabled) continue;
        pausedIds.add(r.id);
        final pRows = await _db.getParticipantsForAlarm(r.id);
        final alarm = _mapRowToAlarm(r, pRows);
        await saveAlarm(
          alarm.copyWith(isEnabled: false, state: AlarmState.archived),
          syncToRemote: false,
        );
      }
      await prefs.setStringList('vacation_paused_ids', pausedIds);
      if (pausedIds.isNotEmpty) {
        final nowUtc = DateTime.now().toUtc();
        await _logPersonalNotification(
          idPrefix: 'p_vac_on',
          alarmId: 'vacation_mode',
          title: 'تم تفعيل وضع الإجازة',
          body:
              'تم إيقاف ${pausedIds.length} منبّه مؤقتاً الساعة ${_formatLocalTime(nowUtc)}',
          kind: 'personal_vacation',
          atUtc: nowUtc,
        );
      }
      return pausedIds.length;
    } else {
      final pausedIds = prefs.getStringList('vacation_paused_ids') ?? const [];
      final pausedSet = pausedIds.toSet();
      int resumed = 0;
      for (final r in rows) {
        if (!pausedSet.contains(r.id)) continue;
        final pRows = await _db.getParticipantsForAlarm(r.id);
        final alarm = _mapRowToAlarm(r, pRows);
        await saveAlarm(
          alarm.copyWith(isEnabled: true, state: AlarmState.upcoming),
          syncToRemote: false,
        );
        resumed++;
      }
      await prefs.remove('vacation_paused_ids');
      if (resumed > 0) {
        final nowUtc = DateTime.now().toUtc();
        await _logPersonalNotification(
          idPrefix: 'p_vac_off',
          alarmId: 'vacation_mode',
          title: 'تم إلغاء وضع الإجازة',
          body:
              'تم استئناف $resumed منبّه الساعة ${_formatLocalTime(nowUtc)}',
          kind: 'personal_vacation',
          atUtc: nowUtc,
        );
      }
      return resumed;
    }
  }

  Future<void> markOccurrenceMissed(Alarm alarm) async {
    final nowUtc = DateTime.now().toUtc();
    await _db.insertOccurrence(
      AlarmOccurrencesTableCompanion.insert(
        alarmId: alarm.id,
        occurrenceIndex: alarm.occurrenceCount + 1,
        scheduledAtUtc: alarm.snoozedUntilUtc ?? alarm.startAtUtc,
        state: AlarmState.missed.name,
        snoozeCount: Value(alarm.currentSnoozeCount),
      ),
    );

    // Crucial: a missed occurrence of a recurring alarm must NOT block future repetitions
    final nextFire = RecurrenceCalculator.computeNextFireUtc(
      alarm.copyWith(clearSnooze: true),
      referenceUtc: nowUtc,
    );
    final nextAlarm = alarm.copyWith(
      state: alarm.repeatRule.isRecurring && nextFire != null
          ? AlarmState.upcoming
          : AlarmState.missed,
      isEnabled: alarm.repeatRule.isRecurring && nextFire != null,
      occurrenceCount: alarm.occurrenceCount + 1,
      currentSnoozeCount: 0,
      clearSnooze: true,
      updatedAtUtc: nowUtc,
    );
    await saveAlarm(nextAlarm, syncToRemote: false);
    if (alarm.type == AlarmType.personal) {
      final schedUtc = alarm.snoozedUntilUtc ?? alarm.startAtUtc;
      await _logPersonalNotification(
        idPrefix: 'p_missed',
        alarmId: alarm.id,
        title: 'فات منبّه شخصي • ${alarm.title}',
        body:
            'موعده كان ${_formatLocalDateTime(schedUtc)} • سُجّل فائت الساعة ${_formatLocalTime(nowUtc)}',
        kind: 'personal_missed',
        atUtc: nowUtc,
      );
    } else if (alarm.type == AlarmType.buddy || alarm.type == AlarmType.group) {
      await _db.upsertNotification(
        NotificationsTableCompanion(
          id: Value('missed_${alarm.id}_${nowUtc.millisecondsSinceEpoch}'),
          title: Value(
            alarm.type == AlarmType.buddy
                ? 'فات منبّه صديق • ${alarm.title}'
                : 'فات منبّه مجموعة • ${alarm.title}',
          ),
          body: Value(
            alarm.participants.isNotEmpty
                ? 'المشاركون: ${alarm.participants.map((p) => p.displayName).join(", ")}'
                : 'لم يتم الرد على المنبّه.',
          ),
          kind: Value(
            alarm.type == AlarmType.buddy ? 'buddy_missed' : 'group_change',
          ),
          alarmId: Value(alarm.id),
          createdAtUtc: Value(nowUtc),
          isRead: const Value(false),
        ),
      );
      await _publishStatusSafe(alarm, 'missed');
    }
    await _native.stopRinging();
  }

  Future<void> _publishStatusSafe(Alarm alarm, String status) async {
    if (_remote == null || alarm.type == AlarmType.personal) return;
    final myUid = _getCurrentUid?.call() ?? '';
    if (myUid.isEmpty || myUid == 'local_user') return;
    final myName = _getCurrentName?.call() ?? 'Buddy';
    try {
      await _remote!.publishAlarmStatusEvent(
        alarmId: alarm.id,
        alarmTitle: alarm.title,
        alarmType: alarm.type.name,
        actorUid: myUid,
        actorName: myName,
        status: status,
      );
    } catch (_) {}
  }

  Future<void> syncNativeEvents() async {
    final events = await _native.consumeHistoryEvents();
    if (events.isEmpty) return;

    final rows = await _db.getActiveAlarms();
    final alarmMap = <String, Alarm>{};
    for (final r in rows) {
      final participantsRows = await _db.getParticipantsForAlarm(r.id);
      alarmMap[r.id] = _mapRowToAlarm(r, participantsRows);
    }

    final nowUtc = DateTime.now().toUtc();
    for (final ev in events) {
      final alarmId = ev['alarmId'] as String?;
      if (alarmId == null || alarmId.isEmpty) continue;

      final scheduledMillis = (ev['scheduledAtMillis'] as num?)?.toInt() ??
          nowUtc.millisecondsSinceEpoch;
      final ackMillis = (ev['acknowledgedAtMillis'] as num?)?.toInt();
      final stateStr = (ev['state'] as String?) ?? 'done';
      final snoozeCount = (ev['snoozeCount'] as num?)?.toInt() ?? 0;
      final occIndex = (ev['occurrenceIndex'] as num?)?.toInt() ?? 1;

      await _db.insertOccurrence(
        AlarmOccurrencesTableCompanion.insert(
          alarmId: alarmId,
          occurrenceIndex: occIndex,
          scheduledAtUtc: DateTime.fromMillisecondsSinceEpoch(
            scheduledMillis,
            isUtc: true,
          ),
          state: stateStr,
          snoozeCount: Value(snoozeCount),
          acknowledgedAtUtc: Value(
            ackMillis != null
                ? DateTime.fromMillisecondsSinceEpoch(ackMillis, isUtc: true)
                : null,
          ),
        ),
      );

      final existing = alarmMap[alarmId];
      if (existing != null &&
          (stateStr == 'location_arrived' || stateStr == 'location_timeout')) {
        final eventTimeUtc = ackMillis != null
            ? DateTime.fromMillisecondsSinceEpoch(ackMillis, isUtc: true)
            : nowUtc;
        final place = existing.snoozeConfig.locationPlaceName.isNotEmpty
            ? existing.snoozeConfig.locationPlaceName
            : 'المكان المحدد';
        if (stateStr == 'location_arrived') {
          final delayMin = existing.snoozeConfig.locationDelayMinutes;
          await _logPersonalNotification(
            idPrefix: 'p_loc_arrived',
            alarmId: existing.id,
            title: 'تم الوصول إلى $place • ${existing.title}',
            body: delayMin > 0
                ? 'رُصد الوصول الساعة ${_formatLocalTime(eventTimeUtc)} • سيرن بعد $delayMin دقيقة'
                : 'رُصد الوصول الساعة ${_formatLocalTime(eventTimeUtc)} • جارٍ التنبيه',
            kind: 'personal_enabled',
            atUtc: eventTimeUtc,
          );
          continue;
        } else {
          // location_timeout: 1 hour passed without entering the place — ignored silently
          await _logPersonalNotification(
            idPrefix: 'p_loc_timeout',
            alarmId: existing.id,
            title: 'تم تجاهل منبّه لعدم تحقق المكان • ${existing.title}',
            body:
                'مرت ساعة بدون الوصول إلى «$place» (حتى ${_formatLocalTime(eventTimeUtc)}) • لم يرن المنبّه',
            kind: 'personal_skipped',
            atUtc: eventTimeUtc,
          );
          final nextFire = RecurrenceCalculator.computeNextFireUtc(
            existing.copyWith(clearSnooze: true),
            referenceUtc: nowUtc,
          );
          final keepRecurring = existing.repeatRule.isRecurring && nextFire != null;
          final updatedAlarm = existing.copyWith(
            state: keepRecurring ? AlarmState.upcoming : AlarmState.archived,
            isEnabled: keepRecurring,
            clearSnooze: true,
            updatedAtUtc: nowUtc,
          );
          alarmMap[alarmId] = updatedAlarm;
          await saveAlarm(updatedAlarm, syncToRemote: false);
          continue;
        }
      }
      if (existing != null) {
        final isQuickTimer = existing.id.startsWith('quick_timer_') ||
            existing.title.startsWith('Quick Timer (') ||
            existing.title.startsWith('مؤقّت سريع (');
        final eventTimeUtc = ackMillis != null
            ? DateTime.fromMillisecondsSinceEpoch(ackMillis, isUtc: true)
            : nowUtc;
        if (isQuickTimer && !existing.repeatRule.isRecurring) {
          if (existing.type == AlarmType.personal) {
            final isMissed = stateStr == 'missed';
            await _logPersonalNotification(
              idPrefix: isMissed ? 'p_missed' : 'p_done',
              alarmId: existing.id,
              title: isMissed
                  ? 'فات مؤقّت/منبّه شخصي • ${existing.title}'
                  : 'تم إنهاء مؤقّت/منبّه شخصي ✓ • ${existing.title}',
              body: isMissed
                  ? 'سُجّل فائت الساعة ${_formatLocalTime(eventTimeUtc)}'
                  : 'تم الإنهاء الساعة ${_formatLocalTime(eventTimeUtc)}',
              kind: isMissed ? 'personal_missed' : 'personal_done',
              atUtc: eventTimeUtc,
            );
          }
          alarmMap.remove(alarmId);
          await deleteAlarm(alarmId, logNotification: false);
          continue;
        }
        final nextFire = RecurrenceCalculator.computeNextFireUtc(
          existing.copyWith(clearSnooze: true),
          referenceUtc: nowUtc,
        );
        final keepRecurring = existing.repeatRule.isRecurring && nextFire != null;
        final updatedAlarm = existing.copyWith(
          state: keepRecurring
              ? AlarmState.upcoming
              : (stateStr == 'missed' ? AlarmState.missed : AlarmState.done),
          isEnabled: keepRecurring,
          occurrenceCount: existing.occurrenceCount + 1,
          currentSnoozeCount: 0,
          clearSnooze: true,
          updatedAtUtc: nowUtc,
        );
        alarmMap[alarmId] = updatedAlarm;
        await saveAlarm(updatedAlarm, syncToRemote: false);
        if (existing.type == AlarmType.personal) {
          final isMissed = stateStr == 'missed';
          await _logPersonalNotification(
            idPrefix: isMissed ? 'p_missed' : 'p_done',
            alarmId: existing.id,
            title: isMissed
                ? 'فات منبّه شخصي • ${existing.title}'
                : 'تم إنهاء منبّه شخصي ✓ • ${existing.title}',
            body: isMissed
                ? 'سُجّل فائت الساعة ${_formatLocalTime(eventTimeUtc)}'
                : 'تم الإيقاف/الإنهاء الساعة ${_formatLocalTime(eventTimeUtc)}',
            kind: isMissed ? 'personal_missed' : 'personal_done',
            atUtc: eventTimeUtc,
          );
        } else {
          await _publishStatusSafe(existing, stateStr);
        }
      }
    }
  }

  Future<void> rescheduleAllAlarms() async {
    final rows = await _db.getActiveAlarms();
    for (final r in rows) {
      final participantsRows = await _db.getParticipantsForAlarm(r.id);
      final alarm = _mapRowToAlarm(r, participantsRows);
      final isQuickTimer = alarm.id.startsWith('quick_timer_') ||
          alarm.title.startsWith('Quick Timer (') ||
          alarm.title.startsWith('مؤقّت سريع (');
      if (isQuickTimer &&
          !alarm.repeatRule.isRecurring &&
          (!alarm.isEnabled ||
              alarm.state == AlarmState.done ||
              alarm.state == AlarmState.missed)) {
        await deleteAlarm(alarm.id, logNotification: false);
        continue;
      }
      await _scheduleOrCancelNative(alarm);
    }
  }

  Future<void> flushSyncQueue() async {
    if (_remote == null) return;
    final items = await _db.getPendingSyncItems();
    final alarms = await _db.getActiveAlarms();
    final alarmMap = {for (final a in alarms) a.id: a};

    for (final item in items) {
      try {
        if (item.entityType == 'delete_alarm') {
          await _remote!.deleteAlarm(item.entityId);
        } else if (item.entityType == 'alarm') {
          final row = alarmMap[item.entityId];
          if (row != null) {
            final participantsRows = await _db.getParticipantsForAlarm(row.id);
            final alarm = _mapRowToAlarm(row, participantsRows);
            final allBuddies = await _db.getAllBuddies();
            final buddyPhoneById = {for (final b in allBuddies) b.id: b.phone};
            final recipientPhones = alarm.participants
                .map((p) => buddyPhoneById[p.uid] ?? '')
                .where((ph) => ph.isNotEmpty)
                .toList();
            await _remote!.syncAlarm(alarm, recipientPhones: recipientPhones);
          }
        }
        await _db.removeSyncItem(item.id);
      } catch (_) {
        // Keep in queue for next connectivity window
      }
    }
  }

  Future<void> _scheduleOrCancelNative(Alarm alarm) async {
    // Buddy alarms created by this user are meant to ring ONLY on the buddy's phone,
    // not on the creator's own phone. (Group alarms ring on everyone's phone.)
    final myUid = _getCurrentUid?.call();
    if (alarm.type == AlarmType.buddy &&
        myUid != null &&
        myUid.isNotEmpty &&
        alarm.ownerId == myUid) {
      await _native.cancelAlarm(alarm.id.hashCode, alarm.id);
      return;
    }

    final cfg = alarm.snoozeConfig;
    final isLocationOnly = cfg.hasValidLocation && !cfg.useTime;
    final nextFireUtc = isLocationOnly
        ? alarm.startAtUtc.toUtc()
        : RecurrenceCalculator.computeNextFireUtc(alarm);
    if (!alarm.isEnabled || (!isLocationOnly && nextFireUtc == null)) {
      await _native.cancelAlarm(alarm.id.hashCode, alarm.id);
      return;
    }

    await _native.scheduleExactAlarm(
      alarmRequestCode: alarm.id.hashCode,
      alarmId: alarm.id,
      title: alarm.title,
      notes: alarm.notes,
      triggerAtMillisUtc:
          (nextFireUtc ?? alarm.startAtUtc.toUtc()).millisecondsSinceEpoch,
      ringtoneUri: alarm.ringtoneUri,
      volume: alarm.volume,
      gradualVolume: alarm.gradualVolume,
      vibrate: alarm.vibrate,
      ringOnVibrateSilent: alarm.ringOnVibrateSilent,
      ringDurationSeconds: cfg.ringDurationSeconds,
      snoozeDurationMinutes: cfg.snoozeDurationMinutes,
      maxSnoozeCount: cfg.maxSnoozeCount,
      currentSnoozeCount: alarm.currentSnoozeCount,
      repeatRuleJson: alarm.repeatRule.toJsonString(),
      creatorTimezoneId: alarm.creatorTimezoneId,
      startAtMillis: alarm.startAtUtc.millisecondsSinceEpoch,
      occurrenceCount: alarm.occurrenceCount,
      preAlarmMinutes: cfg.preAlarmMinutes,
      wakeChallenge: cfg.wakeChallenge,
      speakTitleOnRing: cfg.speakTitleOnRing,
      checklistItemsJson: jsonEncode(cfg.checklistItems),
      useDate: cfg.useDate,
      useTime: cfg.useTime,
      useLocation: cfg.useLocation,
      locationPlaceName: cfg.locationPlaceName,
      locationLat: cfg.locationLat,
      locationLng: cfg.locationLng,
      locationRadiusMeters: cfg.locationRadiusMeters,
      locationDelayMinutes: cfg.locationDelayMinutes,
      locationTimeoutMinutes: cfg.locationTimeoutMinutes,
      locationTimeMode: cfg.locationTimeMode,
      locationStartMinutes: cfg.locationStartMinutes,
      locationEndMinutes: cfg.locationEndMinutes,
    );
  }

  /// Silently recalculates exact astronomical prayer times for any existing
  /// scheduled prayer alarms (prayer_fajr..prayer_isha) on every app open/resume
  /// so the Alarms list and AlarmManager always stay accurate year-round offline.
  Future<void> refreshPrayerAlarmsIfConfigured() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cityId = prefs.getString('prayer_city_id') ?? 'cairo';
      final legacyOffset = prefs.getInt('prayer_offset_min') ?? 0;
      final useOnline = prefs.getBool('prayer_auto_online') ?? true;
      final perPrayerOffsets = <PrayerName, int>{
        for (final p in const [
          PrayerName.fajr,
          PrayerName.dhuhr,
          PrayerName.asr,
          PrayerName.maghrib,
          PrayerName.isha,
        ])
          p: prefs.getInt('prayer_offset_${p.name}') ?? legacyOffset,
      };
      final savedSound = prefs.getString('prayer_adhan_sound') ?? 'adhan_1';
      final soundKey = const ['adhan_1', 'adhan_2', 'adhan_3', 'adhan_4']
              .contains(savedSound)
          ? savedSound
          : 'adhan_1';
      final muteWhenSilent = prefs.getBool('prayer_mute_when_silent') ?? true;

      final city = PrayerTimesCalculator.cityById(cityId);
      final nowLocal = DateTime.now();
      final todayTimes = await PrayerTimesCalculator.getBestTimesForDate(
        nowLocal,
        city: city,
        perPrayerOffsets: perPrayerOffsets,
        useOnline: useOnline,
      );
      final tomorrowTimes = await PrayerTimesCalculator.getBestTimesForDate(
        nowLocal.add(const Duration(days: 1)),
        city: city,
        perPrayerOffsets: perPrayerOffsets,
        useOnline: useOnline,
      );

      for (final p in const [
        PrayerName.fajr,
        PrayerName.dhuhr,
        PrayerName.asr,
        PrayerName.maghrib,
        PrayerName.isha,
      ]) {
        final alarmId = 'prayer_${p.name}';
        final existingRow = await _db.getAlarmById(alarmId);
        if (existingRow == null || existingRow.isDeleted || !existingRow.isEnabled) {
          continue;
        }
        var target = todayTimes[p]!;
        if (!target.isAfter(nowLocal)) {
          target = tomorrowTimes[p]!;
        }
        final targetUtc = target.toUtc();
        final perPrayerSound = prefs.getString('prayer_sound_${p.name}') ?? '';
        final effectiveSoundKey =
            const ['adhan_1', 'adhan_2', 'adhan_3', 'adhan_4']
                    .contains(perPrayerSound)
                ? perPrayerSound
                : soundKey;
        // Only rewrite if the astronomical time shifted or sound/mute setting changed
        final diffSec = (existingRow.startAtUtc.toUtc().difference(targetUtc)).inSeconds.abs();
        if (diffSec < 30 &&
            existingRow.ringtoneUri == effectiveSoundKey &&
            existingRow.ringOnVibrateSilent == !muteWhenSilent &&
            existingRow.notes == city.nameAr) {
          continue;
        }
        final updated = _mapRowToAlarm(existingRow, const []).copyWith(
          notes: city.nameAr,
          startAtUtc: targetUtc,
          ringtoneUri: effectiveSoundKey,
          ringOnVibrateSilent: !muteWhenSilent,
          state: AlarmState.upcoming,
          updatedAtUtc: DateTime.now().toUtc(),
        );
        await saveAlarm(updated, syncToRemote: false);
      }
    } catch (_) {}
  }

  Alarm _mapRowToAlarm(
    AlarmsTableData r,
    List<AlarmParticipantsTableData> pRows,
  ) {
    return Alarm(
      id: r.id,
      ownerId: r.ownerId,
      title: r.title,
      notes: r.notes,
      startAtUtc: r.startAtUtc.toUtc(),
      creatorTimezoneId: r.creatorTimezoneId,
      repeatRule: RepeatRule.fromJsonString(r.repeatRuleJson),
      snoozeConfig: SnoozeConfig.fromJsonString(r.snoozeConfigJson),
      ringtoneUri: r.ringtoneUri,
      volume: r.volume,
      gradualVolume: r.gradualVolume,
      vibrate: r.vibrate,
      ringOnVibrateSilent: r.ringOnVibrateSilent,
      type: AlarmType.values.firstWhere(
        (e) => e.name == r.alarmType,
        orElse: () => AlarmType.personal,
      ),
      state: AlarmState.values.firstWhere(
        (e) => e.name == r.state,
        orElse: () => AlarmState.upcoming,
      ),
      isEnabled: r.isEnabled,
      occurrenceCount: r.occurrenceCount,
      currentSnoozeCount: r.currentSnoozeCount,
      snoozedUntilUtc: r.snoozedUntilUtc?.toUtc(),
      updatedAtUtc: r.updatedAtUtc.toUtc(),
      participants: pRows
          .map((p) => AlarmParticipant(
                uid: p.uid,
                displayName: p.displayName,
                photoUrl: p.photoUrl,
                timezoneId: p.timezoneId,
                status: ParticipantStatus.values.firstWhere(
                  (e) => e.name == p.status,
                  orElse: () => ParticipantStatus.pending,
                ),
                updatedAtUtc: p.updatedAtUtc?.toUtc(),
              ))
          .toList(),
    );
  }

  String _formatLocalTime(DateTime utc) {
    final localDt = utc.toLocal();
    final hh = localDt.hour % 12 == 0 ? 12 : localDt.hour % 12;
    final mm = localDt.minute.toString().padLeft(2, '0');
    final ampm = localDt.hour >= 12 ? 'م' : 'ص';
    return '$hh:$mm $ampm';
  }

  String _formatLocalDateTime(DateTime utc) {
    final localDt = utc.toLocal();
    return '${localDt.day}/${localDt.month} • ${_formatLocalTime(utc)}';
  }

  Future<void> _logPersonalNotification({
    required String idPrefix,
    required String alarmId,
    required String title,
    required String body,
    required String kind,
    DateTime? atUtc,
  }) async {
    final ts = (atUtc ?? DateTime.now()).toUtc();
    await _db.upsertNotification(
      NotificationsTableCompanion(
        id: Value('${idPrefix}_${alarmId}_${ts.millisecondsSinceEpoch}'),
        title: Value(title),
        body: Value(body),
        kind: Value(kind),
        alarmId: Value(alarmId),
        createdAtUtc: Value(ts),
        isRead: const Value(false),
      ),
    );
  }
}
