import 'package:dugsisare/core/router/router.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_api.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

/// Words cut in the middle on the screen, like "eveni" + "ng".
List<String> brokenWords(WidgetTester t) {
  final broken = <String>[];
  for (final p in t.allRenderObjects.whereType<RenderParagraph>().toSet().where(
    (p) => p.hasSize && p.attached,
  )) {
    final text = p.text.toPlainText();
    for (final w in RegExp(r'[A-Za-z]+').allMatches(text)) {
      final lines = p
          .getBoxesForSelection(
            TextSelection(baseOffset: w.start, extentOffset: w.end),
          )
          .map((b) => b.top.round())
          .toSet();
      if (lines.length > 1) broken.add('"${w[0]}" in "$text"');
    }
  }
  return broken;
}

void main() {
  for (final (size, text) in [
    (const Size(320, 568), 1.3),
    (const Size(360, 640), 2.0),
  ]) {
    for (final path in ['/home', '/progress', '/downloads', '/sign-in']) {
      testWidgets('$path breaks no word (${size.width}, text x$text)', (
        t,
      ) async {
        final api = FakeApi()
          ..on('GET', '/config', (_) => (200, configWithExamJson))
          ..on('GET', '/catalog', (_) => (200, catalogJson))
          ..on('GET', '/progress', (_) => (200, progressJson));
        final (_, c) = await pumpApp(
          t,
          prefs: {
            ...signedInPrefs,
            'auth_user':
                '{"id":1,"name":"Abdirahman Hassan","email":"a@x.com"}',
          },
          api: api,
          screen: size,
          textScale: text,
        );
        c.read(routerProvider).go(path);
        await settle(t);
        expect(brokenWords(t), isEmpty);
      });
    }
  }
}
