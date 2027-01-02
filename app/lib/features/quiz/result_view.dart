import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/format.dart';
import '../../core/widgets/math_text.dart';
import '../../l10n/gen/app_localizations.dart';
import '../invite/invite_cards.dart';
import '../progress/badge_widgets.dart';
import 'question_view.dart';
import 'quiz_engine.dart';
import 'save_button.dart';

/// Score, time, topics and what to fix, after an exam quiz.
class ResultView extends StatelessWidget {
  const ResultView({
    super.key,
    required this.label,
    required this.result,
    required this.isNewBest,
    required this.previous,
    required this.waiting,
    required this.onDone,
    this.title = '',
    this.onFix,
    this.fixLocked = false,
    this.badges = const [],
  });
  final String label;

  /// The exam, for a picture of the result to share.
  final String title;
  final QuizResult result;
  final bool isNewBest;

  /// The score of the last try, or null the first time.
  final int? previous;

  /// True when the score is still on the phone only.
  final bool waiting;
  final VoidCallback onDone;

  /// Opens My mistakes. Null hides it: nothing wrong, or switched off.
  final VoidCallback? onFix;
  final bool fixLocked;

  /// Keys of the badges this quiz earned.
  final List<String> badges;

  String _message(AppLocalizations l, List<TopicResult> topics) {
    final praise = isNewBest
        ? l.wellDoneBest
        : result.accuracyPercent >= 60
        ? l.resultGood
        : l.keepGoing;
    final weakest = topics.firstOrNull;
    return weakest == null || !weakest.isWeak || topics.length < 2
        ? praise
        : '$praise ${l.resultTopic(weakest.topic)}';
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final r = result;
    final topics = r.byTopic;
    final diff = previous == null ? null : r.correct - previous!;
    Widget stat(String v, String label, {Color? color}) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Very large text: smaller, not cut into "20" and "%".
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                v,
                style: t.titleLarge!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, style: t.bodySmall),
            ),
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SquareIconButton(icon: Icons.close, onTap: onDone),
          Expanded(
            // Everything scrolls: the summary alone can fill a phone held sideways.
            child: ListView(
              children: [
                const SizedBox(height: 20),
                Text(label, style: t.labelSmall),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '${r.correct}',
                      style: t.displayLarge!.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -2,
                      ),
                    ),
                    Text(
                      ' / ${r.total}',
                      style: t.headlineSmall!.copyWith(color: c.muted),
                    ),
                  ],
                ),
                Text(_message(l, topics), style: t.bodyLarge),
                if (waiting) ...[
                  const SizedBox(height: 4),
                  Text(l.sentLater, style: t.bodySmall),
                ],
                const SizedBox(height: 18),
                const Divider(),
                IntrinsicHeight(
                  child: Row(
                    children: [
                      stat('${r.accuracyPercent}%', l.score),
                      VerticalDivider(color: c.hairline, width: 24),
                      stat(formatClock(r.elapsed), l.time),
                      VerticalDivider(color: c.hairline, width: 24),
                      stat(
                        switch (diff) {
                          null => '–',
                          > 0 => '+$diff',
                          _ => '$diff',
                        },
                        l.sinceLastTry,
                        color: (diff ?? 0) > 0 ? c.accent : null,
                      ),
                    ],
                  ),
                ),
                const Divider(),
                if (badges.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  NewBadgesCard(keys: badges),
                ],
                if (topics.isNotEmpty) ...[
                  SectionLabel(l.byTopic),
                  for (final topic in topics) TopicBar(topic),
                ],
                if (onFix != null && r.wrong > 0) ...[
                  const SizedBox(height: 14),
                  Hairline(
                    key: const Key('to-fix'),
                    onTap: onFix,
                    child: Row(
                      children: [
                        Icon(Icons.replay, size: 20, color: c.accent),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l.toFix(r.wrong),
                                style: t.bodyMedium!.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(l.toFixBody, style: t.bodySmall),
                            ],
                          ),
                        ),
                        Icon(
                          fixLocked ? Icons.lock_outline : Icons.chevron_right,
                          size: 18,
                          color: c.muted,
                        ),
                      ],
                    ),
                  ),
                ],
                if (title.isNotEmpty && r.accuracyPercent >= 60)
                  ShareResultCard((
                    correct: r.correct,
                    total: r.total,
                    exam: title,
                  )),
                const SizedBox(height: 16),
              ],
            ),
          ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(onPressed: onDone, child: Text(l.done)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AnswersPage(result: r),
                    ),
                  ),
                  child: Text(l.seeAnswers, textAlign: TextAlign.center),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Calculus 6 / 11" with a bar. Red when the topic needs practice.
