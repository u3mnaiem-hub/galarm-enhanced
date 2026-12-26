import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../l10n/tr.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';

class HelpScreen extends ConsumerWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final native = ref.watch(nativeAlarmChannelProvider);

    final sections = <_HelpSectionData>[
      _HelpSectionData(
        icon: Icons.mosque_rounded,
        color: const Color(0xFF059669),
        titleEn: 'Prayer Alerts, Adhan Takbir & Hijri Alarms',
        titleAr: 'مواقيت الصلاة وتكبيرة الأذان والتاريخ الهجري',
        pointsEn: const [
          'Egypt Regions Prayer Alerts: From Settings → Prayer Alerts, pick your Egypt governorate/region (Cairo, Alexandria, Delta, Suez Canal, Upper Egypt, Luxor & Aswan, Red Sea, Matrouh) with automatic summer/winter time.',
          'Manual Time Tuning: Fine-tune prayer times by -15 to +15 minutes to match your local mosque.',
          'Adhan Takbir Only: Enable "Adhan Takbir Only" to hear a calm "Allahu Akbar" recitation at prayer time instead of a full alarm siren.',
          'Per-Prayer Toggles: Independently enable or disable Fajr, Dhuhr, Asr, Maghrib, or Isha.',
          'Hijri Date Alarms: In the alarm editor, tap the Hijri button for White Days (13th), 1st of Hijri month, or any custom Hijri date offline.',
        ],
        pointsAr: const [
          'مواقيت الصلاة حسب مناطق مصر: من الإعدادات ← «مواقيت الصلاة وتكبيرة الأذان» اختر محافظتك (القاهرة والجيزة، الإسكندرية، الدلتا، مدن القناة، الصعيد، الأقصر وأسوان، البحر الأحمر وسيناء، مطروح) مع ضبط التوقيت الصيفي/الشتوي تلقائياً.',
          'التعديل اليدوي: يمكنك تقديم أو تأخير المواقيت من -15 إلى +15 دقيقة لتتطابق مع مسجدك.',
          'سماع تكبيرة الأذان فقط: فعّل خيار «تكبيرة الأذان فقط» لسماع («اللهُ أكبرُ، اللهُ أكبر») بهدوء عند حلول الصلاة بدلاً من جرس المنبّه الكامل.',
          'إلغاء تنبيه صلوات معينة: يمكنك تفعيل أو إلغاء تنبيه أي صلاة بشكل مستقل (الفجر، الظهر، العصر، المغرب، العشاء) وتعديل دقائق كل صلاة منفردة.',
          'منبّهات التاريخ الهجري: من محرر المنبّه اختر «التاريخ الهجري» لضبط الأيام البيض (13 هـ) أو أول الشهر الهجري أو أي تاريخ هجري بدون إنترنت.',
        ],
      ),
      _HelpSectionData(
        icon: Icons.widgets_rounded,
        color: const Color(0xFF0EA5E9),
        titleEn: 'Home Screen Widgets (Transparent & 3D Crystal Glass)',
        titleAr: 'الويدجت على الشاشة الرئيسية (الشفافة + الزجاجية ثلاثية الأبعاد)',
        pointsEn: const [
          'Two widgets available: U3m Alarm (square transparent) and U3m Alarm Glass (3D crystal glass style) — add from home screen → Widgets → U3m Alarm.',
          'Both display your live device clock & date plus a compact next-alarm strip.',
          'Quick action buttons: Red Circle ("منبه") for U3m Alarm Voice Assistant, Green Square ("مصروفي") for Masrofy voice expense entry, and the small yellow "Sticky Note" button in the center.',
          'Adjust widget background transparency (0%–100%) anytime from Settings → Appearance & Language.',
        ],
        pointsAr: const [
          'يتوفر نوعان من الويدجت: U3m Alarm (مربّعة شفافة) و U3m Alarm Glass (زجاجية ثلاثية الأبعاد) — أضفهما عبر الضغط المطوّل على الشاشة ← Widgets ← U3m Alarm.',
          'يعرضان ساعة وتاريخ الجهاز الحية مع سطر صغير للمنبّه القادم.',
          'أزرار سريعة مباشرة: الدائرة الحمراء («منبه») لتسجيل منبّه صوتي، والمربّع الأخضر («مصروفي») لفتح التسجيل الصوتي في مصروفي مباشرة، والزر الأصفر الصغير «Sticky Note» في المنتصف.',
          'يمكنك التحكم في درجة شفافية خلفية الويدجت (من 0% إلى 100%) من الإعدادات ← المظهر واللغة والألوان.',
        ],
      ),
      _HelpSectionData(
        icon: Icons.record_voice_over_rounded,
        color: const Color(0xFFEA580C),
        titleEn: 'Speaking Alarm, Voice Memo Ringtone & Alarm Checklist',
        titleAr: 'المنبّه الناطق، تسجيل نغمة بصوتك، وقائمة المهام',
        pointsEn: const [
          'Speaking Alarm: Enable "Speaking Alarm" in the alarm editor so your phone reads the alarm title aloud while ringing.',
          'Record Your Own Voice Ringtone: Tap "Record Voice Tone" in the alarm editor to record a short voice memo and set it as that alarm’s ringtone.',
          'Alarm Checklist: Add short items (e.g., Keys, Wallet, Charger) that appear as interactive checkboxes on the ringing screen so you never forget anything.',
        ],
        pointsAr: const [
          'المنبّه الناطق: فعّل خيار «المنبّه الناطق» في محرر المنبّه ليقرأ الهاتف اسم المهمة بصوت عالٍ (*«حان موعد: ...»*) أثناء الرنين.',
          'تسجيل نغمة بصوتك: اضغط «تسجيل نغمة بصوتك» داخل محرر المنبّه لتسجيل رسالة صوتية قصيرة تعمل هي نفسها كنغمة الرنين.',
          'قائمة مهام داخل المنبّه (Checklist): أضف نقاطاً مثل (المفاتيح، المحفظة، الشاحن) لتظهر كمربعات اختيار تفاعلية على شاشة المنبّه وقت الرنين.',
        ],
      ),
      _HelpSectionData(
        icon: Icons.calendar_month_rounded,
        color: const Color(0xFF6366F1),
        titleEn: 'Monthly Calendar, Quick Timers & Wake-up Challenges',
        titleAr: 'التقويم الشهري، المؤقّت السريع، وتحدّي الاستيقاظ',
        pointsEn: const [
          'Calendar View (📅): Tap the calendar icon in the top bar to see the whole month with Gregorian & Hijri dates and colored dots on days with alarms.',
          'Quick Timers (⏱️): Tap the timer icon for 1-tap timers (5, 10, 15, 30, 45, 60 min).',
          'Hardware Silence: Press Volume Down or Power button to silence a regular ringing alarm.',
          'Wake-up Challenge: Choose "Math Problem" or "Shake Phone" (8 shakes) for heavy sleepers — hardware keys cannot bypass an active challenge.',
          'Pre-Alarm Reminder: Get a gentle quiet notification 5–30 minutes before the main alarm.',
        ],
        pointsAr: const [
          'التقويم الشهري (📅): اضغط أيقونة التقويم بالأعلى لمشاهدة الشهر كاملاً بالتاريخ الميلادي والهجري ونقاط ملونة للأيام التي بها منبّهات.',
          'المؤقّت السريع (⏱️): اضغط أيقونة المؤقّت لضبط مؤقّت بلمسة واحدة (5، 10، 15، 30، 45، 60 دقيقة).',
          'الإسكات بالأزرار: اضغط زر خفض الصوت (Volume Down) أو زر الشاشة (Power) لإسكات المنبّه العادي فوراً.',
          'تحدّي الاستيقاظ: اختر «مسألة حسابية» أو «هزّ الهاتف» (8 هزّات) لمنبّهات النوم الثقيل.',
          'التذكير المبكر: إشعار هادئ قبل موعد المنبّه الرئيسي بـ 5 إلى 30 دقيقة.',
        ],
      ),
      _HelpSectionData(
        icon: Icons.alarm_rounded,
        color: cs.primary,
        titleEn: 'Alarm Types, Buddies, Groups & Instant Reactions',
        titleAr: 'أنواع المنبّهات، الأصدقاء والمجموعات وردود الفعل الفورية',
        pointsEn: const [
          'Personal Alarm: Rings only on your own phone.',
          'Buddy Alarm: Visible in your list to track/edit/delete, and rings ONLY on your buddy’s phone.',
          'Group Alarm: Rings on your phone AND on all group members’ phones together.',
          'Instant Reaction Alerts + Call/WhatsApp: When a buddy stops, snoozes, or misses an alarm, you get a heads-up notification + quick Call & WhatsApp buttons inside the Notifications tab.',
          'Live Chat: Tap "Chat" on any Buddy or Group alarm to message participants.',
        ],
        pointsAr: const [
          'منبّه شخصي: يرن على هاتفك فقط.',
          'منبّه صديق: يظهر في قائمتك لمتابعته أو تعديله ويرن على هاتف صديقك فقط.',
          'منبّه مجموعة: يرن على هاتفك وعلى هواتف جميع أعضاء المجموعة معاً.',
          'تنبيهات رد فعل الصديق + اتصال/واتساب: فور إيقاف الصديق للمنبّه أو الغفوة أو الفوات يصلك إشعار منبثق، مع أزرار «اتصال» و«واتساب» مباشرة داخل الإشعار.',
          'المحادثة المباشرة: اضغط «محادثة» داخل منبّه الصديق أو المجموعة للتواصل المباشر.',
        ],
      ),
      _HelpSectionData(
        icon: Icons.touch_app_rounded,
        color: const Color(0xFF0D9488),
        titleEn: 'Alarm Card Actions, Tags, Search & Vacation Mode',
        titleAr: 'التحكم في كارت المنبّه، الأوسمة، البحث ووضع الإجازة',
        pointsEn: const [
          'Tap any alarm card directly to edit it.',
          'Done (✓): Marks the current occurrence completed in History, turns off one-time alarms, or skips today’s ring on recurring alarms.',
          '+15m & Skip: Delay an active alarm by 15 minutes before it rings, or skip only the next occurrence of a recurring alarm.',
          'Tags & Search: Filter by Medicine, Work, Worship, Appointments, or search by title/notes using 🔍.',
          'Vacation Mode: Pause all enabled alarms in 1 tap from Settings and resume them all together anytime.',
        ],
        pointsAr: const [
          'اضغط مباشرة على كارت أي منبّه لتعديله.',
          'زر «تم» (✓): يسجّل إنجاز المهمة في السجل، يُغلق منبّه المرة الواحدة، أو يتخطى رنّة اليوم في المنبّه المتكرر.',
          'تأجيل (+15د) وتخطي (تخطي): لتأجيل المنبّه 15 دقيقة قبل الرنين، أو تخطي الموعد القادم فقط في التكرار.',
          'الأوسمة والبحث السريع: صنّف منبّهاتك (دواء، عمل، عبادات، مواعيد) وابحث فوراً من أيقونة 🔍.',
          'وضع الإجازة: أوقف جميع المنبّهات مؤقتاً بضغطة واحدة من الإعدادات واستأنفها جميعاً عند العودة.',
        ],
      ),
      _HelpSectionData(
        icon: Icons.mic_rounded,
        color: const Color(0xFFDC2626),
        titleEn: 'Voice Assistant, Red Mic Button & Offline Mode',
        titleAr: 'المساعد الصوتي، زر المايك الأحمر والوضع الأوفلاين',
        pointsEn: const [
          'Tap the large red circular Mic button and speak naturally in any word order (e.g., "فكرني اخذ الدواء كمان ساعه" or "فكرني الساعة 8 اخذ الدواء").',
          'Trigger words and times are automatically stripped so only the pure task title appears.',
          'Customize the red Mic button opacity and startup blink count in Settings → Voice Assistant.',
          'Install Arabic Speech Voice (TTS) or Offline Voice Mode from Settings.',
        ],
        pointsAr: const [
          'اضغط على زر المايك الأحمر الدائري وتحدث بطبيعتك بأي ترتيب (مثل: «فكرني اخذ الدواء كمان ساعه» أو «فكرني الساعة 8 اخذ الدواء»).',
          'يتم تنظيف كلمة «فكرني» وموعد المنبّه تلقائياً ليظهر اسم المهمة الصافي فقط.',
          'يمكنك التحكم في شفافية زر المايك وعدد مرات وميضه عند الفتح من الإعدادات.',
          'يمكنك تثبيت صوت النطق العربي (TTS) أو تفعيل الوضع الأوفلاين من الإعدادات للعمل بدون إنترنت.',
        ],
      ),
      _HelpSectionData(
        icon: Icons.palette_rounded,
        color: const Color(0xFFE11D48),
        titleEn: 'Themes, Crystal Glass, Ringing Screen & Backup',
        titleAr: 'الثيمات، الزجاج الكريستالي، شاشة الرنين والنسخ الاحتياطي',
        pointsEn: const [
          'Choose Light/Dark/System mode, Arabic/English language, 10 color themes, and the Crystal Glass (Day & Night) 3D glass toggle in Settings.',
          'Active alarms ring with a realistic Sticky Note ringing screen showing the title, checklist, and quick Stop/Snooze actions.',
          'Backup & Restore saves all alarms, buddies, groups, and default/custom ringtones — warning you and falling back to your phone’s default notification tone if a custom file is missing.',
          'Battery-friendly native scheduling (no unnecessary background polling). For reliable lock-screen ringing on Samsung/Xiaomi/Oppo/Huawei: allow Full-Screen Alerts, Appear on Top, and set Battery to "Unrestricted".',
        ],
        pointsAr: const [
          'اختر الوضع الفاتح/الداكن/النظام، اللغة، 10 ثيمات ألوان، وخيار «الزجاج الكريستالي (نهار/ليل)» من الإعدادات.',
          'عند رنين أي منبّه تظهر شاشة رنين واقعية على شكل ورقة Sticky Note واضحة مع الاسم وقائمة المهام وأزرار الإيقاف والغفوة.',
          'النسخ الاحتياطي يحفظ المنبّهات والأصدقاء والمجموعات والنغمة الافتراضية والنغمات المخصصة؛ وينبّهك لو لم يجد نغمة مخصصة ويشغّل نغمة إشعارات الهاتف الافتراضية بدلاً منها.',
          'جدولة موفّرة للبطارية بدون استهلاك زائد في الخلفية؛ ولضمان الرنين دائماً فوق القفل على سامسونج وشاومي وأوبو وهواوي: فعّل «إشعارات ملء الشاشة» و«الظهور فوق التطبيقات» واجعل البطارية «غير مقيد».',
        ],
      ),
      _HelpSectionData(
        icon: Icons.sticky_note_2_rounded,
        color: Colors.amber.shade700,
        titleEn: 'Sticky Note (Quick Capture, Close & Inline Edit)',
        titleAr: 'الملاحظات السريعة Sticky Note (الإضافة، الإغلاق، والتعديل)',
        pointsEn: const [
          'Open Settings → Sticky Notes Settings to enable Display Over Other Apps and Microphone permissions, and toggle Notification / Quick Settings Tile triggers.',
          'Tap the small yellow "Sticky Note" button in the center of the U3m Alarm widget (or use the Notification / Quick Tile button) to open Quick Capture at the top of the screen so the keyboard never hides Record or Save.',
          'After saving, a tiny tilted sticky note (1/4 icon size, Scotch tape, folded corner, no text) floats on your screen — drag it anywhere or tap it to open the full note.',
          'Inside the open Sticky Note: tap the red X at the top-left to close and hide its mini icon from the screen (restorable anytime from Sticky Notes Settings), or tap the blue pencil (✎) at the top-right to edit the text directly and press Save (✓).',
          'Choose Sticky Note colors in Sticky Notes Settings: Yellow only or Random (Red, Light Blue, Green, Pink).',
        ],
        pointsAr: const [
          'افتح الإعدادات ثم «إعدادات الملاحظات السريعة Sticky Note» لتفعيل صلاحيتي الظهور فوق التطبيقات والميكروفون والتحكم في أزرار الإشعار الدائم ولوحة الاختصارات العلوية.',
          'اضغط على الزر الأصفر الصغير «Sticky Note» في منتصف الويدجت (أو زر الإشعار الدائم / لوحة الاختصارات العلوية) لفتح نافذة التسجيل الفوري في أعلى الشاشة حتى لا تغطي لوحة المفاتيح أزرار التسجيل الصوتي والحفظ.',
          'بعد الحفظ تظهر ورقة صغيرة جداً (ربع حجم الأيقونة، مائلة، بسولوتيب علوي وطيّة سفلية، بدون نص) عائمة على الشاشة — اسحبها لأي مكان أو اضغط عليها لفتح الملاحظة الكاملة.',
          'عند فتح الملاحظة الكاملة: اضغط علامة X الحمراء أعلى اليسار لإغلاقها وإخفاء أيقونتها من الشاشة (ويمكن استرجاعها في أي وقت من إعدادات Sticky Note)، أو اضغط علامة القلم الزرقاء (✎) أعلى اليمين لتعديل النص مباشرة والضغط على «حفظ ✓».',
          'يمكنك التحكم في ألوان الملاحظات من إعدادات Sticky Note: صفراء فقط أو ألوان عشوائية (أحمر، أزرق فاتح، أخضر، بمبي).',
        ],
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        flexibleSpace: AppTheme.appBarFlexibleSpaceOf(context),
        title: Text(context.tr('Help & Features Guide', 'المساعدة ودليل المميزات')),
      ),
      body: AppTheme.wrapBodyWithGradient(
        context,
        ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [cs.primary, cs.secondary],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: cs.primary.withOpacity(0.32),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.help_center_rounded,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('Welcome to U3m Alarm', 'مرحباً بك في منبّه U3m'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.tr(
                          'Tap any section below to learn how every feature works.',
                          'اضغط على أي قسم بالأسفل للتعرف على شرح كامل لكل مميزات التطبيق.',
                        ),
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.92),
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          for (int i = 0; i < sections.length; i++)
            _HelpSectionCard(
              data: sections[i],
              initiallyExpanded: false,
            ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: Icon(Icons.bolt_rounded, color: cs.primary),
              title: Text(
                context.tr(
                  'Disable Battery Optimization Now',
                  'تعطيل تحسين البطارية الآن',
                ),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                context.tr(
                  'Recommended for reliable lock-screen and buddy alarms',
                  'موصى به لضمان رنين المنبهات ومنبهات الأصدقاء مع قفل الشاشة',
                ),
              ),
              trailing: const Icon(Icons.open_in_new_rounded, size: 18),
              onTap: () => native.requestIgnoreBatteryOptimizations(),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _HelpSectionData {
  final IconData icon;
  final Color color;
  final String titleEn;
  final String titleAr;
  final List<String> pointsEn;
  final List<String> pointsAr;

  const _HelpSectionData({
    required this.icon,
    required this.color,
    required this.titleEn,
    required this.titleAr,
    required this.pointsEn,
    required this.pointsAr,
  });
}

class _HelpSectionCard extends StatelessWidget {
  final _HelpSectionData data;
  final bool initiallyExpanded;

  const _HelpSectionCard({
    required this.data,
    this.initiallyExpanded = false,
  });

  @override
  Widget build(BuildContext context) {
    final points = context.isAr ? data.pointsAr : data.pointsEn;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: data.color.withOpacity(0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(data.icon, color: data.color, size: 20),
          ),
          title: Text(
            context.tr(data.titleEn, data.titleAr),
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          children: [
            const Divider(height: 12),
            for (final point in points)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: data.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        point,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
