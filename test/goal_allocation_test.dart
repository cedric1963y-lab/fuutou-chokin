import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fuutou_chokin/domain/goals.dart';
import 'package:fuutou_chokin/domain/ledger.dart';
import 'package:fuutou_chokin/domain/payday.dart';

Ledger _ledger({int savedCarried = 50000, int savedBudget = 20000}) => Ledger(
  envelopes: [
    Envelope(id: 'food', name: '食費', budget: 30000),
    Envelope(
      id: 'savings',
      name: '貯金',
      budget: savedBudget,
      isSavings: true,
      carried: savedCarried,
    ),
  ],
  spends: [],
  periodStart: DateTime(2026, 9, 25),
  rule: const PaydayRule(day: 25),
  history: [],
);

void main() {
  test('旧データは並び順の進捗のまま移行し、ずれない', () {
    final raw = _ledger().toJson();
    raw['v'] = 1;
    raw['goals'] = [
      {'id': 'a', 'name': '旅行', 'target': 100000, 'memo': ''},
      {'id': 'b', 'name': '車検', 'target': 80000, 'memo': ''},
    ];
    // totalSaved = 70000 → 旅行 70%、車検 0%
    final l = Ledger.fromJson(jsonDecode(jsonEncode(raw)) as Map<String, dynamic>);
    expect(l.totalSaved, 70000);
    expect(l.goals[0].allocated, 70000);
    expect(l.goals[1].allocated, 0);
    final p = l.goalProgress;
    expect((p[0].ratio * 100).floor(), 70);
    expect((p[1].ratio * 100).floor(), 0);
    expect(l.unallocatedSaved, 0);
    // もう一度保存しても再移行しない
    final again = Ledger.fromJson(
      jsonDecode(jsonEncode(l.toJson())) as Map<String, dynamic>,
    );
    expect(again.toJson()['v'], 2);
    expect(again.goals[0].allocated, 70000);
    expect(again.goals[1].allocated, 0);
  });

  test('目標が1つだけの旧データは、あふれ分も含めてその目標へ', () {
    final raw = _ledger(savedCarried: 130000, savedBudget: 0).toJson();
    raw['v'] = 1;
    raw['goals'] = [
      {'id': 'a', 'name': '旅行', 'target': 100000},
    ];
    final l = Ledger.fromJson(jsonDecode(jsonEncode(raw)) as Map<String, dynamic>);
    expect(l.totalSaved, 130000);
    expect(l.goals.single.allocated, 130000);
    expect(l.goalProgress.single.reached, isTrue);
    expect(l.unallocatedSaved, 0);
  });

  test('複数目標では、選んだ目標だけが進む', () {
    final l = _ledger(savedCarried: 0, savedBudget: 0)
      ..goals.addAll([
        SavingsGoal(id: 'a', name: '旅行', target: 100000),
        SavingsGoal(id: 'b', name: '車検', target: 80000),
      ]);
    l.additions.add(
      Addition(
        id: 'x',
        envelopeId: 'savings',
        amount: 10000,
        on: DateTime(2026, 10, 1),
        goalId: 'b',
      ),
    );
    l.applySavingsDelta(10000, goalId: 'b');
    expect(l.totalSaved, 10000);
    expect(l.goals[0].allocated, 0);
    expect(l.goals[1].allocated, 10000);
    expect((l.goalProgress[0].ratio * 100).floor(), 0);
    expect((l.goalProgress[1].ratio * 100).floor(), 12);
  });

  test('目標が1つなら、指定しなくてもその目標へ入る', () {
    final l = _ledger(savedCarried: 0, savedBudget: 0)
      ..goals.add(SavingsGoal(id: 'a', name: '旅行', target: 100000));
    l.applySavingsDelta(5000);
    expect(l.goals.single.allocated, 5000);
    expect(l.unallocatedSaved, 0);
  });

  test('最初の目標を追加すると、いまの貯金はその目標へ入る', () {
    final l = _ledger(); // 70000
    expect(l.unallocatedSaved, 70000);
    l.goals.add(SavingsGoal(id: 'a', name: '旅行', target: 100000));
    l.absorbUnallocatedIfSingleGoal();
    expect(l.goals.single.allocated, 70000);
    expect(l.unallocatedSaved, 0);
    // 2つ目は 0 から
    l.goals.add(SavingsGoal(id: 'b', name: '車検', target: 80000));
    expect(l.goals[0].allocated, 70000);
    expect(l.goals[1].allocated, 0);
  });

  test('目標を消しても貯金の合計は残る。1つだけ残ればそこにまとまる', () {
    final l = _ledger(savedCarried: 0, savedBudget: 0)
      ..goals.addAll([
        SavingsGoal(id: 'a', name: '旅行', target: 100000, allocated: 8000),
        SavingsGoal(id: 'b', name: '車検', target: 80000, allocated: 2000),
      ]);
    l.additions.add(
      Addition(
        id: 'x',
        envelopeId: 'savings',
        amount: 10000,
        on: DateTime(2026, 10, 1),
      ),
    );
    expect(l.totalSaved, 10000);
    l.goals.removeWhere((g) => g.id == 'b');
    expect(l.totalSaved, 10000);
    expect(l.unallocatedSaved, 2000);
    l.absorbUnallocatedIfSingleGoal();
    expect(l.goals.single.allocated, 10000);
    expect(l.unallocatedSaved, 0);
  });

  test('給料日の締めの増分を、選んだ目標へ入れられる', () {
    final l = _ledger(savedCarried: 0, savedBudget: 0)
      ..goals.addAll([
        SavingsGoal(id: 'a', name: '旅行', target: 100000),
        SavingsGoal(id: 'b', name: '車検', target: 80000),
      ]);
    // 食費の残り 30000 を貯金へ。貯金の予算は 0。
    final closed = l.closePeriod(
      {'food': Leftover.save},
      DateTime(2026, 10, 23),
      savedGoalId: 'b',
    );
    l.applySavingsDelta(l.totalSaved - 0, goalId: 'b');
    // wait: closePeriod already happened; before was 0, after is 30000
    // But I called applySavingsDelta AFTER with totalSaved-0, and closePeriod
    // does not itself apply delta. Good. But I wrongly assumed before=0 and
    // apply after close. totalSaved is already 30000, apply 30000 to b.
    expect(closed.movedToSavings, 30000);
    expect(closed.savedGoalId, 'b');
    expect(l.totalSaved, 30000);
    expect(l.goals[0].allocated, 0);
    expect(l.goals[1].allocated, 30000);
  });

  test('貯金を減らすと、未振り分けを先に、足りなければ後ろの目標から減る', () {
    final l = _ledger(savedCarried: 0, savedBudget: 0)
      ..goals.addAll([
        SavingsGoal(id: 'a', name: '旅行', target: 100000, allocated: 4000),
        SavingsGoal(id: 'b', name: '車検', target: 80000, allocated: 4000),
      ]);
    l.additions.add(
      Addition(
        id: 'x',
        envelopeId: 'savings',
        amount: 10000,
        on: DateTime(2026, 10, 1),
      ),
    );
    // 10000 saved, 8000 allocated, 2000 unallocated
    expect(l.unallocatedSaved, 2000);
    l.spends.add(
      Spend(
        id: 's1',
        envelopeId: 'savings',
        amount: 3000,
        on: DateTime(2026, 10, 2),
      ),
    );
    l.applySavingsDelta(-3000);
    expect(l.totalSaved, 7000);
    expect(l.unallocatedSaved, 0);
    expect(l.goals[0].allocated, 4000);
    expect(l.goals[1].allocated, 3000);
  });

  test('振り分けていない分を、あとから目標へ移せる', () {
    final l = _ledger(savedCarried: 0, savedBudget: 0)
      ..goals.addAll([
        SavingsGoal(id: 'a', name: '旅行', target: 100000),
        SavingsGoal(id: 'b', name: '車検', target: 80000),
      ]);
    l.additions.add(
      Addition(
        id: 'x',
        envelopeId: 'savings',
        amount: 12000,
        on: DateTime(2026, 10, 1),
      ),
    );
    expect(l.unallocatedSaved, 12000);
    l.assignUnallocatedTo('a', 5000);
    expect(l.goals[0].allocated, 5000);
    expect(l.unallocatedSaved, 7000);
    l.assignUnallocatedTo('b');
    expect(l.goals[1].allocated, 7000);
    expect(l.unallocatedSaved, 0);
  });
}
