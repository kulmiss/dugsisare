import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/auth/sign_in_screen.dart';
import '../../features/gate/feature_gate.dart';
import '../../features/invite/invite_pictures_screen.dart';
import '../../features/invite/invite_screen.dart';
import '../../features/invite/invited_screens.dart';
import '../../features/invite/invites.dart';
import '../../features/notifications/notification_settings_section.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/premium/payment_history_screen.dart';
import '../../features/premium/payments.dart';
import '../../features/premium/premium_screen.dart';
import '../../features/progress/badges_screen.dart';
import '../../features/progress/progress_screen.dart';
import '../../features/progress/study_plan_screen.dart';
import '../../features/quiz/mixed_exam_screen.dart';
import '../../features/quiz/practice_screen.dart';
import '../../features/quiz/quiz_screens.dart';
import '../../features/reader/reader_screen.dart';
import '../../features/subject/exam_screen.dart';
import '../../features/subject/subject_screen.dart';
import '../analytics/analytics.dart';
import '../../features/web/web_page_screen.dart';
import '../content/models.dart';
import '../../features/downloads/downloads_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/onboarding/welcome_screen.dart';
import '../../features/profile/account_screen.dart';
import '../../features/profile/help_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/shell/app_shell.dart';
import '../settings/theme_mode.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Opens a page above this one. A quick double tap on a slow phone opens it once, not twice.
extension OpenPage on BuildContext {
  void open(String location, {Object? extra}) {
    final router = GoRouter.of(this);
    if (router.state.matchedLocation == location) return;
    unawaited(router.push(location, extra: extra));
  }
}

/// The page on top: its address pattern ("/subject/:id") and a key for this one page.
({String pattern, String key})? _openPage(RouteMatchList list) {
  final top = list.lastOrNull;
  if (top == null) return null;
  final pattern = top is ImperativeRouteMatch
      ? top.matches.fullPath
      : list.fullPath;
  return (pattern: pattern, key: top.pageKey.value);
}

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/home',
    redirect: (context, state) {
      final done = ref.read(onboardingDoneProvider);
      final atWelcome = state.matchedLocation == '/welcome';
      // A friend's link comes before the welcome pages.
      final invited = state.matchedLocation.startsWith('/invite');
      if (!done && !atWelcome && !invited) return '/welcome';
      if (done && atWelcome) return '/home';
      return null;
    },
    routes: [
      GoRoute(
        path: '/welcome',
        builder: (context, state) => WelcomeScreen(
          onDone: () async {
            await ref.read(onboardingDoneProvider.notifier).finish();
            ref.read(analyticsProvider).event('tutorial_complete');
            if (!context.mounted) return;
            context.go('/home');
            ref.read(invitesProvider).openExam();
          },
        ),
      ),
      GoRoute(
        path: '/sign-in',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) =>
            const MaterialPage(fullscreenDialog: true, child: SignInScreen()),
      ),
      GoRoute(
        path: '/premium',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) =>
            const MaterialPage(fullscreenDialog: true, child: PremiumScreen()),
      ),
      GoRoute(
        path: '/invite',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const InviteGate(child: InviteScreen()),
      ),
      GoRoute(
        path: '/invite/pictures',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => InviteGate(
          child: InvitePicturesScreen(score: state.extra as QuizScore?),
        ),
      ),
      GoRoute(
        path: '/invited',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const InvitedScreen(),
      ),
      GoRoute(
        path: '/invite-answer',
        parentNavigatorKey: rootNavigatorKey,
        redirect: (context, state) =>
            state.extra is InviteAnswer ? null : '/home',
        builder: (context, state) =>
            InviteAnswerScreen(answer: state.extra! as InviteAnswer),
      ),
      GoRoute(
        path: '/notifications',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/notifications/settings',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) =>
            const SignedInPage(child: NotificationSettingsScreen()),
      ),
      GoRoute(
        path: '/help',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const HelpScreen(),
      ),
      GoRoute(
        path: '/account',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SignedInPage(child: AccountScreen()),
      ),
      GoRoute(
        path: '/payments',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const PaymentHistoryScreen(),
      ),
      GoRoute(
        path: '/payments/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => switch (state.extra) {
          final Payment p => ReceiptScreen(payment: p),
          _ => const PaymentHistoryScreen(),
        },
      ),
      GoRoute(
        path: '/badges',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) =>
            FeatureGate(isOn: (f) => f.streaks, child: const BadgesScreen()),
      ),
      GoRoute(
        path: '/study-plan',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => FeatureGate(
          isOn: (f) => f.studyPlan,
          child: const StudyPlanScreen(),
        ),
      ),
      GoRoute(
        path: '/subject/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => SubjectScreen(
          subjectId: int.parse(state.pathParameters['id']!),
          tab: SubjectTab.values
              .asNameMap()[state.uri.queryParameters['tab'] ?? ''],
        ),
      ),
      GoRoute(
        path: '/subject/:id/exam/:exam',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => ExamScreen(
          subjectId: int.parse(state.pathParameters['id']!),
          examId: int.parse(state.pathParameters['exam']!),
        ),
      ),
      GoRoute(
        path: '/subject/:id/mixed',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => FeatureGate(
          isOn: (f) => f.mixedExam,
          child: MixedExamScreen(
            subjectId: int.parse(state.pathParameters['id']!),
          ),
        ),
      ),
      // One topic ("?topic="), My mistakes, or Saved questions ("?saved=1").
      // The last two also with one question only ("?question=").
      GoRoute(
        path: '/practice/:subject',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final query = state.uri.queryParameters;
          final topic = query['topic'];
          final saved = query.containsKey('saved');
          return FeatureGate(
            isOn: (f) => saved
                ? f.savedQuestions
                : topic == null
                ? f.mistakes
                : f.topics,
            child: PracticeScreen(
              subjectId: int.parse(state.pathParameters['subject']!),
              topic: topic,
              saved: saved,
              questionId: int.tryParse(query['question'] ?? ''),
            ),
          );
        },
      ),
      GoRoute(
        path: '/reader',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) =>
            ReaderScreen(item: state.extra! as ContentItem),
      ),
      GoRoute(
        path: '/web',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final page = state.extra! as ({Uri url, String title});
          return WebPageScreen(url: page.url, title: page.title);
        },
      ),
      GoRoute(
        path: '/quiz/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => FeatureGate(
          isOn: (f) => f.quizzes,
          child: QuizFlowScreen(
            quizId: int.parse(state.pathParameters['id']!),
            subjectName: (state.extra as String?) ?? '',
            start: QuizStart.values
                .asNameMap()[state.uri.queryParameters['mode'] ?? ''],
          ),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/progress',
                builder: (_, _) => FeatureGate(
                  isOn: (f) => f.progress,
                  page: false,
                  child: const ProgressScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/downloads',
                builder: (_, _) => const DownloadsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (_, _) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  final analytics = ref.read(analyticsProvider);
  String? lastPage;
  void countPage() {
    final page = _openPage(router.routerDelegate.currentConfiguration);
    if (page == null || page.key == lastPage) return;
    lastPage = page.key;
    analytics.screen(screenName(page.pattern));
  }

  router.routerDelegate.addListener(countPage);
  ref.onDispose(router.dispose);
  return router;
});
