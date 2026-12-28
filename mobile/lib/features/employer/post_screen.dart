import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/employer_providers.dart';
import '../../app/hiring.dart';
import '../../app/router.dart';
import '../../app/session.dart';
import '../../core/app_config.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/labels.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/employer/job_models.dart';
import '../../data/identity/models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_chip.dart';
import '../../widgets/fmw_ink_well.dart';
import '../../widgets/fmw_stepper.dart';
import '../../widgets/fmw_text_field.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';
import '../../widgets/status_banner.dart';
import '../profile/profile_rules.dart';
import '../profile/seeker_form.dart' show SelectRow;
import 'post/post_errors.dart';
import 'post/post_logic.dart';
import 'post/post_widgets.dart';
import 'post/time_sheet.dart';

/// E03 Post a job (UX 2.9.1): one scrolling form, six groups in a fixed order.
/// Values live in [postDraftProvider]; errors show when a field is left and all
/// at once when "Preview and post" is tapped.
class PostScreen extends ConsumerStatefulWidget {
  const PostScreen({super.key});

  @override
  ConsumerState<PostScreen> createState() => _PostScreenState();
}

class _PostScreenState extends ConsumerState<PostScreen> {
  final _title = TextEditingController();
  final _amount = TextEditingController();
  final _landmark = TextEditingController();
  final _description = TextEditingController();
  final _scroll = ScrollController();
  final Map<PostField, GlobalKey> _keys = {for (final f in PostField.values) f: GlobalKey()};
  final _focus = {for (final f in [PostField.title, PostField.pay, PostField.landmark, PostField.description]) f: FocusNode()};
  bool _detailsOpen = false;
  bool _draftBack = false;

  DateTime get _now => ref.read(clockProvider)().toUtc();

  @override
  void initState() {
    super.initState();
    final d = ref.read(postDraftProvider);
    _loadControllers(d);
    _draftBack = d.isDirty;
    _detailsOpen = d.openDetails || d.descriptionTouched || d.reqs.isNotEmpty;
    for (final e in _focus.entries) {
      e.value.addListener(() {
        if (!e.value.hasFocus) _touch(e.key);
      });
    }
  }

