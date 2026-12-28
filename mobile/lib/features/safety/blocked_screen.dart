import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/router.dart';
import '../../app/safety_providers.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/api_error.dart';
import '../../data/safety/safety_api.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/fmw_snackbar.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';
import '../../widgets/skeleton.dart';
import '../seeker/feed/feed_parts.dart' show StatusBlock;
import '../work/work_common.dart';

/// Blocked people (UX 3.5): names only, grouped by role, an Unblock that says what it does not undo. No phone,
/// no rating, never "Verified". Reloaded on every open; an error shows Retry and no stale list.
class BlockedPeopleScreen extends ConsumerStatefulWidget {
  const BlockedPeopleScreen({super.key});

  @override
  ConsumerState<BlockedPeopleScreen> createState() => _BlockedPeopleScreenState();
}

class _BlockedPeopleScreenState extends ConsumerState<BlockedPeopleScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) ref.invalidate(blockedProvider);
    });
  }

  Future<void> _unblock(BlockedPerson p) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final yes = await showWorkSheet<bool>(
      context,
      builder: (_) => Builder(
        builder: (ctx) => FmwSheetBody(
          title: l.blockListUnblockTitle(p.name),
          actions: [
            FmwButton(label: l.blockListUnblock, onPressed: () => Navigator.of(ctx).pop(true)),
            FmwButton(label: l.blockCancel, kind: FmwButtonKind.text, onPressed: () => Navigator.of(ctx).pop(false)),
          ],
          child: Text(l.blockListUnblockBody, style: FmwType.body),
        ),
      ),
    );
    if (yes != true) return;
    try {
      await ref.read(safetyApiProvider).unblock(p.userId);
      ref.invalidate(blockedProvider);
    } on ApiError catch (e) {
      showFmwSnackOn(messenger, e.code == ApiErrorCode.network ? l.commonNoInternetKept : l.commonServerError);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final data = ref.watch(blockedProvider);
    return Scaffold(
      backgroundColor: FmwColors.paper,
      body: ScreenFrame(
        topBar: FmwTopBar.title(title: l.blockListTitle, onBack: () => context.canPop() ? context.pop() : context.go(Routes.me)),
        child: data.when(
          loading: () => const Padding(padding: EdgeInsets.all(FmwSizes.screenMargin), child: SkeletonScope(child: SkeletonBox(height: 72))),
          error: (_, _) => StatusBlock(
            icon: FmwIcons.error,
            title: l.blockListLoadFailed,
            body: '',
            actions: [FmwButton(label: l.commonRetry, kind: FmwButtonKind.secondary, expand: false, onPressed: () => ref.invalidate(blockedProvider))],
          ),
          data: (items) {
            if (items.isEmpty) return EmptyState(title: l.blockListEmptyTitle, body: l.blockListEmptyBody, showShape: false);
            final employers = [for (final p in items) if (p.isEmployer) p];
            final workers = [for (final p in items) if (!p.isEmployer) p];
            return RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(blockedProvider);
                await ref.read(blockedProvider.future).catchError((Object _) => const <BlockedPerson>[]);
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, FmwSpacing.s6),
                children: [
                  if (employers.isNotEmpty) ..._group(l, l.blockListEmployers, employers),
                  if (workers.isNotEmpty) ..._group(l, l.blockListWorkers, workers),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _group(AppLocalizations l, String title, List<BlockedPerson> people) => [
    Padding(
      padding: const EdgeInsets.only(top: FmwSpacing.s3, bottom: FmwSpacing.s1),
      child: Semantics(header: true, child: Text(title, style: FmwType.title3)),
    ),
    for (final p in people) _Row(person: p, onUnblock: () => _unblock(p)),
  ];
}

class _Row extends StatelessWidget {
  const _Row({required this.person, required this.onUnblock});
  final BlockedPerson person;
  final VoidCallback onUnblock;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final at = person.blockedAt;
    final when = at == null ? '' : l.blockListOn(DateFormat('d MMM').format(FmwFormat.ist(at)));
    final role = person.isEmployer ? l.blockListRoleEmployer : l.blockListRoleWorker;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l.blockListSpoken(person.name, role, when),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: FmwSpacing.s2),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: FmwSpacing.s1,
          spacing: FmwSpacing.s3,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 240),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(person.name, style: FmwType.bodyStrong),
                  Text([role, when].where((s) => s.isNotEmpty).join(' · '), style: FmwType.secondary),
                ],
              ),
            ),
            FmwButton(label: l.blockListUnblock, kind: FmwButtonKind.secondary, expand: false, onPressed: onUnblock),
          ],
        ),
      ),
    );
  }
}
