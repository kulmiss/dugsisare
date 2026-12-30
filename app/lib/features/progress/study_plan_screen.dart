import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/format.dart';
import '../../l10n/gen/app_localizations.dart';
import '../premium/premium_access.dart';
import 'progress_models.dart';
import 'progress_repository.dart';
import 'progress_widgets.dart';

/// Premium study plan: daily goal, this week, topics to practise first and today's quiz.
class StudyPlanScreen extends ConsumerStatefulWidget {
  const StudyPlanScreen({super.key});

  @override
  ConsumerState<StudyPlanScreen> createState() => _StudyPlanScreenState();
}

class _StudyPlanScreenState extends ConsumerState<StudyPlanScreen> {
  bool _saving = false;

  Future<void> _setGoal(StudyPlan plan, int goal) async {
    if (_saving || goal == plan.goal && plan.goalIsCustom) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final l = AppLocalizations.of(context);
    try {
      // Picking the suggested goal goes back to "follow the suggestion".
      await ref
          .read(studyPlanProvider.notifier)
          .setGoal(goal == plan.suggestedGoal ? null : goal);
    } on ApiException {
      messenger.showSnackBar(SnackBar(content: Text(l.goalSaveFailed)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final premium = ref.watch(premiumActiveProvider);
    final async = ref.watch(studyPlanProvider);
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              const SizedBox(height: 16),
              Row(
                children: [
                  SquareIconButton(
                    icon: Icons.chevron_left,
                    tooltip: MaterialLocalizations.of(context)
                        .backButtonTooltip,
                    onTap: () => context.pop(),
                  ),
                  const SizedBox(width: 14),
                  Text(l.studyPlanTitle, style: t.titleLarge),
                ],
              ),
              const SizedBox(height: 16),
              if (!premium)
                const StudyPlanCardLocked()
              else
                switch (async) {
                  AsyncData(:final value) => _body(context, value),
                  AsyncError() => LoadError(
                    message: l.couldNotLoad,
                    retryLabel: l.tryAgain,
                    onRetry: () => ref.invalidate(studyPlanProvider),
                  ),
                  _ => const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                },
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, StudyPlan plan) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final days = [
      l.weekdaySat,
      l.weekdaySun,
      l.weekdayMon,
      l.weekdayTue,
      l.weekdayWed,
      l.weekdayThu,
      l.weekdayFri,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (plan.exam.showOn(ref.watch(clockProvider)()))
          ExamCountdownCard(exam: plan.exam),
        SectionLabel(l.dailyGoalLabel),
        Hairline(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.studyPlanToday(plan.answeredToday, plan.goal),
                style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              GoalBar(fraction: plan.todayFraction),
              const SizedBox(height: 16),
              Text(l.dailyGoalHelp, style: t.bodySmall),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final (i, g) in plan.goalOptions.indexed) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(child: _goalChip(context, plan, g)),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Text(
                l.goalSuggestedBody(plan.suggestedGoal),
                style: t.bodySmall!.copyWith(color: c.muted),
              ),
            ],
          ),
        ),
        SectionLabel(l.thisWeekLabel),
        Hairline(
          child: Row(
            children: [
              for (final (i, d) in plan.week.indexed)
                Expanded(
                  child: Column(
                    children: [
                      Text(i < days.length ? days[i] : '', style: t.labelSmall),
                      const SizedBox(height: 8),
                      Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: d.goalMet
                              ? c.accent
                              : (d.answered > 0 ? c.accentSoft : c.background),
                          border: d.goalMet || d.answered > 0
                              ? null
                              : Border.all(color: c.hairline),
                        ),
                        child: d.goalMet
                            ? Icon(Icons.check, size: 16, color: c.onAccent)
                            : Text(
                                d.answered > 0 ? '${d.answered}' : '',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: c.accent,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        SectionLabel(l.focusLabel),
        if (plan.focus.isEmpty)
          Text(l.focusEmpty, style: t.bodyMedium!.copyWith(color: c.muted))
        else
          Hairline(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, f) in plan.focus.indexed) ...[
                  if (i > 0) Divider(height: 1, color: c.hairline),
                  ListTile(
                    title: Text(f.topic),
                    subtitle: Text(f.subjectName),
                    trailing: Text(
                      l.percentValue(f.percent),
                      style: t.bodyMedium!.copyWith(
                        color: c.danger,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        if (plan.nextQuiz case final q?) ...[
          SectionLabel(l.nextQuizLabel),
          Hairline(child: _NextQuiz(quiz: q)),
        ],
      ],
    );
  }

  Widget _goalChip(BuildContext context, StudyPlan plan, int g) {
    final c = context.ds;
    final selected = g == plan.goal;
    return Semantics(
      selected: selected,
      button: true,
      child: GestureDetector(
        key: Key('goal-$g'),
        onTap: () => _setGoal(plan, g),
        child: Container(
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? c.accent : c.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? c.accent
                  : (g == plan.suggestedGoal
                        ? c.accent.withValues(alpha: 0.5)
                        : c.hairline),
            ),
          ),
          child: Text(
            '$g',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: selected ? c.onAccent : c.text,
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown instead of the plan to students without Premium.
class StudyPlanCardLocked extends StatelessWidget {
  const StudyPlanCardLocked({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    return EmptyState(
      icon: Icons.event_note_outlined,
      title: l.studyPlanTitle,
      body: l.studyPlanPremiumBody,
      action: FilledButton(
        onPressed: () => context.open('/premium'),
        child: Text(
          l.getPremium,
          style: t.labelLarge!.copyWith(color: context.ds.onAccent),
        ),
      ),
    );
  }
}

/// Today's quiz and its button. With very large text the button goes below the words.
class _NextQuiz extends StatelessWidget {
  const _NextQuiz({required this.quiz});
  final NextQuiz quiz;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          quiz.title,
          style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
        ),
        Text(quiz.subjectName, style: t.bodySmall),
      ],
    );
    final start = FilledButton(
      style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
      onPressed: () =>
          context.open('/quiz/${quiz.id}', extra: quiz.subjectName),
      child: Text(AppLocalizations.of(context).startQuiz),
    );
    return MediaQuery.textScalerOf(context).scale(10) > 14
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [words, const SizedBox(height: 12), start],
          )
        : Row(
            children: [
              Expanded(child: words),
              start,
            ],
          );
  }
}
