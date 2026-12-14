import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuutou_chokin/app.dart';
import 'package:fuutou_chokin/domain/ledger.dart';
import 'package:fuutou_chokin/domain/payday.dart';
import 'package:fuutou_chokin/monetization/ad_service.dart';
import 'package:fuutou_chokin/persistence/ledger_repository.dart';
import 'package:fuutou_chokin/premium/premium_store.dart';
import 'package:fuutou_chokin/state/ledger_controller.dart';

Ledger _ledger() {
  final food = Envelope(id: 'food', name: '食費', budget: 30000);
  final daily = Envelope(
    id: 'daily',
    name: '日用品',
    budget: 5000,
    tint: EnvelopeTint.sage,
  );
  final l = Ledger(
    envelopes: [food, daily],
    spends: [
      Spend(
        id: 's1',
        envelopeId: 'daily',
        amount: 3200,
        on: DateTime(2026, 12, 3),
        memo: '洗剤',
      ),
      Spend(
        id: 's2',
        envelopeId: 'daily',
        amount: 2800,
        on: DateTime(2026, 12, 9),
        memo: 'ティッシュ',
      ),
      Spend(
        id: 's3',
        envelopeId: 'food',
        amount: 1500,
        on: DateTime(2026, 12, 5),
        memo: 'スーパー',
      ),
    ],
    periodStart: DateTime(2026, 12, 1),
    rule: const PaydayRule(day: 1),
    history: [
      ClosedPeriod(
        start: DateTime(2026, 11, 1),
        end: DateTime(2026, 11, 30),
        movedToSavings: 0,
        spends: [
          Spend(
            id: 'o1',
            envelopeId: 'daily',
            amount: 1000,
            on: DateTime(2026, 11, 7),
            memo: '電池',
          ),
          Spend(
            id: 'o2',
            envelopeId: 'food',
            amount: 9999,
            on: DateTime(2026, 11, 8),
            memo: '別の袋',
          ),
        ],
        results: [
          EnvelopeResult(
            name: '食費',
            tint: EnvelopeTint.kraft,
            isSavings: false,
            budget: 30000,
            carriedIn: 0,
            spent: 9999,
            leftover: 20001,
            action: Leftover.carry,
          ),
          EnvelopeResult(
            name: '日用品',
            tint: EnvelopeTint.sage,
            isSavings: false,
            budget: 5000,
            carriedIn: 0,
            spent: 1000,
            leftover: 4000,
            action: Leftover.carry,
          ),
        ],
      ),
    ],
  );
  l.ensureSavings();
  return l;
}

void main() {
  testWidgets('履歴タブの袋チップから、その袋だけの一覧・予算オーバー・期間切り替え', (tester) async {
    final c = LedgerController(
      MemoryLedgerRepository(_ledger()),
      clock: () => DateTime(2026, 12, 14),
    );
    await c.load();
    await tester.pumpWidget(
      FuutouApp(
        controller: c,
        ads: AdService(enabled: false),
        premium: PremiumStore(enabled: false),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('貯金と履歴').last);
    await tester.pumpAndSettle();
    expect(find.text('袋ごとに見る'), findsOneWidget);
    await tester.tap(find.widgetWithText(ActionChip, '日用品'));
    await tester.pumpAndSettle();
    // 今の期間: 日用品だけ（食費の記録は出ない）。合計 6,000 / 入っていた 5,000 → 1,000 オーバー
    expect(find.text('日用品の履歴'), findsOneWidget);
    expect(find.text('洗剤'), findsOneWidget);
    expect(find.text('ティッシュ'), findsOneWidget);
    expect(find.text('スーパー'), findsNothing);
    expect(find.text('¥6,000'), findsOneWidget);
    expect(find.textContaining('¥1,000 多い'), findsOneWidget);
    // 新しい順
    final y1 = tester.getTopLeft(find.text('ティッシュ')).dy;
    final y2 = tester.getTopLeft(find.text('洗剤')).dy;
    expect(y1 < y2, isTrue);
    // 前の期間へ
    await tester.tap(find.byTooltip('前の期間'));
    await tester.pumpAndSettle();
    expect(find.text('電池'), findsOneWidget);
    expect(find.text('別の袋'), findsNothing);
    expect(find.text('洗剤'), findsNothing);
    expect(find.textContaining('のこり ¥4,000'), findsOneWidget);
    await tester.tap(find.byTooltip('次の期間'));
    await tester.pumpAndSettle();
    expect(find.text('洗剤'), findsOneWidget);
    // 直す・消す: 行をタップ → 記録を直すシート
    await tester.tap(find.text('洗剤'));
    await tester.pumpAndSettle();
    expect(find.text('記録を直す'), findsOneWidget);
    await tester.tap(find.byTooltip('消す'));
    await tester.pumpAndSettle();
    expect(c.ledger.spends.where((s) => s.id == 's1'), isEmpty);
    expect(find.text('洗剤'), findsNothing);
    expect(find.text('¥2,800'), findsWidgets);
  });

  testWidgets('支出シートの「この袋の履歴」から開ける（無料のまま）', (tester) async {
    final c = LedgerController(
      MemoryLedgerRepository(_ledger()),
      clock: () => DateTime(2026, 12, 14),
    );
    await c.load();
    await tester.pumpWidget(
      FuutouApp(
        controller: c,
        ads: AdService(enabled: false),
        premium: PremiumStore(enabled: false),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('支出を記録'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('この袋の履歴'));
    await tester.pumpAndSettle();
    expect(find.text('食費の履歴'), findsOneWidget);
    expect(find.text('スーパー'), findsOneWidget);
  });

  testWidgets('締めた期の袋の行をタップすると、その期の一覧が開く', (tester) async {
    final c = LedgerController(
      MemoryLedgerRepository(_ledger()),
      clock: () => DateTime(2026, 12, 14),
    );
    await c.load();
    await tester.pumpWidget(
      FuutouApp(
        controller: c,
        ads: AdService(enabled: false),
        premium: PremiumStore(enabled: false),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('貯金と履歴').last);
    await tester.pumpAndSettle();
    // 上の「袋ごとに見る」チップにも『日用品』があるので、締めた期のカードの中だけを狙う
    final closedRow = find.descendant(
      of: find.byType(ExpansionTile),
      matching: find.text('日用品'),
    );
    await tester.scrollUntilVisible(closedRow, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(closedRow);
    await tester.pumpAndSettle();
    expect(find.text('日用品の履歴'), findsOneWidget);
    expect(find.text('電池'), findsOneWidget);
    expect(find.text('洗剤'), findsNothing);
  });
}
