import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/content_repository.dart';
import '../../core/content/models.dart';
import '../../core/files/download_manager.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/format.dart';
import '../../l10n/gen/app_localizations.dart';
import '../premium/premium_access.dart';
import 'open_item.dart';

/// The box on the left: "EXAM / 2024", "SOLVED / 2024" or a book.
class ItemLead extends StatelessWidget {
  const ItemLead({super.key, required this.item, this.accentBar = false});
  final ContentItem item;

  /// The coloured bar beside a book.
  final bool accentBar;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final year = '${item.year ?? ''}';
    return switch (item.kind) {
      ContentKind.exam => LeadBox(top: l.examYearLabel, bottom: year),
      ContentKind.solution => LeadBox(top: l.solvedYearLabel, bottom: year),
      ContentKind.textbook => LeadBox(
        icon: Icons.menu_book_outlined,
        accentBar: accentBar,
      ),
    };
  }
}

/// One exam paper, its solutions or a textbook, with its download state on the right.
class ItemRow extends ConsumerWidget {
  const ItemRow({super.key, required this.item, this.trailing});
  final ContentItem item;
  final Widget? trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = context.ds;
    final t = Theme.of(context).textTheme;
    final s = ref.watch(downloadManagerProvider.select((d) => d[item.key]));
    final locked = item.isPremium && !ref.watch(premiumActiveProvider);
    final status = s?.status ?? DownloadStatus.none;

    final meta = <Widget>[];
    if (status == DownloadStatus.downloading) {
      meta.add(
        Text(
          l.downloadingPercent((s!.progress * 100).round()),
          style: t.bodySmall!.copyWith(color: c.accent),
        ),
      );
    } else if (status == DownloadStatus.queued) {
      meta.add(Text(l.waiting, style: t.bodySmall));
    } else if (status == DownloadStatus.failed &&
        s?.error != 'premium_required') {
      meta.add(
        Text(
          s?.error == 'no_space' ? l.downloadNoSpace : l.downloadFailed,
          style: t.bodySmall!.copyWith(color: c.danger),
        ),
      );
    } else {
      meta.add(
        item.isPremium
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lock_outline, size: 11, color: c.muted),
                  const SizedBox(width: 3),
                  Text(l.premium, style: t.bodySmall),
                ],
              )
            : Text(
                l.free,
                style: t.bodySmall!.copyWith(
                  color: c.accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
      );
      if (item.isNew) meta.add(Tag(l.newTag));
    }

    return InkWell(
      onTap: () => openOrDownload(context, ref, item),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            ItemLead(item: item, accentBar: true),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 3),
                  // On the next line when a small phone has no room beside each other.
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: meta,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing ??
                _StatusIcon(
                  item: item,
                  status: status,
                  progress: s?.progress ?? 0,
                  locked: locked,
                ),
          ],
        ),
      ),
    );
  }
}

/// "Solutions" under an exam paper. Same rules as every file: sign in, Premium,
/// download, open. It shows its own download, apart from the paper's.
class SolutionButton extends ConsumerWidget {
  const SolutionButton({super.key, required this.item});
  final ContentItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = context.ds;
    final t = Theme.of(context).textTheme;
    final s = ref.watch(downloadManagerProvider.select((d) => d[item.key]));
    final locked = item.isPremium && !ref.watch(premiumActiveProvider);
    final status = s?.status ?? DownloadStatus.none;
    final failed =
        status == DownloadStatus.failed && s?.error != 'premium_required';
    final note = switch (status) {
      DownloadStatus.downloading => l.downloadingPercent(
        (s!.progress * 100).round(),
      ),
      DownloadStatus.queued => l.waiting,
      DownloadStatus.failed when failed =>
        s?.error == 'no_space' ? l.downloadNoSpace : l.downloadFailed,
      _ => item.isPremium ? l.premium : l.free,
    };
    return Padding(
      // In line with the title of the paper above it.
      padding: const EdgeInsets.only(left: 58, bottom: 12),
      child: Semantics(
        container: true,
        button: true,
        label: '${item.title}, $note',
        excludeSemantics: true,
        onTap: () => openOrDownload(context, ref, item),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => openOrDownload(context, ref, item),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: c.hairline),
            ),
            child: Row(
              children: [
                Icon(Icons.task_alt, size: 16, color: c.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        l.solutions,
                        style: t.bodyMedium!.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        note,
                        style: t.bodySmall!.copyWith(
                          color: failed ? c.danger : null,
                        ),
                      ),
                      if (item.isNew && status == DownloadStatus.none)
                        Tag(l.newTag),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _StatusIcon(
                  item: item,
                  status: status,
                  progress: s?.progress ?? 0,
                  locked: locked,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusIcon extends StatelessWidget {
  const _StatusIcon({
    required this.item,
    required this.status,
    required this.progress,
    required this.locked,
  });
  final ContentItem item;
  final DownloadStatus status;
  final double progress;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    return SizedBox(
      width: 28,
      height: 28,
      child: switch (status) {
        DownloadStatus.done => Icon(
          Icons.check,
          key: Key('status-done-${item.key}'),
          size: 18,
          color: c.accent,
        ),
        DownloadStatus.downloading || DownloadStatus.queued => Padding(
          padding: const EdgeInsets.all(4),
          child: CircularProgressIndicator(
            key: Key('status-progress-${item.key}'),
            value: status == DownloadStatus.queued ? null : progress,
            strokeWidth: 1.6,
            color: c.accent,
            backgroundColor: c.hairline,
          ),
        ),
        _ when locked => Icon(Icons.lock_outline, size: 16, color: c.muted),
        DownloadStatus.failed => Icon(Icons.refresh, size: 18, color: c.danger),
        _ => Icon(Icons.download_outlined, size: 18, color: c.muted),
      },
    );
  }
}

/// "Download all · 34.9 MB" for the files this student can open and has not saved yet.
class DownloadAllButton extends ConsumerWidget {
  const DownloadAllButton({super.key, required this.items});
  final List<ContentItem> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = context.ds;
    final premium = ref.watch(premiumActiveProvider);
    // As text, so the button is built again only when a file is finished or removed,
    // not for every step of a running download.
    final done = ref
        .watch(
          downloadManagerProvider.select(
            (d) => [
              for (final i in items)
                if (d[i.key]?.status == DownloadStatus.done) i.key,
            ].join(','),
          ),
        )
        .split(',')
        .toSet();
    final todo = items
        .where((i) => (premium || !i.isPremium) && !done.contains(i.key))
        .toList();
    if (items.isEmpty || !ref.watch(featuresProvider).downloads) {
      return const SizedBox.shrink();
    }
    final size = todo.fold<int>(0, (a, i) => a + i.size);
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        style: TextButton.styleFrom(
          padding: EdgeInsets.zero,
          foregroundColor: todo.isEmpty ? c.muted : c.accent,
        ),
        onPressed: todo.isEmpty
            ? null
            : () {
                if (!canStartQuiz(context, ref, isPremium: false)) {
                  return; // same sign-in rule
                }
                ref.read(downloadManagerProvider.notifier).downloadAll(todo);
              },
        icon: Icon(
          todo.isEmpty ? Icons.check : Icons.download_outlined,
          size: 16,
        ),
        label: Text(
          todo.isEmpty ? l.allDownloaded : l.downloadAll(formatBytes(size)),
        ),
      ),
    );
  }
}
