import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/gen/app_localizations.dart';
import 'notification_history.dart';
import 'push_bridge.dart';

/// The bell on Home, with a red dot when something new was sent.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.ds;
    final l = AppLocalizations.of(context);
    final isNew = ref.watch(hasNewNotificationProvider);
    return Semantics(
      button: true,
      label: isNew ? l.notificationsNew : l.notifications,
      onTap: () => context.open('/notifications'),
      excludeSemantics: true,
      child: GestureDetector(
        key: const Key('notification-bell'),
        behavior: HitTestBehavior.opaque,
        onTap: () => context.open('/notifications'),
        child: SizedBox.square(
          dimension: 36,
          child: Center(
            child: Badge(
              key: const Key('notification-dot'),
              isLabelVisible: isNew,
              backgroundColor: c.danger,
              smallSize: 8,
              child: Icon(Icons.notifications_none, size: 24, color: c.text),
            ),
          ),
        ),
      ),
    );
  }
}

/// Every notification of the last weeks, newest first.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  /// What was seen before this visit: newer ones keep their dot while the page is open.
  late final int _seenBefore = ref.read(seenNotificationsProvider);

  @override
  void initState() {
    super.initState();
    _seenBefore;
    ref.listenManual(notificationHistoryProvider, (_, next) {
      final list = next.value;
      if (list == null || next.isLoading) return;
      // After this frame: Home shows the dot too, and may be building now.
      Future.microtask(() {
        if (!mounted) return;
        ref.read(seenNotificationsProvider.notifier).markSeen(list);
      });
    }, fireImmediately: true);
  }

  Future<void> _reload() async {
    ref.invalidate(notificationHistoryProvider);
    try {
      await ref.read(notificationHistoryProvider.future);
    } catch (_) {
      // The page shows the error.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final history = ref.watch(notificationHistoryProvider);
    final items =
        history.value ??
        ref.watch(notificationHistoryRepositoryProvider)?.saved();
    return Scaffold(
      appBar: AppBar(title: Text(l.notifications)),
      body: PhoneWidth(
        child: switch (items) {
          null when history.hasError => LoadError(
            message: l.couldNotLoad,
            retryLabel: l.tryAgain,
            onRetry: () => ref.invalidate(notificationHistoryProvider),
          ),
          null => const SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: SkeletonRows(lead: false),
          ),
          _ => RefreshIndicator(
            onRefresh: _reload,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: items.isEmpty ? 1 : items.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (context, i) => items.isEmpty
                  ? EmptyState(
                      icon: Icons.notifications_none,
                      title: l.noNotifications,
                      body: l.noNotificationsBody,
                    )
                  : _row(context, items[i]),
            ),
          ),
        },
      ),
    );
  }

  Widget _row(BuildContext context, PastNotification n) {
    final c = context.ds;
    final t = Theme.of(context).textTheme;
    final route = pushRoute(n.data);
    final isNew = n.id > _seenBefore;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 4),
      title: Row(
        children: [
          Flexible(
            child: Text(
              n.title,
              style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          if (isNew) ...[
            const SizedBox(width: 8),
            Badge(
              key: Key('new-${n.id}'),
              backgroundColor: c.danger,
              smallSize: 8,
            ),
          ],
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 2),
          Text(n.body, style: t.bodyMedium),
          const SizedBox(height: 4),
          Text(
            DateFormat('d MMM y, h:mm a', 'en').format(n.sentAt.toLocal()),
            style: t.bodySmall!.copyWith(color: c.muted),
          ),
        ],
      ),
      trailing: route == null
          ? null
          : Icon(Icons.chevron_right, color: c.muted, size: 18),
      onTap: route == null
          ? null
          : () => openPushRoute(GoRouter.of(context), route),
    );
  }
}
