import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/session.dart';
import '../../core/app_config.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_mark.dart';
import '../../widgets/onboarding_scaffold.dart';
import '../../widgets/status_banner.dart';

/// Moment W01 plays once per app start (the "first launch only" rule needs
/// saved state that is not available yet).
bool _markPlayed = false;

/// S02 Welcome: one plain screen, one button for new and returning people.
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final ended = ref.watch(sessionProvider.select((s) => s.loginEnded));
    final height = MediaQuery.sizeOf(context).height;
    return OnboardingScaffold(
      primaryLabel: l.welcomeCta,
      onPrimary: () => context.push(Routes.phone),
      extraActions: [
        const SizedBox(height: FmwSpacing.s2),
        Center(child: Text(l.welcomeMade(AppConfig.area), style: FmwType.caption)),
      ],
      children: [
        if (ended) ...[
          StatusBanner(message: l.welcomeSessionEnded, kind: StatusBannerKind.info),
          const SizedBox(height: FmwSpacing.s4),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: _IntroMark(size: (height * 0.2).clamp(48.0, 96.0)),
        ),
        const SizedBox(height: FmwSpacing.s4),
        Semantics(header: true, child: Text(AppConfig.appName, style: FmwType.title1)),
        Text(l.welcomeTagline, style: FmwType.title3),
        const SizedBox(height: FmwSpacing.s4),
        Text(l.welcomeBody, style: FmwType.body),
        const SizedBox(height: FmwSpacing.s3),
        Text(l.welcomeAge, style: FmwType.bodyStrong),
      ],
    );
  }
}

/// W01: the mark drops in (about 600 ms). Static with reduce-motion, and on
/// every later visit in the same run.
class _IntroMark extends StatefulWidget {
  const _IntroMark({required this.size});
  final double size;

  @override
  State<_IntroMark> createState() => _IntroMarkState();
}

class _IntroMarkState extends State<_IntroMark> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (_markPlayed || reduce) {
      _c.value = 1;
    } else {
      _markPlayed = true;
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) {
          final t = Curves.easeOut.transform(_c.value);
          return Opacity(
            opacity: t,
            child: Transform.translate(offset: Offset(0, (1 - t) * -6), child: child),
          );
        },
        child: FmwMark(size: widget.size),
      ),
    );
  }
}
