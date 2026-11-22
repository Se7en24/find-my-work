import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/alert_row.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';

/// S09 notifications for seekers. Mock data.
class AlertsScreen extends ConsumerWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final items = ref.watch(seekerAlertsProvider);
    return ScreenFrame(
      topBar: FmwTopBar.title(title: l.navAlerts),
      child: items.isEmpty
          ? EmptyState(title: l.emptyAlertsTitle, body: l.emptyAlertsBody)
          : ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: FmwSizes.screenMargin),
              itemCount: items.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) => AlertRow(item: items[i]),
            ),
    );
  }
}
