import 'package:dugsisare/core/app_info.dart';
import 'package:dugsisare/core/external/external_actions.dart';
import 'package:dugsisare/features/web/web_page_screen.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/fake_external.dart';
import '../../helpers/fake_webview.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';

final l = AppLocalizationsEn();

void main() {
  late FakeWebViewPlatform web;
  late FakeExternal ext;

  setUp(() {
    web = FakeWebViewPlatform.install();
    ext = FakeExternal();
  });

  Future<void> openRow(
    WidgetTester t,
    String row, {
    ThemeMode themeMode = ThemeMode.light,
  }) async {
    await pumpApp(
      t,
      prefs: signedInPrefs,
      api: FakeApi()
        ..on('GET', '/catalog', (_) => (200, catalogJson))
        ..on('GET', '/config', (_) => (200, configJson)),
      location: '/profile',
      themeMode: themeMode,
      overrides: [externalActionsProvider.overrideWithValue(ext)],
    );
    await scrollToCenter(t, find.text(row));
    await t.tap(find.text(row));
    await settle(t);
  }

  testWidgets('privacy and terms open inside the app', (t) async {
    await openRow(t, l.privacyPolicy);
    expect(find.byType(WebPageScreen), findsOneWidget);
    expect(web.controller.loaded, [webPage('/privacy')]);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    web.delegate.finished('${webPage('/privacy')}');
    await settle(t);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await t.binding.handlePopRoute();
    await settle(t);
    expect(find.byType(WebPageScreen), findsNothing);

    await scrollToCenter(t, find.text(l.termsOfUse));
    await t.tap(find.text(l.termsOfUse));
    await settle(t);
    expect(web.controller.loaded, [webPage('/terms')]);
    expect(ext.opened, isEmpty);
  });

  testWidgets('links in a page stay inside, except ones for other apps', (
    t,
  ) async {
    await openRow(t, l.privacyPolicy);
    Future<NavigationDecision> tapLink(String url, {bool main = true}) async =>
        web.delegate.request(NavigationRequest(url: url, isMainFrame: main));

    expect(await tapLink('${webPage('/terms')}'), NavigationDecision.navigate);
    expect(await tapLink('https://example.com/a'), NavigationDecision.navigate);
    expect(ext.opened, isEmpty);
    for (final url in [
      'mailto:help@example.com',
      'tel:+252610000000',
      'https://wa.me/252610000000',
      '$playStoreUrl',
    ]) {
      expect(await tapLink(url), NavigationDecision.prevent);
      expect(ext.opened.last, Uri.parse(url));
    }
    // A page must not be able to start arbitrary apps.
    final n = ext.opened.length;
    expect(await tapLink('intent://x#Intent;end'), NavigationDecision.prevent);
    expect(await tapLink('file:///data/x'), NavigationDecision.prevent);
    expect(ext.opened, hasLength(n));
  });

  testWidgets('no internet shows Try again, which loads the page again', (
    t,
  ) async {
    await openRow(t, l.privacyPolicy);
    web.delegate.resourceError(
      const WebResourceError(
        errorCode: -2,
        description: 'offline',
        isForMainFrame: true,
      ),
    );
    web.delegate.finished('${webPage('/privacy')}');
    await settle(t);
    expect(find.text(l.couldNotLoad), findsOneWidget);

    await t.tap(find.text(l.tryAgain));
    await settle(t);
    expect(find.text(l.couldNotLoad), findsNothing);
    expect(web.controller.loaded, hasLength(2));
  });

  testWidgets('a server error on the page counts, on an image it does not', (
    t,
  ) async {
    await openRow(t, l.privacyPolicy);
    void fail(Uri uri) => web.delegate.httpError(
      HttpResponseError(
        request: WebResourceRequest(uri: uri),
        response: WebResourceResponse(uri: uri, statusCode: 500),
      ),
    );
    web.delegate.started('${webPage('/privacy')}');
    fail(webPage('/images/logo.svg'));
    await settle(t);
    expect(find.text(l.couldNotLoad), findsNothing);
    fail(webPage('/privacy'));
    await settle(t);
    expect(find.text(l.couldNotLoad), findsOneWidget);
  });

  testWidgets('back goes to the previous page first; the title follows', (
    t,
  ) async {
    await openRow(t, l.privacyPolicy);
    web.controller
      ..hasHistory = true
      ..title = 'Terms of use · Dugsi Sare';
    web.delegate.started('${webPage('/terms')}');
    web.delegate.finished('${webPage('/terms')}');
    await settle(t);
    expect(find.widgetWithText(AppBar, 'Terms of use'), findsOneWidget);
    await t.binding.handlePopRoute();
    await settle(t);
    expect(web.controller.backs, 1);
    expect(find.byType(WebPageScreen), findsOneWidget);
  });

  testWidgets('the page uses the theme picked in the app', (t) async {
    await openRow(t, l.privacyPolicy, themeMode: ThemeMode.dark);
    web.delegate.finished('${webPage('/privacy')}');
    await settle(t);
    expect(web.controller.scripts.single, contains("theme = 'dark'"));
  });
}
