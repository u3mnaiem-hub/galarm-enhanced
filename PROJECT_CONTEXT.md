# U3m Alarm (`galarm_enhanced`) — PROJECT_CONTEXT

> **AI Working Rules:** Always read this file first before scanning the repo. Open only files needed for the task. Update Changelog and affected sections after every change. **STRICT NO-LOCAL-BUILD RULE:** Never run `flutter`, `gradlew`, or compilers locally (PC overheating hazard); all APK builds run via GitHub Actions.

## 1. Overview
**U3m Alarm** (package `galarm_enhanced`, `com.galarmenhanced.app`, v1.7.3+45) is a bilingual (Arabic/English) Android social alarm clock, prayer/Adhan scheduler, and Egyptian-Arabic voice-controlled reminder app. Built for personal alarms, Egypt prayer alerts, shared buddy/group alarms, and Masrofy home-widget integration.

## 2. Tech Stack
- **Frontend:** Flutter `3.24.0` (Dart `>=3.3.0 <4.0.0`), Riverpod (`flutter_riverpod`), `intl` / `flutter_localizations`, `audioplayers`.
- **Local DB & Prefs:** Drift (`drift`, `sqlite3_flutter_libs`) SQLite (`app_database.dart`) + `shared_preferences`.
- **Backend / Cloud:** Firebase (`firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_storage`, `firebase_messaging`) + `functions/`.
- **Native Android (Kotlin):** `AlarmManager` exact/alarmClock scheduling, `AlarmRingingService`, `AlarmActivity`, `TextToSpeech` + `SpeechRecognizer`, optional Vosk offline Arabic model, `AppWidgetProvider`, `stickynote/` (`StickyNoteOverlayService`, `StickyNoteAccessibilityService`, `StickyNoteCaptureActivity`, `StickyNoteFullActivity`).
- **CI/CD:** GitHub Actions (`.github/workflows/flutter-ci.yml`) building `android-arm,android-arm64` APK + publishing GitHub Releases + Telegram delivery.

## 3. Project Structure
- `GEMINI.md` & `PROJECT_CONTEXT.md`: Project rules and single project memory (`<= 150` lines).
- `pubspec.yaml`: Dependencies and app version (`1.7.3+45`).
- `.github/workflows/flutter-ci.yml`: Cloud CI (Drift gen, unit tests, ARM release APK, GitHub Release `U3m-Alarm.apk`, Telegram).
- `lib/main.dart`: Bootstrap, `SharedPreferences` hydration, `ProviderScope` overrides, `GAlarmEnhancedApp`.
- `lib/l10n/`: `tr.dart`, `app_ar.arb`, `app_en.arb` — Arabic/English translation helpers and repeat labels.
- `lib/domain/entities/`: `alarm.dart` (`Alarm`, `RepeatRule`, `SnoozeConfig`, `AlarmParticipant`), `buddy_group.dart`.
- `lib/domain/services/`:
  - `voice_alarm_parser.dart`: Rule-based Egyptian Arabic / English voice intent & title parser.
  - `voice_engine_selector.dart`: Selects online Android / on-device Android / Vosk / text fallback.
  - `recurrence_calculator.dart`: Next-fire calculation for one-time, recurring, weekday, and custom alarms.
  - `prayer_times_calculator.dart` & `hijri_helper.dart`: Egypt governorates prayer times + Hijri calendar conversion.
