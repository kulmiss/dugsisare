import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/content_repository.dart';
import '../../core/content/models.dart';
import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/fade_in.dart';
import '../../core/widgets/subject_icon.dart';
import '../../l10n/gen/app_localizations.dart';
import '../gate/feature_gate.dart';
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
          child: FadeIn(
            trigger: async.hasValue,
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
              _ => _loading(context),
            },
          ),
        ),
      ),
    );
  }

  /// The name and icon are known from the list, so the page is there from the first
  /// moment, with a way back, also when the internet is slow.
  Widget _loading(BuildContext context) {
    final known = ref
        .read(catalogProvider)
        .value
        ?.grades
        .expand((g) => g.subjects)
        .where((s) => s.id == widget.subjectId)
        .firstOrNull;
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      children: [
        ..._header(context, name: known?.name ?? '', icon: known?.icon),
        const Padding(
          padding: EdgeInsets.all(40),
          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
        ),
      ],
    );
  }

  List<Widget> _header(
    BuildContext context, {
    required String name,
    required String? icon,
  }) => [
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
    Align(
      alignment: Alignment.centerLeft,
      child: icon == null
          ? const SizedBox(height: 22)
          : Icon(subjectIcon(icon), size: 22, color: context.ds.text),
    ),
    const SizedBox(height: 10),
    Text(
      name,
      style: Theme.of(context).textTheme.headlineMedium,
      // Already big: larger still would split "Mathematics" on a small phone.
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5),
    ),
  ];

  Widget _body(
    BuildContext context,
    SubjectDetail s,
    AppLocalizations l,
    TextTheme t,
  ) {
    final f = ref.watch(featuresProvider);
    // Only the kinds the admin has switched on get a tab.
    final kinds = [
      if (f.exams) _Kind.exams,
      if (f.textbooks) _Kind.textbooks,
      if (f.quizzes) _Kind.quizzes,
    ];
    if (kinds.isEmpty) return const FeatureOffView(showBack: true);
    final kind = kinds[_tab.clamp(0, kinds.length - 1)];
    final tabs = [
      for (final k in kinds)
        switch (k) {
          _Kind.exams => l.tabExams,
          _Kind.textbooks => l.tabTextbooks,
          _Kind.quizzes => l.tabQuizzes,
        },
    ];
    final items = switch (kind) {
      _Kind.exams => s.exams,
      _Kind.textbooks => s.textbooks,
      _Kind.quizzes => <ContentItem>[],
    };
    return RefreshIndicator(
      onRefresh: () =>
          ref.read(subjectProvider(widget.subjectId).notifier).reload(),
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          ..._header(context, name: s.name, icon: s.icon),
          const SizedBox(height: 6),
          Text(
            subjectMetaText(
              l,
              f,
              exams: s.exams.length,
              books: s.textbooks.length,
              quizzes: s.quizzes.length,
            ),
            style: t.bodySmall,
          ),
          const SizedBox(height: 18),
          if (tabs.length > 1)
            TextTabs(
              labels: tabs,
              index: kinds.indexOf(kind),
              onChanged: (i) => setState(() => _tab = i),
            ),
          if (kind != _Kind.quizzes) ...[
            const SizedBox(height: 8),
            DownloadAllButton(
              items: [
                for (final i in items) ...[i, if (f.solutions) ?i.solution],
              ],
            ),
            if (items.isEmpty)
              EmptyState(
                icon: Icons.inbox_outlined,
                title: l.itemsEmpty,
                body: l.nothingYetBody,
              ),
            for (final (i, item) in items.indexed) ...[
              ItemRow(item: item),
              if (item.solution case final s? when f.solutions)
                SolutionButton(item: s),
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
      ),
    );
  }
}

enum _Kind { exams, textbooks, quizzes }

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
        context.open('/quiz/${quiz.id}', extra: subject.name);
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
