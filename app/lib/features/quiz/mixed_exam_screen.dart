import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/analytics/analytics.dart';
import '../../core/content/content_repository.dart';
import '../../core/content/models.dart';
import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/fade_in.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../auth/sign_in_screen.dart';
import '../gate/no_internet.dart';
import '../invite/invites.dart';
import '../premium/premium_access.dart';
import '../premium/premium_gate.dart';
import '../rating/rating_prompt.dart';
import '../subject/exam_screen.dart';
import 'mixed_exam.dart';
import 'question_view.dart';
import 'quiz_content.dart';
import 'quiz_engine.dart';
import 'quiz_models.dart';
import 'quiz_screens.dart';
import 'quiz_store.dart';
import 'result_view.dart';

/// A timed exam with random questions from the exams of several years: first the length,
/// then the questions as in Exam mode, then the result.
class MixedExamScreen extends ConsumerStatefulWidget {
  const MixedExamScreen({super.key, required this.subjectId});
  final int subjectId;

  @override
  ConsumerState<MixedExamScreen> createState() => _MixedExamScreenState();
}

class _MixedExamScreenState extends ConsumerState<MixedExamScreen> {
  QuizSession? _session;
  QuizResult? _result;
  bool _newBest = false;
  int? _prevLast;
  List<String> _badges = const [];
  bool _waiting = false;

  /// From the tap on a length until its questions are there.
  bool _starting = false;

  /// From the end until the result shows, so a double tap cannot count it twice.
  bool _finishing = false;
  final _watch = clock.stopwatch();
  Timer? _tick;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _leave() => context.canPop() ? context.pop() : context.go('/home');

  /// From the result back to the two lengths, for another try.
  void _again() => setState(() {
    _session = null;
    _result = null;
    _badges = const [];
    _waiting = false;
  });

  Map<String, Object> _details() => {
    'mode': QuizMode.mixed.name,
    'questions': _session!.quiz.questions.length,
  };

