import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/alerts_providers.dart';
import '../../../app/router.dart';
import '../../../app/session.dart';
import '../../../core/icons.dart';
import '../../../core/tokens.dart';
import '../../../core/typography.dart';
import '../../../l10n/app_localizations.dart';
import '../../../widgets/fmw_button.dart';
import '../../../widgets/screen_frame.dart';
import '../../alerts/alert_sheets.dart';
import 'approval_text.dart';

/// E20, shown once after the hiring details are sent: waiting for the team's
/// call within one working day. Plain: no drawing, no progress bar.
class ApprovalSentScreen extends ConsumerStatefulWidget {
  const ApprovalSentScreen({super.key});

  @override
  ConsumerState<ApprovalSentScreen> createState() => _ApprovalSentScreenState();
}

class _ApprovalSentScreenState extends ConsumerState<ApprovalSentScreen> {
  @override
  void initState() {
    super.initState();
    // Right after "Send for checking": the result arrives later, so this is when we ask about alerts.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) askForAlerts(context, ref, AlertAsk.afterSend);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final config = ref.watch(publicConfigProvider).value?.approval;
    final household = ref.watch(sessionProvider.select((s) => s.me?.employer?.isHousehold ?? false));
    final own = ownPhoneText(ref.read(authRepositoryProvider).ownPhone);
    Widget line(String text, {TextStyle? style}) => Padding(
      padding: const EdgeInsets.only(bottom: FmwSpacing.s3),
      child: Text(text, style: style ?? FmwType.body),
    );
    return Scaffold(
      backgroundColor: FmwColors.paper,
      body: ScreenFrame(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            FmwSizes.screenMargin,
            FmwSpacing.s10,
            FmwSizes.screenMargin,
            FmwSpacing.s6,
          ),
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: Icon(FmwIcons.clock, size: 32, color: FmwColors.ink),
            ),
            const SizedBox(height: FmwSpacing.s3),
            Semantics(header: true, child: Text(l.approvalWaitingTitle, style: FmwType.title1)),
            const SizedBox(height: FmwSpacing.s3),
            line(own == null ? l.approvalWaitingBodyNoPhone : l.approvalWaitingBody(own)),
            if (config != null) line(l.approvalHours(teamHoursText(l, config))),
            line(household ? l.approvalAskHome : l.approvalAsk),
            line(l.approvalNoId, style: FmwType.bodyStrong),
            line(l.approvalWaitingAlertsLine, style: FmwType.secondary),
            const SizedBox(height: FmwSpacing.s3),
            FmwButton(label: l.approvalWriteNow, onPressed: () => context.go(Routes.post)),
            const SizedBox(height: FmwSpacing.s2),
            FmwButton(
              label: l.approvalGoPosts,
              kind: FmwButtonKind.secondary,
              onPressed: () => context.go(Routes.posts),
            ),
          ],
        ),
      ),
    );
  }
}
