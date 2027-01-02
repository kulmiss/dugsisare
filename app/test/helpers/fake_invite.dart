import 'package:dugsisare/features/invite/invite_links.dart';

import 'sample_data.dart';

class FakeInviteLinks implements InviteLinks {
  FakeInviteLinks({this.first, this.note = '', this.play = true});
  String? first;
  String? note;
  bool? play;
  void Function(String link)? onLink;

  @override
  Future<String?> initialLink() async => first;
  @override
  void listen(void Function(String link) onLink) => this.onLink = onLink;
  @override
  Future<String?> referrer() async => note;
  @override
  Future<String?> phone() async => 'a1b2c3';
  @override
  Future<bool?> fromPlay() async => play;
}

/// GET /config with Invite friends switched on.
Map<String, Object?> inviteConfig({
  int days = 3,
  int friendDays = 3,
  int questions = 0,
  int? maxDays = 30,
}) => {
  ...configJson,
  'invite': {
    'days': days,
    'friend_days': friendDays,
    'questions': questions,
    'max_days': maxDays,
  },
};

/// GET /invite.
Map<String, Object?> inviteStatus({
  int questions = 0,
  int earned = 6,
  int joined = 2,
  int? answered,
  bool canClaim = false,
  List<String> pictures = const [],
}) => {
  'days': 3,
  'friend_days': 3,
  'questions': questions,
  'max_days': 30,
  'link': 'https://site.test/i/k7m2pqr',
  'message': 'Open my link:',
  'earned_days': earned,
  'joined': joined,
  'finished': joined,
  'pictures': pictures,
  'answered': answered,
  'can_claim': canClaim,
};
