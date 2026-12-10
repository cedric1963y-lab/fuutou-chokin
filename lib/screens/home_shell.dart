import 'package:flutter/material.dart';

import '../app.dart';
import '../look/kraft_paper.dart';
import '../monetization/banner_strip.dart';
import '../look/kraft_theme.dart';
import '../premium/premium_moments.dart';
import '../premium/premium_screen.dart';
import '../premium/seasonal.dart';
import 'board_screen.dart';
import 'guide_screen.dart';
import 'history_screen.dart';
import 'settings_screen.dart';
import 'trend_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeShowGuide();
      final show = AppScope.of(context).showcase;
      if (show != null) {
        if (show.startTab != _tab) setState(() => _tab = show.startTab);
        if (show.scene == 'premium') {
          Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PremiumScreen()));
        } else if (show.scene.startsWith('invite')) {
          // 撮影・確認用（デバッグのみ）：案内シートの見た目
          final kind = switch (show.scene) {
            'invite-spend' => MomentKind.spendMilestone,
            'invite-env' => MomentKind.envelopeAdded,
            _ => MomentKind.payday,
          };
          final copy = PremiumMoments.copyFor(
            kind,
            season: seasonFor(seasonClock()),
            moved: 12000,
          );
          showModalBottomSheet<InviteChoice>(
            context: context,
            useSafeArea: true,
            backgroundColor: Kraft.card,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            ),
            builder: (_) => PremiumInviteSheet(title: copy.title, body: copy.body),
          );
        } else if (show.scene == 'trend') {
          Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const TrendScreen()));
        }
      }
    });
  }

  /// はじめて（またはこの更新ではじめて）開いたときに1回だけ使い方ガイドを出す。
  Future<void> _maybeShowGuide() async {
    final scope = AppScope.of(context);
    if (scope.showcase != null) return;
    if (!await scope.guide.shouldAutoShow()) return;
    if (!mounted) return;
    await scope.guide.markSeen();
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => const GuideScreen(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final pages = const [BoardScreen(), HistoryScreen(), SettingsScreen()];
    return Scaffold(
      body: KraftPaper(
        child: IndexedStack(index: _tab, children: pages),
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: scope.premium,
        builder: (context, _) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (scope.showcase == null && !scope.premium.unlocked) BannerStrip(ads: scope.ads),
          NavigationBar(
            selectedIndex: _tab,
            height: 64,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.mail_outline),
                selectedIcon: Icon(Icons.mail),
                label: '封筒',
              ),
              NavigationDestination(
                icon: Icon(Icons.savings_outlined),
                selectedIcon: Icon(Icons.savings),
                label: '貯金と履歴',
              ),
              NavigationDestination(
                icon: Icon(Icons.tune_outlined),
                selectedIcon: Icon(Icons.tune),
                label: '設定',
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }
}
