import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/analytics/analytics.dart';
import '../../core/api/api_client.dart';
import '../../core/content/content_repository.dart';
import '../../core/content/models.dart';
import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/fade_in.dart';
import '../../core/widgets/format.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../auth/sign_in_screen.dart';
import '../gate/no_internet.dart';
import '../invite/invites.dart';
import '../premium/premium_access.dart';
import '../progress/progress_repository.dart';
import '../rating/rating_prompt.dart';
import 'mistakes.dart';
import 'question_view.dart';
import 'quiz_content.dart';
import 'quiz_engine.dart';
import 'quiz_models.dart';
import 'quiz_store.dart';
import 'result_view.dart';

/// Sends a finished quiz or mixed exam, or keeps it for later. "sent" is true when the server has it.
Future<({bool sent, List<String> badges})> saveAttempt(
  ProviderContainer container,
  QuizSession s,
  QuizResult r,
) async {
  final repo = container.read(progressRepositoryProvider);
  var badges = const <String>[];
  try {
    badges = await repo.recordAttempt(
      quizId: s.quiz.id,
      subjectId: s.quiz.subjectId > 0 ? s.quiz.subjectId : null,
      mode: s.mode,
      result: r,
    );
  } catch (_) {
    // Never block the result screen.
  }
  container.invalidate(mistakesProvider(s.quiz.subjectId));
  container.invalidate(progressProvider);
  container.invalidate(studyPlanProvider);
  return (sent: repo.pending().isEmpty, badges: badges);
}

/// "Leave this quiz?" An exam that is left is not saved.
Future<bool> confirmLeaveExam(BuildContext context) async {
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
  return leave;
}

/// How the page of an exam opens its quiz.
enum QuizStart { practice, exam, trial }

/// Questions → result, all in one screen. Opened without [start] (a notification from
/// before the exam pages) it first asks for Practice or Exam mode.
class QuizFlowScreen extends ConsumerStatefulWidget {
  const QuizFlowScreen({
    super.key,
    required this.quizId,
    required this.subjectName,
    this.start,
  });
  final int quizId;
  final String subjectName;

  /// Starts at once, in this mode. "trial" has only the free questions.
  final QuizStart? start;

  @override
  ConsumerState<QuizFlowScreen> createState() => _QuizFlowScreenState();
}

class _QuizFlowScreenState extends ConsumerState<QuizFlowScreen> {
  late QuizMode _mode = widget.start == QuizStart.exam
      ? QuizMode.exam
      : QuizMode.practice;
  bool get _trial => widget.start == QuizStart.trial;
  late final _provider = _trial
      ? quizTrialProvider(widget.quizId)
      : quizProvider(widget.quizId);
  bool _timer = true;
  QuizSession? _session;
  QuizResult? _result;
  bool _newBest = false;
  int? _prevLast;

  /// Keys of the badges this quiz earned.
  List<String> _badges = const [];

  /// The score waits on the phone for internet.
  bool _waiting = false;
  final _watch = clock.stopwatch();
  Timer? _tick;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  /// Which quizzes are started, finished or left. Never the score or the answers.
  Map<String, Object> _details() => {
    'quiz_id': '${widget.quizId}',
    'mode': _trial ? 'trial' : _session!.mode.name,
  };

  void _leave(BuildContext context) =>
      context.canPop() ? context.pop() : context.go('/home');

  /// Every answer is kept, so the student can close Practice and go on another day.
  void _keepPractice() {
    final s = _session!;
    if (s.mode != QuizMode.practice || _trial) return;
    final open = s.answers.indexOf(null);
    unawaited(
      ref
          .read(practiceStoreProvider.notifier)
          .save(
            SavedPractice(
              quizId: s.quiz.id,
              examId: s.quiz.examId,
              subjectId: s.quiz.subjectId,
              title: s.quiz.title,
              answers: s.saved,
              spent: s.before + _watch.elapsed,
              at: open < 0 ? s.answers.length : open + 1,
              total: s.answers.length,
            ),
          ),
    );
  }

