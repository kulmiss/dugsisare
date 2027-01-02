import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/models.dart';
import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../auth/sign_in_screen.dart';
import '../premium/premium_gate.dart';
import '../quiz/save_button.dart';
import '../quiz/saved_questions.dart';
import 'subject_tabs.dart';

/// Questions the student saved with the bookmark, until they take them out.
class SavedTab extends ConsumerStatefulWidget {
  const SavedTab({super.key, required this.subject});
  final SubjectDetail subject;

  @override
  ConsumerState<SavedTab> createState() => _SavedTabState();
}

class _SavedTabState extends ConsumerState<SavedTab> {
  /// Formulas take time to draw, so a long list comes in parts.
  static const _step = 20;
  int _shown = _step;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final id = widget.subject.id;
    if (ref.watch(authControllerProvider) is! SignedIn) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          Text(l.signInToSaved, style: t.bodyMedium!.copyWith(color: c.muted)),
          const SizedBox(height: 16),
          const GoogleButton(),
        ],
      );
    }
    if (!ref.watch(savedOpenProvider)) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: PremiumGate(title: l.savedGateTitle, body: l.savedGateBody),
      );
    }
    final list = ref.watch(savedListProvider(id)).value;
    if (list == null) return const SkeletonRows(lead: false);
    final questions = list.questions;
    if (questions.isEmpty && list.locked == 0) {
      return list.missing > 0
          ? LoadError(
              message: l.noInternetBody,
              retryLabel: l.tryAgain,
              onRetry: () => retrySaved(ref, id),
            )
          : EmptyState(
              icon: Icons.bookmark_border,
              title: l.savedEmpty,
              body: l.savedEmptyBody,
            );
    }
    Widget note(IconData icon, String text, VoidCallback onTap) => InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 18, color: c.muted),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: t.bodySmall)),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (questions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 6),
            child: Text(l.savedHelp, style: t.bodySmall),
          ),
        for (final (i, q) in questions.take(_shown).indexed) ...[
          if (i > 0) const Divider(),
          QuestionRow(
            key: ValueKey(q.id),
            question: q,
            onTap: () => context.open('/practice/$id?saved=1&question=${q.id}'),
            trailing: SaveButton(q, canUndo: true),
          ),
        ],
        if (questions.length > _shown)
          note(
            Icons.expand_more,
            l.andMore(questions.length - _shown),
            () => setState(() => _shown += _step),
          ),
        if (list.missing > 0)
          note(
            Icons.wifi_off_outlined,
            l.savedOffline(list.missing),
            () => retrySaved(ref, id),
          ),
        if (list.locked > 0)
          note(
            Icons.lock_outline,
            l.savedLocked(list.locked),
            () => context.open('/premium'),
          ),
      ],
    );
  }
}

/// "Practise 14 questions" under the list.
class PractiseSavedButton extends ConsumerWidget {
  const PractiseSavedButton({super.key, required this.subject});
  final SubjectDetail subject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(savedOpenProvider)) return const SizedBox.shrink();
    final count =
        ref.watch(savedListProvider(subject.id)).value?.questions.length ?? 0;
    if (count == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: FilledButton(
        onPressed: () => context.open('/practice/${subject.id}?saved=1'),
        child: Text(AppLocalizations.of(context).practiseCount(count)),
      ),
    );
  }
}
