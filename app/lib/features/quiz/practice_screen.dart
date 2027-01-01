import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/analytics/analytics.dart';
import '../../core/content/content_repository.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../auth/sign_in_screen.dart';
import '../gate/no_internet.dart';
import '../premium/premium_access.dart';
import '../premium/premium_gate.dart';
import '../progress/badge_widgets.dart';
import '../progress/progress_repository.dart';
import 'mistakes.dart';
import 'question_view.dart';
import 'quiz_content.dart';
import 'quiz_engine.dart';
import 'quiz_models.dart';

/// Questions of one topic, or from My mistakes, from the exams of every year.
/// There is no score at the end: each answer counts when the student leaves.
class PracticeScreen extends ConsumerStatefulWidget {
  const PracticeScreen({
    super.key,
    required this.subjectId,
    this.topic,
    this.questionId,
  });
  final int subjectId;

  /// Null for My mistakes.
  final String? topic;

  /// Only this question of My mistakes.
  final int? questionId;

  @override
  ConsumerState<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends ConsumerState<PracticeScreen> {
  /// The most answers the server takes at once.
  static const _most = 500;

  QuizSession? _session;
  final _watch = Stopwatch();
  ProviderContainer? _container;
  bool _saved = false;

  bool get _isTopic => widget.topic != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _container = ProviderScope.containerOf(context, listen: false);
  }

  @override
  void dispose() {
    // Closed half way, or by a notification: what was answered still counts.
    final container = _container;
    // After this frame: other pages are told that the list changed.
    if (container != null) Future.microtask(() => _save(container));
    super.dispose();
  }

  Future<void> _save(ProviderContainer container) async {
    final s = _session;
    if (_saved || s == null || s.answered == 0) return;
    _saved = true;
    final repo = container.read(progressRepositoryProvider);
    var badges = const <String>[];
    try {
      badges = await repo.recordAttempt(
        subjectId: widget.subjectId,
        mode: s.mode,
        result: s.result(elapsed: _watch.elapsed, answeredOnly: true),
      );
    } catch (_) {
      // Kept on the phone and sent later.
    }
    container
      ..invalidate(mistakesProvider(widget.subjectId))
      ..invalidate(progressProvider)
      ..invalidate(studyPlanProvider);
    // There is no result page here, and this page is closed already.
    if (container.read(featuresProvider).streaks) showNewBadges(badges);
  }

  void _leave() => context.canPop() ? context.pop() : context.go('/home');

  /// The questions are picked once: getting one right must not change the list half way.
  void _start(SubjectQuestions all) {
    final list = _isTopic
        ? all.ofTopic(widget.topic!)
        : all.withIds([
            if (widget.questionId case final id?)
              id
            else
              ...ref.read(mistakesProvider(widget.subjectId)),
          ]);
    if (list.isEmpty) return;
    final mode = _isTopic ? QuizMode.topic : QuizMode.mistakes;
    final questions = list.take(_most).toList();
    _session = QuizSession(
      QuizData(
        id: 0,
        subjectId: widget.subjectId,
        title: widget.topic ?? '',
        isPremium: false,
        questions: questions,
      ),
      mode: mode,
    );
    _watch.start();
    unawaited(ref.read(quizPicturesProvider).prefetch(questions));
    ref.read(analyticsProvider).event('quiz_start', {'mode': mode.name});
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = _session;
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: session != null ? _question(l, session) : _before(l),
        ),
      ),
    );
  }

  Widget _question(AppLocalizations l, QuizSession s) {
    final q = s.current;
    final source = [
      if (q.year != null && q.number != null)
        l.questionSource('${q.year}', q.number!)
      else if (q.year != null)
        '${q.year}',
    ];
    return QuestionView(
      session: s,
      label: [widget.topic ?? l.tabMistakes, ...source].join(' · '),
      lastLabel: l.done,
      onChoose: (i) => setState(() => s.choose(i)),
      onNext: () {
        if (s.isLast) {
          HapticFeedback.mediumImpact();
          ref.read(analyticsProvider).event('quiz_finish', {
            'mode': s.mode.name,
          });
          _leave();
        } else {
          setState(s.next);
        }
      },
      onClose: _leave,
    );
  }

  Widget _before(AppLocalizations l) {
    if (ref.watch(authControllerProvider) is! SignedIn) {
      return _page([
        Text(l.signInToQuiz, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 20),
        const GoogleButton(),
      ]);
    }
    final access = ref.watch(accessProvider);
    final needsPremium = _isTopic
        ? access.topicsPremium
        : access.mistakesPremium;
    if (needsPremium && !ref.watch(premiumActiveProvider)) return _gate(l);
    switch (ref.watch(subjectQuestionsProvider(widget.subjectId))) {
      case AsyncData(:final value):
        _start(value);
        if (_session case final s?) return _question(l, s);
        if (value.missing > 0) return NoInternetView(onRetry: _retry);
        // Every question of this topic is in an exam for Premium students.
        if (value.locked > 0) return _gate(l);
        return _page([
          EmptyState(
            icon: Icons.inbox_outlined,
            title: _isTopic ? l.itemsEmpty : l.mistakesEmpty,
            body: _isTopic ? l.nothingYetBody : l.mistakesEmptyBody,
          ),
        ]);
      case AsyncError():
        return NoInternetView(onRetry: _retry);
      default:
        return _page(const [
          Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          ),
        ]);
    }
  }

  void _retry() {
    ref.invalidate(subjectProvider(widget.subjectId));
    ref.invalidate(subjectQuestionsProvider(widget.subjectId));
  }

  Widget _gate(AppLocalizations l) => _page([
    PremiumGate(
      title: _isTopic ? l.topicsGateTitle : l.mistakesGateTitle,
      body: _isTopic ? l.topicsGateBody : l.mistakesGateBody,
    ),
  ]);

  Widget _page(List<Widget> children) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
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
