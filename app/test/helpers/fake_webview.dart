import 'package:flutter/widgets.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

/// A web view with no browser behind it. Tests drive the page events.
class FakeWebViewPlatform extends WebViewPlatform {
  late FakeWebViewController controller;
  late FakeNavigationDelegate delegate;

  static FakeWebViewPlatform install() {
    final p = FakeWebViewPlatform();
    WebViewPlatform.instance = p;
    return p;
  }

  @override
  PlatformWebViewController createPlatformWebViewController(
    PlatformWebViewControllerCreationParams params,
  ) => controller = FakeWebViewController(params);

  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(
    PlatformNavigationDelegateCreationParams params,
  ) => delegate = FakeNavigationDelegate(params);

  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
    PlatformWebViewWidgetCreationParams params,
  ) => FakeWebViewWidget(params);
}

class FakeWebViewController extends PlatformWebViewController {
  FakeWebViewController(super.params) : super.implementation();

  final loaded = <Uri>[];
  final scripts = <String>[];
  String? title;
  var backs = 0;
  var hasHistory = false;

  @override
  Future<void> loadRequest(LoadRequestParams params) async =>
      loaded.add(params.uri);
  @override
  Future<void> setJavaScriptMode(JavaScriptMode mode) async {}
  @override
  Future<void> setBackgroundColor(Color color) async {}
  @override
  Future<void> setPlatformNavigationDelegate(
    PlatformNavigationDelegate handler,
  ) async {}
  @override
  Future<void> runJavaScript(String javaScript) async =>
      scripts.add(javaScript);
  @override
  Future<String?> getTitle() async => title;
  @override
  Future<bool> canGoBack() async => hasHistory;
  @override
  Future<void> goBack() async => backs++;
}

class FakeNavigationDelegate extends PlatformNavigationDelegate {
  FakeNavigationDelegate(super.params) : super.implementation();

  late NavigationRequestCallback request;
  late PageEventCallback started;
  late PageEventCallback finished;
  late HttpResponseErrorCallback httpError;
  late WebResourceErrorCallback resourceError;

  @override
  Future<void> setOnNavigationRequest(NavigationRequestCallback cb) async =>
      request = cb;
  @override
  Future<void> setOnPageStarted(PageEventCallback cb) async => started = cb;
  @override
  Future<void> setOnPageFinished(PageEventCallback cb) async => finished = cb;
  @override
  Future<void> setOnHttpError(HttpResponseErrorCallback cb) async =>
      httpError = cb;
  @override
  Future<void> setOnWebResourceError(WebResourceErrorCallback cb) async =>
      resourceError = cb;
}

class FakeWebViewWidget extends PlatformWebViewWidget {
  FakeWebViewWidget(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
