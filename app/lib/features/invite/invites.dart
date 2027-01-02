import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/content/content_repository.dart';
import '../../core/content/models.dart';
import '../../core/router/router.dart';
import '../../core/settings/theme_mode.dart';
import '../../core/storage/prefs.dart';
import '../../core/storage/secure_store.dart';
import '../../core/widgets/format.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../notifications/push_bridge.dart';
import '../premium/premium_access.dart';
import 'invite_links.dart';
import 'invited_screens.dart';

/// What the invite gives. Null while the admin has it switched off.
final inviteTermsProvider = Provider<InviteTerms?>(
  (ref) => ref.watch(configProvider.select((c) => c.value?.invite)),
);

/// GET /invite: the student's own link and how many days it earned.
class InviteStatus {
  const InviteStatus({
    required this.terms,
    required this.link,
    required this.message,
    required this.earnedDays,
    required this.joined,
    required this.finished,
    required this.pictures,
    required this.waiting,
    required this.canClaim,
  });
  final InviteTerms terms;
  final String link;
  final String message;
  final int earnedDays;
  final int joined;

  /// Friends who also answered the questions, when the admin asks for some.
  final int finished;
  final List<String> pictures;

  /// This student was invited and has questions left to answer.
  final bool waiting;

  /// A new student who has not said who invited them.
  final bool canClaim;

  /// What is shared: the words and the link.
  String get text => '$message $link';

  factory InviteStatus.fromJson(Map<String, dynamic> j) => InviteStatus(
    terms: InviteTerms.fromJson(j)!,
    link: j['link'] as String,
    message: j['message'] as String,
    earnedDays: (j['earned_days'] as num).toInt(),
    joined: (j['joined'] as num).toInt(),
    finished: (j['finished'] as num).toInt(),
    pictures: (j['pictures'] as List).cast<String>(),
    waiting: j['answered'] != null,
    canClaim: j['can_claim'] == true,
  );
}

/// What the server said about a link: "rewarded", "waiting", "old_student", "same_phone",
/// "own" or "unknown".
class InviteAnswer {
  const InviteAnswer(this.status, {this.friendDays = 0, this.inviterDays = 0});
  final String status;
  final int friendDays;
  final int inviterDays;
  bool get rewarded => status == 'rewarded';

  factory InviteAnswer.fromJson(Map<String, dynamic> j) => InviteAnswer(
    j['status'] as String,
    friendDays: (j['friend_days'] as num?)?.toInt() ?? 0,
    inviterDays: (j['inviter_days'] as num?)?.toInt() ?? 0,
  );
}

final inviteStatusProvider = FutureProvider.autoDispose<InviteStatus>((ref) {
  ref.watch(authControllerProvider);
  // Not kept: the numbers are right again each time the page opens.
  return ref.watch(invitesProvider).status();
});

/// Remembers the link a student came with, until they have signed in and the server has
/// given the free days. Survives closing the app, and a bad connection.
class Invites {
  Invites(this._ref);
  final Ref _ref;

  static const _codeKey = 'invite_code';
  static const _examKey = 'invite_exam';
  static const _referrerKey = 'invite_referrer_read';
  static const _askedKey = 'invite_asked';
  static const _keepDays = 7;

  InviteTerms? get _terms => _ref.read(inviteTermsProvider);
  bool get _signedIn => _ref.read(authControllerProvider) is SignedIn;
  GoRouter get _router => _ref.read(routerProvider);

  /// Called once, when the app starts.
  Future<void> start() async {
    final links = _ref.read(inviteLinksProvider);
    links.listen((link) async {
      await _keep(AppLink.parse(link));
      await act();
    });
    final first = await links.initialLink();
    if (!_ref.mounted) return;
    final prefs = _ref.read(sharedPreferencesProvider);
    if (first != null) await _keep(AppLink.parse(first));
    if (!(prefs.getBool(_referrerKey) ?? false)) {
      final note = await links.referrer();
      if (!_ref.mounted) return;
      if (note != null) {
        await prefs.setBool(_referrerKey, true);
        if (first == null) await _keep(AppLink.parse(note));
      }
    }
    await act();
  }

  Future<void> _keep(AppLink? link) async {
    if (link == null || !_ref.mounted) return;
    final prefs = _ref.read(sharedPreferencesProvider);
    if (link.hasExam) {
      await prefs.setString(_examKey, '${link.subjectId}/${link.examId}');
    }
    if (link.code != null) {
      await _save({
        'code': link.code,
        'at': _ref.read(clockProvider)().millisecondsSinceEpoch,
        // Who opens an exam wants the exam, not a page about invites.
        'quiet': link.hasExam,
      });
    }
  }

