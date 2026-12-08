import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../domain/entities/buddy_group.dart';
import '../../l10n/tr.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';

class NotificationsTab extends ConsumerWidget {
  const NotificationsTab({super.key});

  (IconData, Color) _styleForKind(String kind, ColorScheme cs) {
    switch (kind) {
      case 'buddy_sent':
      case 'buddy_received':
        return (Icons.people_alt_rounded, AppTheme.buddyPurple);
      case 'group_sent':
      case 'group_received':
      case 'group_change':
        return (Icons.groups_rounded, AppTheme.groupTeal);
      case 'buddy_done':
        return (Icons.check_circle_rounded, const Color(0xFF059669));
      case 'buddy_missed':
        return (Icons.error_rounded, const Color(0xFFDC2626));
      default:
        return (Icons.notifications_active_rounded, cs.primary);
    }
  }

  String? _findBuddyPhone(String title, String body, List<SavedBuddy> buddies) {
    final hay = '$title $body';
    // 1) Try matching a phone number directly embedded in the notification text
    final match = RegExp(r'\+?\d{8,15}').firstMatch(hay);
    if (match != null) return match.group(0);
    // 2) Try matching any saved buddy by name
    for (final b in buddies) {
      if (b.name.trim().isNotEmpty &&
          b.phone.trim().isNotEmpty &&
          hay.contains(b.name.trim())) {
        return b.phone.trim();
      }
    }
    return null;
  }

  Future<void> _callPhone(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _openWhatsApp(String phone, String alarmTitle) async {
    var digits = phone.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.startsWith('0') && digits.length == 11) {
      digits = '2$digits'; // Egypt default
    }
    final text = Uri.encodeComponent('تذكير بخصوص المنبّه: $alarmTitle');
    final uri = Uri.parse('https://wa.me/$digits?text=$text');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifsAsync = ref.watch(notificationsStreamProvider);
    final buddies = ref.watch(buddiesStreamProvider).valueOrNull ?? const <SavedBuddy>[];
    final db = ref.watch(appDatabaseProvider);
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        flexibleSpace: AppTheme.appBarFlexibleSpaceOf(context),
        title: Text(context.tr('Notifications', 'الإشعارات')),
        actions: [
          TextButton(
            onPressed: () => db.clearNotifications(),
            child: Text(
              context.tr('Clear all', 'مسح الكل'),
              style: TextStyle(
                color: Theme.of(context).appBarTheme.foregroundColor ?? Colors.white,
              ),
            ),
          ),
        ],
      ),
      body: AppTheme.wrapBodyWithGradient(
        context,
        notifsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('${context.tr('Error', 'خطأ')}: $e')),
        data: (items) {
          if (items.isEmpty) {
            return Center(
              child: Text(
                context.tr("You're all caught up!", 'لا توجد إشعارات جديدة.'),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
            itemCount: items.length,
            itemBuilder: (context, i) {
              final n = items[i];
              final (icon, accent) = _styleForKind(n.kind, cs);
              final isBuddyNotif = n.kind.startsWith('buddy_');
              final phone = isBuddyNotif
                  ? _findBuddyPhone(n.title, n.body, buddies)
                  : null;

              return Card(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: accent.withOpacity(n.isRead ? 0.09 : 0.18),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          icon,
                          color: n.isRead ? accent.withOpacity(0.6) : accent,
                          size: 22,
                        ),
                      ),
                      title: Text(
                        n.title,
                        style: TextStyle(
                          fontWeight: n.isRead ? FontWeight.w500 : FontWeight.w800,
                        ),
                      ),
                      subtitle: Text(
                        '${n.body}\n${context.df('d MMM, hh:mm a').format(n.createdAtUtc.toLocal())}',
                      ),
                      isThreeLine: true,
                      trailing: n.isRead
                          ? null
                          : Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                      onTap: () => db.markNotificationRead(n.id),
                    ),
                    if (phone != null && phone.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _callPhone(phone),
                              icon: const Icon(Icons.call_rounded, size: 16),
                              label: Text(
                                context.tr('Call', 'اتصال'),
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF16A34A).withOpacity(0.15),
                                foregroundColor: const Color(0xFF15803D),
                              ),
                              onPressed: () => _openWhatsApp(phone, n.title),
                              icon: const Icon(Icons.chat_rounded, size: 16),
                              label: Text(
                                context.tr('WhatsApp', 'واتساب'),
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    ),
  );
  }
}