  void _loadControllers(PostDraft d) {
    _title.text = d.title;
    _amount.text = d.amount;
    _landmark.text = d.landmark;
    _description.text = d.description;
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _landmark.dispose();
    _description.dispose();
    _scroll.dispose();
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _edit(void Function(PostDraft d) change, {PostField? clears}) {
    ref.read(postDraftProvider.notifier).edit((d) {
      change(d);
      if (clears != null) d.serverErrors.remove(clears);
      // A policy refusal marks the title and the details together; editing either one clears both.
      if (clears == PostField.title || clears == PostField.description) {
        d.serverErrors.remove(PostField.title);
        d.serverErrors.remove(PostField.description);
      }
      d.banner = null;
    });
  }

  void _touch(PostField f) {
    if (!mounted) return;
    ref.read(postDraftProvider.notifier).edit((d) => d.touched.add(f));
  }

  Me? get _me => ref.read(sessionProvider).me;
  EmployerSummary? get _employer => _me?.employer;
  bool get _household => _employer?.isHousehold ?? false;

  String _defaultDescription(AppLocalizations l, String slug) => switch (slug) {
    'catering_waiter' => l.postDescDefaultCateringWaiter,
    'kitchen_helper' => l.postDescDefaultKitchenHelper,
    'workshop_assistant' => l.postDescDefaultWorkshopAssistant,
    'automotive_helper' => l.postDescDefaultAutomotiveHelper,
    'shop_assistant' => l.postDescDefaultShopAssistant,
    'delivery' => l.postDescDefaultDelivery,
    'event_staff' => l.postDescDefaultEventStaff,
    'loading_unloading' => l.postDescDefaultLoadingUnloading,
    'farm_field' => l.postDescDefaultFarmField,
    'cleaning' => l.postDescDefaultCleaning,
    _ => '',
  };

  String _titleHint(AppLocalizations l, String? slug) => switch (slug) {
    'catering_waiter' => l.postTitleHintCateringWaiter,
    'kitchen_helper' => l.postTitleHintKitchenHelper,
    'workshop_assistant' => l.postTitleHintWorkshopAssistant,
    'automotive_helper' => l.postTitleHintAutomotiveHelper,
    'shop_assistant' => l.postTitleHintShopAssistant,
    'delivery' => l.postTitleHintDelivery,
    'event_staff' => l.postTitleHintEventStaff,
    'loading_unloading' => l.postTitleHintLoadingUnloading,
    'farm_field' => l.postTitleHintFarmField,
    'cleaning' => l.postTitleHintCleaning,
    _ => l.postTitleHintOther,
  };

  void _pickCategory(AppLocalizations l, String slug) {
    final before = ref.read(postDraftProvider);
    _edit((d) {
      d.applyCategory(slug, defaultDescription: _defaultDescription(l, slug));
      // First fill shows the quiet line once.
      if (before.categorySlug == null) d.filledNoteShown = true;
      d.touched.add(PostField.category);
    }, clears: PostField.category);
    final d = ref.read(postDraftProvider);
    if (!d.descriptionTouched) _description.text = d.description;
  }

  Future<void> _pickTime(AppLocalizations l, {required bool start}) async {
    final rules = ref.read(postRulesProvider);
    final d = ref.read(postDraftProvider);
    final now = _now;
    final day = d.dayFor(now);
    final picked = await showTimeSlotSheet(
      context: context,
      title: start ? l.postStartSheet : l.postEndSheet,
      slots: start ? startSlots(rules, now, day) : endSlots(rules, d.startMin),
      selected: start ? d.startMin : d.endMin,
    );
    if (picked == null) return;
    _edit((d) {
      if (start) {
        d.startMin = picked;
        d.startTouched = true;
        d.touched.add(PostField.start);
      } else {
        d.endMin = picked;
        d.endTouched = true;
        d.touched.add(PostField.end);
      }
    }, clears: start ? PostField.start : PostField.end);
  }

  Future<void> _pickDate() async {
    final rules = ref.read(postRulesProvider);
    final now = _now;
    final today = Ist.day(now);
    final d = ref.read(postDraftProvider);
    final current = d.dayFor(now);
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(current.year, current.month, current.day),
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: DateTime(today.year, today.month, today.day).add(Duration(days: rules.horizonDays)),
    );
    if (picked == null) return;
    _edit((d) {
      d.dateMode = DateMode.custom;
      d.customDay = DateTime.utc(picked.year, picked.month, picked.day);
      d.touched.add(PostField.date);
    }, clears: PostField.date);
  }

  Future<void> _pickPin() async {
    final d = ref.read(postDraftProvider);
    final p = await context.push<GeoPoint>(Routes.pin, extra: d.otherPin);
    if (p == null || !mounted) return;
    _edit((d) => d.otherPin = p, clears: PostField.place);
  }

