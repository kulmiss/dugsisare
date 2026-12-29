import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/content_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/subject_icon.dart';
import '../../l10n/gen/app_localizations.dart';
import '../gate/feature_gate.dart';
import '../grade/grade_picker.dart';
import '../shell/app_shell.dart';

/// Every subject with what it holds.
class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final catalog = ref.watch(visibleCatalogProvider);
    final f = ref.watch(featuresProvider);
    return SafeArea(
      child: PhoneWidth(
        child: RefreshIndicator(
          onRefresh: () => ref.read(catalogProvider.notifier).reload(),
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              Row(
                children: [
                  Expanded(child: PageTitle(l.libraryTitle)),
                  const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: GradeButton(),
                  ),
                ],
              ),
              switch (catalog) {
                AsyncData(:final value) when value.subjects.isEmpty =>
                  EmptyState(
                    icon: Icons.inbox_outlined,
                    title: l.nothingYet,
                    body: l.nothingYetBody,
                  ),
                AsyncData(:final value) => Column(
                  children: [
                    for (final s in value.subjects) ...[
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          subjectIcon(s.icon),
                          color: context.ds.text,
                          size: 20,
                        ),
                        title: Text(
                          s.name,
                          style: t.bodyLarge!.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          subjectMetaText(
                            l,
                            f,
                            exams: s.examCount,
                            books: s.bookCount,
                            quizzes: s.quizCount,
                          ),
                          style: t.bodySmall,
                        ),
                        trailing: Icon(
                          Icons.chevron_right,
                          color: context.ds.muted,
                          size: 18,
                        ),
                        onTap: () => context.push('/subject/${s.id}'),
                      ),
                      const Divider(),
                    ],
                  ],
                ),
                AsyncError() => LoadError(
                  message: l.couldNotLoad,
                  retryLabel: l.tryAgain,
                  onRetry: () => ref.invalidate(catalogProvider),
                ),
                _ => const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              },
            ],
          ),
        ),
      ),
    );
  }
}
