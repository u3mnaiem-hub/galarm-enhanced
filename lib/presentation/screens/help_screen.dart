import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../l10n/tr.dart';
import '../providers/app_providers.dart';

class HelpScreen extends ConsumerWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final native = ref.watch(nativeAlarmChannelProvider);

    final sections = <_HelpSectionData>[
      _HelpSectionData(
        icon: Icons.alarm_rounded,
        color: cs.primary,
        titleEn: 'Alarm Types (Personal, Buddy, Group)',
        titleAr: 'أنواع المنبّهات (شخصي، صديق، مجموعة)',
        pointsEn: const [
          'Personal Alarm: Rings only on your own phone.',
          'Buddy Alarm: Set an alarm for a friend. It stays visible in your list so you can track, edit, or delete it, and rings ONLY on your buddy’s phone.',
          'Group Alarm: Rings on your phone AND on all group members’ phones at the exact same time.',
          'Instant Reaction Alerts: When a buddy stops, snoozes, or misses an alarm, you receive an immediate heads-up notification and status entry.',
        ],
        pointsAr: const [
          'منبّه شخصي: يرن على هاتفك أنت فقط.',
          'منبّه صديق: تضبطه لصديقك فيظهر في قائمتك لمتابعته أو تعديله أو حذفه، ويرن على هاتف صديقك فقط.',
          'منبّه مجموعة: يرن على هاتفك وعلى هواتف جميع أعضاء المجموعة في نفس الوقت.',
          'تنبيهات رد فعل الصديق الفورية: بمجرد أن يوقف الصديق المنبّه أو يضغط غفوة أو يفوته، يصلك إشعار منبثق فوري بالإضافة لشاشة الإشعارات.',
        ],
      ),
      _HelpSectionData(
        icon: Icons.widgets_rounded,
        color: const Color(0xFF0EA5E9),
        titleEn: 'Square Transparent Home Screen Widget',
        titleAr: 'ويدجت الساعة والمنبّه المربّعة الشفافة',
        pointsEn: const [
          'Add the square U3m Alarm widget to your phone home screen (long-press home screen → Widgets → U3m Alarm).',
          'Displays your live device clock & date (replacing the stock clock widget), a compact next-alarm line, and a red Mic button for instant voice alarms.',
          'Adjust the widget background opacity (0%–100%) anytime from Settings → Appearance & Language.',
        ],
        pointsAr: const [
          'أضف ويدجت U3m Alarm المربّعة على الشاشة الرئيسية للموبايل (اضغط مطوّلاً على الشاشة الرئيسية ← Widgets ← U3m Alarm).',
          'تعرض ساعة وتاريخ الجهاز بشكل حي (لتستغني عن ويدجت الساعة الأصلي) مع سطر صغير للمنبّه القادم وزر مايك أحمر للتسجيل الصوتي المباشر.',
          'يمكنك التحكم في درجة شفافية خلفية الويدجت (من 0% إلى 100%) من الإعدادات ← المظهر واللغة والألوان.',
        ],
      ),
      _HelpSectionData(
        icon: Icons.psychology_rounded,
        color: const Color(0xFFD97706),
        titleEn: 'Wake-up Challenges, Hardware Silence & Pre-Alarm',
        titleAr: 'تحدّي الاستيقاظ، الإسكات بالأزرار والتذكير المبكر',
        pointsEn: const [
          'Hardware Key Silence: Press Volume Down or Power button while ringing to immediately silence/stop a regular alarm.',
          'Wake-up Challenge: For heavy sleepers, choose "Math Problem" or "Shake Phone" (8 shakes) in the alarm editor — the alarm cannot be dismissed until solved.',
          'Pre-Alarm Early Reminder: Receive a gentle quiet notification 5, 10, 15, or 30 minutes before the main alarm rings.',
        ],
        pointsAr: const [
          'الإسكات بالأزرار: عند رنين أي منبّه عادي يمكنك إسكاته فوراً بالضغط على زر خفض الصوت (Volume Down) أو زر الشاشة (Power).',
          'تحدّي الاستيقاظ: للنوم الثقيل يمكنك اختيار «مسألة حسابية» أو «هزّ الهاتف» (8 هزّات) من شاشة المنبّه، ولن يُغلق المنبّه إلا بعد إتمام التحدّي.',
          'التذكير المبكر (Pre-Alarm): إشعار هادئ قبل موعد المنبّه الرئيسي بـ 5 أو 10 أو 15 أو 30 دقيقة.',
        ],
      ),
      _HelpSectionData(
        icon: Icons.touch_app_rounded,
        color: const Color(0xFF059669),
        titleEn: 'Alarm Card Actions, Tags, Search & Vacation Mode',
        titleAr: 'التحكم في كارت المنبّه، الأوسمة، البحث ووضع الإجازة',
        pointsEn: const [
          'Tap any alarm card directly to edit it.',
          'Done (✓): Marks the current occurrence as completed in History, turns off one-time alarms, or skips today’s ring on recurring alarms.',
          '+15m Delay & Skip Next: Delay any active alarm by 15 minutes before it rings, or skip only the next occurrence of a recurring alarm.',
          'Category Tags & Search: Organize alarms with tags (Medicine, Work, Worship, Appointments) and search instantly using the 🔍 icon.',
          'Vacation Mode: Pause all enabled alarms in 1 tap from Settings and resume them all together when you return.',
        ],
        pointsAr: const [
          'لتعديل أي منبّه اضغط مباشرة على كارت المنبّه نفسه.',
          'زر «تم» (✓): يسجّل إنجاز المهمة في السجل، يُغلق منبّه المرة الواحدة، أو يتخطى رنّة اليوم في المنبّه المتكرر مع إبقائه مفعّلاً للموعد القادم.',
          'تأجيل سريع (+15د) وتخطي القادم (تخطي): لتأجيل أي منبّه 15 دقيقة بضغطة واحدة، أو تخطي الموعد القادم فقط في المنبّهات المتكررة.',
          'الأوسمة والبحث السريع: صنّف منبّهاتك (دواء، عمل، عبادات، مواعيد) وابحث فوراً بالاسم أو الملاحظة من أيقونة البحث 🔍 بالأعلى.',
          'وضع الإجازة: أوقف جميع المنبّهات المفعّلة مؤقتاً بضغطة واحدة من الإعدادات ثم استأنفها جميعاً عند العودة.',
        ],
      ),
      _HelpSectionData(
        icon: Icons.mic_rounded,
        color: const Color(0xFFDC2626),
        titleEn: 'Voice Assistant, Red Mic Button & Offline Mode',
        titleAr: 'المساعد الصوتي، زر المايك الأحمر والوضع الأوفلاين',
        pointsEn: const [
          'Tap the large red circular Mic button and speak naturally in Arabic or English in any word order (e.g., "فكرني اخذ الدواء كمان ساعه" or "فكرني الساعة 8 اخذ الدواء").',
          'Trigger words and times are automatically cleaned so only the pure task title appears.',
          'Customize the red Mic button opacity and startup blink count in Settings → Voice Assistant.',
          'Install Arabic Speech Voice (TTS) or Offline Voice Mode from Settings.',
        ],
        pointsAr: const [
          'اضغط على زر المايك الأحمر الدائري وتحدث بطبيعتك بأي ترتيب (مثل: «فكرني اخذ الدواء كمان ساعه» أو «فكرني الساعة 8 اخذ الدواء»).',
          'يقوم التطبيق تلقائياً بإزالة كلمة «فكرني» وموعد المنبّه ليظهر اسم المهمة الصافي فقط (مثل: «اخذ الدواء»).',
          'يمكنك التحكم في شفافية زر المايك الدائري وعدد مرات وميضه عند فتح التطبيق من الإعدادات.',
          'يمكنك تثبيت صوت النطق العربي (TTS) أو تفعيل الوضع الأوفلاين من الإعدادات للعمل بدون إنترنت.',
        ],
      ),
      _HelpSectionData(
        icon: Icons.people_alt_rounded,
        color: const Color(0xFF7C3AED),
        titleEn: 'Buddies & Groups Setup',
        titleAr: 'الأصدقاء والمجموعات والمشاركة',
        pointsEn: const [
          'Register your phone number in Settings (free and instant, no SMS required) so friends can send you alarms.',
          'Add friends from contacts or manually in the Buddies tab, and build independent groups in the Groups tab.',
          'Use the Chat button on Buddy/Group alarms to exchange live messages.',
        ],
        pointsAr: const [
          'سجّل رقم هاتفك من الإعدادات (مجاني وفوري بدون رسائل SMS) ليتمكن أصدقاؤك من إرسال منبّهات لك.',
          'أضف أصدقاءك من جهات الاتصال أو يدوياً في تبويب «الأصدقاء»، وأنشئ مجموعات مستقلة في تبويب «المجموعات».',
          'استخدم زر «محادثة» داخل منبّهات الأصدقاء والمجموعات للتواصل المباشر حول المنبّه.',
        ],
      ),
      _HelpSectionData(
        icon: Icons.palette_rounded,
        color: const Color(0xFFE11D48),
        titleEn: 'Themes, Ringtones & Backup/Restore',
        titleAr: 'الثيمات، النغمات والنسخ الاحتياطي',
        pointsEn: const [
          'Choose Light/Dark/System mode, Arabic/English language, and 10 color themes (6 rich + 4 light pastel themes).',
          'Set a Main Default Ringtone from your phone or a custom ringtone per alarm.',
          'Backup & Restore saves all alarms, buddies, groups, and default/custom ringtones — and automatically falls back to your phone’s default notification tone with a warning if a custom audio file is missing.',
        ],
        pointsAr: const [
          'اختر الوضع الفاتح/الداكن/النظام، واللغة، ومن بين 10 ثيمات ألوان (6 ألوان قوية + 4 ثيمات فاتحة هادئة).',
          'اختر نغمة رئيسية من ملفات هاتفك أو نغمة مخصصة لكل منبّه مع رفع الصوت التدريجي والغفوة.',
          'النسخ الاحتياطي يحفظ جميع المنبّهات والأصدقاء والمجموعات والنغمة الافتراضية والنغمات المخصصة؛ وعند الاستعادة ينبّهك لو لم يجد نغمة مخصصة ويشغّل نغمة إشعارات الهاتف الافتراضية بدلاً منها.',
        ],
      ),
      _HelpSectionData(
        icon: Icons.battery_saver_rounded,
        color: const Color(0xFF0D9488),
        titleEn: 'Reliability Tips (Samsung, Xiaomi, Oppo, Huawei)',
        titleAr: 'نصائح لضمان رنين المنبّهات دائماً',
        pointsEn: const [
          'Enable Full-Screen Alerts & Appear on Top permissions so alarms open full-screen over the lock screen.',
          'Set Battery usage to "Unrestricted" and add U3m Alarm to "Never sleeping apps" on Samsung.',
          'On Xiaomi / Oppo / Huawei, enable Autostart and Background Activity.',
        ],
        pointsAr: const [
          'فعّل إذن «إشعارات ملء الشاشة» و«الظهور فوق التطبيقات» لتفتح شاشة المنبّه الكاملة فوق القفل دائماً.',
          'اضبط البطارية على «غير مقيد» وأضف U3m Alarm إلى «التطبيقات التي لا تنام أبداً» في هواتف سامسونج.',
          'في شاومي وأوبو وهواوي: فعّل «التشغيل التلقائي» و«النشاط في الخلفية».',
        ],
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Help & Features Guide', 'المساعدة ودليل المميزات')),
      ),
      body: ListView(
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
              initiallyExpanded: i == 0,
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
