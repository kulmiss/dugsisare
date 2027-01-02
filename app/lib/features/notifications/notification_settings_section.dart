import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/content_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../l10n/gen/app_localizations.dart';
import 'notification_settings.dart';

/// Each notification type on or off, and the reminder time. Opened from Profile.
class NotificationSettingsScreen extends StatelessWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(AppLocalizations.of(context).notifications)),
    body: PhoneWidth(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: const [NotificationSettingsSection()],
      ),
    ),
  );
}

class NotificationSettingsSection extends ConsumerWidget {
  const NotificationSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = context.ds;
    final t = Theme.of(context).textTheme;
    final s = ref.watch(notificationSettingsProvider);
    final ctrl = ref.read(notificationSettingsProvider.notifier);
    final f = ref.watch(featuresProvider);
    // Types the admin switched off are not sent, so they are not shown.
    if (!f.anyNotification) return const SizedBox.shrink();

    Future<void> save(NotificationSettings next) async {
      final messenger = ScaffoldMessenger.of(context);
      if (!await ctrl.update(next)) {
        messenger.showSnackBar(SnackBar(content: Text(l.goalSaveFailed)));
      }
    }

    Widget toggle(
      String key,
      String title,
      bool value,
      NotificationSettings Function(bool) next, {
      String? subtitle,
    }) => SwitchListTile(
      key: Key('notify-$key'),
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: subtitle == null
          ? null
          : Text(subtitle, style: t.bodySmall!.copyWith(color: c.muted)),
      value: value,
      activeThumbColor: c.onAccent,
      activeTrackColor: c.accent,
      onChanged: (v) => save(next(v)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (f.notifyNewContent)
          toggle(
            'content',
            l.notifyNewContent,
            s.newContent,
            (v) => s.copyWith(newContent: v),
          ),
        if (f.notifyNewQuizzes)
          toggle(
            'quizzes',
            l.notifyNewQuizzes,
            s.newQuizzes,
            (v) => s.copyWith(newQuizzes: v),
          ),
        if (f.notifyDailyReminder)
          toggle(
            'reminder',
            l.notifyDailyReminder,
            s.dailyReminder,
            (v) => s.copyWith(dailyReminder: v),
          ),
        if (f.notifyDailyReminder && s.dailyReminder)
          ListTile(
            key: const Key('reminder-time'),
            contentPadding: const EdgeInsets.only(left: 16),
            title: Text(l.reminderTime),
            trailing: Text(
              formatReminderTime(s.reminderTime),
              style: t.bodyMedium!.copyWith(
                color: c.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
            onTap: () async {
              final (h, m) = s.reminderHourMinute;
              final picked = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(hour: h, minute: m),
              );
              // Signed out by the server while the clock was open: nothing to save.
              if (picked == null || !context.mounted) return;
              final hh = picked.hour.toString().padLeft(2, '0');
              final mm = picked.minute.toString().padLeft(2, '0');
              await save(
                ref
                    .read(notificationSettingsProvider)
                    .copyWith(reminderTime: '$hh:$mm'),
              );
            },
          ),
        if (f.notifyStreak && f.streaks)
          toggle(
            'streak',
            l.notifyStreak,
            s.streak,
            (v) => s.copyWith(streak: v),
            subtitle: l.notifyStreakSub,
          ),
      ],
    );
  }
}
