import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../shared/widgets/finease_widgets.dart';

/// Dedicated Notifications Center screen with category icons, unread badges,
/// tap-to-read, mark all read, and clear read actions.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  IconData _iconFor(AppNotification n) {
    final text = '${n.title} ${n.body}'.toLowerCase();
    if (text.contains('card') || text.contains('lost')) {
      return Icons.credit_card_rounded;
    }
    if (text.contains('kyc') || text.contains('identity')) {
      return Icons.verified_user_outlined;
    }
    if (text.contains('deposit') || text.contains('top up')) {
      return Icons.account_balance_outlined;
    }
    if (text.contains('subscription') || text.contains('renewal')) {
      return Icons.subscriptions_rounded;
    }
    if (text.contains('received') || text.contains('transfer')) {
      return Icons.swap_horiz_rounded;
    }
    return Icons.notifications_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final items = store.notifications;
    final unread = store.unreadNotificationCount;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            FinEaseTopBar(
              title: context.tr('notifications'),
              trailing: items.isNotEmpty
                  ? PopupMenuButton<String>(
                      icon: const Icon(
                        Icons.more_horiz_rounded,
                        color: AppColors.primary,
                      ),
                      onSelected: (v) {
                        if (v == 'read_all') {
                          store.markAllNotificationsRead();
                        } else if (v == 'clear_read') {
                          store.clearReadNotifications();
                        }
                      },
                      itemBuilder: (ctx) => [
                        PopupMenuItem(
                          value: 'read_all',
                          child: Row(
                            children: [
                              const Icon(Icons.done_all_rounded, size: 18),
                              const SizedBox(width: 8),
                              Text(ctx.tr('mark_all_read')),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'clear_read',
                          child: Row(
                            children: [
                              const Icon(Icons.delete_sweep_outlined, size: 18),
                              const SizedBox(width: 8),
                              Text(ctx.tr('notif_clear_read')),
                            ],
                          ),
                        ),
                      ],
                    )
                  : null,
            ),
            if (unread > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        '$unread ${context.tr('notif_unread')}',
                        style: AppText.footnoteSemibold.copyWith(
                          color: AppColors.primary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: InkWell(
                        onTap: store.markAllNotificationsRead,
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.done_all_rounded,
                                size: 16,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  context.tr('mark_all_read'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.caption1.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: items.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: const BoxDecoration(
                              color: AppColors.primaryLight,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.notifications_none_rounded,
                              color: AppColors.primary,
                              size: 28,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            context.tr('notif_empty'),
                            style: AppText.footnote,
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final n = items[i];
                        return Material(
                          color: n.read
                              ? AppColors.white
                              : AppColors.primaryLight.withValues(alpha: 0.45),
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: n.read
                                  ? AppColors.stroke
                                  : AppColors.primary.withValues(alpha: 0.35),
                            ),
                          ),
                          child: ListTile(
                            onTap: () => store.markNotificationRead(n.id),
                            leading: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: n.read
                                    ? AppColors.background
                                    : AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _iconFor(n),
                                size: 19,
                                color: n.read
                                    ? AppColors.primary
                                    : AppColors.white,
                              ),
                            ),
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    n.title,
                                    style: AppText.subheadingSemibold,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (!n.read)
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: AppColors.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                              ],
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(n.body, style: AppText.footnote),
                                  const SizedBox(height: 4),
                                  Text(
                                    DateFormat('MMM d, HH:mm').format(n.date),
                                    style: AppText.caption1,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
