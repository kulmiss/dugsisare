import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/fade_in.dart';
import '../../core/widgets/format.dart';
import '../../core/widgets/math_text.dart';
import '../../l10n/gen/app_localizations.dart';
import 'question_picture.dart';
import 'quiz_engine.dart';
import 'quiz_models.dart';
import 'report_sheet.dart';
import 'save_button.dart';
import 'your_answers.dart';

/// "A", "B"… for an answer.
String optionLetter(int i) => String.fromCharCode(65 + i);

/// One question with its answers. The same page for Practice, Exam mode, the free
/// questions, Topics, My mistakes and Saved questions.
class QuestionView extends ConsumerStatefulWidget {
  const QuestionView({
    super.key,
    required this.session,
    required this.label,
    required this.onChoose,
    required this.onNext,
    required this.onClose,
    required this.onBack,
    required this.onOpen,
    this.timeLeft,
    this.tag,
    this.lastLabel,
  });
  final QuizSession session;

  /// Small line above the question: the exam, or the topic and year.
  final String label;
  final ValueChanged<int> onChoose;
  final VoidCallback onNext;
  final VoidCallback onClose;
  final VoidCallback onBack;

  /// Another question, picked from the list of answers.
  final ValueChanged<int> onOpen;
  final Duration? timeLeft;

  /// "Free question 3 of 10".
  final String? tag;

  /// The button under the last question.
  final String? lastLabel;

  @override
  ConsumerState<QuestionView> createState() => _QuestionViewState();
}

class _QuestionViewState extends ConsumerState<QuestionView> {
  /// The open list of answers.
  Route<int>? _list;

  Future<void> _openList() async {
    if (_list != null) return;
    final route = _list = MaterialPageRoute<int>(
      builder: (_) => YourAnswersPage(
        session: widget.session,
        timeLeft: () => widget.timeLeft,
      ),
    );
    final picked = await Navigator.of(context).push(route);
    _list = null;
    if (mounted && picked != null) widget.onOpen(picked);
  }

