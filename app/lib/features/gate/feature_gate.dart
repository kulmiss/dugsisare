import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/content_repository.dart';
import '../../core/content/models.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../l10n/gen/app_localizations.dart';

/// Shows [child] only while the admin has the feature switched on.
/// Otherwise a short "turned off for now" page, with a back button when [page] is true.
class FeatureGate extends ConsumerWidget {
  const FeatureGate({
    super.key,
    required this.isOn,
    required this.child,
    this.page = true,
  });

  final bool Function(AppFeatures f) isOn;
  final Widget child;

  /// True for a full screen opened on top (has a back button).
  final bool page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (isOn(ref.watch(featuresProvider))) return child;
    final off = FeatureOffView(showBack: page);
    return page ? Scaffold(body: SafeArea(child: off)) : SafeArea(child: off);
  }
}

class FeatureOffView extends StatelessWidget {
  const FeatureOffView({super.key, this.showBack = false});
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PhoneWidth(
      child: ListView(
        key: const Key('feature-off'),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          if (showBack) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                SquareIconButton(
                  icon: Icons.chevron_left,
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onTap: () =>
                      context.canPop() ? context.pop() : context.go('/home'),
                ),
              ],
            ),
          ],
          EmptyState(
            icon: Icons.pause_circle_outline,
            title: l.featureOffTitle,
            body: l.featureOffBody,
          ),
        ],
      ),
    );
  }
}

/// "3 exams · 1 book · 1 quiz", leaving out kinds the admin switched off.
String subjectMetaText(
  AppLocalizations l,
  AppFeatures f, {
  required int exams,
  required int books,
  required int quizzes,
}) => [
  if (f.exams) l.countExams(exams),
  if (f.textbooks) l.countBooks(books),
  if (f.quizzes) l.countQuizzes(quizzes),
].join(' · ');

/// "3 papers · 1 book" on the Home grid. Quizzes show only when papers and books are both off.
String subjectCardMetaText(
  AppLocalizations l,
  AppFeatures f, {
  required int exams,
  required int books,
  required int quizzes,
}) {
  final parts = [
    if (f.exams) l.countPapers(exams),
    if (f.textbooks) l.countBooks(books),
  ];
  if (parts.isEmpty && f.quizzes) parts.add(l.countQuizzes(quizzes));
  return parts.join(' · ');
}
