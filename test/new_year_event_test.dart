import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuutou_chokin/app.dart';
import 'package:fuutou_chokin/domain/ledger.dart';
import 'package:fuutou_chokin/domain/new_year_event.dart';
import 'package:fuutou_chokin/domain/payday.dart';
import 'package:fuutou_chokin/feedback/rating_ask.dart';
import 'package:fuutou_chokin/monetization/ad_service.dart';
import 'package:fuutou_chokin/persistence/ledger_repository.dart';
import 'package:fuutou_chokin/premium/premium_store.dart';
import 'package:fuutou_chokin/state/ledger_controller.dart';
import 'package:fuutou_chokin/widget/deep_link_bus.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<LedgerController> _ready(DateTime today) async {
  final c = LedgerController(MemoryLedgerRepository(), clock: () => today);
  await c.load();
  await c.finishSetup(
    rule: const PaydayRule(day: 25),
    picks: starterEnvelopes.where((e) => e.onByDefault).toList(),
  );
  return c;
}

void main() {
  test('期間の境目（1/1〜1/31）', () {
    expect(NewYearEvent.phaseAt(DateTime(2026, 12, 31, 23, 59)), NewYearPhase.upcoming);
    expect(NewYearEvent.phaseAt(DateTime(2027, 1, 1)), NewYearPhase.live);
    expect(NewYearEvent.phaseAt(DateTime(2027, 1, 31, 23, 59)), NewYearPhase.live);
    expect(NewYearEvent.phaseAt(DateTime(2027, 2, 1)), NewYearPhase.ended);
  });

  test('ディープリンクの判定', () {
    expect(NewYearEvent.isEventLink(Uri.parse('fuutouchokin://event/newyear')), isTrue);
    expect(NewYearEvent.isEventLink(Uri.parse('fuutouchokin://event/newyear/')), isTrue);
    expect(NewYearEvent.isEventLink(Uri.parse('/event/newyear')), isTrue);
    expect(NewYearEvent.isEventRoute('fuutouchokin://event/newyear'), isTrue);
    expect(NewYearEvent.isEventLink(Uri.parse('fuutouchokin://home')), isFalse);
    expect(NewYearEvent.isEventLink(Uri.parse('fuutouchokin://event/other')), isFalse);
    expect(NewYearEvent.isEventLink(Uri.parse('fuutouchokin://envelope/abc?homeWidget')), isFalse);
    expect(NewYearEvent.isEventLink(Uri.parse('https://example.com/event/newyear')), isFalse);
    expect(NewYearEvent.isEventRoute('/'), isFalse);
    expect(NewYearEvent.isEventRoute(null), isFalse);
  });

  test('進み具合: 期間内の支出だけ数え、お年玉の袋は名前で判定', () async {
    final c = await _ready(DateTime(2027, 1, 10));
    final food = c.ledger.envelopes.first;
    await c.addSpend(envelopeId: food.id, amount: 500, on: DateTime(2026, 12, 30));
    await c.addSpend(envelopeId: food.id, amount: 500, on: DateTime(2027, 1, 2));
    await c.addSpend(envelopeId: food.id, amount: 500, on: DateTime(2027, 1, 3));
    var p = NewYearEvent.progress(c.ledger);
    expect(p.spends, 2);
    expect(p.hasEnvelope, isFalse);
    expect(p.complete, isFalse);
    await c.addEnvelope(name: 'お年玉', budget: 5000, tint: EnvelopeTint.rose);
    for (var i = 0; i < 3; i++) {
      await c.addSpend(envelopeId: food.id, amount: 100, on: DateTime(2027, 1, 4 + i));
    }
    p = NewYearEvent.progress(c.ledger);
    expect(p.spends, 5);
    expect(p.hasEnvelope, isTrue);
    expect(p.complete, isTrue);
  });

  Widget app(LedgerController c, DeepLinkBus bus) => FuutouApp(
        controller: c,
        ads: AdService(enabled: false),
        premium: PremiumStore(enabled: false),
        deepLinks: bus,
      );

  testWidgets('期間中はホームにバナー、タップでイベント画面（無料の機能だけ）', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final c = await _ready(DateTime(2027, 1, 5));
    await tester.pumpWidget(app(c, DeepLinkBus()));
    await tester.pumpAndSettle();
    expect(find.text('新年の袋分け'), findsOneWidget);
    expect(find.textContaining('チャレンジ 0/2'), findsOneWidget);
    await tester.tap(find.text('新年の袋分け'));
    await tester.pumpAndSettle();
    expect(find.text('1月1日 〜 1月31日'), findsOneWidget);
    expect(find.text('お年玉・お正月用の袋をつくる'), findsOneWidget);
    expect(find.textContaining('記録した回数: 0/5'), findsOneWidget);
    expect(find.textContaining('プレミアム'), findsNothing);
    expect(find.textContaining('¥'), findsNothing);
  });

  testWidgets('期間外はバナーなし。リンクで開くと期間前は案内、終了後は終了表示', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final before = await _ready(DateTime(2026, 12, 20));
    final bus = DeepLinkBus();
    await tester.pumpWidget(app(before, bus));
    await tester.pumpAndSettle();
    expect(find.text('新年の袋分け'), findsNothing);
    bus.openNewYear();
    await tester.pumpAndSettle();
    expect(find.text('1月1日からはじまります'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    final after = await _ready(DateTime(2027, 2, 3));
    final bus2 = DeepLinkBus();
    await tester.pumpWidget(app(after, bus2));
    await tester.pumpAndSettle();
    expect(find.text('新年の袋分け'), findsNothing);
    bus2.openNewYear();
    await tester.pumpAndSettle();
    expect(find.text('新年の袋分けは終了しました'), findsOneWidget);
  });

  testWidgets('リンクが先に届いていても、起動後にイベント画面が開く', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final c = await _ready(DateTime(2027, 1, 5));
    final bus = DeepLinkBus()..openNewYear();
    await tester.pumpWidget(app(c, bus));
    await tester.pumpAndSettle();
    expect(find.text('1月1日 〜 1月31日'), findsOneWidget);
  });

  test('RatingAsk のバージョンを更新済み', () {
    expect(RatingAsk.version, '1.2.0');
  });
}
