import 'package:flutter/material.dart';
import 'package:localsend_app/config/theme.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/pages/changelog_page.dart';
import 'package:localsend_app/pages/receive_history_page.dart';
import 'package:localsend_app/provider/local_ip_provider.dart';
import 'package:localsend_app/provider/network/server/server_provider.dart';
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:localsend_app/provider/whats_new_provider.dart';
import 'package:localsend_app/util/ip_helper.dart';
import 'package:localsend_app/util/receive_strings.dart';
import 'package:localsend_app/widget/dialogs/whats_new_dialog.dart';
import 'package:localsend_app/widget/nearby_transfer_surface.dart';
import 'package:refena_flutter/addons.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

class ReceiveTab extends StatelessWidget {
  const ReceiveTab();

  @override
  Widget build(BuildContext context) {
    final strings = ReceiveStrings(context);
    final server = context.watch(serverProvider);
    final alias = context.watch(settingsProvider.select((s) => s.alias));
    final ips = context.watch(localIpProvider.select((s) => s.localIps));
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final active = server != null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(15),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OverflowBar(
                alignment: MainAxisAlignment.spaceBetween,
                overflowAlignment: OverflowBarAlignment.start,
                children: [
                  Text(t.receiveTab.title, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                  TextButton.icon(
                    onPressed: () async {
                      final gate = context.ref.notifier(serverProvider).gate;
                      gate.update(history: true);
                      try {
                        await context.push(() => const ReceiveHistoryPage());
                      } finally {
                        gate.update(history: false);
                      }
                    },
                    icon: const Icon(Icons.history_rounded),
                    label: Text(t.receiveHistoryPage.title),
                  ),
                ],
              ),
              const _WhatsNewBanner(),
              const SizedBox(height: 12),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 27),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      NearbySignal(active: active, icon: active ? Icons.sensors_rounded : Icons.sensors_off_rounded),
                      const SizedBox(height: 15),
                      Text(
                        server?.alias ?? alias,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Semantics(
                        liveRegion: true,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            color: active ? nearbyAccent(context).withValues(alpha: .13) : scheme.surfaceContainerHighest,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            child: Text(
                              active ? strings.waiting : t.general.offline,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.labelLarge?.copyWith(color: active ? nearbyAccent(context) : scheme.onSurfaceVariant),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (active) ...[
                        Text(strings.scope, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
                        if (ips.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(ips.map((ip) => '#${ip.visualId}').toSet().join('  '), textAlign: TextAlign.center),
                        ],
                      ] else
                        OutlinedButton.icon(
                          onPressed: () => context.ref.notifier(serverProvider).gate.update(retry: true),
                          icon: const Icon(Icons.refresh_rounded),
                          label: Text(strings.retry, textAlign: TextAlign.center),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              ExpansionTile(
                key: const ValueKey('info-btn'),
                shape: const Border(),
                leading: const Icon(Icons.info_outline),
                title: Text(strings.connectionDetails),
                expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                childrenPadding: const EdgeInsets.fromLTRB(17, 0, 17, 16),
                children: [
                  Text(t.receiveTab.infoBox.ip, style: theme.textTheme.labelMedium),
                  if (ips.isEmpty) Text(t.general.unknown),
                  for (final ip in ips) SelectableText(ip),
                  const SizedBox(height: 10),
                  Text(t.receiveTab.infoBox.port, style: theme.textTheme.labelMedium),
                  SelectableText(server?.port.toString() ?? '–'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Announces the release the app was just updated to, see [whatsNewBannerProvider].
class _WhatsNewBanner extends StatelessWidget {
  const _WhatsNewBanner();

  @override
  Widget build(BuildContext context) {
    final release = context.watch(whatsNewBannerProvider);
    if (release == null) {
      return const SizedBox();
    }

    void dismiss() => context.ref.notifier(whatsNewBannerProvider).setState((_) => null);

    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(right: 8),
      clipBehavior: Clip.antiAlias,
      shape: const StadiumBorder(),
      color: colors.secondaryContainerIfDark,
      child: InkWell(
        onTap: () async {
          final ref = context.ref;
          final showChangelog = await WhatsNewDialog.open(context, release);
          // Dismissing removes this widget, so the context is no longer usable afterwards.
          ref.notifier(whatsNewBannerProvider).setState((_) => null);
          if (showChangelog) {
            await ref.global.dispatchAsync(NavigateAction.push(const ChangelogPage()));
          }
        },
        child: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.auto_awesome, size: 18, color: colors.primary),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  t.whatsNewPage.title(version: release.version),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                onPressed: dismiss,
                tooltip: t.general.close,
                iconSize: 18,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
