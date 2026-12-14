import 'package:dugsisare/core/external/external_actions.dart';

/// Records links, shares and review prompts instead of leaving the app.
class FakeExternal implements ExternalActions {
  final opened = <Uri>[];
  final shared = <String>[];
  var reviewRequests = 0;

  @override
  Future<bool> openUrl(Uri url) async {
    opened.add(url);
    return true;
  }

  @override
  Future<void> share(String text) async => shared.add(text);

  @override
  Future<void> requestReview() async => reviewRequests++;
}
