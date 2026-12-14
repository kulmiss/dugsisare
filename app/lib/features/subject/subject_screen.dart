import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/content_repository.dart';
import '../../core/content/models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/subject_icon.dart';
import '../../l10n/gen/app_localizations.dart';
import '../premium/premium_access.dart';
import 'item_row.dart';
import 'open_item.dart';

class SubjectScreen extends ConsumerStatefulWidget {
  const SubjectScreen({super.key, required this.subjectId});
  final int subjectId;

  @override
  ConsumerState<SubjectScreen> createState() => _SubjectScreenState();
}

class _SubjectScreenState extends ConsumerState<SubjectScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final async = ref.watch(subjectProvider(widget.subjectId));
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: switch (async) {
            AsyncData(:final value) => _body(context, value, l, t),
            AsyncError() => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: SquareIconButton(
                    icon: Icons.chevron_left,
                    onTap: () => context.pop(),
                  ),
                ),
                LoadError(
                  message: l.couldNotLoad,
                  retryLabel: l.tryAgain,
                  onRetry: () =>
                      ref.invalidate(subjectProvider(widget.subjectId)),
                ),
              ],
            ),
            _ => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
          },
        ),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    SubjectDetail s,
    AppLocalizations l,
    TextTheme t,
  ) {
    final c = context.ds;
    final tabs = [l.tabExams, l.tabTextbooks, l.tabQuizzes];
    final items = switch (_tab) {
      0 => s.exams,
      1 => s.textbooks,
      _ => <ContentItem>[],
    };
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      children: [
        const SizedBox(height: 16),
        Row(
          children: [
            SquareIconButton(
              icon: Icons.chevron_left,
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onTap: () => context.pop(),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Icon(subjectIcon(s.icon), size: 22, color: c.text),
        const SizedBox(height: 10),
        Text(s.name, style: t.headlineMedium),
        const SizedBox(height: 6),
        Text(
          l.subjectMeta(s.exams.length, s.textbooks.length, s.quizzes.length),
          style: t.bodySmall,
        ),
        const SizedBox(height: 18),
        TextTabs(
          labels: tabs,
          index: _tab,
          onChanged: (i) => setState(() => _tab = i),
        ),
        if (_tab < 2) ...[
          const SizedBox(height: 8),
          DownloadAllButton(items: items),
          if (items.isEmpty)
            EmptyState(
              icon: Icons.inbox_outlined,
              title: l.itemsEmpty,
              body: l.nothingYetBody,
            ),
          for (final (i, item) in items.indexed) ...[
            ItemRow(item: item),
            if (i < items.length - 1) const Divider(),
          ],
        ] else ...[
          const SizedBox(height: 8),
          if (s.quizzes.isEmpty)
            EmptyState(
              icon: Icons.inbox_outlined,
              title: l.itemsEmpty,
              body: l.nothingYetBody,
            ),
          for (final q in s.quizzes) ...[
            _QuizRow(subject: s, quiz: q),
            const Divider(),
          ],
        ],
        const SizedBox(height: 24),
      ],
    );
  }
}

class _QuizRow extends ConsumerWidget {
  const _QuizRow({required this.subject, required this.quiz});
  final SubjectDetail subject;
  final QuizSummary quiz;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final locked = quiz.isPremium && !ref.watch(premiumActiveProvider);
    final meta = [
      l.questionsCount(quiz.questionCount),
      if (quiz.timeLimitMinutes != null) l.minutesCount(quiz.timeLimitMinutes!),
    ].join(' · ');
    return InkWell(
      onTap: () {
        if (!canStartQuiz(context, ref, isPremium: quiz.isPremium)) return;
        context.push('/quiz/${quiz.id}', extra: subject.name);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            const LeadBox(icon: Icons.check_circle_outline),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    quiz.title,
                    style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 3),
                  Text(meta, style: t.bodySmall),
                ],
              ),
            ),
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