  void _start(QuizData quiz) {
    HapticFeedback.lightImpact();
    final session = QuizSession(
      quiz,
      mode: _mode,
      timerOn:
          _mode == QuizMode.exam && _timer && quiz.timeLimitMinutes != null,
    );
    if (_mode == QuizMode.practice && !_trial) {
      final saved = ref.read(practiceStoreProvider.notifier).of(quiz.id);
      if (saved != null) session.restore(saved.answers, saved.spent);
    }
    // The pictures come while the student reads the first questions.
    unawaited(ref.read(quizPicturesProvider).prefetch(quiz.questions));
    setState(() {
      _session = session;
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
    final s = _session!;
    final r = s.result(elapsed: _watch.elapsed);
    if (_trial) {
      await container.read(quizScoresProvider).setTrialUsed(widget.quizId);
      container.read(analyticsProvider).event('quiz_finish', _details());
      _finishing = false;
      if (mounted) setState(() => _result = r);
      return;
    }
    final (best, prev) = await container
        .read(quizScoresProvider)
        .record(widget.quizId, r.correct, mode: s.mode);
    if (s.mode == QuizMode.practice) {
      await container
          .read(practiceStoreProvider.notifier)
          .remove(widget.quizId);
    }
    HapticFeedback.mediumImpact();
    container.read(analyticsProvider).event('quiz_finish', _details());
    container.read(ratingPromptProvider).quizFinished();
    // Saved on the server for progress and streaks. Offline: kept and sent later.
    unawaited(
      saveAttempt(container, s, r).then((saved) {
        if (!mounted) return;
        setState(() {
          _waiting = !saved.sent;
          _badges = saved.badges;
        });
      }),
    );
    _finishing = false;
    if (!mounted) return;
    setState(() {
      _result = r;
      _newBest = best;
      _prevLast = prev;
    });
  }

  /// Only Exam mode loses something: Practice goes on from the same question later.
  bool get _mayLeave =>
      _session == null || _result != null || _session!.mode != QuizMode.exam;

  void _countLeave() {
    if (_session == null || _result != null) return;
    ref.read(analyticsProvider).event('quiz_leave', {
      ..._details(),
      'question': _session!.index + 1,
    });
  }

  Future<bool> _confirmLeave() async {
    if (_mayLeave) return true;
    return confirmLeaveExam(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final async = ref.watch(_provider);
    // A notification can open a quiz directly, so the sign-in and Premium rules
    // of the subject screen are checked here too (also for a copy saved offline).
    final signedIn = ref.watch(authControllerProvider) is SignedIn;
    final premiumOk = ref.watch(premiumActiveProvider);
    void reloadWhen(bool? before, bool now) {
      if (now && before != true && async.hasError) {
        ref.invalidate(_provider);
      }
    }

    ref.listen(
      authControllerProvider,
      (p, n) => reloadWhen(p is SignedIn, n is SignedIn),
    );
    ref.listen(premiumActiveProvider, reloadWhen);
    final notStarted = _session == null && _result == null;
    return PopScope(
      canPop: _mayLeave,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) {
          _countLeave();
        } else if (await _confirmLeave() && context.mounted) {
          _leave(context);
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: PhoneWidth(
            child: _stage(switch (async) {
              // A quiz in progress is never interrupted by the check in the background.
              _ when _result != null && _trial => TrialOffer(
                count: _result!.total,
                left: _session!.quiz.total - _result!.total,
                result: _result,
                onClose: () => _leave(context),
              ),
              _ when _result != null => _resultView(
                context,
                _session!,
                _result!,
              ),
              _ when _session != null => _questionView(context, _session!),
              _ when notStarted && !signedIn => _locked(
                context,
                premium: false,
              ),
              _
                  when _trial &&
                      ref.read(quizScoresProvider).trialUsed(widget.quizId) =>
                TrialOffer(
                  count:
                      async.value?.questions.length ??
                      ref.watch(freeQuestionsProvider),
                  left: switch (async.value) {
                    final q? => q.total - q.questions.length,
                    _ => 0,
                  },
                  onClose: () => _leave(context),
                ),
              AsyncData(:final value)
                  when notStarted && value.isPremium && !premiumOk && !_trial =>
                _locked(context, premium: true),
              // With Premium now (bought since), the old refusal falls through to "Try again".
              AsyncError(:final ApiException error)
                  when error.code == 'premium_required' && !premiumOk =>
                _locked(context, premium: true),
              AsyncData(:final value)
                  when widget.start != null && value.questions.isNotEmpty =>
                _starting(value),
              AsyncData(:final value) => _setupView(context, value),
              AsyncError(:final ApiException error) when error.isOffline =>
                NoInternetView(onRetry: () => ref.invalidate(_provider)),
              AsyncError() => _withBack(
                LoadError(
                  message: l.couldNotLoad,
                  retryLabel: l.tryAgain,
                  onRetry: () => ref.invalidate(_provider),
                ),
              ),
              _ => _spinner(),
            }, loading: async.isLoading),
          ),
        ),
      ),
    );
  }

  Widget _spinner() => _withBack(
    const Expanded(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: SkeletonCards(count: 4, height: 52),
      ),
    ),
  );

