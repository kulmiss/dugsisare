import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/format.dart';
import '../../l10n/gen/app_localizations.dart';
import 'progress_models.dart';

/// Small "3 wk" pill with a flame, shown on Home next to the avatar.
class StreakChip extends StatelessWidget {
  const StreakChip({super.key, required this.weeks, this.onTap});
  final int weeks;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final l = AppLocalizations.of(context);
    return Semantics(
      button: onTap != null,
      label: l.streakSemantics(weeks),
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          key: const Key('streak-chip'),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: c.accentSoft,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.local_fire_department, size: 16, color: c.accent),
              const SizedBox(width: 4),
              Text(
                l.streakShort(weeks),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: c.accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Big streak number with the last 12 weeks as small squares.
class StreakCard extends StatelessWidget {
  const StreakCard({super.key, required this.streak});
  final Streak streak;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final t = Theme.of(context).textTheme;
    final l = AppLocalizations.of(context);
    // With very large text the two do not fit beside each other.
    final large = MediaQuery.textScalerOf(context).scale(10) > 14;
    final best = Text(l.streakBest(streak.best), style: t.bodySmall);
    final note = streak.activeThisWeek
        ? l.streakDoneThisWeek
        : (streak.current > 0 ? l.streakKeepGoing : l.streakStart);
    final weeks = streak.recentWeeks.isEmpty
        ? List<bool>.filled(12, false)
        : streak.recentWeeks;
    return Hairline(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(
                Icons.local_fire_department,
                size: 28,
                color: streak.current > 0 ? c.accent : c.muted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l.streakWeeks(streak.current),
                  style: t.titleLarge!.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (streak.best > 0 && !large) best,
            ],
          ),
          if (streak.best > 0 && large) best,
          const SizedBox(height: 6),
          Text(note, style: t.bodyMedium!.copyWith(color: c.muted)),
          const SizedBox(height: 14),
          Row(
            children: [
              for (final (i, on) in weeks.indexed) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  child: Container(
                    height: 10,
                    decoration: BoxDecoration(
                      color: on ? c.accent : c.background,
                      borderRadius: BorderRadius.circular(3),
                      border: on ? null : Border.all(color: c.hairline),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Badges for 4, 8 and 12 week streaks. Earned ones are teal.
class BadgeRow extends StatelessWidget {
  const BadgeRow({super.key, required this.badges});
  final List<StreakBadge> badges;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final l = AppLocalizations.of(context);
    return Row(
      children: [
        for (final (i, b) in badges.indexed) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: Semantics(
              container: true,
              label: b.earned ? l.badgeEarned(b.weeks) : l.badgeLocked(b.weeks),
              excludeSemantics: true,
              child: Container(
                key: Key('badge-${b.weeks}'),
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: b.earned ? c.accentSoft : c.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: b.earned
                        ? c.accent.withValues(alpha: 0.35)
                        : c.hairline,
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      b.earned
                          ? Icons.workspace_premium
                          : Icons.workspace_premium_outlined,
                      size: 26,
                      color: b.earned ? c.accent : c.muted,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l.badgeWeeks(b.weeks),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: b.earned ? c.accent : c.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// "142 days to the national exam". Free for everyone.
class ExamCountdownCard extends ConsumerWidget {
  const ExamCountdownCard({
    super.key,
    required this.exam,
    this.compact = false,
  });
  final ExamCountdown exam;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.ds;
    final t = Theme.of(context).textTheme;
    final l = AppLocalizations.of(context);
    final days = exam.daysLeftOn(ref.watch(clockProvider)()) ?? 0;
    return Hairline(
      key: const Key('exam-countdown'),
      padding: compact ? const EdgeInsets.all(14) : const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: FittedBox(
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Text(
                  '$days',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: c.accent,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.examCountdownDays(days),
                  style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                ),
                if (exam.date != null)
                  Text(
                    l.examCountdownDate(
                      DateFormat('EEEE, d MMMM y').format(exam.date!),
                    ),
                    style: t.bodySmall,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Thin teal bar for goal progress.
class GoalBar extends StatelessWidget {
  const GoalBar({super.key, required this.fraction});
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Container(
        height: 8,
        color: c.hairline,
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: fraction.clamp(0, 1).toDouble(),
          heightFactor: 1,
          child: ColoredBox(color: c.accent),
        ),
      ),
    );
  }
}

/// Quiz scores over time: a quiet line with dots, 0 to 100%.
class ScoreChart extends StatelessWidget {
  const ScoreChart({super.key, required this.points});
  final List<ScorePoint> points;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final l = AppLocalizations.of(context);
    final last = points.isEmpty ? 0 : points.last.percent;
    return Semantics(
      label:
          '${l.lastScores(points.length)}: ${points.map((p) => '${p.percent}%').join(', ')}',
      excludeSemantics: true,
      child: SizedBox(
        height: 120,
        child: CustomPaint(
          painter: _ScorePainter(
            values: [for (final p in points) p.percent],
            line: c.accent,
            grid: c.hairline,
            label: c.muted,
            dotFill: c.surface,
          ),
          child: Align(
            alignment: Alignment.topRight,
            child: Text(
              '$last%',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: c.accent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScorePainter extends CustomPainter {
  _ScorePainter({
    required this.values,
    required this.line,
    required this.grid,
    required this.label,
    required this.dotFill,
  });
  final List<int> values;
  final Color line;
  final Color grid;
  final Color label;
  final Color dotFill;

  @override
  void paint(Canvas canvas, Size size) {
    const top = 18.0;
    const bottom = 6.0;
    final h = size.height - top - bottom;
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final g in [0, 50, 100]) {
      final y = top + h * (1 - g / 100);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    if (values.isEmpty) return;
    final step = values.length == 1 ? 0.0 : size.width / (values.length - 1);
    Offset at(int i) => Offset(
      values.length == 1 ? size.width / 2 : step * i,
      top + h * (1 - values[i].clamp(0, 100) / 100),
    );
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
    for (var i = 0; i < values.length; i++) {
      final isLast = i == values.length - 1;
      canvas.drawCircle(at(i), isLast ? 4 : 2.5, Paint()..color = dotFill);
      canvas.drawCircle(
        at(i),
        isLast ? 4 : 2.5,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(_ScorePainter old) =>
      old.line != line || old.grid != grid || !_same(old.values, values);

  static bool _same(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// One small labelled number, like "Average 62%".
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: t.headlineSmall!.copyWith(fontWeight: FontWeight.w700),
        ),
        Text(label, style: t.bodySmall),
      ],
    );
  }
}
