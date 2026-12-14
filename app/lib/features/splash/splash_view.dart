import 'package:material_ui/material_ui.dart';

import '../../core/widgets/ds_widgets.dart';

/// Logo only. Matches the Android launch screen so the switch is invisible.
class SplashView extends StatelessWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: LogoMark(size: 72)));
}
