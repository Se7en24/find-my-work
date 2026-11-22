import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/tokens.dart';
import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/job_card.dart';
import '../../widgets/screen_frame.dart';
import '../../widgets/status_pill.dart';

/// K11 My Jobs (UX 2.8): each booking with its status pill. Mock data.
class MyJobsScreen extends ConsumerWidget {
  const MyJobsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    final items = ref.watch(myJobsProvider);

    return ScreenFrame(
      topBar: FmwTopBar.title(title: l.navMyJobs),
      child: items.isEmpty
          ? EmptyState(title: l.emptyMyJobsTitle, body: l.emptyMyJobsBody)
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                FmwSizes.screenMargin,
                FmwSpacing.s2,
                FmwSizes.screenMargin,
                FmwSpacing.s6,
              ),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: FmwSpacing.s4),
              itemBuilder: (context, i) {
                final item = items[i];
                final (status, text) = switch (item.state) {
                  MyJobState.confirmed => (PillStatus.confirmed, l.statusConfirmed),
                  MyJobState.pending => (PillStatus.pending, l.statusPending),
                  MyJobState.standby => (PillStatus.standby, l.statusStandby(item.standbyNumber)),
                  MyJobState.done => (PillStatus.done, l.statusDone),
                  MyJobState.closed => (PillStatus.closed, l.statusClosed),
                };
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: StatusPill(status: status, label: text),
                    ),
                    const SizedBox(height: FmwSpacing.s2),
                    JobCard(job: item.job, now: now),
                  ],
                );
              },
            ),
    );
  }
}
