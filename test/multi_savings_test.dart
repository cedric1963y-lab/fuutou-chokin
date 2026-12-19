import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fuutou_chokin/domain/ledger.dart';
import 'package:fuutou_chokin/domain/payday.dart';
import 'package:fuutou_chokin/persistence/ledger_repository.dart';
import 'package:fuutou_chokin/state/ledger_controller.dart';

Future<LedgerController> _ready() async {
  final c = LedgerController(
    MemoryLedgerRepository(),
    clock: () => DateTime(2026, 12, 10),
  );
  await c.load();
  await c.finishSetup(
    rule: const PaydayRule(day: 25),
    picks: starterEnvelopes.where((e) => e.onByDefault).toList(),
  );
  return c;
}

void main() {
  test('貯金の袋を複数作れる（主な貯金の袋は最初のまま）', () async {
    final c = await _ready();
    final primary = c.ledger.savings;
    final side = await c.addEnvelope(
      name: '副業貯金',
      budget: 0,
      tint: EnvelopeTint.sage,
      isSavings: true,
    );
    final bonus = await c.addEnvelope(
      name: 'ボーナス貯金',
      budget: 0,
      tint: EnvelopeTint.mustard,
      isSavings: true,
    );
    expect(c.ledger.savingsEnvelopes.map((e) => e.name), [
      '貯金',
      '副業貯金',
      'ボーナス貯金',
    ]);
    expect(c.ledger.savings.id, primary.id);
    expect(side.isSavings && bonus.isSavings, isTrue);
    // 使う袋は今までどおり貯金の袋より前に入る
    await c.addEnvelope(name: '交通費', budget: 6000, tint: EnvelopeTint.slate);
    final envs = c.ledger.envelopes;
    expect(
      envs.indexWhere((e) => e.name == '交通費') <
          envs.indexWhere((e) => e.isSavings),
      isTrue,
    );
  });

  test('毎月0円の貯金の袋に、入ったときだけ足せる', () async {
    final c = await _ready();
    final side = await c.addEnvelope(
      name: '副業貯金',
      budget: 0,
      tint: EnvelopeTint.sage,
      isSavings: true,
    );
    final before = c.ledger.totalSaved;
    await c.addAddition(envelopeId: side.id, amount: 30000, memo: '副業');
    expect(c.ledger.balanceOf(side), 30000);
    expect(c.ledger.totalSaved, before + 30000);
    // 締めても0円の貯金の袋の中身は持ち越す
    c.ledger.closePeriod(c.ledger.defaultChoices(), DateTime(2026, 12, 25));
    expect(c.ledger.balanceOf(c.ledger.byId(side.id)!), 30000);
  });

  test('貯金の合計は貯金の袋ぜんぶの合計', () async {
    final c = await _ready();
    final l = c.ledger;
    final main = l.savings;
    final side = await c.addEnvelope(
      name: '副業貯金',
      budget: 0,
      tint: EnvelopeTint.sage,
      isSavings: true,
    );
    await c.addAddition(envelopeId: side.id, amount: 5000);
    await c.addSpend(envelopeId: main.id, amount: 1000);
    expect(l.totalSaved, l.balanceOf(main) + l.balanceOf(side));
    expect(l.totalSaved, main.budget - 1000 + 5000);
  });

  test('締めの残りは、選ばなければ主な貯金の袋へ', () async {
    final c = await _ready();
    final l = c.ledger;
    final side = await c.addEnvelope(
      name: '副業貯金',
      budget: 0,
      tint: EnvelopeTint.sage,
      isSavings: true,
    );
    final food = l.envelopes.firstWhere((e) => e.name == '食費');
    final left = l.balanceOf(food);
    final mainBefore = l.balanceOf(l.savings);
    l.closePeriod({food.id: Leftover.save}, DateTime(2026, 12, 25));
    // 新しい期の毎月分も入る
    expect(l.balanceOf(l.savings), mainBefore + left + l.savings.budget);
    expect(l.balanceOf(l.byId(side.id)!), 0);
  });

  test('締めの残りを、選んだ貯金の袋へ入れられる', () async {
    final c = await _ready();
    final l = c.ledger;
    final side = await c.addEnvelope(
      name: '副業貯金',
      budget: 0,
      tint: EnvelopeTint.sage,
      isSavings: true,
    );
    await c.addAddition(envelopeId: side.id, amount: 2000);
    final food = l.envelopes.firstWhere((e) => e.name == '食費');
    final fun = l.envelopes.firstWhere((e) => e.name == '娯楽');
    final moved = l.balanceOf(food) + l.balanceOf(fun);
    final mainBefore = l.balanceOf(l.savings);
    final totalBefore = l.totalSaved;
    final closed = l.closePeriod(
      {food.id: Leftover.save, fun.id: Leftover.save},
      DateTime(2026, 12, 25),
      savingsEnvelopeId: side.id,
    );
    expect(closed.movedToSavings, moved);
    expect(l.balanceOf(l.byId(side.id)!), 2000 + moved);
    expect(l.balanceOf(l.savings), mainBefore + l.savings.budget);
    expect(l.totalSaved, totalBefore + moved + l.savings.budget);
    // 履歴には貯金の袋がそれぞれ残る
    expect(closed.results.where((r) => r.isSavings).length, 2);
    // 使う袋ではない id を渡しても主な貯金の袋へ入る
    expect(l.savingsTarget(food.id).id, l.savings.id);
  });

  test('貯金の袋は最後の1つを残して消せる', () async {
    final c = await _ready();
    final l = c.ledger;
    final main = l.savings;
    expect(l.canRemove(main), isFalse);
    await c.removeEnvelope(main);
    expect(l.savingsEnvelopes.length, 1);
    final side = await c.addEnvelope(
      name: '副業貯金',
      budget: 0,
      tint: EnvelopeTint.sage,
      isSavings: true,
    );
    await c.addAddition(envelopeId: side.id, amount: 7000);
    final total = l.totalSaved;
    expect(l.canRemove(side), isTrue);
    await c.removeEnvelope(side);
    expect(l.byId(side.id), isNull);
    expect(l.totalSaved, total - 7000);
    expect(l.canRemove(l.savings), isFalse);
  });

  test('1.2.4 までの保存データ（貯金の袋1つ）をそのまま読める', () {
    final old = {
      'v': 2,
      'envelopes': [
        {
          'id': 'food',
          'name': '食費',
          'budget': 30000,
          'tint': 0,
          'savings': false,
          'carried': 1200,
        },
        {
          'id': 'savings',
          'name': '貯金',
          'budget': 20000,
          'tint': 6,
          'savings': true,
          'carried': 80000,
        },
      ],
      'spends': [
        {
          'id': 's1',
          'env': 'food',
          'amount': 5000,
          'on': '2026-12-01T00:00:00.000',
          'memo': '',
        },
      ],
      'additions': [
        {
          'id': 'a1',
          'env': 'savings',
          'amount': 3000,
          'on': '2026-12-02T00:00:00.000',
          'memo': '',
        },
      ],
      'start': '2026-11-25T00:00:00.000',
      'rule': const PaydayRule(day: 25).toJson(),
      'history': [],
      'setup': true,
      'goals': [
        {'id': 'g1', 'name': '旅行', 'target': 100000, 'allocated': 50000},
      ],
    };
    final l = Ledger.fromJson(
      jsonDecode(jsonEncode(old)) as Map<String, dynamic>,
    );
    expect(l.savingsEnvelopes.length, 1);
    expect(l.savings.id, 'savings');
    expect(l.envelopes.firstWhere((e) => e.id == 'food').carried, 1200);
    expect(l.totalSaved, 80000 + 20000 + 3000);
    expect(l.goals.single.allocated, 50000);
    // 保存し直しても同じ中身
    final again = Ledger.fromJson(
      jsonDecode(jsonEncode(l.toJson())) as Map<String, dynamic>,
    );
    expect(again.totalSaved, l.totalSaved);
    expect(again.envelopes.length, 2);
  });

  test('貯金の袋が複数ある保存データを読み書きできる', () async {
    final c = await _ready();
    await c.addEnvelope(
      name: 'ボーナス貯金',
      budget: 0,
      tint: EnvelopeTint.mustard,
      isSavings: true,
    );
    final json =
        jsonDecode(jsonEncode(c.ledger.toJson())) as Map<String, dynamic>;
    final l = Ledger.fromJson(json);
    expect(l.savingsEnvelopes.length, 2);
    expect(l.totalSaved, c.ledger.totalSaved);
  });
}
