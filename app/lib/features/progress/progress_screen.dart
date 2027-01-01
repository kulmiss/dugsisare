import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/content_repository.dart';
import '../../core/content/models.dart';
import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/format.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../auth/sign_in_screen.dart';
import '../premium/premium_access.dart';
import '../premium/premium_gate.dart';
import '../shell/app_shell.dart';
import 'progress_models.dart';
import 'progress_repository.dart';
import 'progress_widgets.dart';

/// Progress tab: weekly streak, exam countdown, study plan, scores and weak topics.
class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final auth = ref.watch(authControllerProvider);
    final f = ref.watch(featuresProvider);
    final exam = f.examCountdown ? ref.watch(examProvider) : null;

    if (auth is! SignedIn) {
      return SafeArea(
        child: PhoneWidth(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              PageTitle(l.progressTitle),
              if (exam != null && exam.showOn(ref.watch(clockProvider)())) ...[
                ExamCountdownCard(exam: exam),
                const SizedBox(height: 20),
              ],
              Text(
                l.progressSignIn,
                style: t.bodyMedium!.copyWith(color: c.muted),
              ),
              const SizedBox(height: 16),
              const GoogleButton(),
            ],
          ),
        ),
      );
    }

    final async = ref.watch(progressProvider);
    final data = ref.watch(gradeProgressProvider);
    return SafeArea(
      child: PhoneWidth(
        child: RefreshIndicator(
          onRefresh: () async {
            final config = ref.read(configProvider.notifier).reload();
            await ref.refresh(progressProvider.future).catchError((_) => null);
            await config;
          },
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              PageTitle(l.progressTitle),
              if (data == null && async.hasError)
                LoadError(
                  message: l.couldNotLoad,
                  retryLabel: l.tryAgain,
                  onRetry: () => ref.invalidate(progressProvider),
                )
              else if (data == null)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else
                ..._content(
                  context,
                  ref,
                  data,
                  f,
                  f.examCountdown ? (exam ?? data.exam) : const ExamCountdown(),
                ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    WidgetRef ref,
    ProgressSummary p,
    AppFeatures f,
    ExamCountdown exam,
  ) {
    final l = AppLocalizations.of(context);
    return [
      if (f.streaks) ...[
        StreakCard(streak: p.streak),
        const SizedBox(height: 12),
      ],
      if (exam.showOn(ref.watch(clockProvider)())) ...[
        ExamCountdownCard(exam: exam),
        const SizedBox(height: 12),
      ],
      if (f.studyPlan) const StudyPlanCard(),
      // The server sends no scores then. The phone's own copy can be from before.
      if (p.locked ||
          ref.watch(accessProvider).progressPremium &&
              !ref.watch(premiumActiveProvider)) ...[
        const SizedBox(height: 12),
        PremiumGate(title: l.progressGateTitle, body: l.progressGateBody),
      ] else
        ..._scores(context, p, f),
    ];
  }

  List<Widget> _scores(BuildContext context, ProgressSummary p, AppFeatures f) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    return [
      SectionLabel(l.scoresLabel),
      if (p.quizzesDone == 0)
        EmptyState(
          icon: Icons.insights_outlined,
          title: l.progressEmptyTitle,
          body: l.progressEmptyBody,
        )
      else
        Hairline(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      label: l.averageScore,
                      value: l.percentValue(p.averagePercent ?? 0),
                    ),
                  ),
                  Expanded(
                    child: StatTile(
                      label: l.quizzesDone,
                      value: '${p.quizzesDone}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(l.lastScores(p.history.length), style: t.labelSmall),
              const SizedBox(height: 8),
              ScoreChart(points: p.history),
            ],
          ),
        ),
      if (p.subjects.isNotEmpty) ...[
        SectionLabel(l.subjectsProgressLabel),
        Container(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c.hairline),
          ),
          child: Column(
            children: [
              for (final (i, s) in p.subjects.indexed) ...[
                if (i > 0) Divider(height: 1, color: c.hairline),
                _SubjectRow(subject: s, toTopics: f.topics),
              ],
            ],
          ),
        ),
      ],
    ];
  }
}

class _SubjectRow extends StatelessWidget {
  const _SubjectRow({required this.subject, required this.toTopics});
  final SubjectProgress subject;

  /// Opens the topics, with the weak ones first.
  final bool toTopics;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final weak = subject.weakTopics;
    return InkWell(
      onTap: () => context.open(
        '/subject/${subject.id}${toTopics ? '?tab=topics' : ''}',
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    subject.name,
                    style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  l.percentValue(subject.averagePercent),
                  style: t.bodyMedium!.copyWith(
                    fontWeight: FontWeight.w700,
                    color: subject.averagePercent < 50 ? c.danger : c.accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            GoalBar(fraction: subject.averagePercent / 100),
            const SizedBox(height: 8),
            Text(
              weak.isEmpty
                  ? l.noWeakTopics
                  : l.weakTopics(weak.map((w) => w.topic).join(', ')),
              style: t.bodySmall!.copyWith(
                color: weak.isEmpty ? c.muted : c.danger,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Today's goal, or an offer of the study plan for students without Premium.
class StudyPlanCard extends ConsumerWidget {
  const StudyPlanCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    if (!ref.watch(studyPlanOpenProvider)) {
      return Hairline(
        key: const Key('study-plan-locked'),
        onTap: () => context.open('/premium'),
        child: Row(
          children: [
            Icon(Icons.event_note_outlined, color: c.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        l.studyPlanTitle,
                        style: t.bodyMedium!.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Tag(l.premium.toUpperCase()),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(l.studyPlanPremiumBody, style: t.bodySmall),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: c.muted, size: 18),
          ],
        ),
      );
    }
    final plan = switch (ref.watch(studyPlanProvider)) {
      AsyncData(:final value) => value,
      _ => null, // loading, perhaps with the plan of the grade before
    };
    return Hairline(
      key: const Key('study-plan-card'),
      onTap: () => context.open('/study-plan'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.event_note_outlined, color: c.accent, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l.studyPlanTitle,
                  style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                l.studyPlanOpen,
                style: t.labelLarge!.copyWith(
                  color: c.accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          if (plan != null) ...[
            const SizedBox(height: 12),
            Text(
              l.studyPlanToday(plan.answeredToday, plan.goal),
              style: t.bodySmall,
            ),
            const SizedBox(height: 8),
            GoalBar(fraction: plan.todayFraction),
          ],
        ],
      ),
    );
  }
}
