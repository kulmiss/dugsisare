import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/content_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../l10n/gen/app_localizations.dart';
import 'grade_controller.dart';

/// All grades in a sheet, the current one ticked.
Future<void> showGradeSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.ds.background,
  builder: (_) => const _GradeSheet(),
);

class _GradeSheet extends ConsumerWidget {
  const _GradeSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final catalog = ref.watch(visibleCatalogProvider).value;
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
        children: [
          Text(l.gradeQuestion, style: t.titleLarge),
          const SizedBox(height: 8),
          for (final g in catalog?.grades ?? const []) ...[
            ListTile(
              key: Key('grade-option-${g.id}'),
              contentPadding: EdgeInsets.zero,
              selected: g.id == catalog?.grade?.id,
              selectedColor: c.accent,
              title: Text(g.name),
              trailing: g.id == catalog?.grade?.id
                  ? Icon(Icons.check, color: c.accent, size: 20)
                  : null,
              onTap: () {
                ref.read(gradeChoiceProvider.notifier).pick(g.id);
                Navigator.of(context).pop();
              },
            ),
            const Divider(),
          ],
        ],
      ),
    );
  }
}

/// "Grade 12 ⌄": shows the grade on screen and opens the list. Hidden with one grade.
class GradeButton extends ConsumerWidget {
  const GradeButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(visibleCatalogProvider).value;
    final grade = catalog?.grade;
    if (grade == null || catalog!.grades.length < 2) return const SizedBox();
    final c = context.ds;
    return Semantics(
      button: true,
      label: AppLocalizations.of(context).gradeChange,
      child: InkWell(
        key: const Key('grade-button'),
        borderRadius: BorderRadius.circular(8),
        onTap: () => showGradeSheet(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                grade.name,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: c.accent,
                ),
              ),
              Icon(Icons.expand_more, size: 18, color: c.accent),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asked once on Home, until the student picks.
class GradeQuestionCard extends ConsumerWidget {
  const GradeQuestionCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(visibleCatalogProvider).value;
    if (catalog == null || !catalog.needsGrade) return const SizedBox();
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    return Padding(
      key: const Key('grade-question'),
      padding: const EdgeInsets.only(top: 18),
      child: Hairline(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l.gradeQuestion,
              style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Text(l.gradeQuestionBody, style: t.bodySmall),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in catalog.grades)
                  OutlinedButton(
                    key: Key('grade-chip-${g.id}'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      foregroundColor: c.text,
                    ),
                    onPressed: () =>
                        ref.read(gradeChoiceProvider.notifier).pick(g.id),
                    child: Text(g.name),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
