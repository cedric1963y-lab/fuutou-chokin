import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuutou_chokin/app.dart';
import 'package:fuutou_chokin/domain/ledger.dart';
import 'package:fuutou_chokin/domain/payday.dart';
import 'package:fuutou_chokin/monetization/ad_service.dart';
import 'package:fuutou_chokin/persistence/ledger_repository.dart';
import 'package:fuutou_chokin/premium/premium_nudge.dart';
import 'package:fuutou_chokin/premium/premium_store.dart';
import 'package:fuutou_chokin/premium/seasonal.dart';
import 'package:fuutou_chokin/state/ledger_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 12, 1);
  test('出す条件', () {
    bool f({int s = 5, int l = 3, int d = 0, int? at}) => PremiumNudge.shouldShow(
        now: now, spends: s, launches: l, dismissCount: d, dismissedAtMs: at);
    expect(f(), isTrue);
    expect(f(s: 4), isFalse);
    expect(f(l: 2), isFalse);
    expect(f(d: 3), isFalse);
    // 12/1 は年末年始の期間なので、閉じたあとの休みは7日
    expect(f(d: 1, at: now.subtract(const Duration(days: 6)).millisecondsSinceEpoch), isFalse);
    expect(f(d: 1, at: now.subtract(const Duration(days: 7)).millisecondsSinceEpoch), isTrue);
    // ふだん（期間外）は14日
    final off = DateTime(2026, 6, 1);
    bool g(int days) => PremiumNudge.shouldShow(
        now: off,
        spends: 5,
        launches: 3,
        dismissCount: 1,
        dismissedAtMs: off.subtract(Duration(days: days)).millisecondsSinceEpoch);
    expect(g(13), isFalse);
    expect(g(14), isTrue);
  });

  Future<LedgerController> ledger() async {
    final c = LedgerController(MemoryLedgerRepository(), clock: () => DateTime(2026, 10, 19));
    await c.load();
    await c.finishSetup(
      rule: const PaydayRule(day: 25),
      picks: starterEnvelopes.where((e) => e.onByDefault).toList(),
    );
    return c;
  }

  Widget app(LedgerController c, PremiumStore p) =>
      FuutouApp(controller: c, ads: AdService(enabled: false), premium: p);

  testWidgets('使い込んだ人にだけカードが出て、閉じると出なくなる', (tester) async {
    seasonClock = () => DateTime(2026, 6, 10);
    addTearDown(() => seasonClock = DateTime.now);
    SharedPreferences.setMockInitialValues({
      PremiumNudge.kSpendCount: 6,
      PremiumNudge.kLaunches: 4,
    });
    final c = await ledger();
    await tester.pumpWidget(app(c, PremiumStore(enabled: false)));
    await tester.pumpAndSettle();
    expect(find.text('広告なしで、もっと便利に'), findsOneWidget);
    await tester.tap(find.byTooltip('閉じる'));
    await tester.pumpAndSettle();
    expect(find.text('広告なしで、もっと便利に'), findsNothing);
    final p = await SharedPreferences.getInstance();
    expect(p.getInt(PremiumNudge.kDismissCount), 1);
  });

  testWidgets('年末と新年は季節の文言になる', (tester) async {
    addTearDown(() => seasonClock = DateTime.now);
    for (final (d, title) in [
      (DateTime(2026, 12, 10), 'ボーナス・年末の出費に、貯金の目標を'),
      (DateTime(2027, 1, 3), 'お年玉・新年の貯金目標に'),
    ]) {
      seasonClock = () => d;
      SharedPreferences.setMockInitialValues({
        PremiumNudge.kSpendCount: 6,
        PremiumNudge.kLaunches: 4,
      });
      final c = await ledger();
      await tester.pumpWidget(app(c, PremiumStore(enabled: false)));
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      expect(find.text('広告なしで、もっと便利に'), findsNothing);
    }
  });

  testWidgets('使い始めたばかり・購入済みでは出ない', (tester) async {
    seasonClock = () => DateTime(2026, 6, 10);
    addTearDown(() => seasonClock = DateTime.now);
    SharedPreferences.setMockInitialValues({PremiumNudge.kSpendCount: 1, PremiumNudge.kLaunches: 1});
    final c = await ledger();
    await tester.pumpWidget(app(c, PremiumStore(enabled: false)));
    await tester.pumpAndSettle();
    expect(find.text('広告なしで、もっと便利に'), findsNothing);

    SharedPreferences.setMockInitialValues({PremiumNudge.kSpendCount: 9, PremiumNudge.kLaunches: 9});
    final c2 = await ledger();
    await tester.pumpWidget(app(c2, PremiumStore(enabled: false, unlocked: true)));
    await tester.pumpAndSettle();
    expect(find.text('広告なしで、もっと便利に'), findsNothing);
  });
}
