import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';

/// Employer alerts. No mock rows on purpose: shows the empty state in the
/// employer colourway.
class EmployerAlertsScreen extends StatelessWidget {
  const EmployerAlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ScreenFrame(
      topBar: FmwTopBar.title(title: l.navAlerts),
      child: EmptyState(title: l.emptyEmployerAlertsTitle, body: l.emptyEmployerAlertsBody),
    );
  }
}
