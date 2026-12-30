import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/analytics/analytics.dart';
import '../../core/api/api_client.dart';
import '../../core/content/content_repository.dart';
import '../../core/router/router.dart';
import '../../core/storage/prefs.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/fade_in.dart';
import '../../core/widgets/format.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../auth/sign_in_screen.dart';
import '../premium/premium_access.dart';
import '../progress/progress_repository.dart';
import '../rating/rating_prompt.dart';
import 'quiz_engine.dart';
import 'quiz_models.dart';

/// Best and last score per quiz and student, on this phone (phones are often shared).
class QuizScores {
  QuizScores(this._ref);
  final Ref _ref;
  String _key(String kind, int id) {
    final auth = _ref.read(authControllerProvider);
    return 'quiz_$kind:${auth is SignedIn ? auth.user.id : 0}:$id';
  }

  int? best(int id) =>
      _ref.read(sharedPreferencesProvider).getInt(_key('best', id));
  int? last(int id) =>
      _ref.read(sharedPreferencesProvider).getInt(_key('last', id));

  /// Saves and returns (isNewBest, previousLast).
  Future<(bool, int?)> record(int id, int score) async {
    final p = _ref.read(sharedPreferencesProvider);
    final prevBest = best(id);
    final prevLast = last(id);
    await p.setInt(_key('last', id), score);
    final isBest = prevBest == null || score > prevBest;
    if (isBest) await p.setInt(_key('best', id), score);
    return (isBest && prevBest != null, prevLast);
  }
}

final quizScoresProvider = Provider<QuizScores>(QuizScores.new);

/// Setup → questions → result, all in one screen so "Try again" is instant.
class QuizFlowScreen extends ConsumerStatefulWidget {
  const QuizFlowScreen({
    super.key,
    required this.quizId,
    required this.subjectName,
  });
  final int quizId;
  final String subjectName;

  @override
  ConsumerState<QuizFlowScreen> createState() => _QuizFlowScreenState();
}

class _QuizFlowScreenState extends ConsumerState<QuizFlowScreen> {
  QuizMode _mode = QuizMode.practice;
  bool _timer = true;
  QuizSession? _session;
  QuizResult? _result;
  bool _newBest = false;
  int? _prevLast;
  final _watch = Stopwatch();
  Timer? _tick;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  /// Which quizzes are started, finished or left. Never the score or the answers.
  Map<String, Object> _details() => {
    'quiz_id': '${widget.quizId}',
    'mode': _session!.mode.name,
  };