  Future<void> _start(
    SubjectDetail subject,
    List<QuizQuestion> pool,
    MixedLength length,
  ) async {
    if (_starting) return;
    HapticFeedback.lightImpact();
    setState(() => _starting = true);
    final open = await _withPictures(pool);
    if (!mounted) return;
    final questions = pickMixed(
      open,
      length.count,
      used: ref.read(mixedHistoryProvider).used(widget.subjectId),
      random: ref.read(mixedRandomProvider),
    );
    if (questions.isEmpty) {
      setState(() => _starting = false);
      return;
    }
    unawaited(ref.read(quizPicturesProvider).prefetch(questions));
    setState(() {
      _starting = false;
      _session = QuizSession(
        QuizData(
          id: 0,
          subjectId: widget.subjectId,
          title: subject.name,
          isPremium: false,
          questions: questions,
          timeLimitMinutes: length.withCount(questions.length).minutes,
        ),
        mode: QuizMode.mixed,
        timerOn: true,
      );
      _watch
        ..reset()
        ..start();
    });
    ref.read(analyticsProvider).event('quiz_start', _details());
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      final s = _session;
      if (s == null || s.finished) return;
      if (s.timeLeft(_watch.elapsed) == Duration.zero) {
        s.finishNow();
        _finish();
      } else {
        setState(() {});
      }
    });
  }

  /// Without internet, a question whose picture is not on the phone cannot be answered.
  Future<List<QuizQuestion>> _withPictures(List<QuizQuestion> pool) async {
    final pictures = ref.read(quizPicturesProvider);
    bool there(QuizQuestion q) => q.image == null || pictures.has(q.image!);
    final missing = pool.where((q) => !there(q)).firstOrNull;
    if (missing == null) return pool;
    try {
      await pictures.load(missing.image!).timeout(const Duration(seconds: 6));
      return pool;
    } catch (_) {
      return pool.where(there).toList();
    }
  }

  Future<void> _finish() async {
    if (_finishing || _result != null) return;
    _finishing = true;
    // Kept here: the student may leave the screen while scores are saved.
    final container = ProviderScope.containerOf(context, listen: false);
    _watch.stop();
    _tick?.cancel();
    final s = _session!;
    final r = s.result(elapsed: _watch.elapsed);
    final details = _details();
    await container
        .read(mixedHistoryProvider)
        .add(widget.subjectId, s.quiz.questions);
    final (best, prev) = await container
        .read(quizScoresProvider)
        .record(mixedScoreId(widget.subjectId, r.total), r.correct);
    HapticFeedback.mediumImpact();
    container.read(analyticsProvider).event('quiz_finish', details);
    container.read(ratingPromptProvider).quizFinished();
    unawaited(
      saveAttempt(container, s, r).then((saved) {
        // Another try may have started meanwhile.
        if (!mounted || _session != s) return;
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

  Future<void> _close() async {
    if (_result != null) return _again();
    if (_session == null) return _leave();
    if (!await confirmLeaveExam(context) || !mounted || _result != null) return;
    ref.read(analyticsProvider).event('quiz_leave', {
      ..._details(),
      'question': _session!.index + 1,
    });
    // Back to the lengths. The questions were not finished, so they can come again.
    _tick?.cancel();
    _watch.stop();
    _again();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _session == null,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _close();
    },
    child: Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: FadeIn(
            trigger: _result != null
                ? 'result'
                : _session != null
                ? 'questions'
                : 'start',
            child: switch ((_session, _result)) {
              (final s?, final r?) => _resultView(s, r),
              (final s?, _) => _question(s),
              _ => _before(),
            },
          ),
        ),
      ),
    ),
  );

  String _label(QuizSession s) =>
      '${s.quiz.title.toUpperCase()} · ${AppLocalizations.of(context).mixedLabel}';

  Widget _question(QuizSession s) => QuestionView(
    session: s,
    label: _label(s),
    timeLeft: s.timeLeft(_watch.elapsed),
    onChoose: (i) {
      setState(() => s.choose(i));
      unawaited(
        ref.read(inviteAnswersProvider.notifier).answered(s.current.id),
      );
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
    onClose: _close,
  );

  Widget _resultView(QuizSession s, QuizResult r) {
    final f = ref.watch(featuresProvider);
    return ResultView(
      label: _label(s),
      result: r,
      title: s.quiz.title,
      isNewBest: _newBest,
      previous: _prevLast,
      waiting: _waiting,
      badges: f.streaks ? _badges : const [],
      onDone: _again,
      onFix: f.mistakes
          ? () => context.open('/subject/${widget.subjectId}?tab=mistakes')
          : null,
      fixLocked:
          ref.watch(accessProvider).mistakesPremium &&
          !ref.watch(premiumActiveProvider),
    );
  }

  // ------------------------------------------------------ before the start

  void _retry() {
    ref.invalidate(subjectProvider(widget.subjectId));
    ref.invalidate(subjectQuestionsProvider(widget.subjectId));
  }

  Widget _before() {
    final l = AppLocalizations.of(context);
    return switch (ref.watch(subjectProvider(widget.subjectId))) {
      AsyncValue(:final value?) => _lengths(l, value),
      AsyncError() => NoInternetView(onRetry: _retry),
      _ => _page(const [SkeletonCards(count: 3, height: 72)]),
    };
  }

  Widget _lengths(AppLocalizations l, SubjectDetail subject) {
    final t = Theme.of(context).textTheme;
    final access = ref.watch(accessProvider);
    final premium = ref.watch(premiumActiveProvider);
    final head = [
      Text(subject.name.toUpperCase(), style: t.labelSmall),
      const SizedBox(height: 4),
      Text(
        l.mixedExam,
        style: t.headlineMedium,
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5),
      ),
    ];
    final empty = EmptyState(
      icon: Icons.inbox_outlined,
      title: l.itemsEmpty,
      body: l.nothingYetBody,
    );
    if (!hasMixedExam(subject, ref.watch(featuresProvider), access)) {
      return _page([...head, empty]);
    }
    if (ref.watch(authControllerProvider) is! SignedIn) {
      return _page([
        ...head,
        const SizedBox(height: 16),
        Text(l.signInToQuiz, style: t.bodyMedium),
        const SizedBox(height: 16),
        const GoogleButton(),
      ]);
    }
    if (mixedExamLocked(subject, access, premium: premium)) {
      return _page([
        ...head,
        const SizedBox(height: 20),
        PremiumGate(title: l.mixedGateTitle, body: l.mixedGateBody),
      ]);
    }
    final all = ref.watch(subjectQuestionsProvider(widget.subjectId));
    if (all.hasError) return NoInternetView(onRetry: _retry);
    final value = all.value;
    if (value == null || _starting) {
      return _page([
        ...head,
        const SizedBox(height: 28),
        const SkeletonCards(count: 2, height: 72),
      ]);
    }
    final pool = mixedPool(value.questions);
    final years = {for (final q in pool) q.year!}.toList()..sort();
    if (years.length < mixedMinYears) {
      if (value.missing > 0) return NoInternetView(onRetry: _retry);
      // The exams have the same questions, so there is nothing to mix.
      return _page([...head, empty]);
    }

    final real = MixedLength.full(subject);
    final full = real.withCount(
      pool.length < real.count ? pool.length : real.count,
    );
    Widget card(String key, IconData icon, String title, MixedLength length) {
      final best = ref
          .watch(quizScoresProvider)
          .best(mixedScoreId(subject.id, length.count));
      return ModeCard(
        key: Key(key),
        icon: icon,
        title: title,
        body: switch (length.minutes) {
          final m? => l.mixedBody(length.count, examTime(l, m)),
          _ => l.countQuestions(length.count),
        },
        locked: false,
        onTap: () => _start(subject, pool, length),
        extra: [
          if (best != null)
            Text(
              l.bestScoreLong(best, length.count),
              style: t.bodySmall!.copyWith(
                color: context.ds.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      );
    }

    return _page([
      ...head,
      const SizedBox(height: 6),
      Text(
        l.mixedExamFrom(years.length, '${years.first}', '${years.last}'),
        style: t.bodySmall,
      ),
      SectionLabel(l.mixedLength),
      card('mixed-full', Icons.timer_outlined, l.mixedFull, full),
      if (full.count > mixedShortCount) ...[
        const SizedBox(height: 10),
        card(
          'mixed-short',
          Icons.bolt_outlined,
          l.mixedShort,
          real.withCount(mixedShortCount),
        ),
      ],
      const SizedBox(height: 16),
      Text(l.mixedHelp, style: t.bodySmall),
      if (value.missing > 0) ...[
        const SizedBox(height: 10),
        Text(l.mixedMissing(value.missing), style: t.bodySmall),
      ],
    ]);
  }

  Widget _page(List<Widget> children) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
    children: [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: SquareIconButton(icon: Icons.chevron_left, onTap: _leave),
      ),
      const SizedBox(height: 24),
      ...children,
    ],
  );
}
