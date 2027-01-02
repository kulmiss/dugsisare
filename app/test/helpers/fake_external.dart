import 'dart:typed_data';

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

  final pictures = <(Uint8List, String)>[];

  @override
  Future<void> sharePicture(Uint8List bytes, String text) async =>
      pictures.add((bytes, text));

  @override
  Future<void> requestReview() async => reviewRequests++;
}
