import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuutou_chokin/app.dart';
import 'package:fuutou_chokin/domain/ledger.dart';
import 'package:fuutou_chokin/domain/payday.dart';
import 'package:fuutou_chokin/monetization/ad_service.dart';
import 'package:fuutou_chokin/persistence/ledger_repository.dart';
import 'package:fuutou_chokin/premium/premium_store.dart';
import 'package:fuutou_chokin/screens/guide_screen.dart';
import 'package:fuutou_chokin/state/ledger_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<LedgerController> _ready() async {
  final c = LedgerController(
    MemoryLedgerRepository(),
    clock: () => DateTime(2026, 10, 19),
  );
  await c.load();
  await c.finishSetup(
    rule: const PaydayRule(day: 25),
    picks: starterEnvelopes.where((e) => e.onByDefault).toList(),
  );
  return c;
}

Widget _app(LedgerController c) => FuutouApp(
      controller: c,
      ads: AdService(enabled: false),
      premium: PremiumStore(enabled: false),
      guide: const GuideStore(),
    );

void main() {
  testWidgets('はじめて開くと使い方ガイドが出て、スキップすると二度と出ない', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final c = await _ready();
    await tester.pumpWidget(_app(c));
    await tester.pumpAndSettle();
    expect(find.text('使ったら、封筒をタップ'), findsOneWidget);
    expect(find.text('スキップ'), findsOneWidget);
    expect(find.text('次へ'), findsOneWidget);
    await tester.tap(find.text('スキップ'));
    await tester.pumpAndSettle();
    expect(find.text('支出を記録'), findsOneWidget);
    final p = await SharedPreferences.getInstance();
    expect(p.getBool(GuideStore.seenKey), isTrue);

    // 作り直しても出ない
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(c));
    await tester.pumpAndSettle();
    expect(find.text('使ったら、封筒をタップ'), findsNothing);
  });

  testWidgets('3ページを順に進めて「はじめる」で閉じる', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final c = await _ready();
    await tester.pumpWidget(_app(c));
    await tester.pumpAndSettle();
    await tester.tap(find.text('次へ'));
    await tester.pumpAndSettle();
    expect(find.text('残りが一目で分かる'), findsOneWidget);
    await tester.tap(find.text('次へ'));
    await tester.pumpAndSettle();
    expect(find.text('ホーム画面で残りをチェック'), findsOneWidget);
    expect(find.text('次へ'), findsNothing);
    await tester.tap(find.text('はじめる'));
    await tester.pumpAndSettle();
    expect(find.text('支出を記録'), findsOneWidget);
  });

  testWidgets('見たあとでも、設定の「使い方ガイド」から開き直せる', (tester) async {
    SharedPreferences.setMockInitialValues({GuideStore.seenKey: true});
    final c = await _ready();
    await tester.pumpWidget(_app(c));
    await tester.pumpAndSettle();
    expect(find.text('使ったら、封筒をタップ'), findsNothing);
    await tester.tap(find.text('設定').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('使い方ガイド'), 200);
    await tester.tap(find.text('使い方ガイド'));
    await tester.pumpAndSettle();
    expect(find.text('使ったら、封筒をタップ'), findsOneWidget);
    expect(find.text('とじる'), findsOneWidget);
    await tester.tap(find.text('とじる'));
    await tester.pumpAndSettle();
    expect(find.text('使い方ガイド'), findsOneWidget);
  });
}
