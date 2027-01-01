import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../l10n/gen/app_localizations.dart';
import '../notifications/push_bridge.dart' show rootMessengerKey;
import 'progress_models.dart';
import 'progress_widgets.dart';

/// "1,000". The app's numbers are in English, like its words.
String formatCount(int n) => NumberFormat.decimalPattern('en').format(n);

/// The picture of a badge and the short number on it, by the key of the badge.
/// The number is the last part of the key: questions_1000 is "1k".
(IconData, String?) badgeLook(String key) {
  final parts = key.split('_');
  final n = int.tryParse(parts.last);
  final short = n == null
      ? null
      : n >= 1000
      ? '${NumberFormat('0.#', 'en').format(n / 1000)}k'
      : '$n';
  return switch (key) {
    'early' => (Icons.wb_twilight, null),
    'evening' => (Icons.nights_stay_outlined, null),
    'friday' => (Icons.event_outlined, null),
    'full_week' => (Icons.date_range_outlined, '7'),
    'welcome_back' => (Icons.waving_hand_outlined, null),
    'premium_start' => (Icons.workspace_premium_outlined, null),
    'premium_again' => (Icons.favorite_outline, null),
    _ when key.startsWith('premium_quizzes') => (Icons.quiz_outlined, short),
    _ when key.startsWith('premium_days') => (Icons.today_outlined, short),
    _ when key.startsWith('premium_questions') => (
      Icons.psychology_outlined,
      short,
    ),
    _ when key.startsWith('premium_exams') => (Icons.star_outline, short),
    _ when key.startsWith('good_subjects') => (Icons.thumb_up_outlined, short),
    _ when key.startsWith('one_subject') => (
      Icons.import_contacts_outlined,
      short,
    ),
    _ when key.startsWith('strong_topics') => (
      Icons.fitness_center_outlined,
      short,
    ),
    _ => switch (parts.first) {
      'streak' => (Icons.local_fire_department_outlined, short),
      'days' => (Icons.calendar_today_outlined, short),
      'questions' => (Icons.edit_outlined, short),
      'correct' => (Icons.check_circle_outline, short),
      'exams' => (Icons.description_outlined, short),
      'score' => (Icons.track_changes, '$short%'),
      'perfect' => (Icons.diamond_outlined, short),
      'timed' => (Icons.timer_outlined, short),
      'pass' => (Icons.verified_outlined, short),
      'top' => (Icons.emoji_events_outlined, short),
      'subjects' => (Icons.category_outlined, short),
      'topics' => (Icons.lightbulb_outline, short),
      'mistakes' => (Icons.replay, short),
      'day' => (Icons.bolt_outlined, short),
      'better' => (Icons.trending_up, '+$short'),
      'premium' => (Icons.workspace_premium_outlined, short),
      _ => (Icons.military_tech_outlined, null),
    },
  };
}

/// Each kind of badge has its own calm colour, as quiet as the app's teal.
Color badgeColor(String key, {required bool dark}) {
  final (light, night) = switch (key.split('_').first) {
    'streak' => (0xFFA9482A, 0xFFE0936F),
    'days' => (0xFF2F5D8A, 0xFF86B1DA),
    'questions' => (0xFF6A4C8C, 0xFFB79BD6),
    'correct' => (0xFF3F7043, 0xFF8DC090),
    'exams' => (0xFF0B5F59, 0xFF63B9AE),
    'score' || 'perfect' => (0xFF9C3F5B, 0xFFDB8FA6),
    'timed' || 'pass' => (0xFF454F87, 0xFF9CA7DE),
    'top' => (0xFF885C0E, 0xFFD9B060),
    'subjects' || 'good' || 'one' => (0xFF5F6B2A, 0xFFB3C072),
    'topics' || 'strong' || 'mistakes' => (0xFF2B6777, 0xFF7FBCCC),
    'premium' => (0xFF86651A, 0xFFD6B564),
    _ => (0xFF7D4674, 0xFFCB94C2), // special
  };
  return Color(dark ? night : light);
}

/// The pale circle behind the icon of an earned badge.
Color badgeFill(Color color, Color surface, {required bool dark}) =>
    Color.alphaBlend(color.withValues(alpha: dark ? 0.2 : 0.13), surface);