  void _start(QuizData quiz) {
    HapticFeedback.lightImpact();
    setState(() {
      _session = QuizSession(
        quiz,
        mode: _mode,
        timerOn: _timer && quiz.timeLimitMinutes != null,
      );
      _result = null;
      _watch
        ..reset()
        ..start();
    });
    ref.read(analyticsProvider).event('quiz_start', _details());
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      final s = _session;
      if (s == null || s.finished) return;
      final left = s.timeLeft(_watch.elapsed);
      if (left == Duration.zero) {
        s.finishNow();
        _finish();
      } else {
        setState(() {});
      }
    });
  }

  /// True from the first tap on Finish (or the timer running out) until the result shows,
  /// so a double tap cannot count the same quiz twice.
  bool _finishing = false;

  Future<void> _finish() async {
    if (_finishing || _result != null) return;
    _finishing = true;
    // Kept here: the student may leave the screen while scores are saved.
    final container = ProviderScope.containerOf(context, listen: false);
    _watch.stop();
    _tick?.cancel();
    final r = _session!.result(elapsed: _watch.elapsed);
    final (best, prev) = await container
        .read(quizScoresProvider)
        .record(widget.quizId, r.correct);
    HapticFeedback.mediumImpact();
    container.read(analyticsProvider).event('quiz_finish', _details());
    container.read(ratingPromptProvider).quizFinished();
    // Saved on the server for progress and streaks. Offline: kept and sent later.
    unawaited(_saveAttempt(container, _session!, r));
    _finishing = false;
    if (!mounted) return;
    setState(() {
      _result = r;
      _newBest = best;
      _prevLast = prev;
    });
  }

  static Future<void> _saveAttempt(
    ProviderContainer container,
    QuizSession s,
    QuizResult r,
  ) async {
    try {
      await container
          .read(progressRepositoryProvider)
          .recordAttempt(quizId: s.quiz.id, mode: s.mode, result: r);
    } catch (_) {
      // Never block the result screen.
    }
    container.invalidate(progressProvider);
    container.invalidate(studyPlanProvider);
  }

  Future<bool> _confirmLeave() async {
    if (_session == null || _result != null) return true;
    final l = AppLocalizations.of(context);
    final leave =
        await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(l.quitQuizTitle),
            content: Text(l.quitQuizBody),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(l.stay),
              ),
              TextButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text(l.leave),
              ),
            ],
          ),
        ) ??
        false;
    if (leave && mounted) {
      ref.read(analyticsProvider).event('quiz_leave', {
        ..._details(),
        'question': _session!.index + 1,
      });
    }
    return leave;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final async = ref.watch(quizProvider(widget.quizId));
    // A notification can open a quiz directly, so the sign-in and Premium rules
    // of the subject screen are checked here too (also for a copy saved offline).
    final signedIn = ref.watch(authControllerProvider) is SignedIn;
    final premiumOk = ref.watch(premiumActiveProvider);
    void reloadWhen(bool? before, bool now) {
      if (now && before != true && async.hasError) {
        ref.invalidate(quizProvider(widget.quizId));
      }
    }

    ref.listen(
      authControllerProvider,
      (p, n) => reloadWhen(p is SignedIn, n is SignedIn),
    );
    ref.listen(premiumActiveProvider, reloadWhen);
    final notStarted = _session == null && _result == null;
    return PopScope(
      canPop: _session == null || _result != null,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop && await _confirmLeave() && context.mounted) context.pop();
      },
      child: Scaffold(
        body: SafeArea(
          child: PhoneWidth(
            child: _stage(switch (async) {
              // A quiz in progress is never interrupted by the check in the background.
              _ when _result != null => _resultView(
                context,
                _session!.quiz,
                _result!,
                onAgain: () => switch (async) {
                  AsyncData(:final value)
                      when signedIn && (!value.isPremium || premiumOk) =>
                    _start(value),
                  // Refused meanwhile (signed out, Premium ended, quiz removed): say so.
                  _ => setState(() => _session = _result = null),
                },
              ),
              _ when _session != null => _questionView(context, _session!),
              _ when notStarted && !signedIn => _locked(
                context,
                premium: false,
              ),
              AsyncData(:final value)
                  when notStarted && value.isPremium && !premiumOk =>
                _locked(context, premium: true),
              // With Premium now (bought since), the old refusal falls through to "Try again".
              AsyncError(:final ApiException error)
                  when error.code == 'premium_required' && !premiumOk =>
                _locked(context, premium: true),
              AsyncData(:final value) => _setupView(context, value),
              AsyncError() => _withBack(
                LoadError(
                  message: l.couldNotLoad,
                  retryLabel: l.tryAgain,
                  onRetry: () => ref.invalidate(quizProvider(widget.quizId)),
                ),
              ),
              _ => _withBack(
                const Expanded(
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
            }, loading: async.isLoading),
          ),
        ),
      ),
    );
  }

  /// Loading can take long on slow internet, and some phones have no back button.
  Widget _withBack(Widget child) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: SquareIconButton(
          icon: Icons.chevron_left,
          onTap: () => context.canPop() ? context.pop() : context.go('/home'),
        ),
      ),
      child,
    ],
  );

  /// Loading, start page, questions and result fade into each other.
  Widget _stage(Widget child, {required bool loading}) => FadeIn(
    trigger: _result != null
        ? 'result'
        : _session != null
        ? 'questions'
        : loading
        ? 'loading'
        : 'start',
    child: child,
  );

  Widget _setupView(BuildContext context, QuizData quiz) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final best = ref.read(quizScoresProvider).best(quiz.id);
    final meta = [
      l.questionsCount(quiz.questions.length),
      if (quiz.timeLimitMinutes != null) l.minutesCount(quiz.timeLimitMinutes!),
      if (best != null) l.bestScore('$best/${quiz.questions.length}'),
    ].join('   ');
    Widget modeTile(QuizMode m, String title, String body) => InkWell(
      onTap: () => setState(() => _mode = m),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              _mode == m ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 20,
              color: _mode == m ? c.accent : c.muted,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(body, style: t.bodySmall),
                ],
              ),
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
          Expanded(
            child: ListView(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: SquareIconButton(
                    icon: Icons.chevron_left,
                    onTap: () => context.pop(),
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  widget.subjectName.isEmpty
                      ? l.quizLabelPlain
                      : l.quizLabel(widget.subjectName.toUpperCase()),
                  style: t.labelSmall,
                ),
                const SizedBox(height: 6),
                Text(quiz.title, style: t.headlineMedium),
                const SizedBox(height: 8),
                Text(meta, style: t.bodySmall),
                const SizedBox(height: 28),
                Text(l.mode, style: t.labelSmall),
                modeTile(QuizMode.practice, l.modePractice, l.modePracticeBody),
                const Divider(),
                modeTile(QuizMode.exam, l.modeExam, l.modeExamBody),
                const Divider(),
                if (quiz.timeLimitMinutes != null)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _timer,
                    onChanged: (v) => setState(() => _timer = v),
                    title: Text(
                      l.timer,
                      style: t.bodyMedium!.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      l.minutesCount(quiz.timeLimitMinutes!),
                      style: t.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: quiz.questions.isEmpty ? null : () => _start(quiz),
            child: Text(l.startQuiz),
          ),
        ],
      ),
    );
  }

  /// Shown instead of the quiz when the student must sign in or needs Premium.
  Widget _locked(BuildContext context, {required bool premium}) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    return Padding(
      key: Key(premium ? 'quiz-premium-required' : 'quiz-sign-in-required'),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SquareIconButton(
            icon: Icons.chevron_left,
            onTap: () => context.canPop() ? context.pop() : context.go('/home'),
          ),
          const Spacer(),
          Icon(Icons.lock_outline, color: c.muted),
          const SizedBox(height: 12),
          Text(
            premium ? l.quizPremiumRequired : l.signInToQuiz,
            style: t.titleLarge!.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 20),
          if (premium)
            FilledButton(
              onPressed: () => context.open('/premium'),
              child: Text(l.premiumTitle),
            )
          else
            const GoogleButton(),
          const Spacer(),
        ],
      ),
    );
  }

  Widget _questionView(BuildContext context, QuizSession s) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final q = s.current;
    final left = s.timeLeft(_watch.elapsed);
    final chosen = s.answers[s.index];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SquareIconButton(
                icon: Icons.close,
                onTap: () async {
                  if (await _confirmLeave() && context.mounted) context.pop();
                },
              ),
              Expanded(
                child: Center(
                  child: Text(
                    '${s.index + 1} / ${s.quiz.questions.length}',
                    style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              ConstrainedBox(
                // As wide as the close button, and wider for "179:59" or large text.
                constraints: const BoxConstraints(minWidth: 40),
                child: Text(
                  left == null ? '' : formatClock(left),
                  textAlign: TextAlign.right,
                  softWrap: false,
                  style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LinearProgressIndicator(
            value: (s.index + 1) / s.quiz.questions.length,
            minHeight: 2,
            color: c.accent,
            backgroundColor: c.hairline,
          ),
          const SizedBox(height: 28),
          Text(
            '${s.quiz.title.toUpperCase()} · ${s.mode == QuizMode.practice ? l.practiceLabel : l.examLabel}',
            style: t.labelSmall,
          ),
          const SizedBox(height: 8),
          Expanded(
            child: FadeIn(
              trigger: s.index,
              from: const Offset(0.06, 0),
              child: ListView(
                // The question scrolls with its answers: a long one would otherwise push
                // them off a small phone. A new key starts each question at the top.
                key: ValueKey(s.index),
                children: [
                  // Long exam questions use smaller text, so the answers are near.
                  ContentText(
                    q.prompt,
                    style: q.prompt.length > 140
                        ? t.titleMedium!.copyWith(height: 1.4)
                        : t.headlineSmall,
                  ),
                  const SizedBox(height: 24),
                  for (final (i, option) in q.options.indexed) ...[
                    _OptionTile(
                      letter: String.fromCharCode(65 + i),
                      text: option,
                      state: switch ((
                        s.revealed,
                        chosen == i,
                        i == q.correctIndex,
                      )) {
                        (true, true, true) ||
                        (true, false, true) => _OptionState.right,
                        (true, true, false) => _OptionState.wrong,
                        (false, true, _) => _OptionState.chosen,
                        _ => _OptionState.idle,
                      },
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => s.choose(i));
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (s.revealed) ...[
                    const SizedBox(height: 8),
                    const Divider(),
                    const SizedBox(height: 12),
                    Text(
                      chosen == q.correctIndex ? l.correct : l.notQuite,
                      style: t.bodyMedium!.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (q.explanation != null) ...[
                      const SizedBox(height: 4),
                      ContentText(
                        q.explanation!,
                        style: t.bodySmall!.copyWith(height: 1.5),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
          FilledButton(
            onPressed: s.canGoNext
                ? () {
                    if (s.isLast) {
                      s.next();
                      _finish();
                    } else {
                      setState(s.next);
                    }
                  }
                : null,
            child: Text(s.isLast ? l.finish : l.nextQuestion),
          ),
        ],
      ),
    );
  }

  Widget _resultView(
    BuildContext context,
    QuizData quiz,
    QuizResult r, {
    required VoidCallback onAgain,
  }) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final message = _newBest
        ? l.wellDoneBest
        : (r.accuracyPercent >= 60 ? l.wellDone : l.keepGoing);
    final delta = _prevLast == null
        ? '–'
        : '${r.correct - _prevLast! >= 0 ? '+' : ''}${r.correct - _prevLast!}';
    Widget stat(String v, String label) => Expanded(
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
                style: t.titleLarge!.copyWith(fontWeight: FontWeight.w700),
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
          SquareIconButton(icon: Icons.close, onTap: () => context.pop()),
          Expanded(
            // Everything scrolls: the summary alone can fill a phone held sideways.
            child: ListView(
              children: [
                const SizedBox(height: 28),
                Text(
                  '${quiz.title.toUpperCase()} · ${_session!.mode == QuizMode.practice ? l.practiceLabel : l.examLabel}',
                  style: t.labelSmall,
                ),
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
                Text(message, style: t.bodyLarge),
                const SizedBox(height: 18),
                const Divider(),
                IntrinsicHeight(
                  child: Row(
                    children: [
                      stat('${r.accuracyPercent}%', l.accuracy),
                      VerticalDivider(color: c.hairline, width: 24),
                      stat(formatClock(r.elapsed), l.time),
                      VerticalDivider(color: c.hairline, width: 24),
                      stat(delta, l.sinceLastTry),
                    ],
                  ),
                ),
                const Divider(),
                const SizedBox(height: 16),
                Text(l.answers, style: t.labelSmall),
                for (final (item, right) in r.items.map(
                  (i) => (
                    i,
                    keepTogether(i.question.options[i.question.correctIndex]),
                  ),
                )) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          item.isCorrect ? Icons.check : Icons.close,
                          size: 16,
                          color: item.isCorrect ? c.accent : c.danger,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ContentText(
                                item.question.prompt,
                                style: t.bodyMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.isCorrect
                                    ? right
                                    : item.chosen == null
                                    ? l.notAnswered(right)
                                    : l.youChose(
                                        keepTogether(
                                          item.question.options[item.chosen!],
                                        ),
                                        right,
                                      ),
                                style: t.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => context.pop(),
                  child: Text(l.done),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: onAgain,
                  child: Text(l.tryAgain),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _OptionState { idle, chosen, right, wrong }

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.letter,
    required this.text,
    required this.state,
    required this.onTap,
  });
  final String letter;
  final String text;
  final _OptionState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final (bg, border, lead) = switch (state) {
      _OptionState.right => (
        c.accentSoft,
        c.accent,
        Icon(Icons.check, size: 16, color: c.accent),
      ),
      _OptionState.wrong => (
        c.dangerSoft,
        c.danger,
        Icon(Icons.close, size: 16, color: c.danger),
      ),
      _OptionState.chosen => (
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
      _OptionState.idle => (
        c.surface,
        c.hairline,
        Text(letter, style: TextStyle(fontSize: 12, color: c.muted)),
      ),
    };
    return Semantics(
      button: true,
      selected: state != _OptionState.idle,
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
                child: ContentText(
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
