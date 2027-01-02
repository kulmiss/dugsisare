import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What an invite or exam link says.
class AppLink {
  const AppLink({this.code, this.subjectId, this.examId});
  final String? code;
  final int? subjectId;
  final int? examId;

  bool get hasExam => subjectId != null && examId != null;

  /// "https://site/i/CODE", "https://site/e/3/41/CODE", "dugsisare://open/i/CODE", or the
  /// note Google Play keeps: "invite=CODE" or "exam=3-41&invite=CODE". Null: none of these.
  static AppLink? parse(String? text) {
    if (text == null || text.isEmpty) return null;
    if (!text.contains('://')) {
      final Map<String, String> note;
      try {
        note = Uri.splitQueryString(text);
      } catch (_) {
        return null;
      }
      final exam = (note['exam'] ?? '').split('-').map(int.tryParse).toList();
      return _of(
        note['invite'],
        exam.firstOrNull,
        exam.length == 2 ? exam[1] : null,
      );
    }
    final parts = Uri.tryParse(text)?.pathSegments ?? const [];
    final i = parts.indexWhere((p) => p == 'i' || p == 'e');
    if (i < 0) return null;
    String? at(int n) => i + n < parts.length ? parts[i + n] : null;
    return parts[i] == 'i'
        ? _of(at(1), null, null)
        : _of(at(3), int.tryParse(at(1) ?? ''), int.tryParse(at(2) ?? ''));
  }

  static AppLink? _of(String? code, int? subject, int? exam) {
    final c = code?.toLowerCase() ?? '';
    final link = AppLink(
      code: RegExp(r'^[a-z0-9]{4,16}$').hasMatch(c) ? c : null,
      subjectId: exam == null ? null : subject,
      examId: subject == null ? null : exam,
    );
    return link.code == null && !link.hasExam ? null : link;
  }
}

/// The phone's side of the links. Tests swap it for a fake.
abstract class InviteLinks {
  /// The link that started the app. Given once.
  Future<String?> initialLink();

  /// Links tapped while the app is open.
  void listen(void Function(String link) onLink);

  /// What Google Play kept of the link before the install. Empty: nothing. Null: not known yet.
  Future<String?> referrer();

  /// Android's own id of this phone for this app. Only a hash of it is ever sent.
  Future<String?> phone();

  /// False for an APK. Null: not known.
  Future<bool?> fromPlay();
}

class PluginInviteLinks implements InviteLinks {
  static const _channel = MethodChannel('com.kulmis.dugsisare/invites');

  Future<T?> _ask<T>(String method) async {
    try {
      return await _channel
          .invokeMethod<T>(method)
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      return null; // another kind of phone, or Google Play does not answer
    }
  }

  @override
  Future<String?> initialLink() => _ask('initialLink');
  @override
  Future<String?> referrer() => _ask('referrer');
  @override
  Future<String?> phone() => _ask('phone');
  @override
  Future<bool?> fromPlay() => _ask('fromPlay');

  @override
  void listen(void Function(String link) onLink) =>
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'link') onLink(call.arguments as String);
      });
}

final inviteLinksProvider = Provider<InviteLinks>((_) => PluginInviteLinks());
