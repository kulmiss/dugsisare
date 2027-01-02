import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/content_repository.dart';
import '../../core/content/models.dart';
import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/format.dart';
import '../../core/widgets/math_text.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../auth/sign_in_screen.dart';
import '../premium/premium_access.dart';
import '../premium/premium_gate.dart';
import '../progress/progress_models.dart';
import '../progress/progress_repository.dart';
import '../quiz/mistakes.dart';
import '../quiz/mixed_exam.dart';
import '../quiz/offline_subjects.dart';
import '../quiz/quiz_content.dart';
import '../quiz/quiz_engine.dart';
import '../quiz/quiz_models.dart';
import '../quiz/quiz_store.dart';
import 'item_row.dart';
import 'open_item.dart';

/// One exam in the list. Opens its page, with the quiz and the papers.
class ExamRow extends ConsumerWidget {
  const ExamRow({super.key, required this.exam});
  final ContentItem exam;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final premium = ref.watch(premiumActiveProvider);
    final quiz = ref.watch(featuresProvider).quizzes ? exam.quiz : null;
    final free = ref.watch(freeQuestionsProvider);
    final best = quiz == null
        ? null
        : ref.watch(quizScoresProvider).bestPercent(quiz);
    // The quiz is the main thing of an exam, so its Free or Premium shows in the list.
    final isPremium = quiz?.isPremium ?? exam.isPremium;
    final strong = t.bodySmall!.copyWith(
      color: c.accent,
      fontWeight: FontWeight.w600,
    );
    final meta = <Widget>[
      if (isPremium && !premium) ...[
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_outline, size: 12, color: c.muted),
            const SizedBox(width: 4),
            Text(l.premium, style: t.bodySmall),
          ],
        ),
        if (quiz != null && free > 0) Text(l.tryFree(free), style: strong),
      ] else ...[
        if (!premium && !isPremium) Text(l.free, style: strong),
        if (quiz != null)
          Text(l.countQuestions(quiz.questionCount), style: t.bodySmall),
        if (best != null) Text(l.bestPercent(best), style: strong),
        if (quiz == null && premium) Text(l.readExam, style: t.bodySmall),
      ],
      if (exam.isNew) Tag(l.newTag),
    ];
    return InkWell(
      onTap: () => context.open('/subject/${exam.subjectId}/exam/${exam.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            ItemLead(item: exam),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    exam.title,
                    style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: meta,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right, size: 18, color: c.muted),
          ],
        ),
      ),
    );
  }
}

/// "Practise every year" under the exams, for a student who cannot open all of them.
class PremiumOffer extends ConsumerWidget {
  const PremiumOffer({super.key, required this.exams});
  final List<ContentItem> exams;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = ref.watch(featuresProvider);
    if (ref.watch(premiumActiveProvider) ||
        !f.premiumPurchase ||
        !f.quizzes ||
        !exams.any((e) => e.quiz?.isPremium ?? false)) {
      return const SizedBox.shrink();
    }
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: _ActionCard(
        icon: Icons.workspace_premium_outlined,
        title: l.practiseEveryYear,
        body: l.practiseEveryYearBody,
        trailing: Icons.chevron_right,
        onTap: () => context.open('/premium'),
      ),
    );
  }
}

/// "Mixed exam" above the exams: a new exam with questions of several years.
class MixedExamCard extends ConsumerWidget {
  const MixedExamCard({super.key, required this.subject});
  final SubjectDetail subject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(accessProvider);
    if (!hasMixedExam(subject, ref.watch(featuresProvider), access)) {
      return const SizedBox.shrink();
    }
    final l = AppLocalizations.of(context);
    final locked = mixedExamLocked(
      subject,
      access,
      premium: ref.watch(premiumActiveProvider),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 8),
      child: _ActionCard(
        key: const Key('mixed-exam'),
        icon: Icons.shuffle,
        title: l.mixedExam,
        body: locked ? l.premium : l.mixedExamCard,
        trailing: locked ? Icons.lock_outline : Icons.chevron_right,
        onTap: () => context.open('/subject/${subject.id}/mixed'),
      ),
    );
  }
}

/// "Download for offline": all quizzes of the subject, for days without internet.
class OfflineCard extends ConsumerWidget {
  const OfflineCard({super.key, required this.subject});
  final SubjectDetail subject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final premium = ref.watch(premiumActiveProvider);
    final locked = !premium && ref.watch(accessProvider).offlinePremium;
    final saved = ref.watch(offlineSubjectsProvider)[subject.id];
    final notifier = ref.read(offlineSubjectsProvider.notifier);
    final open = subject.openQuizzes(premium: premium);
    final progress = saved?.progress;

