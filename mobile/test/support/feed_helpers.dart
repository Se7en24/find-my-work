import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';
import 'fakes.dart';

Future<ProviderContainer> pumpFeed(
  WidgetTester t, {
  FakeFeedApi? feed,
  MemoryFeedCache? cache,
  double textScale = 1.0,
  TestClock? clock,
  FakeBackend? backend,
  bool settle = true,
  Size size = const Size(360, 800),
}) => pumpApp(
  t,
  feed: feed,
  feedCache: cache,
  now: feedNow,
  clock: clock ?? TestClock(feedNow),
  textScale: textScale,
  backend: backend,
  settle: settle,
  size: size,
);

/// Every visible text and every screen reader label on the page, joined.
Future<String> everythingOnScreen(WidgetTester t) async {
  final handle = t.ensureSemantics();
  await t.pump();
  final out = StringBuffer();
  for (final w in t.widgetList<Text>(find.byType(Text))) {
    out.writeln(w.data ?? w.textSpan?.toPlainText() ?? '');
  }
  for (final w in t.widgetList<RichText>(find.byType(RichText))) {
    out.writeln(w.text.toPlainText());
  }
  void walk(SemanticsNode n) {
    out.writeln(n.label);
    out.writeln(n.hint);
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(RendererBinding.instance.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
  handle.dispose();
  return out.toString();
}

Me meWith({int? areaId = 1, int radiusKm = 10}) => Me(
  userId: 'u1',
  nextStep: NextStep.home,
  canUseApp: true,
  displayName: testName,
  activeMode: AppMode.seeker,
  hasSeeker: true,
  hasEmployer: true,
  seeker: SeekerSummary(skills: const ['delivery'], areaId: areaId, radiusKm: radiusKm),
  employer: const EmployerSummary(
    businessName: 'Hotel Anand',
    type: EmployerType.restaurant,
    areaId: 1,
    displayLabel: 'Hotel Anand',
  ),
  termsVersion: '0.1',
  privacyVersion: '0.1',
);