- `lib/data/local/app_database.dart`: Drift tables (`AlarmsTable`, `BuddiesTable`, `GroupsTable`, `NotificationsTable`, etc.).
- `lib/data/repositories/alarm_repository.dart`: CRUD, native sync, prayer refresh, vacation mode, JSON backup/restore, Firestore sync.
- `lib/data/platform/`: `native_alarm_channel.dart`, `native_voice_channel.dart`, `native_sticky_note_channel.dart` — MethodChannel/EventChannel bridges.
- `lib/data/remote/`: `firestore_service.dart`, `fcm_alarm_service.dart` — shared alarms, chat, status events, push alerts.
- `lib/presentation/providers/app_providers.dart`: Riverpod providers (`alarmsStreamProvider`, theme, style, locale, voice, vacation).
- `lib/presentation/theme/app_theme.dart`: `AppColorTheme` (24 themes: 18 light/pastel + 6 rich), `AppThemeStyle` (`solid`, `gradientLinear`, `gradientDiagonal`), `U3mGradientTheme`.
- `lib/presentation/screens/`:
  - `home_shell.dart`: 5-tab shell, gradient `NavigationBar`, red mic FAB, `New Alarm` button, widget voice deep-link.
  - `alarms_tab.dart`: Alarm list (newest first), auto-scrolling filter pills, search, quick timers, done/skip/+15m/pause actions.
  - `alarm_editor_screen.dart`: Create/edit alarm, doubled date/clock pickers, bilingual weekday chips, `CUSTOM / تخصيص` repeat, wake challenges, checklists.
  - `custom_repeat_screen.dart`: Preset & custom-interval repeat selector + weekday exclusion chips.
  - `buddies_screen.dart`, `groups_screen.dart`, `contacts_groups_tab.dart`: Buddy/group management and contact picker.
  - `notifications_tab.dart`, `alarm_chat_screen.dart`, `alarm_history_screen.dart`, `calendar_alarms_screen.dart`, `help_screen.dart`, `sticky_notes_screen.dart`.
  - `settings_tab.dart`: 7 collapsed-by-default accordion sections + standalone About App card (`u3mnaiem@gmail.com`).
  - `onboarding_screen.dart` & `phone_auth_screen.dart`: First-run onboarding and Firebase phone auth.
- `lib/presentation/widgets/voice_assistant_sheet.dart`: Live STT, transcript UI, `speakAndWait` confirmation, text fallback.
- `android/.../kotlin/com/galarmenhanced/app/`:
  - `MainActivity.kt`: MethodChannel handlers (`scheduleExactAlarm`, Adhan preview, backups, voice memo, widget opacity).
  - `alarm/`: `AlarmRingingService.kt`, `AlarmActivity.kt`, `AlarmReceiver.kt`, `AlarmRepeatHelper.kt`, `BootCompletedReceiver.kt`, `PreAlarmReceiver.kt`, `PrayerTimesHelper.kt`, `SharedAlarmSyncReceiver.kt`, `U3mAlarmWidgetProvider.kt`, `U3mAlarmGlassWidgetProvider.kt`.
  - `voice/`: `VoiceAssistantChannel.kt` (`SpeechRecognizer` + `TextToSpeech` `speakAndWait`), `VoskOfflineEngine.kt`.
- `test/`: `voice_alarm_parser_test.dart`, `voice_engine_selector_test.dart`, `recurrence_calculator_test.dart`, `alarm_form_widget_test.dart`.

## 4. Screens & Features Status
- **Alarms List & Editor** (`alarms_tab.dart`, `alarm_editor_screen.dart`, `custom_repeat_screen.dart`): Working (newest-first ordering, bilingual weekday chips, `CUSTOM / تخصيص`).
- **Voice Assistant & Confirmation TTS** (`voice_assistant_sheet.dart`, `voice_alarm_parser.dart`, `VoiceAssistantChannel.kt`): Working (supports trigger words `فكرني`/`عندي`/`سجلي`/`قيد عندك`/`اعملي`, waits for full TTS via `speakAndWait`).
- **Themes & Gradients** (`app_theme.dart`, `settings_tab.dart`): Working (24 themes, Solid / Linear / Diagonal ↘, live preview).
- **Settings** (`settings_tab.dart`): Working (7 collapsible accordion sections + standalone About card with developer email).
- **Prayer Times & Adhan** (`prayer_times_calculator.dart`, `PrayerTimesHelper.kt`, `settings_tab.dart`): Working (Egypt regions, online sync + astronomical fallback, 4 Adhan sounds).
- **Buddies, Groups, Chat & Sync** (`buddies_screen.dart`, `groups_screen.dart`, `firestore_service.dart`, `SharedAlarmSyncReceiver.kt`): Working (requires Firebase sign-in).
- **Home Widgets** (`U3mAlarmWidgetProvider.kt`, `U3mAlarmGlassWidgetProvider.kt`): Working (classic widget + second 3D crystal-glass widget `U3m Alarm Glass` with clock, date, next-alarm gold pill, red voice orb, and green Masrofy orb `masrofy://assistant`).
- **Backup & Restore** (`alarm_repository.dart`, `MainActivity.kt`): Working (local save, share, import; warns on missing custom ringtones).