/// The round badge itself: in its colour when earned, grey until then.
class BadgeMedal extends StatelessWidget {
  const BadgeMedal({
    super.key,
    required this.badge,
    this.earned = true,
    this.locked = false,
    this.size = 60,
  });
  final String badge;
  final bool earned;

  /// Needs Premium: a small lock on the edge.
  final bool locked;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (icon, number) = badgeLook(badge);
    final color = badgeColor(badge, dark: dark);
    final ink = earned ? color : c.muted.withValues(alpha: 0.65);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: earned
                  ? badgeFill(color, c.surface, dark: dark)
                  : c.surface,
              border: Border.all(
                color: earned ? color.withValues(alpha: 0.35) : c.hairline,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: size * (number == null ? 0.42 : 0.33),
                  color: ink,
                ),
                if (number != null)
                  // Inside a fixed circle: it does not grow with the phone's text size.
                  Text(
                    number,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontSize: size * 0.215,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
              ],
            ),
          ),
          if (locked)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.surface,
                  border: Border.all(color: c.hairline),
                ),
                child: Icon(Icons.lock_outline, size: 12, color: c.muted),
              ),
            ),
        ],
      ),
    );
  }
}

/// Up to four earned badges beside each other, with their names.
class BadgeStrip extends StatelessWidget {
  const BadgeStrip(this.keys, {super.key});
  final List<String> keys;

  static const most = 4;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final l = AppLocalizations.of(context);
    // With very large text only two names fit.
    final large = MediaQuery.textScalerOf(context).scale(10) > 14;
    final places = large ? 2 : most;
    final shown = keys.take(places).toList();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < places; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: i >= shown.length
                ? const SizedBox()
                : Column(
                    children: [
                      BadgeMedal(badge: shown[i], size: 54),
                      const SizedBox(height: 6),
                      Text(
                        l.badgeName(shown[i]),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: c.text,
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ],
    );
  }
}

/// Profile: "12 of 100 badges", the newest ones and the way to all of them.
class BadgesCard extends StatelessWidget {
  const BadgesCard({super.key, required this.badges});
  final BadgeSummary badges;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    // A newer server can have badges this app has no name for.
    final latest = knownBadges(l, badges.latest);
    return Hairline(
      key: const Key('badges-card'),
      onTap: () => context.open('/badges'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l.badgesCount(badges.earned, badges.total),
                  style: t.titleMedium,
                ),
              ),
              Text(
                l.badgesSeeAll,
                style: t.bodyMedium!.copyWith(
                  color: c.accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Icon(Icons.chevron_right, size: 18, color: c.accent),
            ],
          ),
          const SizedBox(height: 10),
          GoalBar(
            fraction: badges.total == 0 ? 0 : badges.earned / badges.total,
          ),
          const SizedBox(height: 14),
          if (latest.isEmpty)
            Text(l.badgesNone, style: t.bodySmall)
          else
            BadgeStrip(latest),
        ],
      ),
    );
  }
}

List<String> knownBadges(AppLocalizations l, List<String> keys) => [
  for (final k in keys)
    if (l.badgeName(k).isNotEmpty) k,
];

/// Result of a quiz: the badges it earned. The highest of each kind comes first.
class NewBadgesCard extends StatelessWidget {
  const NewBadgesCard({super.key, required this.keys});
  final List<String> keys;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final known = knownBadges(l, keys);
    if (known.isEmpty) return const SizedBox();
    // The list goes up within a kind, so the last of each is the best: 80% before 50%.
    final best = {for (final k in known) badgeLook(k).$1: k}.values.toList();
    final order = [...best, ...known.where((k) => !best.contains(k))];
    return Hairline(
      key: const Key('new-badges'),
      onTap: () => context.open('/badges'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(l.newBadges(known.length), style: t.titleMedium),
              ),
              Icon(Icons.chevron_right, size: 18, color: c.muted),
            ],
          ),
          const SizedBox(height: 14),
          BadgeStrip(order),
        ],
      ),
    );
  }
}

/// A short message at the bottom, for practice that ends without a result page.
void showNewBadges(List<String> keys) {
  final messenger = rootMessengerKey.currentState;
  final context = rootMessengerKey.currentContext;
  if (messenger == null || context == null) return;
  final l = AppLocalizations.of(context);
  final known = knownBadges(l, keys);
  if (known.isEmpty) return;
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        known.length == 1
            ? l.newBadgeNamed(l.badgeName(known.single))
            : l.newBadges(known.length),
      ),
    ),
  );
}