  /// Opened from the exam page: the mode is chosen already.
  Widget _starting(QuizData quiz) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _session == null) _start(quiz);
    });
    return _spinner();
  }

  /// Loading can take long on slow internet, and some phones have no back button.
  Widget _withBack(Widget child) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: SquareIconButton(
          icon: Icons.chevron_left,
          onTap: () => _leave(context),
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
                    onTap: () => _leave(context),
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
                if (_mode == QuizMode.exam && quiz.timeLimitMinutes != null)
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
            onTap: () => _leave(context),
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
    return QuestionView(
      session: s,
      label:
          '${s.quiz.title.toUpperCase()} · ${s.mode == QuizMode.practice ? l.practiceLabel : l.examLabel}',
      timeLeft: s.timeLeft(_watch.elapsed),
      tag: _trial
          ? l.freeQuestionOf(s.index + 1, s.quiz.questions.length)
          : null,
      onChoose: (i) {
        setState(() => s.choose(i));
        unawaited(
          ref.read(inviteAnswersProvider.notifier).answered(s.current.id),
        );
        _keepPractice();
      },
      onNext: () {
        if (s.isLast) {
          s.next();
          _finish();
        } else {
          setState(s.next);
        }
      },
      onBack: () => setState(s.back),
      onOpen: (i) => setState(() => s.goTo(i)),
      onClose: () async {
        if (await _confirmLeave() && context.mounted) _leave(context);
      },
    );
  }

  Widget _resultView(BuildContext context, QuizSession s, QuizResult r) {
    final l = AppLocalizations.of(context);
    final f = ref.watch(featuresProvider);
    final quiz = s.quiz;
    return ResultView(
      label:
          '${quiz.title.toUpperCase()} · ${s.mode == QuizMode.practice ? l.practiceLabel : l.examLabel}',
      result: r,
      title: quiz.title,
      isNewBest: _newBest,
      previous: _prevLast,
      waiting: _waiting,
      badges: f.streaks ? _badges : const [],
      onDone: () => _leave(context),
      onFix: f.mistakes && quiz.subjectId > 0
          ? () => context.open('/subject/${quiz.subjectId}?tab=mistakes')
          : null,
      fixLocked:
          ref.watch(accessProvider).mistakesPremium &&
          !ref.watch(premiumActiveProvider),
    );
  }
}

/// After the free questions of a Premium exam: how it went, and what Premium adds.
class TrialOffer extends ConsumerWidget {
  const TrialOffer({
    super.key,
    required this.count,
    required this.left,
    required this.onClose,
    this.result,
  });

  /// How many questions were free.
  final int count;

  /// Questions of this exam the student has not seen. 0 when not known.
  final int left;

  /// Null when the free questions were finished some other day.
  final QuizResult? result;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final config = ref.watch(configProvider).value ?? AppConfig.fallback;
    final season = config.priceSeason;
    return FillOrScroll(
      child: Padding(
        key: const Key('trial-offer'),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SquareIconButton(icon: Icons.close, onTap: onClose),
            const Spacer(),
            Icon(Icons.workspace_premium_outlined, size: 34, color: c.accent),
            const SizedBox(height: 16),
            Text(l.offerTitle(count), style: t.headlineSmall),
            if (result case final r?) ...[
              const SizedBox(height: 10),
              Text(
                l.offerScore(r.correct, r.total),
                style: t.bodyLarge!.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              l.offerBody(left),
              style: t.bodyMedium!.copyWith(color: c.muted),
            ),
            const SizedBox(height: 24),
            Hairline(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          season == null ? l.offerYearly : l.offerSeason,
                          style: t.bodyMedium!.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          season == null ? l.planYearlySub : l.planSeasonSub,
                          style: t.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Text(
                    formatUsd(
                      double.tryParse(season ?? config.priceYearly) ?? 0,
                    ),
                    style: t.titleLarge!.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            const Spacer(),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onClose,
                    child: Text(l.notNow, textAlign: TextAlign.center),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => context.open('/premium'),
                    child: Text(l.seePremium, textAlign: TextAlign.center),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