  Future<void> _save(Map<String, Object?> pending) => _ref
      .read(sharedPreferencesProvider)
      .setString(_codeKey, jsonEncode(pending));

  Map<String, Object?>? _pending() {
    final prefs = _ref.read(sharedPreferencesProvider);
    final raw = prefs.getString(_codeKey);
    if (raw == null) return null;
    final p = (jsonDecode(raw) as Map).cast<String, Object?>();
    final age = _ref
        .read(clockProvider)()
        .difference(DateTime.fromMillisecondsSinceEpoch(p['at']! as int));
    if (age.inDays < _keepDays) return p;
    unawaited(prefs.remove(_codeKey));
    return null;
  }

  /// Opens what a link asked for, as soon as it can.
  Future<void> act() async {
    if (!_ref.mounted) return;
    openExam();
    final p = _pending();
    if (p == null || _terms == null) return;
    final quiet = p['quiet'] == true;
    if (_signedIn) {
      final answer = await _claim();
      if (answer != null) _show(answer, quiet: quiet);
    } else if (!quiet && p['shown'] != true) {
      await _save({...p, 'shown': true});
      if (!_ref.mounted || _router.state.matchedLocation == '/invited') return;
      // Before the welcome pages there is no Home to come back to.
      if (_ref.read(onboardingDoneProvider)) {
        unawaited(_router.push('/invited'));
      } else {
        _router.go('/invited');
      }
    }
  }

  /// The exam of a link. Waits until the welcome pages are done.
  void openExam() {
    final prefs = _ref.read(sharedPreferencesProvider);
    final exam = prefs.getString(_examKey)?.split('/');
    if (exam == null || !_ref.read(onboardingDoneProvider)) return;
    unawaited(prefs.remove(_examKey));
    final page = '/subject/${exam[0]}/exam/${exam[1]}';
    if (_router.state.matchedLocation != page) unawaited(_router.push(page));
  }

  Future<InviteAnswer?>? _claiming;

  /// Null: nothing to ask, or no answer yet (tried again when the app opens).
  Future<InviteAnswer?> _claim() =>
      _claiming ??= _ask().whenComplete(() => _claiming = null);

  Future<InviteAnswer?> _ask() async {
    final p = _pending();
    if (p == null || _terms == null) return null;
    final links = _ref.read(inviteLinksProvider);
    final prefs = _ref.read(sharedPreferencesProvider);
    InviteAnswer answer;
    try {
      final device = await _deviceId();
      final res = await _ref
          .read(dioProvider)
          .post<Map<String, dynamic>>(
            '/invite/claim',
            data: {
              'code': p['code'],
              'phone': await phone(),
              'device_id': device,
              'source': defaultTargetPlatform == TargetPlatform.iOS
                  ? 'iphone'
                  : await links.fromPlay() == true
                  ? 'play'
                  : 'apk',
            },
          );
      answer = InviteAnswer.fromJson(res.data!);
    } catch (e) {
      // Switched off for now, or signed out since: the link still counts later.
      if (e is DioException && e.response?.statusCode == 422) {
        await prefs.remove(_codeKey);
      }
      return null;
    }
    if (!_ref.mounted) return null;
    await prefs.remove(_codeKey);
    if (answer.rewarded) {
      await _ref.read(premiumControllerProvider.notifier).refresh();
    } else if (answer.status == 'waiting') {
      await _ref.read(inviteAnswersProvider.notifier).begin();
    }
    return _ref.mounted ? answer : null;
  }

  Future<String?> _deviceId() async {
    try {
      return await _ref.read(secureStoreProvider).read('device_id');
    } catch (_) {
      return null;
    }
  }

  /// A hash that is the same each time this phone asks. The phone's own id never leaves it.
  Future<String> phone() async {
    final id = await _ref.read(inviteLinksProvider).phone();
    final text = id == null || id.isEmpty
        ? 'device:${await _deviceId() ?? ''}'
        : 'android:$id';
    return sha256.convert(utf8.encode(text)).toString();
  }

  Future<InviteStatus> status() async {
    final dio = _ref.read(dioProvider);
    final options = Options(headers: {'X-Phone': await phone()});
    try {
      final res = await dio.get<Map<String, dynamic>>(
        '/invite',
        options: options,
      );
      return InviteStatus.fromJson(res.data!);
    } on DioException catch (e) {
      throw toApiException(e);
    }
  }

  /// True when a page opened, so nothing else should.
  bool _show(InviteAnswer a, {bool quiet = false}) {
    final page =
        a.rewarded ||
        !quiet && const {'old_student', 'same_phone', 'own'}.contains(a.status);
    if (!page) return false;
    const to = '/invite-answer';
    if (_router.state.matchedLocation != '/invited') {
      unawaited(_router.push(to, extra: a));
    } else if (_router.canPop()) {
      _router.pushReplacement(to, extra: a);
    } else {
      _router.go(to, extra: a);
    }
    return true;
  }

