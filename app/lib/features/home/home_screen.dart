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
import '../../l10n/gen/app_localizations.dart';
import '../gate/feature_gate.dart';
import '../grade/grade_picker.dart';
import '../notifications/notification_history.dart';
import '../notifications/notifications_screen.dart';
import '../premium/premium_reminder.dart';
import '../auth/auth_controller.dart';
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
    final title = auth is SignedIn
        ? l.greetingName(greeting, auth.user.firstName)
        : greeting;
    // Large text, a small phone or a long name: the greeting gets the whole width,
    // or its words break in the middle.
    final media = MediaQuery.of(context);
    final wideTitle =
        media.textScaler.scale(10) > 11 ||
        media.size.width < 350 ||
        title.split(' ').any((w) => w.length > 11);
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
              const SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          DateFormat('EEEE, d MMMM').format(now).toUpperCase(),
                          style: t.labelSmall,
                        ),
                        if (!wideTitle) ...[
                          const SizedBox(height: 4),
                          Text(title, style: t.headlineSmall),
                        ],
                      ],
                    ),
                  ),
                  if (f.streaks && streak != null && streak.current > 0) ...[
                    StreakChip(
                      weeks: streak.current,
                      onTap: f.progress ? () => context.go('/progress') : null,
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (auth is SignedIn) ...[
                    const NotificationBell(),
                    const SizedBox(width: 8),
                    Semantics(
                      button: true,
                      label: l.navProfile,
                      excludeSemantics: true,
                      onTap: () => context.go('/profile'),
                      child: GestureDetector(
                        onTap: () => context.go('/profile'),
                        child: CircleAvatar(
                          radius: 18,
                          backgroundColor: c.surface,
                          child: Text(
                            auth.user.initials,
                            style: t.labelMedium!.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (wideTitle) ...[
                const SizedBox(height: 4),
                Text(title, style: t.headlineSmall),
              ],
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
                _ => const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              },
              const SizedBox(height: 24),
            ],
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
            Icon(subjectIcon(s.icon), size: 18, color: context.ds.text),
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
