import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/fx.dart';
import '../core/session.dart';
import '../design/logo.dart';
import '../design/stage.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import 'home.dart';
import 'nav.dart';
import 'onboarding.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    unawaited(Fx.warmUp());
    final session = SessionScope.read(context);
    // Le réseau ne bloque jamais l'ouverture : l'accueil sait vivre hors ligne.
    unawaited(session.ensureAccount().then((_) => session.purchases.init()).catchError((_) {}));
    _timer = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      enterStage<void>(context, session.onboarded && session.name.isNotEmpty ? const HomeScreen() : const OnboardingScreen(), replace: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stage(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 34),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const FittedBox(child: Padding(padding: EdgeInsets.all(8), child: Logo(height: 84, entrance: true))),
            const SizedBox(height: 26),
            Appear(delay: 650, child: Text('L’animateur est une IA.\nEt elle vous juge.', textAlign: TextAlign.center, style: HType.text(18, weight: 600, color: context.c.soft))),
          ]),
        ),
      );
}
