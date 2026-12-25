import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'core/fx.dart';
import 'core/session.dart';
import 'design/tokens.dart';
import 'screens/shop.dart';
import 'screens/splash.dart';

class HostilApp extends StatefulWidget {
  const HostilApp({super.key, required this.session, this.home = const SplashScreen()});
  final Session session;
  final Widget home;

  @override
  State<HostilApp> createState() => _HostilAppState();
}

class _HostilAppState extends State<HostilApp> with WidgetsBindingObserver {
  final _navigator = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Fx.resumeAll();
      // Partie gratuite du jour, achat fait ailleurs, réseau revenu : on se remet à jour.
      unawaited(widget.session.sync());
    }
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) Fx.pauseAll();
  }

  @override
  Widget build(BuildContext context) => SessionScope(
        session: widget.session,
        child: Builder(
          builder: (context) => MaterialApp(
            title: 'Hostil',
            debugShowCheckedModeBanner: false,
            navigatorKey: _navigator,
            theme: buildTheme(Brightness.light),
            darkTheme: buildTheme(Brightness.dark),
            themeMode: context.session.theme,
            themeAnimationDuration: HMotion.base,
            locale: const Locale('fr'),
            supportedLocales: const [Locale('fr')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: (context, child) {
              final media = MediaQuery.of(context);
              return MediaQuery(
                // Les textes suivent le réglage du téléphone, dans les limites d'un écran de jeu.
                data: media.copyWith(
                  textScaler: media.textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.3),
                  disableAnimations: media.disableAnimations || context.session.calm,
                ),
                child: PurchaseListener(navigator: _navigator, child: child!),
              );
            },
            home: widget.home,
          ),
        ),
      );
}

Future<void> lockPortrait() => SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
