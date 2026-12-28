import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../alerts/alerts_view.dart';

/// S09 Alerts for workers: the real list (slice 5b-1). Push arrives in 5b-2;
/// the list is the truth either way.
class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) => AlertsView(emptyBody: AppLocalizations.of(context).emptyAlertsBody);
}
