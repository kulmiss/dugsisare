import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/content_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/choice_list.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../l10n/gen/app_localizations.dart';
import '../grade/grade_controller.dart';
import '../region/region_controller.dart';

/// Three short welcome screens, then the student's grade and region. First open only.
/// The answers stay on the phone and go to the account at sign-in.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  static const _gradePage = 3;
  static const _regionPage = 4;
  final _page = PageController();
  int _index = 0;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _goTo(int page) => _page.animateToPage(
    page,
    duration: const Duration(milliseconds: 260),
    curve: Curves.easeOutCubic,
  );

  void _next() {
    HapticFeedback.selectionClick();
    _index == _regionPage ? widget.onDone() : _goTo(_index + 1);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.ds;
    // The grades come from the server. Without them the student can go on, and Home asks later.
    final gradeMissing =
        ref.watch(visibleCatalogProvider).value?.needsGrade ?? false;
    final regionMissing = ref.watch(regionChoiceProvider) == null;
    final canGoOn = switch (_index) {
      _gradePage => !gradeMissing,
      _regionPage => !regionMissing,
      _ => true,
    };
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
                    if (_index < _gradePage)
                      TextButton(
                        onPressed: () => _goTo(_gradePage),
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
                        FillOrScroll(
                          child: Column(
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
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                p.$3,
                                style: Theme.of(context).textTheme.bodyLarge!
                                    .copyWith(color: c.muted, height: 1.5),
                              ),
                            ],
                          ),
                        ),
                      const _GradePage(),
                      // A swipe cannot pass the grade question either.
                      if (!gradeMissing || _index == _regionPage)
                        const _RegionPage(),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (var i = 0; i <= _regionPage; i++)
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
                  onPressed: canGoOn ? _next : null,
                  child: Text(_index == _regionPage ? l.getStarted : l.next),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GradePage extends ConsumerWidget {
  const _GradePage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final answer = ref.watch(visibleCatalogProvider);
    final catalog = answer.value;
    final grades = catalog?.grades ?? const [];
    final small = Theme.of(context).textTheme.bodyMedium!
        .copyWith(color: context.ds.muted);
    return _QuestionPage(
      storageKey: 'welcome-grades',
      title: l.gradeQuestion,
      body: l.gradeQuestionBody,
      children: [
        for (final g in grades)
          ChoiceRow(
            key: Key('welcome-grade-${g.id}'),
            label: g.name,
            selected: !catalog!.needsGrade && g.id == catalog.grade?.id,
            onTap: () => ref.read(gradeChoiceProvider.notifier).pick(g.id),
          ),
        if (grades.isEmpty)
          if (catalog == null && !answer.hasError)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            Text(
              catalog == null ? l.welcomeGradesOffline : l.welcomeGradesSoon,
              style: small,
            )
        else ...[
          const SizedBox(height: 16),
          Text(l.welcomeGradeMissing, style: small),
        ],
      ],
    );
  }
}

class _RegionPage extends ConsumerWidget {
  const _RegionPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final picked = ref.watch(regionChoiceProvider);
    return _QuestionPage(
      storageKey: 'welcome-regions',
      title: l.regionQuestion,
      body: l.regionQuestionBody,
      children: [
        for (final MapEntry(:key, :value) in regions.entries)
          ChoiceRow(
            key: Key('welcome-region-$key'),
            label: value,
            selected: key == picked,
            onTap: () => ref.read(regionChoiceProvider.notifier).pick(key),
          ),
      ],
    );
  }
}

/// A question with its answers under it. All of it scrolls, for small phones.
class _QuestionPage extends StatefulWidget {
  const _QuestionPage({
    required this.storageKey,
    required this.title,
    required this.body,
    required this.children,
  });
  final String storageKey;
  final String title;
  final String body;
  final List<Widget> children;

  @override
  State<_QuestionPage> createState() => _QuestionPageState();
}

class _QuestionPageState extends State<_QuestionPage> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    // Its own Material: otherwise the tapped colour is drawn over the logo and the button.
    return Material(
      type: MaterialType.transparency,
      // Always there when the list is longer than the screen, so nobody thinks it ends early.
      child: Scrollbar(
        controller: _scroll,
        thumbVisibility: true,
        child: ListView(
          key: PageStorageKey(widget.storageKey),
          controller: _scroll,
          padding: const EdgeInsets.only(top: 28, bottom: 12, right: 10),
          children: [
            Text(widget.title, style: t.headlineMedium),
            const SizedBox(height: 10),
            Text(
              widget.body,
              style: t.bodyLarge!.copyWith(
                color: context.ds.muted,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 16),
            ...widget.children,
          ],
        ),
      ),
    );
  }
}
