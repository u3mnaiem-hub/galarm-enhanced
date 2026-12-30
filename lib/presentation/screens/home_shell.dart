import 'dart:async';
import 'package:drift/drift.dart' hide Column;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../l10n/tr.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/local/app_database.dart';
import '../../data/remote/fcm_alarm_service.dart';
import '../../data/remote/firebase_health_service.dart';
import '../../data/remote/firestore_service.dart';
import '../../domain/entities/alarm.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import 'alarms_tab.dart';
import 'buddies_screen.dart';
import 'groups_screen.dart';
import 'notifications_tab.dart';
import 'saved_places_screen.dart';
import 'settings_tab.dart';
import 'alarm_editor_screen.dart';
import '../widgets/voice_assistant_sheet.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  int _index = 0;
  StreamSubscription<List<Alarm>>? _sharedByUidSub;
  StreamSubscription<List<Alarm>>? _sharedByPhoneSub;
  StreamSubscription<List<Map<String, dynamic>>>? _statusEventsSub;
  StreamSubscription<List<Map<String, dynamic>>>? _ownedStatusEventsSub;
  final Set<String> _alertedStatusEventIds = <String>{};

  // Red mic button configurable blinking animation on app start
  late final AnimationController _micBlinkCtrl;
  int _remainingBlinks = 0;
  bool _isMicBlinking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _micBlinkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _micBlinkCtrl.addStatusListener((status) {
      if (!_isMicBlinking) return;
      if (status == AnimationStatus.completed) {
        _micBlinkCtrl.reverse();
      } else if (status == AnimationStatus.dismissed) {
        _remainingBlinks--;
        if (_remainingBlinks > 0) {
          _micBlinkCtrl.forward();
        } else if (mounted) {
          setState(() => _isMicBlinking = false);
        }
      }
    });

    final initialBlinks = ref.read(micButtonBlinkCountProvider);
    if (initialBlinks > 0) {
      _remainingBlinks = initialBlinks;
      _isMicBlinking = true;
      _micBlinkCtrl.forward();
    }

    Future.microtask(_syncAlarmsWithNative);
    Future.microtask(_initFirebaseSyncAndFcm);
    Future.microtask(_checkWidgetOpenVoice);
    Future.microtask(_checkSharedLocationIntent);
    Future.microtask(_checkFirebaseHealth);
  }

  Future<void> _checkSharedLocationIntent() async {
    try {
      final shared = await ref
          .read(nativeAlarmChannelProvider)
          .consumeSharedLocationText();
      if (shared != null && shared.isNotEmpty && mounted) {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => SavedPlacesScreen(initialSharedText: shared),
          ),
        );
      }
    } catch (_) {}
  }

  Future<void> _checkFirebaseHealth() async {
    try {
      final status = await FirebaseHealthService.check();
      if (!status.isHealthy && mounted) {
        final msg = context.tr(
          status.messageEn ?? 'Firebase error',
          status.messageAr ?? 'خطأ في Firebase',
        );
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFDC2626),
            duration: const Duration(seconds: 7),
            content: Text(msg),
          ),
        );
      }
    } catch (_) {}
  }

  Future<void> _checkWidgetOpenVoice() async {
    try {
      final openVoice =
          await ref.read(nativeAlarmChannelProvider).consumeOpenVoiceFlag();
      if (openVoice && mounted) {
        setState(() => _index = 0);
        final savedAlarm = await showModalBottomSheet<Alarm?>(
          context: context,
          isScrollControlled: true,
          builder: (_) => const VoiceAssistantSheet(),
        );
        if (savedAlarm != null) {
          // VoiceAssistantSheet already waits for the full TTS confirmation to finish
          // before popping; keep a short grace pause for the sheet close animation.
          await Future.delayed(const Duration(milliseconds: 350));
          await ref.read(nativeAlarmChannelProvider).finishAndRemoveTask();
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _micBlinkCtrl.dispose();
    _sharedByUidSub?.cancel();
    _sharedByPhoneSub?.cancel();
    _statusEventsSub?.cancel();
    _ownedStatusEventsSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _initFirebaseSyncAndFcm() async {
    final fs = ref.read(firestoreServiceProvider);
    final repo = ref.read(alarmRepositoryProvider);
    final db = ref.read(appDatabaseProvider);
    final uid = ref.read(currentUserIdProvider);
    final phone = ref.read(currentUserPhoneProvider);
    if (fs == null || uid == 'local_user') return;

    // 1) Attach real-time Firestore listeners IMMEDIATELY (never block on FCM token)
    _sharedByUidSub?.cancel();
    _sharedByUidSub = fs.watchSharedAlarmsForUser(uid).listen(
      (alarms) async {
        for (final a in alarms) {
          if (a.ownerId != uid) {
            await repo.saveIncomingSharedAlarm(a);
          }
        }
      },
      onError: (_) {},
    );

    if (phone.isNotEmpty) {
      _sharedByPhoneSub?.cancel();
      _sharedByPhoneSub = fs.watchSharedAlarmsForPhone(phone).listen(
        (alarms) async {
          for (final a in alarms) {
            if (a.ownerId != uid) {
              await repo.saveIncomingSharedAlarm(a);
            }
          }
        },
        onError: (_) {},
      );
    }

    Future<void> handleStatusEvents(List<Map<String, dynamic>> events) async {
      for (final ev in events) {
        final id = (ev['id'] as String?) ?? '';
        final actorUid = (ev['actorUid'] as String?) ?? '';
        if (id.isEmpty || actorUid == uid) continue;

        final actorName = (ev['actorName'] as String?) ?? 'صديق';
        final alarmTitle = (ev['alarmTitle'] as String?) ?? 'منبّه مشترك';
        final alarmId = (ev['alarmId'] as String?) ?? '';
        final status = (ev['status'] as String?) ?? 'done';
        final atMillis = (ev['atMillis'] as num?)?.toInt() ??
            DateTime.now().toUtc().millisecondsSinceEpoch;

        final String title;
        final String body;
        final String kind;
        if (status == 'snoozed') {
          title = 'أجّل $actorName المنبّه (غفوة) • $alarmTitle';
          body = 'ضغط $actorName على غفوة (Snooze) للمنبّه';
          kind = 'buddy_sent';
        } else if (status == 'missed') {
          title = 'فات $actorName المنبّه • $alarmTitle';
          body = 'لم يرد $actorName على المنبّه في موعده';
          kind = 'buddy_missed';
        } else {
          title = 'أنهى $actorName المنبّه ✓ • $alarmTitle';
          body = 'تم إيقاف/إنهاء المنبّه بنجاح على هاتف $actorName';
          kind = 'buddy_done';
        }

        await db.upsertNotification(
          NotificationsTableCompanion(
            id: Value(id),
            title: Value(title),
            body: Value(body),
            kind: Value(kind),
            alarmId: Value(alarmId),
            createdAtUtc: Value(
              DateTime.fromMillisecondsSinceEpoch(atMillis, isUtc: true),
            ),
            isRead: const Value(false),
          ),
        );

        // Fire a prominent heads-up Android notification + in-app banner for recent buddy reactions
        final ageMs = DateTime.now().toUtc().millisecondsSinceEpoch - atMillis;
        if (!_alertedStatusEventIds.contains(id) && ageMs.abs() < 10 * 60 * 1000) {
          _alertedStatusEventIds.add(id);
          await ref.read(nativeAlarmChannelProvider).showStatusNotification(
                title: title,
                body: body,
                id: id.hashCode,
              );
          if (mounted) {
            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
              SnackBar(
                content: Text('$title\n$body'),
                backgroundColor: status == 'missed'
                    ? const Color(0xFFDC2626)
                    : (status == 'snoozed'
                        ? const Color(0xFFD97706)
                        : const Color(0xFF059669)),
                duration: const Duration(seconds: 5),
              ),
            );
          }
        }
      }
    }

    // Listen for buddy/group status updates (Done / Snoozed / Missed) to show in Notifications tab
    _statusEventsSub?.cancel();
    _statusEventsSub = fs.watchSharedAlarmStatusEvents(uid).listen(
      handleStatusEvents,
      onError: (_) {},
    );
    _ownedStatusEventsSub?.cancel();
    _ownedStatusEventsSub = fs.watchOwnedAlarmStatusEvents(uid).listen(
      handleStatusEvents,
      onError: (_) {},
    );

    // 2) Flush any queued shared alarms that failed while offline
    unawaited(repo.flushSyncQueue());

    // 3) Start the native Android background sync poller immediately
    unawaited(_refreshNativeSharedSync());

    // 4) Register FCM token in the background (non-blocking)
    unawaited(
      FcmAlarmService.initializeAndRegisterToken(
        uid: uid,
        phoneNumber: phone,
        firestore: fs,
        repo: repo,
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncAlarmsWithNative();
      _refreshNativeSharedSync();
      _checkWidgetOpenVoice();
      _checkSharedLocationIntent();
    }
  }

  Future<void> _refreshNativeSharedSync() async {
    final uid = ref.read(currentUserIdProvider);
    final phone = ref.read(currentUserPhoneProvider);
    final name = ref.read(currentUserNameProvider);
    if (uid == 'local_user' || Firebase.apps.isEmpty) return;
    try {
      final projectId = Firebase.app().options.projectId;
      final normalizedPhone =
          phone.isNotEmpty ? FirestoreService.normalizePhoneNumber(phone) : '';
      String idToken = '';
      try {
        idToken = await FirebaseAuth.instance.currentUser?.getIdToken() ?? '';
      } catch (_) {}
      await ref.read(nativeAlarmChannelProvider).startSharedAlarmSync(
            projectId: projectId,
            uid: uid,
            phone: normalizedPhone,
            name: name,
            idToken: idToken,
          );
    } catch (_) {}
  }

  Future<void> _syncAlarmsWithNative() async {
    final repo = ref.read(alarmRepositoryProvider);
    await repo.syncNativeEvents();
    await repo.refreshPrayerAlarmsIfConfigured();
    await repo.rescheduleAllAlarms();
    unawaited(repo.flushSyncQueue());
  }

  static const _pages = [
    AlarmsTab(),
    BuddiesScreen(),
    GroupsScreen(),
    NotificationsTab(),
    SettingsTab(),
  ];

  Widget _buildRedMicButton(BuildContext context) {
    // Always red regardless of selected color theme, 84x84 circular,
    // user-configurable opacity & blink count from Settings.
    const alwaysRed = Color(0xFFDC2626);
    final baseOpacity = ref.watch(micButtonOpacityProvider).clamp(0.25, 1.0);
    return AnimatedBuilder(
      animation: _micBlinkCtrl,
      builder: (context, child) {
        final double minBlink = (baseOpacity * 0.35).clamp(0.15, 0.50);
        final double maxBlink = (baseOpacity + 0.18).clamp(0.45, 1.0);
        final double bgOpacity = _isMicBlinking
            ? (minBlink + (_micBlinkCtrl.value * (maxBlink - minBlink)))
            : baseOpacity;
        final double iconOpacity = _isMicBlinking
            ? (0.55 + (_micBlinkCtrl.value * 0.45))
            : (baseOpacity + 0.24).clamp(0.55, 1.0);
        final isGlass = AppTheme.isGlassOf(context);
        return Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: isGlass
                ? RadialGradient(
                    center: const Alignment(-0.35, -0.45),
                    colors: [
                      const Color(0xFFFFB4B4).withOpacity(bgOpacity),
                      alwaysRed.withOpacity(bgOpacity),
                      const Color(0xFF991B1B).withOpacity(bgOpacity),
                    ],
                  )
                : null,
            color: isGlass ? null : alwaysRed.withOpacity(bgOpacity),
            border: Border.all(
              color: Colors.white.withOpacity(
                isGlass ? 0.85 : (_isMicBlinking ? 0.55 : 0.35),
              ),
              width: isGlass ? 2.0 : 2.0,
            ),
            boxShadow: [
              BoxShadow(
                color: alwaysRed.withOpacity(isGlass ? 0.52 : 0.45),
                blurRadius: isGlass ? 18 : 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () {
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const VoiceAssistantSheet(),
                );
              },
              child: Tooltip(
                message: context.tr('Voice Assistant', 'المساعد الصوتي'),
                child: SizedBox(
                  width: 84,
                  height: 84,
                  child: Icon(
                    Icons.mic_rounded,
                    size: 42,
                    color: Colors.white.withOpacity(iconOpacity),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Re-attach Firestore shared-alarm listeners if the user signs in from Settings
    // after HomeShell is already mounted.
    ref.listen<String>(currentUserIdProvider, (prev, next) {
      if (next != prev && next != 'local_user') {
        _initFirebaseSyncAndFcm();
      }
    });
    ref.listen<String>(currentUserPhoneProvider, (prev, next) {
      if (next != prev && next.isNotEmpty) {
        _initFirebaseSyncAndFcm();
      }
    });

    final notifs = ref.watch(notificationsStreamProvider).valueOrNull ?? const [];
    final unreadCount = notifs.where((n) => !n.isRead).length;
    final navGrad = AppTheme.navBarGradientOf(context);
    final accentGrad = AppTheme.accentGradientOf(context);
    final isGlass = AppTheme.isGlassOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Widget navBar = NavigationBar(
      selectedIndex: _index,
      onDestinationSelected: (i) => setState(() => _index = i),
      backgroundColor: navGrad != null ? Colors.transparent : null,
      surfaceTintColor: navGrad != null ? Colors.transparent : null,
      elevation: navGrad != null ? 0 : null,
      destinations: [
        NavigationDestination(
          icon: const Icon(Icons.alarm_outlined),
          selectedIcon: const Icon(Icons.alarm),
          label: context.tr('Alarms', 'المنبهات'),
        ),
        NavigationDestination(
          icon: const Icon(Icons.people_outline),
          selectedIcon: const Icon(Icons.people_alt_rounded),
          label: context.tr('Buddies', 'الأصدقاء'),
        ),
        NavigationDestination(
          icon: const Icon(Icons.groups_outlined),
          selectedIcon: const Icon(Icons.groups),
          label: context.tr('Groups', 'المجموعات'),
        ),
        NavigationDestination(
          icon: Badge.count(
            count: unreadCount,
            isLabelVisible: unreadCount > 0,
            child: const Icon(Icons.notifications_outlined),
          ),
          selectedIcon: Badge.count(
            count: unreadCount,
            isLabelVisible: unreadCount > 0,
            child: const Icon(Icons.notifications),
          ),
          label: context.tr('Notifications', 'الإشعارات'),
        ),
        NavigationDestination(
          icon: const Icon(Icons.settings_outlined),
          selectedIcon: const Icon(Icons.settings),
          label: context.tr('Settings', 'الإعدادات'),
        ),
      ],
    );

    final Widget newAlarmButton = accentGrad != null
        ? Container(
            decoration: BoxDecoration(
              gradient: accentGrad,
              borderRadius: BorderRadius.circular(16),
              border: isGlass
                  ? Border.all(
                      color: Colors.white.withOpacity(0.80),
                      width: 1.5,
                    )
                  : null,
              boxShadow: [
                BoxShadow(
                  color: Theme.of(context).colorScheme.primary.withOpacity(0.36),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AlarmEditorScreen()),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.add_alarm, color: Colors.white),
                      const SizedBox(width: 8),
                      Text(
                        context.tr('New Alarm', 'منبه جديد'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          )
        : FloatingActionButton.extended(
            heroTag: 'new_alarm_fab',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AlarmEditorScreen()),
              );
            },
            icon: const Icon(Icons.add_alarm),
            label: Text(context.tr('New Alarm', 'منبه جديد')),
          );

    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      floatingActionButton: _index == 0
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _buildRedMicButton(context),
                const SizedBox(height: 14),
                newAlarmButton,
              ],
            )
          : null,
      bottomNavigationBar: navGrad != null
          ? Container(
              decoration: BoxDecoration(
                gradient: navGrad,
                border: Border(
                  top: BorderSide(
                    color: isGlass
                        ? (isDark
                            ? const Color(0xFFBAE6FD).withOpacity(0.45)
                            : Colors.white.withOpacity(0.95))
                        : Theme.of(context)
                            .colorScheme
                            .outlineVariant
                            .withOpacity(0.35),
                    width: isGlass ? 1.4 : 0.8,
                  ),
                ),
              ),
              child: navBar,
            )
          : navBar,
    );
  }
}
