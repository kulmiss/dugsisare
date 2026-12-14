import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';

/// Placeholder until Phase 4 (WaafiPay).
class PremiumScreen extends StatelessWidget {
  const PremiumScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const Key('premium-screen'),
    appBar: AppBar(),
    body: Center(child: Text(AppLocalizations.of(context).premiumTitle)),
  );
}
