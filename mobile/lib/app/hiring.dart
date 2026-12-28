import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/identity/models.dart';
import 'session.dart';

/// Why posting is off, or [open]. It reads the server's flags only (D30).
enum HiringGate { open, waiting, rejected, recheck, recheckRejected, paused }

HiringGate hiringGateOf(EmployerApproval? a) {
  if (a == null) return HiringGate.open;
  // A hiring pause stands on its own, with or without the approval gate.
  if (a.hiringPaused) return HiringGate.paused;
  if (a.canPost || !a.required) return HiringGate.open;
  return switch (a.state) {
    ApprovalState.waiting => HiringGate.waiting,
    ApprovalState.rejected => HiringGate.rejected,
    ApprovalState.recheck => HiringGate.recheck,
    ApprovalState.recheckRejected => HiringGate.recheckRejected,
    ApprovalState.approved => HiringGate.open,
  };
}

final hiringApprovalProvider = Provider<EmployerApproval?>(
  (ref) => ref.watch(sessionProvider.select((s) => s.me?.employer?.approval)),
);

final hiringGateProvider = Provider<HiringGate>((ref) => hiringGateOf(ref.watch(hiringApprovalProvider)));