  /// Right after signing in. True when it opened a page: then the Premium offer waits.
  Future<bool> afterSignIn() async {
    final terms = _terms;
    final p = _pending();
    if (terms == null) return _leaveInvited();
    if (p != null) {
      final a = await _claim();
      if (a != null && _show(a, quiet: p['quiet'] == true)) return true;
      return _leaveInvited();
    }
    return await _askWho(terms) || _leaveInvited();
  }

  /// The page of the invited friend has done its work.
  bool _leaveInvited() {
    if (_router.state.matchedLocation != '/invited') return false;
    leavePage(_router);
    return !_ref.read(onboardingDoneProvider);
  }

  /// The APK does not know the link: a new student is asked once to tap it again.
  Future<bool> _askWho(InviteTerms terms) async {
    final prefs = _ref.read(sharedPreferencesProvider);
    if (prefs.getBool(_askedKey) ?? false) return false;
    if (await _ref.read(inviteLinksProvider).fromPlay() != false) return false;
    try {
      if (!(await status()).canClaim) return false;
    } catch (_) {
      return false;
    }
    await prefs.setBool(_askedKey, true);
    final context = rootNavigatorKey.currentContext;
    if (context == null || !context.mounted) return false;
    unawaited(showWhoInvitedSheet(context, terms));
    return true;
  }
}

/// Back to where the student was, or Home (the welcome pages come first).
void leavePage(GoRouter router) =>
    router.canPop() ? router.pop() : router.go('/home');

final invitesProvider = Provider<Invites>(Invites.new);

/// The different questions an invited student answered so far, when the admin asks for
/// some. Null: this student is not waiting for free days.
class InviteAnswers extends Notifier<Set<int>?> {
  String? _key;

  @override
  Set<int>? build() {
    final auth = ref.watch(authControllerProvider);
    if (auth is! SignedIn) return null;
    _key = 'invite_answers:${auth.user.id}';
    final saved = ref.watch(sharedPreferencesProvider).getStringList(_key!);
    return saved?.map(int.parse).toSet();
  }

  Future<void> begin() async => _save(state ?? {});

  Future<void> _save(Set<int>? ids) async {
    state = ids;
    final prefs = ref.read(sharedPreferencesProvider);
    if (ids == null) {
      await prefs.remove(_key!);
    } else {
      await prefs.setStringList(_key!, [for (final i in ids) '$i']);
    }
  }

  /// Right or wrong, in Practice, Exam mode and the free questions.
  Future<void> answered(int questionId) async {
    final ids = state;
    if (ids == null) return;
    if (!ids.contains(questionId)) await _save({...ids, questionId});
    await send();
  }

  bool _sending = false;

  /// Sent once there are enough, and again later when the internet was off.
  Future<void> send() async {
    final ids = state;
    final terms = ref.read(inviteTermsProvider);
    if (ids == null ||
        terms == null ||
        _sending ||
        ids.length < terms.questions) {
      return;
    }
    _sending = true;
    try {
      final res = await ref
          .read(dioProvider)
          .post<Map<String, dynamic>>(
            '/invite/answers',
            data: {
              'question_ids': ids.isEmpty ? [0] : ids.take(200).toList(),
            },
          );
      if (!ref.mounted || InviteStatus.fromJson(res.data!).waiting) return;
      await _save(null);
      await ref.read(premiumControllerProvider.notifier).refresh();
      // Only a line: the student may be in the middle of an exam.
      final context = rootMessengerKey.currentContext;
      if (context == null || !context.mounted) return;
      rootMessengerKey.currentState?.showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).inviteRewardTitle(terms.friendDays),
          ),
        ),
      );
    } catch (_) {
      // Tried again with the next answer, and when the app opens.
    } finally {
      _sending = false;
    }
  }
}

final inviteAnswersProvider = NotifierProvider<InviteAnswers, Set<int>?>(
  InviteAnswers.new,
);

/// Listens for links from the start of the app.
class InviteBridge extends ConsumerStatefulWidget {
  const InviteBridge({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<InviteBridge> createState() => _InviteBridgeState();
}

class _InviteBridgeState extends ConsumerState<InviteBridge> {
  @override
  void initState() {
    super.initState();
    // Kept awake, so every quiz page can count.
    ref.listenManual(inviteAnswersProvider, (_, _) {});
    // The switch can come later than the link, on slow internet.
    ref.listenManual(inviteTermsProvider, (_, terms) {
      if (terms == null) return;
      unawaited(ref.read(invitesProvider).act());
      unawaited(ref.read(inviteAnswersProvider.notifier).send());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(ref.read(invitesProvider).start());
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
