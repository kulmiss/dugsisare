import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/content_repository.dart';
import '../../core/content/models.dart';
import '../../core/files/download_manager.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/format.dart';
import '../../l10n/gen/app_localizations.dart';
import '../reader/last_read.dart';
import '../shell/app_shell.dart';
import '../subject/item_row.dart';

/// Saved files, space used, delete. Also the storage screen.
class DownloadsScreen extends ConsumerStatefulWidget {
  const DownloadsScreen({super.key});

  @override
  ConsumerState<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends ConsumerState<DownloadsScreen> {
  int _filter = 0;

  Future<void> _confirmDelete(ContentItem item) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.deleteFileTitle),
        content: Text(l.deleteFileBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(l.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(l.delete, style: TextStyle(color: context.ds.danger)),
          ),
        ],
      ),
    );
    if (ok == true) {
      HapticFeedback.mediumImpact();
      await ref.read(downloadManagerProvider.notifier).delete(item.key);
      await ref.read(lastReadProvider.notifier).forget(item.key);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.ds;
    final t = Theme.of(context).textTheme;
    final states = ref.watch(downloadManagerProvider);
    final dm = ref.read(downloadManagerProvider.notifier);
    final saved = dm.downloaded();
    final active = states.values
        .where(
          (s) =>
              s.item != null &&
              (s.status == DownloadStatus.downloading ||
                  s.status == DownloadStatus.queued ||
                  // Stopped (no internet): stays here, a tap tries again.
                  s.status == DownloadStatus.failed),
        )
        .map((s) => s.item!)
        .toList();
    final f = ref.watch(featuresProvider);
    // Files of a kind the admin switched off stay on the phone but are hidden.
    // A saved file that is being updated shows once, with its progress.
    final activeKeys = {for (final i in active) i.key};
    final other = ref.watch(isOtherGradeProvider);
    final everyGrade = [
      ...active,
      ...saved.map((d) => d.item).where((i) => !activeKeys.contains(i.key)),
    ].where((i) => f.showsKind(i.kind)).toList();
    final all = everyGrade.where((i) => !other(i.subjectId)).toList();
    final hidden = everyGrade.length - all.length;
    final savedHere = saved
        .where((d) => f.showsKind(d.item.kind) && !other(d.item.subjectId))
        .toList();
    final shown = switch (_filter) {
      1 => all.where((i) => i.kind == ContentKind.exam).toList(),
      2 => all.where((i) => i.kind == ContentKind.textbook).toList(),
      _ => all,
    };

    return SafeArea(
      child: PhoneWidth(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          children: [
            PageTitle(l.downloadsTitle),
            if (all.isEmpty)
              EmptyState(
                icon: Icons.cloud_download_outlined,
                title: l.nothingSaved,
                body: l.nothingSavedBody,
                action: TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: () => context.go('/home'),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(l.browseSubjects),
                      const Icon(Icons.chevron_right, size: 16),
                    ],
                  ),
                ),
              )
            else ...[
              const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.verified_user_outlined,
                      size: 20,
                      color: c.accent,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.downloadsSummary(
                              savedHere.length,
                              formatBytes(
                                savedHere.fold(
                                  0,
                                  (sum, d) => sum + d.item.size,
                                ),
                              ),
                            ),
                            style: t.bodyMedium!.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(l.downloadsNote, style: t.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(),
              if (f.exams && f.textbooks)
                Wrap(
                  children: [
                    for (final (i, label) in [
                      l.tabAll,
                      l.tabExams,
                      l.tabTextbooks,
                    ].indexed)
                      Padding(
                        padding: const EdgeInsets.only(right: 18),
                        child: Semantics(
                          button: true,
                          selected: i == _filter,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() => _filter = i),
                            // Room above and below, so a finger does not miss the word.
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: i == _filter
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: i == _filter ? c.text : c.muted,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                )
              else
                const SizedBox(height: 12),
              for (final item in shown) ...[
                ItemRow(
                  key: ValueKey('dl-${item.key}'),
                  item: item,
                  trailing: states[item.key]?.status == DownloadStatus.done
                      ? IconButton(
                          tooltip: l.delete,
                          icon: Icon(
                            Icons.delete_outline,
                            size: 19,
                            color: c.muted,
                          ),
                          onPressed: () => _confirmDelete(item),
                        )
                      : null,
                ),
                const Divider(),
              ],
            ],
            if (hidden > 0)
              Padding(
                key: const Key('other-grade-files'),
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  l.downloadsOtherGrades(hidden),
                  style: t.bodySmall!.copyWith(color: c.muted),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
