import 'package:material_ui/material_ui.dart';

import '../../core/widgets/ds_widgets.dart';
import '../../l10n/gen/app_localizations.dart';
import '../shell/app_shell.dart';

class DownloadsScreen extends StatelessWidget {
  const DownloadsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SafeArea(
      child: PhoneWidth(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          children: [
            PageTitle(l.downloadsTitle),
            EmptyState(
              icon: Icons.cloud_download_outlined,
              title: l.nothingYet,
              body: l.nothingYetBody,
            ),
          ],
        ),
      ),
    );
  }
}
