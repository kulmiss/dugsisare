import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/format.dart';
import '../../l10n/gen/app_localizations.dart';
import 'question_view.dart' show optionLetter;
import 'quiz_engine.dart';

/// Every question of a quiz that is still going on, with the answer the student chose.
/// Exam mode says nothing about right or wrong. Closes with the question to open.
class YourAnswersPage extends StatefulWidget {
  const YourAnswersPage({
    super.key,
    required this.session,
    required this.timeLeft,
  });
  final QuizSession session;

  /// The clock goes on behind this page. Null without a timer.
  final Duration? Function() timeLeft;

  @override
  State<YourAnswersPage> createState() => _YourAnswersPageState();
}

class _YourAnswersPageState extends State<YourAnswersPage> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    if (widget.timeLeft() == null) return;
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final s = widget.session;
    final scale = MediaQuery.textScalerOf(context);
    final timeLeft = widget.timeLeft();
    final shows = s.mode.showsAnswers;
    final left = s.answers.length - s.answered;
    final right = [
      for (final (i, q) in s.quiz.questions.indexed)
        if (s.answers[i] == q.correctIndex) i,
    ].length;
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Row(
                  children: [
                    SquareIconButton(
                      icon: Icons.chevron_left,
                      onTap: () => Navigator.pop(context),
                    ),
                    Expanded(
                      child: Text(
                        timeLeft == null ? '' : formatClock(timeLeft),
                        textAlign: TextAlign.end,
                        style: t.bodyMedium!.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l.yourAnswers, style: t.headlineSmall),
                            const SizedBox(height: 4),
                            Text(
                              shows
                                  ? l.rightWrongLeft(
                                      right,
                                      s.answered - right,
                                      left,
                                    )
                                  : l.answeredLeft(s.answered, left),
                              style: t.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      sliver: SliverGrid.builder(
                        itemCount: s.answers.length,
                        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                          // Seven beside each other on most phones.
                          maxCrossAxisExtent: scale.scale(44),
                          mainAxisExtent: scale.scale(54),
                          mainAxisSpacing: 7,
                          crossAxisSpacing: 7,
                        ),
                        itemBuilder: (_, i) => _Cell(
                          key: Key('answer-${i + 1}'),
                          session: s,
                          index: i,
                          onTap: () => Navigator.pop(context, i),
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                      sliver: SliverToBoxAdapter(
                        child: Text(
                          shows ? l.yourAnswersHint : l.yourAnswersExamHint,
                          style: t.bodySmall,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, s.stoppedAt),
                    child: Text(
                      l.goToQuestion(s.stoppedAt + 1),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "12" with "✓ B" under it. Only the letter in Exam mode.
class _Cell extends StatelessWidget {
  const _Cell({
    super.key,
    required this.session,
    required this.index,
    required this.onTap,
  });
  final QuizSession session;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.ds;
    final chosen = session.answers[index];
    final canOpen = session.canOpen(index);
    // Null in Exam mode: not told before the end.
    final right = chosen == null || !session.mode.showsAnswers
        ? null
        : chosen == session.quiz.questions[index].correctIndex;
    final color = right == false ? c.danger : c.accent;
    final (fill, border) = switch ((chosen, right)) {
      (null, _) when canOpen => (c.surface, c.accent),
      (null, _) => (c.background, c.hairline),
      (_, false) => (c.dangerSoft, c.dangerSoft),
      _ => (c.accentSoft, c.accentSoft),
    };
    final number = index + 1;
    return Semantics(
      container: true,
      button: canOpen,
      excludeSemantics: true,
      onTap: canOpen ? onTap : null,
      label: chosen == null
          ? l.cellOpen(number)
          : [
              l.cellChose(number, optionLetter(chosen)),
              if (right != null) right ? l.cellRight : l.cellWrong,
            ].join(' '),
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: border,
              width: chosen == null && canOpen ? 2 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: canOpen ? onTap : null,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  children: [
                    Text(
                      '$number',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: canOpen ? FontWeight.w700 : FontWeight.w500,
                        color: canOpen ? c.text : c.muted,
                      ),
                    ),
                    if (chosen != null)
                      Row(
                        children: [
                          if (right != null) ...[
                            Icon(
                              right ? Icons.check : Icons.close,
                              size: 11,
                              color: color,
                            ),
                            const SizedBox(width: 2),
                          ],
                          Text(
                            optionLetter(chosen),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: color,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
