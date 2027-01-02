import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/content_repository.dart';
import '../../core/content/models.dart';
import '../../core/files/download_manager.dart';
import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../core/widgets/format.dart';
import '../../core/widgets/subject_icon.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/gen/app_localizations.dart';
import '../gate/feature_gate.dart';
import '../grade/grade_picker.dart';
import '../invite/invite_cards.dart';
import '../notifications/notification_history.dart';
import '../notifications/notifications_screen.dart';
import '../premium/premium_reminder.dart';
import '../auth/auth_controller.dart';
import '../auth/auth_models.dart';
import '../progress/progress_repository.dart';
import '../progress/progress_widgets.dart';
import '../quiz/quiz_store.dart';
import '../reader/last_read.dart';
import '../subject/item_row.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  /// How long the pull-to-refresh spinner may stay on a slow connection.
  static const _refreshLimit = Duration(seconds: 3);

  /// The spinner waits for the lists on this page only, and not for long: what is saved
  /// on the phone is already on screen, and a late answer still shows when it arrives.
  Future<void> _refresh(WidgetRef ref) {
    // Only the dot on the bell needs these, and it changes by itself.
    ref.invalidate(notificationHistoryProvider);
    return Future.wait([
      ref.read(configProvider.notifier).reload(),
      ref.read(catalogProvider.notifier).reload(),
    ]).timeout(_refreshLimit, onTimeout: () => const []);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = context.ds;
    final auth = ref.watch(authControllerProvider);
    final now = ref.watch(clockProvider)();
    final greeting = now.hour < 12
        ? l.goodMorning
        : (now.hour < 17 ? l.goodAfternoon : l.goodEvening);
    final catalog = ref.watch(visibleCatalogProvider);
    final config = ref.watch(configProvider).value;
    final exam = ref.watch(examProvider);
    final f = ref.watch(featuresProvider);
    final last = ref.watch(lastReadProvider);
    final streak = ref.watch(streakProvider);
    // Only this file: a running download changes the list several times a second.
    final lastDownload = last == null
        ? null
        : ref.watch(downloadManagerProvider.select((d) => d[last.key]));
    final lastItem =
        lastDownload?.status == DownloadStatus.done &&
            lastDownload?.item != null &&
            f.showsKind(lastDownload!.item!.kind) &&
            !ref.watch(isOtherGradeProvider)(lastDownload.item!.subjectId)
        ? lastDownload.item
        : null;
    // The practice to go on with: of this grade, and not of a subject that was hidden since.
    final practice = auth is SignedIn && f.quizzes
        ? ref
              .watch(practiceStoreProvider)
              .where(
                (p) =>
                    catalog.value?.subjects.any((s) => s.id == p.subjectId) ??
                    false,
              )
              .firstOrNull
        : null;

    return SafeArea(
      child: PhoneWidth(
        child: RefreshIndicator(
          onRefresh: () => _refresh(ref),
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              _HomeTop(
                greeting: greeting,
                now: now,
                user: auth is SignedIn ? auth.user : null,
                streakWeeks: f.streaks ? streak?.current ?? 0 : 0,
                onStreakTap: f.progress ? () => context.go('/progress') : null,
              ),
              if (config?.announcement case final a? when a.isNotEmpty) ...[
                const SizedBox(height: 18),
                Hairline(
                  child: Row(
                    children: [
                      Icon(Icons.campaign_outlined, size: 18, color: c.accent),
                      const SizedBox(width: 10),
                      Expanded(child: Text(a, style: t.bodyMedium)),
                    ],
                  ),
                ),
              ],
              if (config?.maintenance ?? false) ...[
                const SizedBox(height: 18),
                Hairline(
                  child: Row(
                    children: [
                      Icon(Icons.build_outlined, size: 18, color: c.accent),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.maintenanceTitle,
                              style: t.bodyMedium!.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(l.maintenanceBody, style: t.bodySmall),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const GradeQuestionCard(),
              if (exam case final e? when e.showOn(now) && f.examCountdown) ...[
                const SizedBox(height: 18),
                ExamCountdownCard(exam: e, compact: true),
              ],
              const PremiumReminder(),
              const InviteHomeCard(),
              if (practice != null || lastItem != null)
                SectionLabel(l.continueLabel),
              if (practice != null)
                Hairline(
                  key: const Key('continue-practice'),
                  // The quiz checks sign-in and Premium itself.
                  onTap: () =>
                      context.open('/quiz/${practice.quizId}?mode=practice'),
                  child: Row(
                    children: [
                      Icon(Icons.task_alt, size: 22, color: c.accent),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              practice.title,
                              style: t.bodyMedium!.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              l.practiceAt(practice.at, practice.total),
                              style: t.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, color: c.muted, size: 18),
                    ],
                  ),
                ),
              if (lastItem != null) ...[
                if (practice != null) const SizedBox(height: 10),
                Hairline(
                  onTap: () => context.open('/reader', extra: lastItem),
                  child: Row(
                    children: [
                      ItemLead(item: lastItem),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              lastItem.title,
                              style: t.bodyMedium!.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (last!.page > 0)
                              Text(l.page(last.page), style: t.bodySmall),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, color: c.muted, size: 18),
                    ],
                  ),
                ),
              ],
              SectionLabel(l.subjects, trailing: const GradeButton()),
              switch (catalog) {
                AsyncData(:final value) =>
                  value.subjects.isEmpty
                      ? EmptyState(
                          icon: Icons.inbox_outlined,
                          title: l.nothingYet,
                          body: l.nothingYetBody,
                        )
                      : SubjectGrid(subjects: value.subjects, features: f),
                AsyncError() => LoadError(
                  message: l.couldNotLoad,
                  retryLabel: l.tryAgain,
                  onRetry: () => ref.invalidate(catalogProvider),
                ),
                _ => const SkeletonGrid(),
              },
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

/// The date and the buttons on one line, and the greeting under them on the full width.
class _HomeTop extends StatelessWidget {
  const _HomeTop({
    required this.greeting,
    required this.now,
    required this.user,
    required this.streakWeeks,
    required this.onStreakTap,
  });
  final String greeting;
  final DateTime now;

  /// Null when signed out: then there are no buttons.
  final AppUser? user;
  final int streakWeeks;
  final VoidCallback? onStreakTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final media = MediaQuery.of(context);
    final user = this.user;
    final showStreak = streakWeeks > 0;
    final hasButtons = user != null || showStreak;
    // Large text or a tiny phone: no room for the date beside the buttons.
    final dateBelow =
        hasButtons &&
        (media.textScaler.scale(10) > 11 || media.size.width < 350);
    // "Wednesday, 30 September" does not fit beside the buttons of a narrow phone.
    final shortDate = hasButtons && !dateBelow && media.size.width < 380;
    final date = Text(
      DateFormat(shortDate ? 'EEE, d MMMM' : 'EEEE, d MMMM').format(now),
      style: t.bodySmall,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        if (hasButtons)
          Row(
            children: [
              Expanded(child: dateBelow ? const SizedBox() : date),
              if (showStreak) ...[
                const SizedBox(width: 8),
                // The chip has a fixed height.
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: StreakChip(weeks: streakWeeks, onTap: onStreakTap),
                ),
              ],
              if (user != null) ...[
                const SizedBox(width: 8),
                const NotificationBell(),
                const SizedBox(width: 8),
                _ProfileButton(initials: user.initials),
              ],
            ],
          ),
        if (hasButtons) const SizedBox(height: 10),
        if (!hasButtons || dateBelow) ...[date, const SizedBox(height: 2)],
        // Already large: any larger and a long name breaks in the middle.
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.5,
          child: Text(
            user == null ? greeting : l.greetingName(greeting, user.firstName),
            style: t.headlineSmall,
          ),
        ),
      ],
    );
  }
}

/// The initials of the student. Opens Profile.
class _ProfileButton extends StatelessWidget {
  const _ProfileButton({required this.initials});
  final String initials;

  @override
  Widget build(BuildContext context) {
    void open() => context.go('/profile');
    return Semantics(
      button: true,
      label: AppLocalizations.of(context).navProfile,
      excludeSemantics: true,
      onTap: open,
      child: GestureDetector(
        onTap: open,
        child: CircleAvatar(
          radius: 18,
          backgroundColor: context.ds.surface,
          child: Text(
            initials,
            style: Theme.of(context).textTheme.labelMedium!
                .copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}

/// Two-column grid with hairline dividers, like the design.
class SubjectGrid extends StatelessWidget {
  const SubjectGrid({
    super.key,
    required this.subjects,
    this.features = const AppFeatures(),
  });
  final List<SubjectSummary> subjects;
  final AppFeatures features;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final l = AppLocalizations.of(context);
    final rows = <Widget>[];
    for (var i = 0; i < subjects.length; i += 2) {
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _cell(context, subjects[i], l)),
              VerticalDivider(width: 1, color: c.hairline),
              Expanded(
                child: i + 1 < subjects.length
                    ? _cell(context, subjects[i + 1], l)
                    : const SizedBox(),
              ),
            ],
          ),
        ),
      );
      if (i + 2 < subjects.length) rows.add(Divider(color: c.hairline));
    }
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: rows),
    );
  }

  Widget _cell(BuildContext context, SubjectSummary s, AppLocalizations l) {
    final t = Theme.of(context).textTheme;
    return InkWell(
      onTap: () => context.open('/subject/${s.id}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(subjectIcon(s.icon, s.name), size: 18, color: context.ds.text),
            const SizedBox(height: 18),
            Text(
              s.name,
              style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              subjectCardMetaText(
                l,
                features,
                exams: s.allExamCount,
                books: s.bookCount,
              ),
              style: t.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
