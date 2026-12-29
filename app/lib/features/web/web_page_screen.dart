import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/external/external_actions.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../l10n/gen/app_localizations.dart';

/// Links that only make sense in another app: email, phone, WhatsApp and Google Play.
bool opensOtherApp(Uri url) =>
    const {'mailto', 'tel', 'sms', 'whatsapp', 'market'}.contains(url.scheme) ||
    const {
      'wa.me',
      'api.whatsapp.com',
      'play.google.com',
    }.contains(url.host.toLowerCase());

/// A web page shown inside the app, so links never open the phone's browser.
class WebPageScreen extends ConsumerStatefulWidget {
  const WebPageScreen({super.key, required this.url, required this.title});
  final Uri url;
  final String title;

  @override
  ConsumerState<WebPageScreen> createState() => _WebPageScreenState();
}

class _WebPageScreenState extends ConsumerState<WebPageScreen> {
  late final WebViewController _web;
  late Uri _current = widget.url;
  late String _title = widget.title;
  var _loading = true;
  var _failed = false;
  var _canGoBack = false;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: _onLink,
          onPageStarted: _onStarted,
          onPageFinished: (_) => _onFinished(),
          onHttpError: (e) {
            // Also called for images and styles. Only the page itself matters.
            if (e.request?.uri == _current) _fail();
          },
          onWebResourceError: (e) {
            if (e.isForMainFrame ?? true) _fail();
          },
        ),
      )
      ..loadRequest(widget.url);
  }

  NavigationDecision _onLink(NavigationRequest request) {
    final url = Uri.tryParse(request.url);
    if (url == null) return NavigationDecision.prevent;
    if (opensOtherApp(url)) {
      ref.read(externalActionsProvider).openUrl(url);
      return NavigationDecision.prevent;
    }
    return const {'http', 'https', 'about'}.contains(url.scheme)
        ? NavigationDecision.navigate
        : NavigationDecision.prevent;
  }

  void _onStarted(String url) {
    if (!mounted) return;
    setState(() {
      _current = Uri.tryParse(url) ?? _current;
      _loading = true;
      _failed = false;
    });
  }

  void _fail() {
    if (mounted) setState(() => _failed = true);
  }

  Future<void> _onFinished() async {
    if (!mounted) return;
    final theme = Theme.of(context).brightness.name;
    String? title;
    var canGoBack = false;
    try {
      // Our pages follow the phone's theme. The student may have picked another in the app.
      await _web.runJavaScript(
        "document.documentElement.dataset.theme = '$theme'",
      );
      title = (await _web.getTitle())?.split(' · ').first.trim();
      canGoBack = await _web.canGoBack();
    } catch (_) {
      // The page still shows, only without these extras.
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _canGoBack = canGoBack;
      if (!_failed && title != null && title.isNotEmpty) _title = title;
    });
  }

  void _retry() {
    setState(() {
      _loading = true;
      _failed = false;
    });
    _web.loadRequest(_current);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PopScope(
      canPop: !_canGoBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _web.goBack();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_title)),
        body: Stack(
          children: [
            Positioned.fill(child: WebViewWidget(controller: _web)),
            // Covers the web view's own white or error page.
            if (_loading || _failed)
              Positioned.fill(
                child: ColoredBox(
                  color: context.ds.background,
                  child: _failed
                      ? Align(
                          alignment: Alignment.topLeft,
                          child: LoadError(
                            message: l.couldNotLoad,
                            retryLabel: l.tryAgain,
                            onRetry: _retry,
                          ),
                        )
                      : const Center(child: CircularProgressIndicator()),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