    if (progress != null) {
      return Hairline(
        key: const Key('offline-busy'),
        child: Row(
          children: [
            Icon(Icons.download_outlined, size: 20, color: c.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.offlineDownloading(subject.name),
                    style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 7),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 4,
                      color: c.accent,
                      backgroundColor: c.hairline,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    // Saved with Premium that has ended: the quizzes are still there, and locked.
    if (saved != null && saved.isSaved && !saved.failed && !locked) {
      return _ActionCard(
        key: const Key('offline-saved'),
        icon: Icons.offline_pin_outlined,
        title: l.offlineSaved,
        body: l.offlineSavedBody,
        trailing: Icons.chevron_right,
        soft: true,
        onTap: () => context.go('/downloads'),
      );
    }
    // Nothing to download: every quiz of this subject is for Premium students.
    if (!locked && open.isEmpty) return const SizedBox.shrink();
    return _ActionCard(
      key: const Key('offline-download'),
      icon: Icons.download_outlined,
      title: l.offlineDownload,
      body: locked
          ? l.premium
          : saved?.failed ?? false
          ? l.offlineFailed
          : l.offlineAll(
              subject.name,
              formatBytes(open.fold(0, (n, q) => n + q.size)),
            ),
      danger: !locked && (saved?.failed ?? false),
      trailing: locked ? Icons.lock_outline : null,
      onTap: () {
        if (canStartQuiz(context, ref, isPremium: locked)) {
          notifier.download(subject);
        }
      },
    );
  }
}

/// Icon, two lines and an arrow in a card.
class _ActionCard extends StatelessWidget {
  const _ActionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.onTap,
    this.trailing,
    this.soft = false,
    this.danger = false,
  });
  final IconData icon;
  final String title;
  final String body;
  final VoidCallback onTap;
  final IconData? trailing;
  final bool soft;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: soft ? c.accentSoft : c.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: soft ? c.accentSoft : c.hairline),
          ),
          child: Row(
            children: [
              Icon(icon, size: 22, color: c.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: t.bodyMedium!.copyWith(
                        fontWeight: FontWeight.w600,
                        color: soft ? c.accent : null,
                      ),
                    ),
                    Text(
                      body,
                      style: t.bodySmall!.copyWith(
                        color: danger ? c.danger : null,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                Icon(trailing, size: 18, color: c.muted),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Exam questions of every year, grouped by topic. Weak topics come first.
class TopicsTab extends ConsumerWidget {
  const TopicsTab({super.key, required this.subject});
  final SubjectDetail subject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final locked =
        !ref.watch(premiumActiveProvider) &&
        ref.watch(accessProvider).topicsPremium;
    final done = <String, TopicStat>{
      for (final s
          in ref.watch(gradeProgressProvider)?.subjects ??
              const <SubjectProgress>[])
        if (s.id == subject.id)
          for (final t in s.topics) t.topic: t,
    };
    if (subject.topics.isEmpty) {
      return EmptyState(
        icon: Icons.inbox_outlined,
        title: l.itemsEmpty,
        body: l.nothingYetBody,
      );
    }
    if (locked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          PremiumGate(title: l.topicsGateTitle, body: l.topicsGateBody),
          const SizedBox(height: 8),
          for (final t in subject.topics)
            _TopicRow(subject: subject, topic: t, percent: null, locked: true),
        ],
      );
    }
    bool weak(TopicSummary t) =>
        (done[t.name]?.percent ?? 100) < weakBelow * 100;
    final first = subject.topics.where(weak).toList()
      ..sort((a, b) => done[a.name]!.percent.compareTo(done[b.name]!.percent));
    final others = subject.topics.where((t) => !weak(t)).toList();
    Widget row(TopicSummary t) => _TopicRow(
      subject: subject,
      topic: t,
      percent: done[t.name]?.percent,
      locked: false,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (first.isNotEmpty) ...[
          SectionLabel(l.practiseFirst),
          for (final t in first) row(t),
        ],
        if (others.isNotEmpty) ...[
          SectionLabel(first.isEmpty ? l.topicsLabel : l.otherTopics),
          for (final t in others) row(t),
        ],
      ],
    );
  }
}

class _TopicRow extends ConsumerWidget {
  const _TopicRow({
    required this.subject,
    required this.topic,
    required this.percent,
    required this.locked,
  });
  final SubjectDetail subject;
  final TopicSummary topic;

