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
    'evening' => (Icons.nights_stay, null),
    'friday' => (Icons.event, null),
    'full_week' => (Icons.date_range, '7'),
    'welcome_back' => (Icons.waving_hand, null),
    'premium_start' => (Icons.workspace_premium, null),
    'premium_again' => (Icons.favorite, null),
    _ when key.startsWith('premium_quizzes') => (Icons.quiz, short),
    _ when key.startsWith('premium_days') => (Icons.today, short),
    _ when key.startsWith('premium_questions') => (Icons.psychology, short),
    _ when key.startsWith('premium_exams') => (Icons.star, short),
    _ when key.startsWith('good_subjects') => (Icons.thumb_up, short),
    _ when key.startsWith('one_subject') => (Icons.menu_book, short),
    _ when key.startsWith('strong_topics') => (Icons.fitness_center, short),
    _ => switch (parts.first) {
      'streak' => (Icons.local_fire_department, short),
      'days' => (Icons.calendar_today, short),
      'questions' => (Icons.edit, short),
      'correct' => (Icons.check_circle, short),
      'exams' => (Icons.description, short),
      'score' => (Icons.track_changes, '$short%'),
      'perfect' => (Icons.diamond, short),
      'timed' => (Icons.timer, short),
      'pass' => (Icons.verified, short),
      'top' => (Icons.emoji_events, short),
      'subjects' => (Icons.category, short),
      'topics' => (Icons.lightbulb, short),
      'mistakes' => (Icons.replay, short),
      'day' => (Icons.bolt, short),
      'better' => (Icons.trending_up, '+$short'),
      'premium' => (Icons.workspace_premium, short),
      _ => (Icons.military_tech, null),
    },
  };
}

/// Each kind of badge blends two colours, from the light one at the top to the strong one.
(Color, Color) badgeColors(String key) {
  final (light, strong) = switch (key.split('_').first) {
    'streak' => (0xFFFFB300, 0xFFE64A19),
    'days' => (0xFF26C6DA, 0xFF1E78D6),
    'questions' => (0xFFEC407A, 0xFF8E24AA),
    'correct' => (0xFFA5D02F, 0xFF2A923F),
    'exams' => (0xFF4DD0A8, 0xFF00897B),
    'score' || 'perfect' => (0xFFFF8A65, 0xFFD81B60),
    'timed' || 'pass' => (0xFF7C9BFF, 0xFF3949AB),
    'top' => (0xFFFFCA45, 0xFFDB7100),
    'subjects' || 'good' || 'one' => (0xFFC0CA33, 0xFF558B2F),
    'topics' || 'strong' || 'mistakes' => (0xFF4DD0E1, 0xFF0E7490),
    'premium' => (0xFFFFD95A, 0xFFA87400),
    _ => (0xFFF48FB1, 0xFFA21CAF), // special
  };
  return (Color(light), Color(strong));
}

/// The round badge itself: bright when earned, a pale shade of it until then.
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
    final (light, full) = badgeColors(badge);
    final ink = earned
        ? Colors.white
        : (dark ? Color.lerp(full, Colors.white, 0.45)! : full).withValues(
            alpha: 0.6,
          );
    // Keeps white easy to read where the blend is light.
    final shade = earned
        ? const [
            Shadow(
              color: Color(0x40000000),
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
          ]
        : null;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: earned
                  ? LinearGradient(
                      begin: const Alignment(-0.7, -1),
                      end: const Alignment(0.7, 1),
                      colors: [light, full],
                      stops: const [0, 0.7],
                    )
                  : null,
              color: earned
                  ? null
                  : Color.alphaBlend(
                      full.withValues(alpha: dark ? 0.22 : 0.12),
                      c.background,
                    ),
              boxShadow: earned
                  ? [
                      BoxShadow(
                        color: full.withValues(alpha: 0.3),
                        blurRadius: size * 0.16,
                        offset: Offset(0, size * 0.06),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: size * (number == null ? 0.44 : 0.34),
                  color: ink,
                  shadows: shade,
                ),
                if (number != null)
                  // Inside a fixed circle: it does not grow with the phone's text size.
                  Text(
                    number,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontSize: size * 0.22,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: ink,
                      shadows: shade,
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
