import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/content/content_repository.dart';
import '../../core/content/models.dart';
import '../../core/files/download_manager.dart';
import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/fade_in.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/gen/app_localizations.dart';
import '../gate/no_internet.dart';
import '../invite/invite_cards.dart';
import '../premium/premium_access.dart';
import '../quiz/quiz_store.dart';
import 'item_row.dart';
import 'open_item.dart';

/// "2 hours", "1 h 30 min" or "45 minutes".
String examTime(AppLocalizations l, int minutes) => minutes < 60
    ? l.minutesCount(minutes)
    : minutes % 60 == 0
    ? l.hoursCount(minutes ~/ 60)
    : l.hoursMinutes(minutes ~/ 60, minutes % 60);

/// One exam: its quiz (Practice and Exam mode) and its papers (the exam and the solutions).
class ExamScreen extends ConsumerWidget {
  const ExamScreen({super.key, required this.subjectId, required this.examId});
  final int subjectId;
  final int examId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final async = ref.watch(subjectProvider(subjectId));
    void retry() => ref.invalidate(subjectProvider(subjectId));
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: FadeIn(
            trigger: async.hasValue,
            child: switch (async) {
              AsyncData(:final value) => _body(context, ref, value),
              AsyncError(:final ApiException error) when error.isOffline =>
                NoInternetView(onRetry: retry),
              AsyncError() => _page(context, [
                LoadError(
                  message: l.couldNotLoad,
                  retryLabel: l.tryAgain,
                  onRetry: retry,
                ),
              ]),
              _ => _page(context, const [
                Padding(
                  padding: EdgeInsets.only(top: 24),
                  child: SkeletonCards(),
                ),
              ]),
            },
          ),
        ),
      ),
    );
  }

  Widget _page(BuildContext context, List<Widget> children, {Widget? share}) =>
      ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          const SizedBox(height: 16),
          Row(
            children: [
              SquareIconButton(
                icon: Icons.chevron_left,
                onTap: () =>
                    context.canPop() ? context.pop() : context.go('/home'),
              ),
              const Spacer(),
              ?share,
            ],
          ),
          ...children,
          const SizedBox(height: 24),
        ],
      );

  Widget _body(BuildContext context, WidgetRef ref, SubjectDetail subject) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final f = ref.watch(featuresProvider);
    final exam = subject.examsFor(f).where((e) => e.id == examId).firstOrNull;
    if (exam == null) {
      return _page(context, [
        EmptyState(
          icon: Icons.inbox_outlined,
          title: l.itemsEmpty,
          body: l.examGone,
        ),
      ]);
    }
    final quiz = f.quizzes ? exam.quiz : null;
    final premium = ref.watch(premiumActiveProvider);
    final locked = quiz != null && quiz.isPremium && !premium;
    final paper = f.exams && exam.hasPaper;
    final solution = f.solutions ? exam.solution : null;
    return _page(
      context,
      [
        const SizedBox(height: 24),
        Text(subject.name.toUpperCase(), style: t.labelSmall),
        const SizedBox(height: 4),
        Text(
          exam.year == null ? exam.title : l.nationalExam('${exam.year}'),
          style: t.headlineMedium,
          textScaler: MediaQuery.textScalerOf(context)
              .clamp(maxScaleFactor: 1.5),
        ),
        if (quiz != null) ...[
          const SizedBox(height: 6),
          Text(
            [
              l.countQuestions(quiz.questionCount),
              if (quiz.timeLimitMinutes case final m?) examTime(l, m),
            ].join(' · '),
            style: t.bodySmall,
          ),
          SectionLabel(locked ? l.sectionQuizPremium : l.sectionQuiz),
          ..._quiz(context, ref, quiz, locked: locked),
        ],
        if (paper || solution != null) ...[
          SectionLabel(l.sectionPapers),
          if (paper)
            PaperRow(
              item: exam,
              icon: Icons.description_outlined,
              title: l.readExam,
              body: l.readExamBody,
            ),
          if (paper && solution != null) const Divider(),
          if (solution != null)
            PaperRow(
              item: solution,
              icon: Icons.menu_book_outlined,
              title: l.solutions,
              body: l.solutionsBody,
            ),
        ],
      ],
      share: ShareExamButton(
        subjectId: subjectId,
        examId: examId,
        name: exam.year == null ? exam.title : '${subject.name} ${exam.year}',
      ),
    );
  }

  List<Widget> _quiz(
    BuildContext context,
    WidgetRef ref,
    QuizSummary quiz, {
    required bool locked,
  }) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final free = ref.watch(freeQuestionsProvider);
    // Watched, so the page is right again when the student comes back from the quiz.
    final saved = ref
        .watch(practiceStoreProvider)
        .where((p) => p.quizId == quiz.id)
        .firstOrNull;
    final scores = ref.watch(quizScoresProvider);
    final best = scores.examBest(quiz.id);
    final note = t.bodySmall!.copyWith(
      color: c.accent,
      fontWeight: FontWeight.w600,
    );
    void open(String mode) {
      final trial = mode == 'trial';
      if (!canStartQuiz(context, ref, isPremium: quiz.isPremium && !trial)) {
        return;
      }
      context.open('/quiz/${quiz.id}?mode=$mode');
    }

    final trial = locked && free > 0;
    return [
      ModeCard(
        key: const Key('mode-practice'),
        icon: Icons.task_alt,
        title: l.modePractice,
        body: l.practiceCardBody,
        locked: locked && !trial,
        onTap: () => open(trial ? 'trial' : 'practice'),
        extra: [
          if (trial)
            Text(
              scores.trialUsed(quiz.id) ? l.usedFree : l.tryFreeQuestions(free),
              style: note,
            )
          else if (!locked && saved != null) ...[
            Text(l.continueFrom(saved.at), style: note),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: saved.total == 0
                    ? 0
                    : saved.answers.length / saved.total,
                minHeight: 4,
                color: c.accent,
                backgroundColor: c.hairline,
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: 10),
      ModeCard(
        key: const Key('mode-exam'),
        icon: Icons.timer_outlined,
        title: l.examCard,
        body: switch (quiz.timeLimitMinutes) {
          final m? => l.examCardBody(quiz.questionCount, examTime(l, m)),
          _ => l.examCardBodyNoTime,
        },
        locked: locked,
        onTap: () => open('exam'),
        extra: [
          if (best != null && !locked)
            Text(l.bestScoreLong(best, quiz.questionCount), style: note),
        ],
      ),
    ];
  }
}

