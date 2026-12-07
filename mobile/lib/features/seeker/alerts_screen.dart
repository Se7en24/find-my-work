import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';

/// S09 notifications for workers. Push and the alert rows arrive in slice 5b,
/// so there is nothing to list and no placeholder rows.
class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ScreenFrame(
      topBar: FmwTopBar.title(title: l.navAlerts),
      child: EmptyState(title: l.alertsEmptyTitle, body: l.emptyAlertsBody),
    );
  }
}
