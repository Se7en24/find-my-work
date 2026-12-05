import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';

/// K11 My Jobs (UX 2.8). Applying is built in slice 4, so until then there is
/// nothing to list and the screen says so. It holds no placeholder jobs.
class MyJobsScreen extends StatelessWidget {
  const MyJobsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ScreenFrame(
      topBar: FmwTopBar.title(title: l.navMyJobs),
      child: EmptyState(title: l.emptyMyJobsTitle, body: l.emptyMyJobsBody),
    );
  }
}