## 5. Important Design Decisions & Special Setup
- **Hardware Rule:** PC overheats on local builds — edit code & run lightweight Python syntax checks locally, then `git push origin main` to trigger `.github/workflows/flutter-ci.yml`.
- **Secrets (GitHub Actions):** `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`, `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID`. Note `google-services.json` is in repo root (copied to `android/app/` during CI); ignore untracked `android/app/google-services (3).json`.
- **Permissions (Android):** Exact alarm (`SCHEDULE_EXACT_ALARM`), `USE_FULL_SCREEN_INTENT`, `SYSTEM_ALERT_WINDOW`, `RECORD_AUDIO`, `POST_NOTIFICATIONS`, `READ_CONTACTS`, battery optimization exemption.
- **Alarms Ordering Decision:** `watchActiveAlarms()` orders by `rowid DESC` so newly created alarms appear at the top without jumping on edit/toggle.
- **CI Test Command (Cloud):** `flutter test test/voice_alarm_parser_test.dart test/voice_engine_selector_test.dart test/recurrence_calculator_test.dart`.

## 6. Changelog
- **2027-01-01 (local):** Fixed ~50-word voice dictation cutoff (stopped cancelling recognizer on `onEndOfSpeech`, increased restart backoff to `480ms`/`850ms`, retried `ERROR_RECOGNIZER_BUSY`/`ERROR_CLIENT`/silence, committed partials on error, and added TTS voice alert when dictation cannot continue) plus made `_showNoteActions` scrollable with `viewPadding.bottom + 24` so **Move to Trash** is never hidden under Android nav bar (`rich_note_editor_screen.dart`, `rich_notes_screen.dart`).
- **2027-01-01 (local):** Upgraded **U3m Notes** voice dictation to continuous auto-restarting mode across pauses/phrases (stops only on Stop button or fatal error), saved quick voice notes directly into `body` instead of `title`, added **Edit** button next to **Save** in `_QuickVoiceNoteSheet` to immediately open the editor, and added clear `العنوان (اختياري)` / `محتوى / موضوع الملاحظة` labels (`rich_note_editor_screen.dart`, `rich_notes_screen.dart`).
- **2027-01-01 (local):** Fixed `RichNotesScreen` vertical single-char header squeeze by splitting the crowded 6-icon row into a 2-row frosted glass header (Title+Settings / Select+Sync+Grid+Sort), shrunk & wrapped `U3m Notes`/`Sticky Notes` button labels in `FittedBox` so full text never truncates, and routed the home `Sticky Notes` button to `StickyNotesScreen` (all old notes + settings + new note) (`alarms_tab.dart`, `rich_notes_screen.dart`).
- **2027-01-01 (local):** Added **U3m Notes Settings** screen (`rich_notes_settings_screen.dart` — theme accent color, default layout/sort/folder, card font size, glass blur toggle, Sticky Notes shortcut), added gear icon in `rich_notes_screen.dart` + Settings card in `settings_tab.dart`, and replaced small AppBar icons with an enlarged dedicated blue/gold row displaying **`U3m Notes`** & **`Sticky Notes`** names inside each button (`alarms_tab.dart`).
- **2027-01-01 (local):** Added multi-select + **Select All** mode with floating Bulk Action Bar (Pin, Move to Folder, Archive, Share, Trash / Restore / Delete Forever) in `rich_notes_screen.dart` and raised bottom dock/FAB/banners above Android nav bar using `viewPadding.bottom` across `rich_note_editor_screen.dart` and `rich_notes_screen.dart`.
- **2027-01-01 (local):** Included all **U3m Notes** (`u3mNotes`) and custom folders (`u3mNoteFolders`) in main `U3m Alarm` backup/restore (`version: 3`, merge-by-newer `updatedAtUtc` in `alarm_repository.dart`) and improved `RichNote.fromImportedText` to strip UTF-8 BOM, ignore generic/numeric filenames in favor of the first content line, and avoid duplicating the title in the body.
- **2027-01-01 (local):** Audited U3m Notes & fixed 6 bugs: added `<queries>` for Samsung/Xiaomi Notes (`AndroidManifest.xml`), wrote SAF folder import batch to `cacheDir/imported_notes_batch.json` to prevent Binder `TransactionTooLargeException` (`MainActivity.kt`), distinguished Cancel vs Empty folder, added import deduplication (`rich_notes_repository.dart`), skipped binary ZIP/`.sdocx` files (`PK\x03\x04`), and switched `FilePicker` to `FileType.any` with Dart extension filter (`rich_notes_screen.dart`).
- **2027-01-01 (local):** Fixed `MissingPluginException` on **Import Folder**, **Share/Export**, and **Open Samsung/Xiaomi Notes** by fixing the MethodChannel name from `'galarm_enhanced/native'` to `'com.galarmenhanced/alarm'` in `rich_notes_screen.dart` and `rich_notes_repository.dart`.
- **2027-01-01 (local):** Fixed Android 11–16 Scoped Storage **Import Folder** failure by replacing `FilePicker.getDirectoryPath()` + `Directory.list()` with native SAF `ACTION_OPEN_DOCUMENT_TREE` + recursive `DocumentsContract` reader on a background thread (`MainActivity.kt` `pickNotesFolder` + `rich_notes_screen.dart`).
- **2027-01-01 (local):** Added 1-tap **Import Folder** (`_importFolder` via `FilePicker.getDirectoryPath`) to Samsung Notes and Xiaomi Notes bridge cards in `rich_notes_screen.dart` to recursively import all `.txt`/`.md`/`.html`/`.json`/`.sdocx` files at once.
- **2027-01-01 (local):** Enabled multi-file batch import (`allowMultiple: true`) in `RichNotesScreen._importFile` so all exported Samsung/Xiaomi Notes files can be imported in a single tap.
- **2027-01-01 (local):** Added live voice dictation + TTS Read Aloud inside **U3m Notes** (`rich_note_editor_screen.dart` dock mic & toolbar speaker, `rich_notes_screen.dart` expandable FAB `_QuickVoiceNoteSheet`) and added native Arabic `SpeechRecognizer` dictation (`🗣️ إملاء صوتي`) side-by-side with audio recording inside widget-launched `StickyNoteCaptureActivity.kt`.
- **2027-01-01 (local):** Added **U3m Notes** Samsung Notes-style liquid glass suite (`rich_note.dart`, `rich_notes_repository.dart`, `rich_notes_screen.dart`, `rich_note_editor_screen.dart`) with folders, tags, checklists, handwriting sketch pad, gallery/camera images, pin/lock/archive/trash, Samsung & Xiaomi Notes Share/File/Clipboard import-export bridge (`MainActivity.kt` `shareFile`/`shareTextToApp`/`openExternalApp`), optional Firebase sync, 1-tap `AlarmsTab` AppBar button, and two-way Alarm↔Note linking (`alarm.dart`, `alarm_editor_screen.dart`).
- **2027-01-01 (local):** High-contrast Date/Time/Location trigger chips (blue/purple/emerald vs grey; Date+Time default), auto-disable ONLY the circular Time picker when `!_useTime` (or when Location is turned on), and added zero-schema `SnoozeConfig` location time window (`any`/`between`/`after >`/`before <`) enforced natively in `LocationAlarmHelper.kt`/`LocationAlarmReceiver.kt`.
- **2026-12-30 (local):** Added Date/Time/Location trigger conditions (any 1/2/3 active, zero-schema `SnoozeConfig` fields, customizable arrival delay defaulting to 25m, 1h silent timeout on Time+Location) via native `LocationAlarmHelper.kt`/`LocationAlarmReceiver.kt`, `SavedPlacesScreen` + Google Maps `Share → U3m Alarm` (`saved_place.dart`, `MainActivity.kt`, `AndroidManifest.xml`), voice place matching (`voice_assistant_sheet.dart`), and `FirebaseHealthService` warnings (`firebase_health_service.dart`, `home_shell.dart`, `settings_tab.dart`).
- **2026-12-29 (local):** Logged all personal alarm state transitions (created, edited, enabled, paused, done, missed, snoozed, delayed, skipped with exact time & next occurrence, deleted, vacation mode) into `NotificationsTable` (`app_database.dart`, `alarm_repository.dart`) and added per-item delete (tap + swipe) + highlighted `Skipped / تم التخطي` badge/styling in `notifications_tab.dart`.
- **2026-12-18 (local):** Removed obsolete `StickyNoteAccessibilityService.kt`/`StickyNoteEdgeHandleView.kt` (fixing Run #95 Kotlin build error) and added Sticky Note color mode setting (`yellow` only vs `random` from red/light blue/green/pink) across `StickyNoteStore`, `StickyNoteMiniView`, `StickyNoteFullActivity`, `StickyNotesScreen`, and `help_screen.dart`.
- **2026-12-18 (local):** Replaced widget center pill with yellow `Sticky Note` button (`widget_u3m_alarm.xml`, `widget_u3m_alarm_glass.xml`), removed triple-tap Accessibility & edge handle, raised `StickyNoteCaptureActivity` to top (`SOFT_INPUT_ADJUST_RESIZE`), and replaced top Settings icon with a dedicated Sticky Notes card in `settings_tab.dart` (`help_screen.dart`).
- **2026-12-17 (local):** Added `StickyNoteEdgeHandleView` (side-edge triple-tap trigger that avoids launcher Double-Tap-to-Lock) + Notification Quick Capture action & `StickyNoteTileService` Quick Settings tile, each independently toggleable in `StickyNotesScreen` (`StickyNoteStore`, `StickyNoteOverlayService`, `StickyNoteChannel`).
- **2026-12-17 (local):** Integrated **Sticky Note** feature into U3m Alarm (`stickynote/` native overlay service, triple-tap `StickyNoteAccessibilityService`, `StickyNoteCaptureActivity`, `StickyNoteFullActivity` with top-left `X` dismiss, `StickyNotesScreen` control center, Settings bar icon, and Help guide section) without altering core alarm flows.
- **2026-12-17 (local):** Increased Day glass border +30% (`4.6px`/`2.6px`), green/grey card `Switch`, white shadowed Night card title, ping-pong filter auto-scroll + Settings toggle (`filterAutoScrollEnabledProvider`), and centered 5x-blinking title + toggleable glass cards in `AlarmEditorScreen` (`glassEditorEnabledProvider`).
- **2026-12-17 (local):** Doubled Clear Glossy 3D Glass effect (`3.5px` chrome bevel, `2.0px` inner crystal edge, stronger specular reflections & drop shadows) and set dark-mode glass card text to black (`app_theme.dart`, `alarms_tab.dart`).
- **2026-12-17 (local):** Switched `U3mAlarmGlassCard` to Clear Glossy 3D Glass (removed `BackdropFilter` for 60fps, added `RepaintBoundary`, `20.0` radius, `2.0px` outer metallic bevel + `1.0px` inner crystal edge + specular highlight + exact Light/Dark JSON tokens) (`app_theme.dart`, `alarms_tab.dart`, `home_shell.dart`).
- **2026-12-17 (local):** Added `_ChromeBevelBorderPainter` (`2.6px` 3D brushed-chrome gradient border) and richer Day mode pearl-blue/gold ambient backdrop so Day Crystal Glass matches Night mode (`app_theme.dart`, `alarms_tab.dart`).
- **2026-12-17 (local):** Intensified Crystal Glass UI (`glassCardInnerOverlay` double bevel + diagonal sheen, vivid ambient light orbs, `sigma 18/22` blur, 3D glass `_FilterPill` & glossy ruby mic FAB) (`app_theme.dart`, `alarms_tab.dart`, `home_shell.dart`).
- **2026-12-16 (local):** Added Crystal Glass theme toggle (`glassThemeEnabledProvider`, Frosted Pearl Day & Smoked Midnight Glass Night) with `BackdropFilter` blur, ambient light orbs, and Settings toggle (`app_theme.dart`, `app_providers.dart`, `main.dart`, `alarms_tab.dart`, `home_shell.dart`, `settings_tab.dart`).
- **2026-12-14 (local):** Split `U3m Alarm Glass` widget into semi-transparent smoked interior (`widget_glass_fill.png`, controlled 0–100% by Settings `widget_opacity` slider) + crisp 3D crystal rim (`widget_glass_bg.png`) in `widget_u3m_alarm_glass.xml` and `U3mAlarmGlassWidgetProvider.kt`.
- **2026-12-14 (local):** Added second crystal-glass home screen widget `U3m Alarm Glass` (`U3mAlarmGlassWidgetProvider.kt`, `widget_u3m_alarm_glass.xml`, `u3m_alarm_glass_widget_info.xml`, `widget_glass_alarm_pill.xml`, `widget_glass_bg.png`, `widget_glass_mic_red.png`, `widget_glass_mic_green.png`, `AndroidManifest.xml`), synced updates from `U3mAlarmWidgetProvider.updateAllWidgets`.
- **2026-12-14 (local):** Battery & notification optimization + card time consistency: replaced 15s `RTC_WAKEUP` polling with 30m inexact `RTC` fallback (`SharedAlarmSyncReceiver.kt`), removed 35ms auto-scroll timer & anchored non-hourly card time to `startAtUtc.toLocal()` (`alarms_tab.dart`), and suppressed duplicate heads-up notification when screen is unlocked (`AlarmRingingService.kt`).
- **2026-12-14 (local):** Redesigned `AlarmActivity` ringing screen to display alarm title (large), optional notes (medium-small), and time (medium) inside a realistic tilted yellow sticky note (`sticky_note_bg.jpg`) above Stop/Snooze buttons (`AlarmActivity.kt`, `res/drawable-nodpi/sticky_note_bg.jpg`).
- **2026-12-13 (local):** Added `PROJECT_CONTEXT.md` project memory and `GEMINI.md` rule enforcing read-first & auto-update (`PROJECT_CONTEXT.md`, `GEMINI.md`, parent `../GEMINI.md`).
- **2026-12-10 (`01ee1eb`, `fb5f001`, `14396ab`, v1.7.3+45):** Newest-first alarm ordering, bilingual weekday chips, standalone About card + `u3mnaiem@gmail.com`, `CUSTOM / تخصيص`, speak title only, expanded voice triggers/date-title stripping (`app_database.dart`, `alarm_editor_screen.dart`, `settings_tab.dart`, `voice_alarm_parser.dart`, `AlarmRingingService.kt`).
- **2026-12-08 (`853142f`, `af908f4`):** Added CI Pub/Gradle caching, parallel Gradle, concurrency cancellation, `arm,arm64` target, and auto-publish `U3m-Alarm.apk` to GitHub Releases (`.github/workflows/flutter-ci.yml`).
- **2026-12-08 (`1cbb056`, v1.7.2+44):** Added `speakAndWait` via `UtteranceProgressListener` so voice confirmation finishes speaking before sheet/widget exit (`VoiceAssistantChannel.kt`, `native_voice_channel.dart`, `voice_assistant_sheet.dart`, `home_shell.dart`).
- **2026-12-08 (`a1e956d`, v1.7.1+43):** Reorganized Settings into 7 collapsed-by-default accordion sections with Expand/Collapse All (`settings_tab.dart`).
- **2026-12-08 (`6c7b59b`, v1.7.0+42):** Added 6 bright pastel themes (24 total) and 3-stop Linear/Diagonal gradients across bars, cards, nav bar, and screens (`app_theme.dart`, `alarms_tab.dart`, `home_shell.dart`, `settings_tab.dart`, secondary screens).

## 7. Known Issues & Remaining Work
- New voice parser additions in `v1.7.3+45` (`عندي`/`سجلي`/`قيد عندك`/`كمان يومين`/date stripping) need dedicated unit tests added to `test/voice_alarm_parser_test.dart`.
- Adding `"عندي"` as a create trigger can treat general sentences containing `"عندي"` as alarm-creation intents; existing period words (`الفجر`/`الصبح`/`المغرب`) are still stripped from spoken titles.
- Untracked `android/app/google-services (3).json` and old root `U3m Alarm *.apk` files clutter the workspace root (APKs are gitignored).