  @override
  void dispose() {
    // Time is up: the result must not stay behind the list.
    if (_list case final route?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final QuestionView(
      :label,
      :onChoose,
      :onNext,
      :onClose,
      :onBack,
      :timeLeft,
      :tag,
      :lastLabel,
    ) = widget;
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final s = widget.session;
    final q = s.current;
    final chosen = s.answers[s.index];
    final strong = t.bodyMedium!.copyWith(fontWeight: FontWeight.w600);
    final image = q.image;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SquareIconButton(icon: Icons.close, onTap: onClose),
                ),
              ),
              const SizedBox(width: 8),
              Column(
                children: [
                  Text('${s.index + 1} / ${s.quiz.total}', style: strong),
                  if (timeLeft != null)
                    Text(
                      formatClock(timeLeft),
                      style: t.bodySmall!.copyWith(fontWeight: FontWeight.w600),
                    ),
                ],
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  // Nothing to look back at in a single question.
                  child: s.answers.length > 1
                      ? _AnswersButton(onTap: _openList)
                      : const SizedBox(height: 40),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LinearProgressIndicator(
            value: (s.index + 1) / s.quiz.total,
            minHeight: 2,
            color: c.accent,
            backgroundColor: c.hairline,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: Text(label, style: t.labelSmall)),
              // Also in Exam mode: it says nothing about the answer.
              SaveButton(q),
              IconButton(
                key: const Key('report'),
                tooltip: l.reportTitle,
                icon: Icon(Icons.flag_outlined, size: 20, color: c.muted),
                onPressed: () => showReportSheet(context, ref, q.id),
              ),
            ],
          ),
          Expanded(
            child: FadeIn(
              trigger: s.index,
              from: const Offset(0.06, 0),
              child: ListView(
                // The question scrolls with its answers: a long one would otherwise push
                // them off a small phone. A new key starts each question at the top.
                key: ValueKey(s.index),
                children: [
                  if (tag case final text?) ...[
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Tag(text),
                    ),
                    const SizedBox(height: 8),
                  ],
                  // Long exam questions use smaller text, so the answers are near.
                  MathText(
                    q.prompt,
                    style: q.prompt.length > 140
                        ? t.titleMedium!.copyWith(height: 1.5)
                        : t.titleLarge!.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                            height: 1.45,
                          ),
                  ),
                  if (image != null) ...[
                    const SizedBox(height: 16),
                    QuestionPicture(image, key: ValueKey(image.sha256)),
                  ],
                  const SizedBox(height: 20),
                  for (final (i, option) in q.options.indexed) ...[
                    OptionTile(
                      letter: optionLetter(i),
                      text: option,
                      state: switch ((
                        s.revealed,
                        chosen == i,
                        i == q.correctIndex,
                      )) {
                        (true, _, true) => OptionState.right,
                        (true, true, false) => OptionState.wrong,
                        (false, true, _) => OptionState.chosen,
                        _ => OptionState.idle,
                      },
                      onTap: () {
                        if (s.revealed) return;
                        HapticFeedback.selectionClick();
                        onChoose(i);
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (s.revealed) ...[
                    const SizedBox(height: 8),
                    const Divider(),
                    const SizedBox(height: 12),
                    Text(
                      chosen == q.correctIndex
                          ? l.correctDot
                          : l.notQuiteAnswer(optionLetter(q.correctIndex)),
                      style: t.bodyMedium!.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Explanation(q),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
          Row(
            children: [
              if (s.canGoBack) ...[
                Expanded(
                  child: OutlinedButton(onPressed: onBack, child: Text(l.back)),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: FilledButton(
                  onPressed: s.canGoNext ? onNext : null,
                  child: Text(
                    s.isLast ? lastLabel ?? l.finish : l.nextQuestion,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Opens the list of answers.
class _AnswersButton extends StatelessWidget {
  const _AnswersButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        key: const Key('your-answers'),
        onTap: onTap,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.hairline),
            color: c.surface,
          ),
          // Large text: smaller, not cut off.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                Icon(Icons.grid_view_outlined, size: 16, color: c.text),
                const SizedBox(width: 6),
                Text(
                  AppLocalizations.of(context).answersButton,
                  style: Theme.of(context).textTheme.bodySmall!
                      .copyWith(color: c.text, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// How to solve the question, in numbered steps.
class Explanation extends StatelessWidget {
  const Explanation(this.question, {super.key});
  final QuizQuestion question;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final text = t.bodyMedium!.copyWith(height: 1.55);
    final steps = question.steps;
    if (steps.isEmpty) {
      return question.explanation == null
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(top: 4),
              child: MathText(question.explanation!, style: text),
            );
    }
    return Column(
      children: [
        for (final (i, step) in steps.indexed)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${i + 1}',
                    semanticsLabel: AppLocalizations.of(context)
                        .stepLabel(i + 1),
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: c.accent,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: MathText(step, style: text)),
              ],
            ),
          ),
      ],
    );
  }
}

enum OptionState { idle, chosen, right, wrong }

class OptionTile extends StatelessWidget {
  const OptionTile({
    super.key,
    required this.letter,
    required this.text,
    required this.state,
    required this.onTap,
  });
  final String letter;
  final String text;
  final OptionState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final (bg, border, lead) = switch (state) {
      OptionState.right => (
        c.accentSoft,
        c.accent,
        Icon(Icons.check, size: 16, color: c.accent),
      ),
      OptionState.wrong => (
        c.dangerSoft,
        c.danger,
        Icon(Icons.close, size: 16, color: c.danger),
      ),
      OptionState.chosen => (
        c.accentSoft,
        c.accent,
        Text(
          letter,
          style: TextStyle(
            fontSize: 12,
            color: c.accent,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      OptionState.idle => (
        c.surface,
        c.hairline,
        Text(letter, style: TextStyle(fontSize: 12, color: c.muted)),
      ),
    };
    return Semantics(
      button: true,
      selected: state != OptionState.idle,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              SizedBox(width: 22, child: lead),
              const SizedBox(width: 10),
              Expanded(
                child: MathText(
                  text,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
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
