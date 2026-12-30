import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/analytics/analytics.dart';
import '../../core/content/models.dart';
import '../../core/files/download_manager.dart';
import '../../core/files/secure_screen.dart';
import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../auth/sign_in_screen.dart';
import '../premium/premium_access.dart';
import 'last_read.dart';

/// In-app PDF reader. Decrypts into memory only. Zoom with two fingers.
/// Remembers the last page on this phone. Premium files block screenshots.
class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({super.key, required this.item});
  final ContentItem item;

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> {
  final _controller = PdfViewerController();
  Future<Uint8List>? _bytes;
  int _page = 1;
  int _pages = 0;

  @override
  void initState() {
    super.initState();
    _lastRead = ref.read(lastReadProvider.notifier);
    _page = _lastRead.pageFor(widget.item.key);
    if (widget.item.isPremium) SecureScreen.set(true);
    ref.read(analyticsProvider).event('content_open', {
      'kind': widget.item.kind.name,
      'item_id': '${widget.item.id}',
    });
  }

  late final LastReadController _lastRead;

  @override
  void dispose() {
    _lastRead.flush();
    if (widget.item.isPremium) SecureScreen.set(false);
    super.dispose();
  }

  bool get _allowed {
    final signedIn = ref.read(authControllerProvider) is SignedIn;
    final premiumOk = !widget.item.isPremium || ref.read(premiumActiveProvider);
    return signedIn && premiumOk;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.ds;
    final t = Theme.of(context).textTheme;
    ref.watch(authControllerProvider);
    ref.watch(premiumActiveProvider);
    final item = widget.item;
    final subtitle = item.kind == ContentKind.exam
        ? '${item.subjectName} · Paper ${item.paper}'
        : item.subjectName;

    Widget body;
    if (!_allowed) {
      final signedIn = ref.read(authControllerProvider) is SignedIn;
      body = Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.lock_outline, color: c.muted),
            const SizedBox(height: 12),
            Text(
              signedIn ? l.premiumRequired : l.signInToOpen,
              style: t.titleLarge!.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              l.signInToOpenBody,
              style: t.bodyMedium!.copyWith(color: c.muted),
            ),
            const SizedBox(height: 20),
            if (signedIn)
              FilledButton(
                onPressed: () => context.open('/premium'),
                child: Text(l.premiumTitle),
              )
            else
              const GoogleButton(),
          ],
        ),
      );
    } else {
      _bytes ??= ref.read(downloadManagerProvider.notifier).openBytes(item.key);
      body = FutureBuilder<Uint8List>(
        future: _bytes,
        builder: (context, snap) {
          if (snap.hasError) {
            return EmptyState(
              icon: Icons.error_outline,
              title: l.fileDamaged,
              body: '',
            );
          }
          if (!snap.hasData) {
            return const Center(
              child: CircularProgressIndicator(strokeWidth: 2),
            );
          }
          return ColoredBox(
            color: c.background,
            child: PdfViewer.data(
              snap.data!,
              sourceName: item.key,
              controller: _controller,
              initialPageNumber: _page,
              params: PdfViewerParams(
                backgroundColor: c.background,
                onViewerReady: (doc, ctrl) => setState(() {
                  _pages = doc.pages.length;
                  // The remembered page may be past the end of a shorter, corrected file.
                  if (_pages > 0) _page = _page.clamp(1, _pages);
                }),
                onPageChanged: (p) {
                  if (p == null) return;
                  setState(() => _page = p);
                  ref.read(lastReadProvider.notifier).save(item.key, p);
                },
              ),
            ),
          );
        },
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  SquareIconButton(
                    icon: Icons.chevron_left,
                    onTap: () => context.pop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subtitle,
                          style: t.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          item.title,
                          style: t.titleSmall!.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Row(
                children: [
                  Icon(Icons.check, size: 13, color: c.accent),
                  const SizedBox(width: 4),
                  Text(
                    l.offline,
                    style: t.bodySmall!.copyWith(color: c.accent),
                  ),
                  const SizedBox(width: 14),
                  Icon(Icons.verified_user_outlined, size: 13, color: c.muted),
                  const SizedBox(width: 4),
                  Text(l.encrypted, style: t.bodySmall),
                ],
              ),
            ),
            Divider(color: c.hairline),
            Expanded(child: body),
            if (_allowed && _pages > 0)
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: c.hairline)),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: MaterialLocalizations.of(context)
                            .previousPageTooltip,
                        icon: const Icon(Icons.chevron_left),
                        onPressed: _page > 1
                            ? () => _controller.goToPage(pageNumber: _page - 1)
                            : null,
                      ),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Text(
                                  l.page(_page),
                                  style: t.bodySmall!.copyWith(
                                    color: c.text,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const Spacer(),
                                Text(l.ofPages(_pages), style: t.bodySmall),
                              ],
                            ),
                            const SizedBox(height: 6),
                            LinearProgressIndicator(
                              value: _page / _pages,
                              minHeight: 2,
                              color: c.accent,
                              backgroundColor: c.hairline,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: MaterialLocalizations.of(context)
                            .nextPageTooltip,
                        icon: const Icon(Icons.chevron_right),
                        onPressed: _page < _pages
                            ? () => _controller.goToPage(pageNumber: _page + 1)
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
