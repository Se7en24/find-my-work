import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../alerts/alerts_view.dart';

/// Employer Alerts: the same list in the employer colourway.
class EmployerAlertsScreen extends StatelessWidget {
  const EmployerAlertsScreen({super.key});

  @override
  Widget build(BuildContext context) => AlertsView(emptyBody: AppLocalizations.of(context).emptyEmployerAlertsBody);
}
