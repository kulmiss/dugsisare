import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../l10n/gen/app_localizations.dart';
import '../progress/progress_repository.dart';

/// "Report a mistake": one tap on what is wrong. It goes to the Reports page in the
/// admin, now or when the phone has internet again.
Future<void> showReportSheet(
  BuildContext context,
  WidgetRef ref,
  int questionId,
) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final repo = ref.read(progressRepositoryProvider);
  final reason = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true, // as high as it needs, also with large text
    showDragHandle: true,
    backgroundColor: context.ds.surface,
    builder: (_) => const _ReportSheet(),
  );
  if (reason == null) return;
  HapticFeedback.lightImpact();
  final sent = await repo.report(questionId, reason);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 3),
        content: Text(sent ? l.reportThanks : l.reportLater),
      ),
    );
}

class _ReportSheet extends StatelessWidget {
  const _ReportSheet();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final reasons = [
      ('answer', l.reportAnswer),
      ('unclear', l.reportUnclear),
      ('picture', l.reportPicture),
      ('other', l.reportOther),
    ];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(child: Text(l.reportTitle, style: t.headlineSmall)),
                SquareIconButton(
                  icon: Icons.close,
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(l.reportBody, style: t.bodyMedium!.copyWith(color: c.muted)),
            const SizedBox(height: 8),
            for (final (i, (key, label)) in reasons.indexed) ...[
              if (i > 0) const Divider(),
              InkWell(
                key: Key('report-$key'),
                onTap: () => Navigator.pop(context, key),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  child: Row(
                    children: [
                      Expanded(child: Text(label, style: t.bodyLarge)),
                      Icon(Icons.chevron_right, size: 20, color: c.muted),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