  void _preview(AppLocalizations l) {
    final rules = ref.read(postRulesProvider);
    final now = _now;
    ref.read(postDraftProvider.notifier).edit((d) => d.submitted = true);
    final d = ref.read(postDraftProvider);
    final issues = d.validate(rules, now, household: _household);
    final all = {...issues.keys, ...d.serverErrors.keys};
    if (all.isEmpty) {
      context.push(Routes.postPreview);
      return;
    }
    if (issues.containsKey(PostField.description) || d.serverErrors.containsKey(PostField.description)) {
      setState(() => _detailsOpen = true);
    }
    final first = PostField.values.firstWhere(all.contains);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[first]?.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 200), alignment: 0.1);
      _focus[first]?.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = ref.watch(postDraftProvider);
    final rules = ref.watch(postRulesProvider);
    final employer = ref.watch(sessionProvider.select((s) => s.me?.employer));
    final categories = ref.watch(postCategoriesProvider).value;
    final areas = ref.watch(areasProvider).value ?? const <Area>[];
    final now = ref.watch(clockProvider)().toUtc();
    final household = employer?.isHousehold ?? false;
    final gate = ref.watch(hiringGateProvider);

    ref.listen<int>(postDraftProvider.select((s) => s.epoch), (prev, next) {
      _loadControllers(ref.read(postDraftProvider));
      if (_scroll.hasClients) _scroll.jumpTo(0);
      final draft = ref.read(postDraftProvider);
      setState(() {
        _detailsOpen = draft.restored && (draft.openDetails || draft.descriptionTouched || draft.reqs.isNotEmpty);
        _draftBack = draft.restored;
      });
    });
    // A server answer that marks fields: bring the first one into view.
    ref.listen<int>(postDraftProvider.select((s) => s.serverErrors.length), (prev, next) {
      if (next == 0) return;
      final marked = ref.read(postDraftProvider).serverErrors.keys.toSet();
      final first = PostField.values.firstWhere(marked.contains);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _keys[first]?.currentContext;
        if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 200), alignment: 0.15);
      });
    });
    ref.listen<bool>(postDraftProvider.select((s) => s.openDetails), (prev, next) {
      if (next) setState(() => _detailsOpen = true);
    });

    final issues = d.validate(rules, now, household: household);
    String? errorFor(PostField f) {
      final server = d.serverErrors[f];
      if (server != null) return server;
      final issue = issues[f];
      if (issue == null) return null;
      if (!d.submitted && !d.touched.contains(f)) return null;
      return issueText(l, issue, rules, now);
    }

    final shownErrors = {...issues.keys.where((f) => d.submitted || d.touched.contains(f)), ...d.serverErrors.keys};
    final fixCount = d.submitted || d.serverErrors.isNotEmpty ? shownErrors.length : 0;

    final slugs = categories?.map((c) => c.slug).toList() ?? knownSkillSlugs;
    final day = d.dayFor(now);
    final todayLeft = rules.firstAllowedSlot(now, Ist.day(now)) != null;
    final payWarning = d.payWarning(rules.pay);
    final privatePlace = d.isPrivatePlace(household: household);
    final areaName = _areaName(areas, employer?.areaId);
    final otherArea = d.otherPin == null ? null : nearestArea(areas, d.otherPin!)?.name ?? AppConfig.area;
    final cap = rules.maxSlots;
    final startError = errorFor(PostField.start);
    final announce = [l.postCountsAnnounce(d.needed, d.backups), if (d.backupNote != null) l.postBackupsAutoNote(d.backupNote!, cap)].join(' ');
    final categoryName0 = d.categorySlug == null ? null : categoryName(l, categories, d.categorySlug!);

    return ScreenFrame(
      topBar: FmwTopBar.title(title: l.postTitle),
      child: SingleChildScrollView(
        controller: _scroll,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, FmwSpacing.s6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (gate != HiringGate.open) ...[
              StatusBanner(
                message: gate == HiringGate.paused ? l.hiringPostReasonPaused : l.approvalDraftBanner,
                kind: StatusBannerKind.info,
              ),
              const SizedBox(height: FmwSpacing.s3),
            ],
            if (d.banner != null) ...[StatusBanner(message: d.banner!), const SizedBox(height: FmwSpacing.s3)],
            if (fixCount > 0) ...[StatusBanner(message: l.postFixCount(fixCount)), const SizedBox(height: FmwSpacing.s3)],
            if (_draftBack) ...[
              Row(
                children: [
                  Expanded(child: Text(l.postDraftBack, style: FmwType.secondaryStrong)),
                  FmwButton(
                    label: l.postDraftStartOver,
                    kind: FmwButtonKind.text,
                    expand: false,
                    onPressed: () => ref.read(postDraftProvider.notifier).reset(),
                  ),
                ],
              ),
            ],

            // 1. What work
            KeyedSubtree(
              key: _keys[PostField.category],
              child: Semantics(
                container: true,
                explicitChildNodes: true,
                label: l.postWhatWork,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(header: true, child: Text(l.postWhatWork, style: FmwType.title3)),
                    const SizedBox(height: FmwSpacing.s2),
                    Wrap(
                      spacing: FmwSpacing.s2,
                      children: [
                        for (final slug in slugs)
                          FmwFilterChip(
                            label: categoryName(l, categories, slug),
                            icon: FmwIcons.forCategory(jobCategoryForSlug(slug)),
                            selected: d.categorySlug == slug,
                            onSelected: (_) => _pickCategory(l, slug),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: FmwSpacing.s1),
            if (errorFor(PostField.category) case final e?)
              _FieldError(text: e)
            else
              Text(l.postCategoryHelper, style: FmwType.secondary),
            if (d.filledNoteShown && categoryName0 != null) ...[
              const SizedBox(height: FmwSpacing.s1),
              Semantics(liveRegion: true, child: Text(l.postFilledFrom(categoryName0), style: FmwType.secondary)),
            ],
            const SizedBox(height: FmwSpacing.s4),

            KeyedSubtree(
              key: _keys[PostField.title],
              child: FmwTextField(
                label: l.postJobTitle,
                controller: _title,
                focusNode: _focus[PostField.title],
                hint: _titleHint(l, d.categorySlug),
                textCapitalization: TextCapitalization.sentences,
                error: errorFor(PostField.title),
                onChanged: (v) => _edit((d) {
                  d.title = v;
                  d.titleTouched = true;
                }, clears: PostField.title),
              ),
            ),
            if (d.categorySlug != null && _title.text.trim().isEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: FmwButton(
                  label: l.postTitleUseHint(_titleHint(l, d.categorySlug)),
                  kind: FmwButtonKind.text,
                  expand: false,
                  onPressed: () {
                    final t = _titleHint(l, d.categorySlug);
                    _title.text = t;
                    _edit((d) {
                      d.title = t;
                      d.titleTouched = true;
                    }, clears: PostField.title);
                  },
                ),
              ),
            const SizedBox(height: FmwSpacing.s5),

            // 2. When
            Semantics(header: true, child: Text(l.postWhen, style: FmwType.title3)),
            const SizedBox(height: FmwSpacing.s1),
            KeyedSubtree(
              key: _keys[PostField.date],
              child: Semantics(
                container: true,
                explicitChildNodes: true,
                label: l.postWhen,
                child: Wrap(
                  spacing: FmwSpacing.s2,
                  children: [
                    FmwFilterChip(
                      label: l.timeToday,
                      selected: d.dateMode == DateMode.today,
                      onSelected: todayLeft
                          ? (_) => _edit((d) {
                              d.dateMode = DateMode.today;
                              d.touched.add(PostField.date);
                            }, clears: PostField.date)
                          : null,
                    ),
                    FmwFilterChip(
                      label: l.timeTomorrow,
                      selected: d.dateMode == DateMode.tomorrow,
                      onSelected: (_) => _edit((d) {
                        d.dateMode = DateMode.tomorrow;
                        d.touched.add(PostField.date);
                      }, clears: PostField.date),
                    ),
                    FmwFilterChip(
                      label: d.dateMode == DateMode.custom ? FmwFormat.date(day) : l.postDatePick,
                      icon: FmwIcons.calendar,
                      selected: d.dateMode == DateMode.custom,
                      onSelected: (_) => _pickDate(),
                    ),
                  ],
                ),
              ),
            ),
            if (!todayLeft) Text(l.postTodayLate, style: FmwType.secondary),
            if (errorFor(PostField.date) case final e?) _FieldError(text: e) else Text(l.postDateHelper, style: FmwType.secondary),
            const SizedBox(height: FmwSpacing.s3),
            KeyedSubtree(
              key: _keys[PostField.start],
              child: _TimeField(
                label: l.postStarts,
                value: FmwFormat.time(Ist.clock(d.startMin)),
                error: startError,
                onTap: () => _pickTime(l, start: true),
              ),
            ),
            if (issues[PostField.start] == PostIssue.startSoon && startError != null)
              Align(
                alignment: Alignment.centerLeft,
                child: FmwButton(
                  label: l.postUseEarliest(earliestText(rules, now)),
                  kind: FmwButtonKind.text,
                  expand: false,
                  onPressed: () {
                    final w = Ist.wall(rules.earliestSlotInstant(now));
                    _edit((d) {
                      d.startMin = w.hour * 60 + w.minute;
                      d.startTouched = true;
                    }, clears: PostField.start);
                  },
                ),
              ),
            const SizedBox(height: FmwSpacing.s3),
            KeyedSubtree(
              key: _keys[PostField.end],
              child: _TimeField(
                label: l.postEnds,
                value: FmwFormat.time(Ist.clock(d.endMin)),
                error: errorFor(PostField.end),
                helper: d.endsNextDay && d.durationMinutes != null ? l.postEndsNextDay(FmwFormat.time(Ist.clock(d.endMin))) : null,
                onTap: () => _pickTime(l, start: false),
              ),
            ),
            const SizedBox(height: FmwSpacing.s2),
            Text(
              rules.isNewEmployer ? l.postLeadHelper(leadText(l, rules.minLeadMinutes)) : l.postLeadHelperTrusted(leadText(l, rules.minLeadMinutes)),
              style: FmwType.secondary,
            ),
            const SizedBox(height: FmwSpacing.s5),

            // 3. Pay
            Semantics(header: true, child: Text(l.postPay, style: FmwType.title3)),
            const SizedBox(height: FmwSpacing.s1),
            KeyedSubtree(
              key: _keys[PostField.pay],
              child: FmwTextField(
                label: l.postPay,
                controller: _amount,
                focusNode: _focus[PostField.pay],
                prefixText: l.moneyRs,
                digitsOnly: true,
                large: true,
                helper: l.postPayHelper,
                error: errorFor(PostField.pay),
                onChanged: (v) => _edit((d) => d.amount = v, clears: PostField.pay),
              ),
            ),
            if (d.categorySlug != null && defaultsFor(d.categorySlug).payChips.isNotEmpty)
              Wrap(
                spacing: FmwSpacing.s2,
                children: [
                  for (final v in defaultsFor(d.categorySlug).payChips)
                    FmwFilterChip(
                      label: l.postPayHintChip(v),
                      selected: d.amount == '$v',
                      onSelected: (_) {
                        _amount.text = '$v';
                        _edit((d) => d.amount = '$v', clears: PostField.pay);
                      },
                    ),
                ],
              ),
            const SizedBox(height: FmwSpacing.s2),
            Text(l.postPayTypeLabel, style: FmwType.secondaryStrong.copyWith(color: FmwColors.ink2)),
            Semantics(
              container: true,
              explicitChildNodes: true,
              label: l.postPayTypeLabel,
              child: Wrap(
                spacing: FmwSpacing.s2,
                children: [
                  for (final t in PayType.values)
                    FmwFilterChip(
                      label: payTypeLabel(l, t),
                      selected: d.payType == t,
                      onSelected: (_) => _edit((d) {
                        d.payType = t;
                        d.payTypeTouched = true;
                      }),
                    ),
                ],
              ),
            ),
            if (payWarning != PayWarning.none) ...[
              const SizedBox(height: FmwSpacing.s2),
              PostNote(
                warning: true,
                live: true,
                text: switch (payWarning) {
                  PayWarning.lowDay => l.postPayWarnDay(rules.pay.perDayLow),
                  PayWarning.lowHour => l.postPayWarnHour(rules.pay.perHourLow),
                  PayWarning.lowFixed => l.postPayWarnFixed(rules.pay.perHourLow),
                  _ => l.postPayWarnHigh,
                },
              ),
            ],
            const SizedBox(height: FmwSpacing.s5),

            // 4. How many people
            KeyedSubtree(
              key: _keys[PostField.needed],
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(header: true, child: Text(l.postWorkersNeeded, style: FmwType.title3)),
                  FmwStepper(
                    label: l.postWorkersNeeded,
                    value: d.needed,
                    min: 1,
                    canIncrease: d.canIncreaseNeeded(cap),
                    onChanged: (v) => _edit((d) => d.setNeeded(v, cap), clears: PostField.needed),
                  ),
                  FmwStepper(
                    label: l.postBackups,
                    value: d.backups,
                    canIncrease: d.canIncreaseBackups(cap),
                    onChanged: (v) => _edit((d) => d.setBackups(v, cap), clears: PostField.needed),
                  ),
                  Text(l.postBackupsNote, style: FmwType.secondary),
                  const SizedBox(height: FmwSpacing.s2),
                  Semantics(
                    liveRegion: true,
                    container: true,
                    label: announce,
                    child: ExcludeSemantics(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(FmwIcons.users, size: FmwSizes.icon, color: FmwColors.ink),
                          const SizedBox(width: FmwSpacing.s2),
                          Expanded(child: Text(l.postCapLine(cap, d.total), style: FmwType.secondaryStrong)),
                        ],
                      ),
                    ),
                  ),
                  if (d.backupNote != null) ...[
                    const SizedBox(height: FmwSpacing.s2),
                    PostNote(text: l.postBackupsAutoNote(d.backupNote!, cap)),
                  ],
                  if (d.backupsTouched && d.needed < cap && !d.canIncreaseNeeded(cap)) ...[
                    const SizedBox(height: FmwSpacing.s2),
                    PostNote(text: l.postBackupsLowerFirst),
                  ],
                  if (d.total >= cap && rules.isNewEmployer) ...[
                    const SizedBox(height: FmwSpacing.s2),
                    PostNote(text: l.postCapReached(cap)),
                  ],
                  if (errorFor(PostField.needed) case final e?) ...[const SizedBox(height: FmwSpacing.s2), _FieldError(text: e)],
                ],
              ),
            ),
            const SizedBox(height: FmwSpacing.s5),

            // 5. Where
            KeyedSubtree(
              key: _keys[PostField.place],
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(header: true, child: Text(l.postWhere, style: FmwType.title3)),
                  const SizedBox(height: FmwSpacing.s1),
                  Semantics(
                    container: true,
                    explicitChildNodes: true,
                    label: l.postWhere,
                    child: Wrap(
                      spacing: FmwSpacing.s2,
                      children: [
                        FmwFilterChip(
                          label: l.postWhereSaved,
                          selected: d.place == PlaceChoice.saved,
                          onSelected: (_) => _edit((d) => d.place = PlaceChoice.saved, clears: PostField.place),
                        ),
                        FmwFilterChip(
                          label: l.postWhereOther,
                          selected: d.place == PlaceChoice.other,
                          onSelected: (_) => _edit((d) => d.place = PlaceChoice.other, clears: PostField.place),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: FmwSpacing.s2),
                  if (d.place == PlaceChoice.saved)
                    Text(l.postWhereNear(areaName), style: FmwType.bodyStrong)
                  else ...[
                    SelectRow(
                      text: otherArea == null ? l.postWherePick : l.postWhereNear(otherArea),
                      onTap: _pickPin,
                      error: errorFor(PostField.place) != null,
                    ),
                    if (otherArea != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FmwButton(label: l.postWhereChange, kind: FmwButtonKind.text, expand: false, onPressed: _pickPin),
                      ),
                  ],
                  if (errorFor(PostField.place) case final e?) ...[const SizedBox(height: FmwSpacing.s1), _FieldError(text: e)],
                  if (d.place == PlaceChoice.other && !household) ...[
                    const SizedBox(height: FmwSpacing.s3),
                    KeyedSubtree(
                      key: _keys[PostField.kind],
                      child: Semantics(
                        container: true,
                        explicitChildNodes: true,
                        label: l.postKindLabel,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l.postKindLabel, style: FmwType.secondaryStrong.copyWith(color: FmwColors.ink2)),
                            Wrap(
                              spacing: FmwSpacing.s2,
                              children: [
                                FmwFilterChip(
                                  label: l.postKindBusiness,
                                  selected: d.otherKind == PlaceKind.business,
                                  onSelected: (_) => _edit((d) => d.otherKind = PlaceKind.business, clears: PostField.kind),
                                ),
                                FmwFilterChip(
                                  label: l.postKindHome,
                                  selected: d.otherKind == PlaceKind.home,
                                  onSelected: (_) => _edit((d) => d.otherKind = PlaceKind.home, clears: PostField.kind),
                                ),
                              ],
                            ),
                            if (errorFor(PostField.kind) case final e?) _FieldError(text: e),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: FmwSpacing.s2),
                  if (employer != null)
                    Text(
                      privatePlace
                          ? l.postExpoApprox
                          : (d.publishesExact(employer)
                                ? l.postExpoExact
                                // With the approval gate the exact place comes after a first finished job (D30).
                                : (employer.approval?.required ?? false)
                                ? l.approvalExpoFirst
                                : l.postExpoFirst),
                      style: FmwType.secondary,
                    ),
                  if (d.place == PlaceChoice.saved) ...[
                    const SizedBox(height: FmwSpacing.s1),
                    Text(l.postSavedAddressNote, style: FmwType.secondary),
                  ],
                  if (d.landmarkApplies) ...[
                    const SizedBox(height: FmwSpacing.s3),
                    KeyedSubtree(
                      key: _keys[PostField.landmark],
                      child: FmwTextField(
                        label: privatePlace ? l.postHintLabelRequired : l.postHintLabel,
                        controller: _landmark,
                        focusNode: _focus[PostField.landmark],
                        plainText: true,
                        helper: l.postHintHelper,
                        error: errorFor(PostField.landmark),
                        onChanged: (v) => _edit((d) => d.landmark = v, clears: PostField.landmark),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: FmwSpacing.s5),

            // 6. Details and requirements
            KeyedSubtree(
              key: _keys[PostField.description],
              child: _DetailsSection(
                open: _detailsOpen,
                summary: '${d.description.trim()} ${l.postDetailsSummary(d.reqs.length)}'.trim(),
                onToggle: () => setState(() => _detailsOpen = !_detailsOpen),
                title: l.postDetails,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FmwTextField(
                      label: l.postDescLabel,
                      controller: _description,
                      focusNode: _focus[PostField.description],
                      maxLines: 4,
                      helper: l.postDescHelper,
                      textCapitalization: TextCapitalization.sentences,
                      error: errorFor(PostField.description),
                      onChanged: (v) => _edit((d) {
                        d.description = v;
                        d.descriptionTouched = true;
                      }, clears: PostField.description),
                    ),
                    const SizedBox(height: FmwSpacing.s3),
                    Text(l.postReqLabel, style: FmwType.secondaryStrong.copyWith(color: FmwColors.ink2)),
                    Semantics(
                      container: true,
                      explicitChildNodes: true,
                      label: l.postReqLabel,
                      child: Wrap(
                        spacing: FmwSpacing.s2,
                        children: [
                          for (final c in _orderedChips(d.categorySlug))
                            FmwFilterChip(
                              label: _chipLabel(l, c),
                              selected: d.reqs.contains(c),
                              onSelected: (on) => _edit((d) => on ? d.reqs.add(c) : d.reqs.remove(c)),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: FmwSpacing.s6),
            FmwButton(label: gate == HiringGate.open ? l.postPreview : l.approvalPreview, onPressed: () => _preview(l)),
          ],
        ),
      ),
    );
  }

  List<ReqChip> _orderedChips(String? slug) {
    final first = defaultsFor(slug).reqFirst;
    return [...first, ...ReqChip.values.where((c) => !first.contains(c))];
  }

  String _chipLabel(AppLocalizations l, ReqChip c) => switch (c) {
    ReqChip.experience => l.postReqExperience,
    ReqChip.transport => l.postReqTransport,
    ReqChip.neat => l.postReqNeat,
    ReqChip.lift => l.postReqLift,
    ReqChip.tools => l.postReqTools,
    ReqChip.food => l.postReqFood,
    ReqChip.late => l.postReqLate,
  };

  String _areaName(List<Area> areas, int? id) {
    for (final a in areas) {
      if (a.id == id) return a.name;
    }
    return AppConfig.area;
  }
}

class _FieldError extends StatelessWidget {
  const _FieldError({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(FmwIcons.error, size: 16, color: FmwColors.danger),
          const SizedBox(width: FmwSpacing.s1),
          Expanded(child: Text(text, style: FmwType.secondary.copyWith(color: FmwColors.danger))),
        ],
      ),
    );
  }
}

/// A label above a field-like row that opens the time sheet.
class _TimeField extends StatelessWidget {
  const _TimeField({required this.label, required this.value, required this.onTap, this.error, this.helper});
  final String label;
  final String value;
  final VoidCallback onTap;
  final String? error;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: FmwType.secondaryStrong.copyWith(color: FmwColors.ink2)),
        const SizedBox(height: FmwSpacing.s1),
        SelectRow(text: value, onTap: onTap, error: error != null),
        if (error != null) ...[const SizedBox(height: FmwSpacing.s1), _FieldError(text: error!)] else if (helper != null) ...[
          const SizedBox(height: FmwSpacing.s1),
          Text(helper!, style: FmwType.secondary),
        ],
      ],
    );
  }
}

/// Collapsed section that shows its summary when closed (UX 2.9.1).
class _DetailsSection extends StatelessWidget {
  const _DetailsSection({required this.open, required this.summary, required this.onToggle, required this.title, required this.child});
  final bool open;
  final String summary;
  final VoidCallback onToggle;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: open,
          label: '$title. $summary',
          excludeSemantics: true,
          onTap: onToggle,
          child: FmwInkWell(
            onTap: onToggle,
            radius: FmwRadii.sm,
            overlay: FmwColors.pressOverlayOnLight,
            builder: (context, _) => ConstrainedBox(
              constraints: const BoxConstraints(minHeight: FmwSizes.tapTarget),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: FmwType.title3),
                        if (!open) Text(summary, maxLines: 2, overflow: TextOverflow.ellipsis, style: FmwType.secondary),
                      ],
                    ),
                  ),
                  Icon(open ? FmwIcons.chevronDown : FmwIcons.chevronRight, size: FmwSizes.icon, color: FmwColors.ink2),
                ],
              ),
            ),
          ),
        ),
        if (open) ...[const SizedBox(height: FmwSpacing.s2), child],
      ],
    );
  }
}
