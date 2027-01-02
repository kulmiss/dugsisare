import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/external/external_actions.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../auth/sign_in_screen.dart';
import 'invites.dart';

/// "48 of 55 in Biology 2025", for a picture of a result.
typedef QuizScore = ({int correct, int total, String exam});

final _pictureProvider = FutureProvider.autoDispose.family<Uint8List, String>((
  ref,
  url,
) async {
  try {
    final res = await ref
        .watch(dioProvider)
        .get<List<int>>(
          url,
          options: Options(responseType: ResponseType.bytes),
        );
    return Uint8List.fromList(res.data!);
  } on DioException catch (e) {
    throw toApiException(e);
  }
});

/// Pictures for a Status or Story. One tap shares the picture with the student's link.
class InvitePicturesScreen extends ConsumerWidget {
  const InvitePicturesScreen({super.key, this.score});

  /// Opened from a result: a picture of it comes first.
  final QuizScore? score;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final signedIn = ref.watch(authControllerProvider) is SignedIn;
    final async = ref.watch(inviteStatusProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.inviteStatusTitle)),
      body: PhoneWidth(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              sliver: SliverToBoxAdapter(
                child: Text(
                  signedIn ? l.inviteStatusBody : l.inviteSignIn,
                  style: t.bodyMedium!.copyWith(color: context.ds.muted),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              sliver: !signedIn
                  ? const SliverToBoxAdapter(child: GoogleButton())
                  : switch (async) {
                      AsyncValue(:final value?) => SliverGrid(
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 12,
                              crossAxisSpacing: 12,
                              childAspectRatio: 9 / 16,
                            ),
                        delegate: SliverChildListDelegate([
                          if (score case final s?)
                            _ScoreTile(score: s, text: value.text),
                          for (final url in value.pictures)
                            _PictureTile(url: url, text: value.text),
                        ]),
                      ),
                      AsyncError() => SliverToBoxAdapter(
                        child: LoadError(
                          message: l.inviteNoPictures,
                          retryLabel: l.tryAgain,
                          onRetry: () => ref.invalidate(inviteStatusProvider),
                        ),
                      ),
                      _ => const SliverToBoxAdapter(child: SkeletonCards()),
                    },
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({super.key, required this.child, required this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: AppLocalizations.of(context).inviteSharePicture,
    child: GestureDetector(
      onTap: onTap,
      child: ClipRRect(borderRadius: BorderRadius.circular(14), child: child),
    ),
  );
}

class _PictureTile extends ConsumerWidget {
  const _PictureTile({required this.url, required this.text});
  final String url;
  final String text;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final picture = ref.watch(_pictureProvider(url));
    final bytes = picture.value;
    return _Tile(
      onTap: bytes != null
          ? () => ref.read(externalActionsProvider).sharePicture(bytes, text)
          : picture.hasError
          ? () => ref.invalidate(_pictureProvider(url))
          : null,
      child: bytes != null
          // Small on screen: a phone with little memory must not keep it in full size.
          ? Image.memory(bytes, fit: BoxFit.cover, cacheWidth: 540)
          : ColoredBox(
              color: context.ds.hairline,
              child: picture.hasError
                  ? Icon(Icons.refresh, color: context.ds.muted)
                  : null,
            ),
    );
  }
}

class _ScoreTile extends ConsumerStatefulWidget {
  const _ScoreTile({required this.score, required this.text});
  final QuizScore score;
  final String text;

  @override
  ConsumerState<_ScoreTile> createState() => _ScoreTileState();
}

class _ScoreTileState extends ConsumerState<_ScoreTile> {
  final _picture = GlobalKey();

  Future<void> _share() async {
    final box =
        _picture.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (box == null) return;
    final actions = ref.read(externalActionsProvider);
    // 360 x 640 drawn three times as large: 1080 x 1920, the size of a Status.
    final image = await box.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (data == null) return;
    await actions.sharePicture(data.buffer.asUint8List(), widget.text);
  }

  @override
  Widget build(BuildContext context) => _Tile(
    key: const Key('score-picture'),
    onTap: _share,
    child: FittedBox(
      fit: BoxFit.cover,
      child: RepaintBoundary(key: _picture, child: ScorePicture(widget.score)),
    ),
  );
}

/// A Status picture of a quiz result. Always the same size and colours, whatever the phone has.
class ScorePicture extends StatelessWidget {
  const ScorePicture(this.score, {super.key});
  final QuizScore score;

  static const _cream = Color(0xFFFBF7EE);
  static const _gold = Color(0xFFF3D48A);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    const base = TextStyle(
      fontFamily: AppTheme.fontFamily,
      color: _cream,
      fontWeight: FontWeight.w700,
      decoration: TextDecoration.none,
    );
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: 360,
        height: 640,
        color: LogoMark.background,
        child: Stack(
          children: [
            Positioned(
              left: -100,
              right: -100,
              bottom: -200,
              child: SvgPicture.asset('assets/logo/mark.svg', height: 560),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 64, 28, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.appName, style: base.copyWith(fontSize: 17)),
                  const SizedBox(height: 22),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      l.challengeScore(score.correct, score.total),
                      style: base.copyWith(
                        fontSize: 58,
                        letterSpacing: -2,
                        height: 1.1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l.challengeIn(score.exam),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: base.copyWith(fontSize: 22, height: 1.25),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l.challengeAsk,
                    style: base.copyWith(fontSize: 20, color: _gold),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
