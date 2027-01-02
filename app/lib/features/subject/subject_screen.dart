import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/content/content_repository.dart';
import '../../core/content/models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/fade_in.dart';
import '../../core/widgets/subject_icon.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/gen/app_localizations.dart';
import '../gate/feature_gate.dart';
import '../gate/no_internet.dart';
import '../premium/premium_access.dart';
import '../quiz/mistakes.dart';
import '../quiz/offline_subjects.dart';
import '../quiz/saved_questions.dart';
import 'saved_tab.dart';
import 'item_row.dart';
import 'subject_tabs.dart';

/// The tabs of a subject. The name is also what "?tab=" in the address says.
enum SubjectTab { exams, topics, mistakes, saved, textbooks }

class SubjectScreen extends ConsumerStatefulWidget {
  const SubjectScreen({super.key, required this.subjectId, this.tab});
  final int subjectId;

  /// The tab to start with. Null: the first one.
  final SubjectTab? tab;

  @override
  ConsumerState<SubjectScreen> createState() => _SubjectScreenState();
}

class _SubjectScreenState extends ConsumerState<SubjectScreen> {
  late SubjectTab? _tab = widget.tab;

  @override
  void initState() {
    super.initState();
    if (_tab == SubjectTab.mistakes) _refreshMistakes();
  }

  void _refreshMistakes() => Future.microtask(() {
    if (!mounted) return;
    final premium = ref.read(premiumActiveProvider);
    if (!premium && ref.read(accessProvider).mistakesPremium) return;
    ref.read(mistakesProvider(widget.subjectId).notifier).refresh();
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final async = ref.watch(subjectProvider(widget.subjectId));
    // A saved subject stays complete: a new exam is fetched when the page is opened.
    ref.listen(subjectProvider(widget.subjectId), (_, now) {
      final premium = ref.read(premiumActiveProvider);
      if (now case AsyncData(:final value)
          when premium || !ref.read(accessProvider).offlinePremium) {
        ref
            .read(offlineSubjectsProvider.notifier)
            .topUp(value, premium: premium);
      }
    });
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: FadeIn(
            trigger: async.hasValue,
            child: switch (async) {
              AsyncData(:final value) => _body(context, value, l, t),
              AsyncError(:final ApiException error) when error.isOffline =>
                NoInternetView(
                  onRetry: () =>
                      ref.invalidate(subjectProvider(widget.subjectId)),
                ),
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
        const Padding(padding: EdgeInsets.only(top: 32), child: SkeletonRows()),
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
          : Icon(subjectIcon(icon, name), size: 22, color: context.ds.text),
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
    final exams = s.examsFor(f);
    final hasQuizzes = f.quizzes && s.quizzes.isNotEmpty;
    final hasBooks = f.textbooks && s.textbooks.isNotEmpty;
    final examsOn = f.exams || f.quizzes;
    // Only what the admin has switched on, and the subject has, gets a tab. Topics, My mistakes
    // and Saved come from the exam questions, so a subject without any has none of them. An empty subject keeps
    // one tab, which says that there is nothing yet.
    final tabs = [
      if (examsOn && (exams.isNotEmpty || !hasBooks)) SubjectTab.exams,
      if (f.topics && hasQuizzes) SubjectTab.topics,
      if (f.mistakes && hasQuizzes) SubjectTab.mistakes,
      if (f.savedQuestions && hasQuizzes) SubjectTab.saved,
      if (hasBooks || f.textbooks && !examsOn) SubjectTab.textbooks,
    ];
    if (tabs.isEmpty) return const FeatureOffView(showBack: true);
    final tab = tabs.contains(_tab) ? _tab! : tabs.first;
    final counts = [
      if (exams.isNotEmpty) l.countExams(exams.length),
      if (hasQuizzes) l.countQuestions(s.questionCount),
      if (hasBooks) l.countBooks(s.textbooks.length),
    ];
    final list = RefreshIndicator(
      onRefresh: () =>
          ref.read(subjectProvider(widget.subjectId).notifier).reload(),
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          ..._header(context, name: s.name, icon: s.icon),
          if (counts.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(counts.join(' · '), style: t.bodySmall),
          ],
          if (f.offlineQuizzes && hasQuizzes) ...[
            const SizedBox(height: 14),
            OfflineCard(subject: s),
          ],
          const SizedBox(height: 14),
          if (tabs.length > 1)
            TextTabs(
              labels: [
                for (final k in tabs)
                  switch (k) {
                    SubjectTab.exams => l.tabExams,
                    SubjectTab.topics => l.tabTopics,
                    SubjectTab.mistakes => l.tabMistakes,
                    SubjectTab.saved => l.tabSaved,
                    SubjectTab.textbooks => l.tabTextbooks,
                  },
              ],
              index: tabs.indexOf(tab),
              onChanged: (i) {
                setState(() => _tab = tabs[i]);
                if (tabs[i] == SubjectTab.mistakes) _refreshMistakes();
                if (tabs[i] == SubjectTab.saved) {
                  ref.read(savedQuestionsProvider.notifier).sync();
                }
              },
            ),
          const SizedBox(height: 8),
          ...switch (tab) {
            SubjectTab.exams => _exams(l, f, s, exams),
            SubjectTab.topics => [TopicsTab(subject: s)],
            SubjectTab.mistakes => [MistakesTab(subject: s)],
            SubjectTab.saved => [SavedTab(subject: s)],
            SubjectTab.textbooks => _textbooks(l, s),
          },
          const SizedBox(height: 24),
        ],
      ),
    );
    return Column(
      children: [
        Expanded(child: list),
        if (tab == SubjectTab.mistakes) PractiseMistakesButton(subject: s),
        if (tab == SubjectTab.saved) PractiseSavedButton(subject: s),
      ],
    );
  }

  List<Widget> _exams(
    AppLocalizations l,
    AppFeatures f,
    SubjectDetail s,
    List<ContentItem> exams,
  ) => [
    MixedExamCard(subject: s),
    if (exams.isEmpty) _empty(l),
    for (final (i, e) in exams.indexed) ...[
      if (i > 0) const Divider(),
      ExamRow(exam: e),
    ],
    PremiumOffer(exams: exams),
    const SizedBox(height: 12),
    DownloadAllButton(
      pdfsOnly: true,
      items: [
        for (final e in exams) ...[
          if (f.exams && e.hasPaper) e,
          if (f.solutions) ?e.solution,
        ],
      ],
    ),
  ];

  List<Widget> _textbooks(AppLocalizations l, SubjectDetail s) => [
    DownloadAllButton(items: s.textbooks),
    if (s.textbooks.isEmpty) _empty(l),
    for (final (i, book) in s.textbooks.indexed) ...[
      if (i > 0) const Divider(),
      ItemRow(item: book),
    ],
  ];

  Widget _empty(AppLocalizations l) => EmptyState(
    icon: Icons.inbox_outlined,
    title: l.itemsEmpty,
    body: l.nothingYetBody,
  );
}
