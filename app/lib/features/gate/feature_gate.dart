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

/// "4 exams · 1 book" on the Home grid, without what the admin switched off
/// and without what the subject does not have yet.
String subjectCardMetaText(
  AppLocalizations l,
  AppFeatures f, {
  required int exams,
  required int books,
}) => [
  if ((f.exams || f.quizzes) && exams > 0) l.countExams(exams),
  if (f.textbooks && books > 0) l.countBooks(books),
].join(' · ');
