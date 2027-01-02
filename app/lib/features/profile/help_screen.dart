import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_info.dart';
import '../../core/content/content_repository.dart';
import '../../core/content/models.dart';
import '../../core/external/external_actions.dart';
import '../../core/router/router.dart';
import '../../core/widgets/ds_rows.dart';
import '../../core/widgets/ds_widgets.dart';
import '../../l10n/gen/app_localizations.dart';

/// Support, share, rating and the legal pages.
class HelpScreen extends ConsumerWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final ext = ref.read(externalActionsProvider);
    final config = ref.watch(configProvider).value ?? AppConfig.fallback;
    final wa = config.supportWhatsapp?.replaceAll(RegExp(r'\D'), '') ?? '';
    final email = config.supportEmail?.trim() ?? '';
    Widget link(String title, IconData icon, VoidCallback onTap) =>
        SettingRow(icon: icon, title: title, opensPage: false, onTap: onTap);
    Widget page(String title, IconData icon, String path) => SettingRow(
      icon: icon,
      title: title,
      onTap: () =>
          context.open('/web', extra: (url: webPage(path), title: title)),
    );
    return Scaffold(
      appBar: AppBar(title: Text(l.helpTitle)),
      body: PhoneWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            // Nothing here until the admin sets them.
            if (wa.isNotEmpty || email.isNotEmpty) ...[
              RowsCard(
                rows: [
                  if (wa.isNotEmpty)
                    link(
                      l.supportWhatsapp,
                      Icons.chat_outlined,
                      () => ext.openUrl(Uri.parse('https://wa.me/$wa')),
                    ),
                  if (email.isNotEmpty)
                    link(
                      l.supportEmail,
                      Icons.mail_outline,
                      () => ext.openUrl(
                        Uri(
                          scheme: 'mailto',
                          path: email,
                          query: 'subject=${Uri.encodeComponent('Dugsi Sare')}',
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            RowsCard(
              rows: [
                if (ref.watch(featuresProvider).shareApp)
                  link(
                    l.shareApp,
                    Icons.share_outlined,
                    () => ext.share(l.shareText(playStoreUrl.toString())),
                  ),
                link(
                  l.rateApp,
                  Icons.star_outline,
                  () => ext.openUrl(playStoreUrl),
                ),
              ],
            ),
            const SizedBox(height: 16),
            RowsCard(
              rows: [
                page(l.privacyPolicy, Icons.shield_outlined, '/privacy'),
                page(l.termsOfUse, Icons.description_outlined, '/terms'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
