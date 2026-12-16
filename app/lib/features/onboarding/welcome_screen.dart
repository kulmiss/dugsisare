import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../l10n/gen/app_localizations.dart';

/// Three short welcome screens, shown on the first open only.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _page = PageController();
  int _index = 0;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _next() {
    HapticFeedback.selectionClick();
    if (_index == 2) {
      widget.onDone();
    } else {
      _page.nextPage(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.ds;
    final pages = [
      (Icons.description_outlined, l.welcome1Title, l.welcome1Body),
      (Icons.menu_book_outlined, l.welcome2Title, l.welcome2Body),
      (Icons.check_circle_outline, l.welcome3Title, l.welcome3Body),
    ];
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const LogoMark(size: 28),
                    const Spacer(),
                    if (_index < 2)
                      TextButton(
                        onPressed: widget.onDone,
                        child: Text(l.skip, style: TextStyle(color: c.muted)),
                      ),
                  ],
                ),
                Expanded(
                  child: PageView(
                    controller: _page,
                    onPageChanged: (i) => setState(() => _index = i),
                    children: [
                      for (final (i, p) in pages.indexed)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '0${i + 1}',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                            const SizedBox(height: 20),
                            Icon(p.$1, size: 32, color: c.accent),
                            const SizedBox(height: 20),
                            Text(
                              p.$2,
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              p.$3,
                              style: Theme.of(context).textTheme.bodyLarge!
                                  .copyWith(color: c.muted, height: 1.5),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < 3; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.only(right: 6),
                        width: i == _index ? 18 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: i == _index ? c.accent : c.hairline,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _next,
                  child: Text(_index == 2 ? l.getStarted : l.next),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
