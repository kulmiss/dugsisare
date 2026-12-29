import 'package:dugsisare/core/content/models.dart';
import 'package:dugsisare/core/files/download_manager.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_api.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

void main() {
  final l = AppLocalizationsEn();

  testWidgets(
    'a download that stopped stays in Downloads with a way to retry',
    (t) async {
      const item = ContentItem(
        kind: ContentKind.exam,
        id: 11,
        subjectId: 1,
        subjectName: 'Mathematics',
        title: 'Mathematics 2024 Paper 1',
        year: 2024,
        paper: 1,
        isPremium: false,
        isNew: false,
        size: 1000,
      );
      await pumpApp(
        t,
        prefs: signedInPrefs,
        api: FakeApi()..on('GET', '/catalog', (_) => (200, catalogJson)),
        location: '/downloads',
        overrides: [
          downloadManagerProvider.overrideWith(
            () => PresetDownloads({
              item.key: const DownloadState(
                DownloadStatus.failed,
                error: 'offline',
                item: item,
              ),
            }),
          ),
        ],
      );
      expect(find.text(item.title), findsOneWidget);
      expect(find.text(l.downloadFailed), findsOneWidget);
      expect(find.text(l.nothingSaved), findsNothing);
    },
  );
}
