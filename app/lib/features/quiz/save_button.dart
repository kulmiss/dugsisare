import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/storage/prefs.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/gen/app_localizations.dart';
import 'quiz_models.dart';
import 'saved_questions.dart';

/// The bookmark of a question. Nothing when this student cannot save questions.
class SaveButton extends ConsumerWidget {
  const SaveButton(this.question, {super.key, this.canUndo = false});
  final QuizQuestion question;

  /// In the list of saved questions, where a tap takes the question off the page.
  final bool canUndo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = question;
    // A question from an old copy does not say where it is from.
    if (q.quizId == 0 || q.subjectId == 0 || !ref.watch(savedOpenProvider)) {
      return const SizedBox.shrink();
    }
    final l = AppLocalizations.of(context);
    final c = context.ds;
    final saved = ref.watch(
      savedQuestionsProvider.select((list) => list.any((o) => o.id == q.id)),
    );
    return IconButton(
      key: Key('save-${q.id}'),
      tooltip: saved ? l.unsaveQuestion : l.saveQuestion,
      isSelected: saved,
      icon: Icon(
        saved ? Icons.bookmark : Icons.bookmark_border,
        size: 20,
        color: saved ? c.accent : c.muted,
      ),
      onPressed: () => _tap(context, ref, l, saved: !saved),
    );
  }

  /// "Next question" and "Practise" stay in reach.
  static const _aboveButton = EdgeInsets.fromLTRB(20, 0, 20, 88);

  void _tap(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l, {
    required bool saved,
  }) {
    HapticFeedback.selectionClick();
    final list = ref.read(savedQuestionsProvider.notifier);
    final SavedQuestion q = (
      id: question.id,
      quizId: question.quizId,
      subjectId: question.subjectId,
    );
    unawaited(list.set(q, saved: saved));
    final messenger = ScaffoldMessenger.of(context);
    if (canUndo && !saved) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            margin: _aboveButton,
            duration: const Duration(seconds: 4),
            persist: false,
            content: Text(l.savedRemoved),
            action: SnackBarAction(
              label: l.undo,
              onPressed: () => unawaited(list.set(q, saved: true)),
            ),
          ),
        );
    }
    if (!saved) return;
    // Only the first time: after that the student knows where they are.
    const key = 'saved_hint_seen';
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs.getBool(key) ?? false) return;
    unawaited(prefs.setBool(key, true));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: _aboveButton,
          duration: const Duration(seconds: 3),
          content: Text(l.savedFirst),
        ),
      );
  }
}