class TopicBar extends StatelessWidget {
  const TopicBar(this.topic, {super.key});
  final TopicResult topic;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final color = topic.isWeak ? c.danger : c.accent;
    final strong = t.bodySmall!.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w600,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(topic.topic, style: strong.copyWith(color: c.text)),
              ),
              const SizedBox(width: 12),
              Text(
                '${topic.correct} / ${topic.total}',
                style: strong.copyWith(color: color),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: topic.fraction,
              minHeight: 4,
              color: color,
              backgroundColor: c.hairline,
            ),
          ),
        ],
      ),
    );
  }
}

/// Every question of the quiz with the right answer. A tap shows how to solve it.
class AnswersPage extends StatefulWidget {
  const AnswersPage({super.key, required this.result});
  final QuizResult result;

  @override
  State<AnswersPage> createState() => _AnswersPageState();
}

class _AnswersPageState extends State<AnswersPage> {
  final _open = <int>{};

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final items = widget.result.items;
    // A mixed exam: each question says which exam it is from.
    final mixed = items.map((i) => i.question.year).toSet().length > 1;
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          // Built as they come on screen: 55 questions with formulas are a lot at once.
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            itemCount: items.length + 1,
            separatorBuilder: (_, i) =>
                i == 0 ? const SizedBox(height: 12) : const Divider(),
            itemBuilder: (context, i) => i == 0
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SquareIconButton(
                        icon: Icons.chevron_left,
                        onTap: () => context.pop(),
                      ),
                      const SizedBox(height: 18),
                      Text(l.allAnswers, style: t.headlineSmall),
                      const SizedBox(height: 4),
                      Text(
                        l.rightWrong(
                          widget.result.correct,
                          widget.result.wrong,
                        ),
                        style: t.bodySmall,
                      ),
                    ],
                  )
                : _row(context, items[i - 1], i, mixed: mixed),
          ),
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context,
    ResultItem item,
    int place, {
    required bool mixed,
  }) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final q = item.question;
    final right = keepTogether(q.options[q.correctIndex]);
    final chosen = item.chosen;
    final open = _open.contains(q.id);
    return InkWell(
      onTap: () => setState(() => open ? _open.remove(q.id) : _open.add(q.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                item.isCorrect ? Icons.check : Icons.close,
                size: 18,
                color: item.isCorrect ? c.accent : c.danger,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (mixed && q.year != null) ...[
                    Text(
                      q.number == null
                          ? '${q.year}'
                          : l.questionSource('${q.year}', q.number!),
                      style: t.bodySmall!.copyWith(
                        color: c.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                  ],
                  MathText(
                    '${mixed ? place : q.number ?? place}. ${q.prompt}',
                    style: t.bodyMedium!.copyWith(height: 1.45),
                  ),
                  const SizedBox(height: 4),
                  MathText(
                    item.isCorrect
                        ? l.answerIs(right)
                        : chosen == null
                        ? l.notAnswered(right)
                        : l.youChose(keepTogether(q.options[chosen]), right),
                    style: t.bodySmall,
                    // An English sentence, also when the answers are long and Arabic.
                    direction: TextDirection.ltr,
                  ),
                  if (open) Explanation(q),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              children: [
                Icon(
                  open ? Icons.expand_less : Icons.expand_more,
                  size: 18,
                  color: c.muted,
                ),
                SaveButton(q),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