/// Practice or Exam mode on the page of an exam.
class ModeCard extends StatelessWidget {
  const ModeCard({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.locked,
    required this.onTap,
    this.extra = const [],
  });
  final IconData icon;
  final String title;
  final String body;
  final bool locked;
  final VoidCallback onTap;
  final List<Widget> extra;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    return Semantics(
      button: true,
      child: Hairline(
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 22, color: c.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: t.bodyLarge!.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(body, style: t.bodySmall),
                  if (extra.isNotEmpty) const SizedBox(height: 8),
                  ...extra,
                ],
              ),
            ),
            const SizedBox(width: 8),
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

/// "Read exam" or "Solutions": one PDF with its download. Same rules as every file.
class PaperRow extends ConsumerWidget {
  const PaperRow({
    super.key,
    required this.item,
    required this.icon,
    required this.title,
    required this.body,
  });
  final ContentItem item;
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final s = ref.watch(downloadManagerProvider.select((d) => d[item.key]));
    final locked = item.isPremium && !ref.watch(premiumActiveProvider);
    final (note, color) = downloadNote(context, s);
    return InkWell(
      onTap: () => openOrDownload(context, ref, item),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 22, color: c.text),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        title,
                        style: t.bodyMedium!.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (item.isNew) Tag(l.newTag),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    note ?? (locked ? l.premium : body),
                    style: t.bodySmall!.copyWith(color: color),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            StatusIcon(
              item: item,
              status: s?.status ?? DownloadStatus.none,
              progress: s?.progress ?? 0,
              locked: locked,
            ),
          ],
        ),
      ),
    );
  }
}
