import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../l10n/gen/app_localizations.dart';
import 'quiz_content.dart';
import 'quiz_models.dart';

/// The picture of a question. White behind it, also in dark mode: the drawings come from
/// the exam paper and have black lines. A tap makes it as big as the phone.
class QuestionPicture extends ConsumerWidget {
  const QuestionPicture(this.image, {super.key});
  final QuizImage image;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = context.ds;
    final key = (path: image.path, sha256: image.sha256, size: image.size);
    final bytes = ref.watch(quizPictureProvider(key));
    final width = image.width ?? 0;
    final height = image.height ?? 0;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      constraints: const BoxConstraints(maxHeight: 260),
      padding: const EdgeInsets.all(10),
      alignment: Alignment.center,
      // The size is known before the picture is there, so the answers do not jump.
      child: AspectRatio(
        aspectRatio: width > 0 && height > 0 ? width / height : 1.6,
        child: switch (bytes) {
          AsyncData(:final value) => Semantics(
            image: true,
            label: l.pictureOf,
            child: GestureDetector(
              onTap: () => showDialog<void>(
                context: context,
                builder: (_) => _BigPicture(MemoryImage(value)),
              ),
              child: Image.memory(
                value,
                fit: BoxFit.contain,
                gaplessPlayback: true,
              ),
            ),
          ),
          AsyncError() => InkWell(
            onTap: () => ref.invalidate(quizPictureProvider(key)),
            child: Center(
              child: Text(
                l.pictureFailed,
                textAlign: TextAlign.center,
                // On white in both themes.
                style: TextStyle(color: DsColors.light.muted, fontSize: 13),
              ),
            ),
          ),
          _ => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        },
      ),
    );
  }
}

class _BigPicture extends StatelessWidget {
  const _BigPicture(this.image);
  final ImageProvider image;

  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
    backgroundColor: Colors.white,
    child: Stack(
      children: [
        Positioned.fill(
          child: InteractiveViewer(
            maxScale: 5,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Image(image: image, fit: BoxFit.contain),
            ),
          ),
        ),
        SafeArea(
          child: IconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            icon: const Icon(Icons.close, color: Colors.black87),
            onPressed: () => Navigator.pop(context),
          ),
        ),
      ],
    ),
  );
}
