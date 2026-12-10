import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';

import 'app.dart';
import 'domain/new_year_event.dart';
import 'feedback/rating_ask.dart';
import 'monetization/ad_service.dart';
import 'persistence/ledger_repository.dart';
import 'screens/guide_screen.dart';
import 'premium/premium_moments.dart';
import 'premium/premium_store.dart';
import 'showcase.dart';
import 'state/ledger_controller.dart';
import 'widget/deep_link_bus.dart';
import 'widget/home_widget_sync.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/licenses/KiwiMaru-OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Kiwi Maru'], text);
  });
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  // 撮影モードは debug ビルドだけ。release では dart-define があっても無視する。
  const scene = String.fromEnvironment('SHOWCASE');
  if (!kReleaseMode && scene.isNotEmpty) {
    final show = Showcase.build(scene);
    // ウィジェット用に App Group へ見本残高を書き込み、WidgetCenter を reload する。
    await show.controller.load();
    runApp(FuutouApp(
      controller: show.controller,
      ads: AdService(enabled: false),
      premium: show.premium,
      showcase: show,
      deepLinks: DeepLinkBus(),
    ));
    return;
  }

  final controller = LedgerController(PrefsLedgerRepository());
  final ads = AdService();
  final premium = PremiumStore();
  final deepLinks = DeepLinkBus();
  // プレミアム（広告なし）ならバナーも全画面広告も止める
  premium.addListener(() => ads.adFree = premium.unlocked);
  const rating = RatingAsk();
  // プレミアムの購入が完了した直後に、評価のお願い（同じバージョンで1回まで）
  premium.onFreshPurchase = () => unawaited(rating.afterPremiumPurchased());

  unawaited(HomeWidgetSync.ensureConfigured());
  unawaited(_wireWidgetLaunches(deepLinks));
  _wireEventLinks(deepLinks);

  runApp(FuutouApp(
    controller: controller,
    ads: ads,
    premium: premium,
    rating: rating,
    moments: const PremiumMoments(),
    guide: const GuideStore(),
    deepLinks: deepLinks,
  ));
  rating.noteLaunch();
  controller.load();
  premium.start();
  WidgetsBinding.instance.addPostFrameCallback((_) => ads.start());
}

Future<void> _wireWidgetLaunches(DeepLinkBus bus) async {
  void handle(Uri? uri) {
    if (uri == null) return;
    final id = HomeWidgetSync.envelopeIdFromUri(uri);
    if (id != null) {
      bus.openEnvelope(id);
    } else if (uri.scheme == HomeWidgetSync.urlScheme) {
      bus.openHome();
    }
  }

  try {
    handle(await HomeWidget.initiallyLaunchedFromHomeWidget());
  } catch (e) {
    debugPrint('widget initial launch: $e');
  }
  HomeWidget.widgetClicked.listen(handle);
}

/// App Store イベントの「開く」(fuutouchokin://event/newyear) を受ける。
/// 起動中に開いたとき（didPushRouteInformation）と、リンクから起動したときの両方に対応。
void _wireEventLinks(DeepLinkBus bus) {
  if (NewYearEvent.isEventRoute(PlatformDispatcher.instance.defaultRouteName)) {
    bus.openNewYear();
  }
  WidgetsBinding.instance.addObserver(EventLinkObserver(bus));
}

class EventLinkObserver with WidgetsBindingObserver {
  EventLinkObserver(this.bus);
  final DeepLinkBus bus;

  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) async {
    if (NewYearEvent.isEventLink(routeInformation.uri)) {
      bus.openNewYear();
      return true;
    }
    return false;
  }
}
