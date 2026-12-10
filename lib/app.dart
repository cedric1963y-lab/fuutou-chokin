import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'feedback/rating_ask.dart';
import 'look/kraft_theme.dart';
import 'monetization/ad_service.dart';
import 'premium/premium_moments.dart';
import 'premium/premium_store.dart';
import 'screens/guide_screen.dart';
import 'screens/home_shell.dart';
import 'screens/welcome_screen.dart';
import 'showcase.dart';
import 'state/ledger_controller.dart';
import 'widget/deep_link_bus.dart';

/// 画面のどこからでも状態と広告に届くようにする。
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.controller,
    required this.ads,
    required this.premium,
    this.showcase,
    this.rating = const RatingAsk(enabled: false),
    this.moments = const PremiumMoments(enabled: false),
    this.guide = const GuideStore(enabled: false),
    required this.deepLinks,
    required super.child,
  });

  final LedgerController controller;
  final AdService ads;
  final PremiumStore premium;
  final Showcase? showcase;
  final RatingAsk rating;
  final PremiumMoments moments;
  final GuideStore guide;
  final DeepLinkBus deepLinks;

  static AppScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  @override
  bool updateShouldNotify(AppScope old) =>
      old.controller != controller ||
      old.ads != ads ||
      old.premium != premium ||
      old.deepLinks != deepLinks;
}

class FuutouApp extends StatelessWidget {
  FuutouApp({
    super.key,
    required this.controller,
    required this.ads,
    required this.premium,
    this.showcase,
    this.rating = const RatingAsk(enabled: false),
    this.moments = const PremiumMoments(enabled: false),
    this.guide = const GuideStore(enabled: false),
    DeepLinkBus? deepLinks,
  }) : deepLinks = deepLinks ?? DeepLinkBus();

  final LedgerController controller;
  final AdService ads;
  final PremiumStore premium;
  final Showcase? showcase;
  final RatingAsk rating;
  final PremiumMoments moments;
  final GuideStore guide;
  final DeepLinkBus deepLinks;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: controller,
      ads: ads,
      premium: premium,
      showcase: showcase,
      rating: rating,
      moments: moments,
      guide: guide,
      deepLinks: deepLinks,
      child: MaterialApp(
        title: '封筒貯金',
        debugShowCheckedModeBanner: false,
        theme: Kraft.theme(),
        locale: const Locale('ja', 'JP'),
        supportedLocales: const [Locale('ja', 'JP')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            if (!controller.loaded) {
              return const Scaffold(body: SizedBox.shrink());
            }
            if (controller.needsSetup) return const WelcomeScreen();
            return const HomeShell();
          },
        ),
      ),
    );
  }
}
