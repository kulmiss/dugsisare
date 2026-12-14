import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_controller.dart';

/// Phase 1 Home: greeting and an empty subjects area. Content comes in Phase 3.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final auth = ref.watch(authControllerProvider);
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? l.goodMorning
        : (hour < 17 ? l.goodAfternoon : l.goodEvening);
    final title = auth is SignedIn
        ? l.greetingName(greeting, auth.user.firstName)
        : greeting;
    return SafeArea(
      child: PhoneWidth(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          children: [
            const SizedBox(height: 24),
            Text(title, style: Theme.of(context).textTheme.headlineSmall),
            SectionLabel(l.subjects),
            EmptyState(
              icon: Icons.inbox_outlined,
              title: l.nothingYet,
              body: l.nothingYetBody,
            ),
            Divider(color: context.ds.hairline),
          ],
        ),
      ),
    );
  }
}