  /// Right answers so far, or null when never tried.
  final int? percent;
  final bool locked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    return InkWell(
      onTap: () {
        if (!canStartQuiz(context, ref, isPremium: locked)) return;
        context.open(
          Uri(
            path: '/practice/${subject.id}',
            queryParameters: {'topic': topic.name},
          ).toString(),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    topic.name,
                    style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l.countQuestions(topic.questionCount),
                    style: t.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            if (percent case final p? when !locked) ...[
              Text(
                l.percentValue(p),
                style: t.bodySmall!.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p < weakBelow * 100 ? c.danger : c.accent,
                ),
              ),
              const SizedBox(width: 6),
            ],
            Icon(
              locked ? Icons.lock_outline : Icons.chevron_right,
              size: 18,
              color: c.muted,
            ),
          ],
        ),
      ),
    );
  }
}

bool _mistakesOpen(WidgetRef ref) =>
    ref.watch(authControllerProvider) is SignedIn &&
    (ref.watch(premiumActiveProvider) ||
        !ref.watch(accessProvider).mistakesPremium);

/// The questions behind the list. Null while they load.
List<QuizQuestion>? _mistakes(WidgetRef ref, int subjectId) {
  final ids = ref.watch(mistakesProvider(subjectId));
  if (ids.isEmpty) return const [];
  return ref
      .watch(subjectQuestionsProvider(subjectId))
      .whenData((q) => q.withIds(ids))
      .value;
}

/// Questions the student got wrong and has not got right since.
class MistakesTab extends ConsumerWidget {
  const MistakesTab({super.key, required this.subject});
  final SubjectDetail subject;

  /// More would only be a long way to the button.
  static const _shown = 20;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    if (ref.watch(authControllerProvider) is! SignedIn) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          Text(
            l.signInToMistakes,
            style: t.bodyMedium!.copyWith(color: c.muted),
          ),
          const SizedBox(height: 16),
          const GoogleButton(),
        ],
      );
    }
    if (!_mistakesOpen(ref)) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: PremiumGate(
          title: l.mistakesGateTitle,
          body: l.mistakesGateBody,
        ),
      );
    }
    final questions = _mistakes(ref, subject.id);
    if (questions == null) {
      return const SkeletonRows(lead: false);
    }
    if (questions.isEmpty) {
      // Some are there, but their exams are not on the phone and there is no internet.
      final waiting =
          ref.watch(mistakesProvider(subject.id)).isNotEmpty &&
          (ref.watch(subjectQuestionsProvider(subject.id)).value?.missing ??
                  0) >
              0;
      return waiting
          ? LoadError(
              message: l.noInternetBody,
              retryLabel: l.tryAgain,
              onRetry: () =>
                  ref.invalidate(subjectQuestionsProvider(subject.id)),
            )
          : EmptyState(
              icon: Icons.task_alt,
              title: l.mistakesEmpty,
              body: l.mistakesEmptyBody,
            );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 6),
          child: Text(l.mistakesHelp, style: t.bodySmall),
        ),
        for (final (i, q) in questions.take(_shown).indexed) ...[
          if (i > 0) const Divider(),
          QuestionRow(
            question: q,
            onTap: () =>
                context.open('/practice/${subject.id}?question=${q.id}'),
            trailing: Icon(Icons.chevron_right, size: 18, color: c.muted),
          ),
        ],
        if (questions.length > _shown)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              l.andMore(questions.length - _shown),
              style: t.bodySmall,
            ),
          ),
      ],
    );
  }
}

/// One question in My mistakes or Saved: its text, topic and exam.
class QuestionRow extends StatelessWidget {
  const QuestionRow({
    super.key,
    required this.question,
    required this.onTap,
    required this.trailing,
  });
  final QuizQuestion question;
  final VoidCallback onTap;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final q = question;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MathText(
                    q.prompt,
                    maxLines: 3,
                    style: t.bodyMedium!.copyWith(
                      fontWeight: FontWeight.w500,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [
                      ?q.topic,
                      if (q.year != null && q.number != null)
                        l.questionSource('${q.year}', q.number!),
                    ].join(' · '),
                    style: t.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing,
          ],
        ),
      ),
    );
  }
}

/// "Practise 14 questions", always in reach under the list.
class PractiseMistakesButton extends ConsumerWidget {
  const PractiseMistakesButton({super.key, required this.subject});
  final SubjectDetail subject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = _mistakesOpen(ref)
        ? _mistakes(ref, subject.id)?.length ?? 0
        : 0;
    if (count == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: FilledButton(
        onPressed: () => context.open('/practice/${subject.id}'),
        child: Text(AppLocalizations.of(context).practiseCount(count)),
      ),
    );
  }
}
