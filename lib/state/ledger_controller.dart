import 'dart:math';

import 'package:flutter/foundation.dart';

import '../domain/goals.dart';
import '../domain/ledger.dart';
import '../domain/payday.dart';
import '../domain/yen.dart';
import '../persistence/ledger_repository.dart';
import '../widget/home_widget_sync.dart';

/// 画面から使う家計の状態。変更のたびに端末へ保存する。
class LedgerController extends ChangeNotifier {
  LedgerController(this._repo, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final LedgerRepository _repo;
  final DateTime Function() _clock;
  Ledger? _ledger;
  bool _loaded = false;

  bool get loaded => _loaded;
  bool get needsSetup => _ledger == null || !_ledger!.setupDone;
  Ledger get ledger => _ledger!;
  DateTime get today => dateOnly(_clock());

  final _rand = Random();
  String _newId() =>
      '${_clock().microsecondsSinceEpoch.toRadixString(36)}${_rand.nextInt(1 << 20).toRadixString(36)}';

  Future<void> load() async {
    _ledger = await _repo.read();
    _loaded = true;
    notifyListeners();
    final l = _ledger;
    if (l != null && l.setupDone) {
      await HomeWidgetSync.publish(l);
    } else {
      await HomeWidgetSync.clear();
    }
  }

  Future<void> _commit() async {
    final l = _ledger;
    if (l != null) {
      l.reconcileAllocations();
      l.absorbUnallocatedIfSingleGoal();
    }
    notifyListeners();
    if (l != null) {
      await _repo.write(l);
      await HomeWidgetSync.publish(l);
    }
  }

  /// 貯金の袋の残高が増減したあと、振り分けを更新する。
  void _applySavingsChange({int? before, String? goalId}) {
    final l = _ledger;
    if (l == null) return;
    final prev = before ?? l.totalSaved;
    l.applySavingsDelta(l.totalSaved - prev, goalId: goalId);
  }

  /// はじめての設定。今日以前で最も近い給料日から期を始める。
  Future<void> finishSetup({
    required PaydayRule rule,
    required List<StarterEnvelope> picks,
  }) async {
    final envelopes = <Envelope>[];
    var i = 0;
    for (final p in picks) {
      envelopes.add(
        Envelope(
          id: p.savings ? 'savings' : 'e${i++}${_newId()}',
          name: p.name,
          budget: p.budget,
          tint: p.tint,
          isSavings: p.savings,
        ),
      );
    }
    final ledger = Ledger(
      envelopes: envelopes,
      spends: [],
      periodStart: rule.latestOnOrBefore(today),
      rule: rule,
      history: [],
    );
    ledger.ensureSavings();
    _ledger = ledger;
    await _commit();
  }

  // ---- 支出 ----

  Future<Spend> addSpend({
    required String envelopeId,
    required int amount,
    DateTime? on,
    String memo = '',
    String? goalId,
  }) async {
    final s = Spend(
      id: _newId(),
      envelopeId: envelopeId,
      amount: amount,
      on: dateOnly(on ?? today),
      memo: memo.trim(),
    );
    final before = ledger.totalSaved;
    ledger.spends.add(s);
    _applySavingsChange(before: before, goalId: goalId);
    await _commit();
    return s;
  }

  Future<void> updateSpend(
    Spend s, {
    String? envelopeId,
    int? amount,
    DateTime? on,
    String? memo,
    String? goalId,
  }) async {
    final before = ledger.totalSaved;
    if (envelopeId != null) s.envelopeId = envelopeId;
    if (amount != null) s.amount = amount;
    if (on != null) s.on = dateOnly(on);
    if (memo != null) s.memo = memo.trim();
    _applySavingsChange(before: before, goalId: goalId);
    await _commit();
  }

  Future<void> removeSpend(Spend s, {String? goalId}) async {
    final before = ledger.totalSaved;
    ledger.spends.removeWhere((x) => x.id == s.id);
    _applySavingsChange(before: before, goalId: goalId);
    await _commit();
  }

  Future<void> restoreSpend(Spend s, {String? goalId}) async {
    if (ledger.spends.any((x) => x.id == s.id)) return;
    final before = ledger.totalSaved;
    ledger.spends.add(s);
    _applySavingsChange(before: before, goalId: goalId);
    await _commit();
  }

  /// 新しい順
  List<Spend> spendsNewestFirst({String? envelopeId}) {
    final list = ledger.spends
        .where((s) => envelopeId == null || s.envelopeId == envelopeId)
        .toList();
    list.sort((a, b) {
      final c = b.on.compareTo(a.on);
      return c != 0 ? c : b.id.compareTo(a.id);
    });
    return list;
  }

  // ---- 臨時収入（今期の追加） ----

  Future<Addition> addAddition({
    required String envelopeId,
    required int amount,
    DateTime? on,
    String memo = '',
    String? goalId,
  }) async {
    final a = Addition(
      id: _newId(),
      envelopeId: envelopeId,
      amount: amount,
      on: dateOnly(on ?? today),
      memo: memo.trim(),
      goalId: goalId,
    );
    final before = ledger.totalSaved;
    ledger.additions.add(a);
    _applySavingsChange(before: before, goalId: goalId);
    await _commit();
    return a;
  }

  Future<void> updateAddition(
    Addition a, {
    String? envelopeId,
    int? amount,
    DateTime? on,
    String? memo,
    String? goalId,
    bool updateGoal = false,
  }) async {
    final before = ledger.totalSaved;
    if (envelopeId != null) a.envelopeId = envelopeId;
    if (amount != null) a.amount = amount;
    if (on != null) a.on = dateOnly(on);
    if (memo != null) a.memo = memo.trim();
    if (updateGoal) a.goalId = goalId;
    _applySavingsChange(before: before, goalId: a.goalId);
    await _commit();
  }

  Future<void> removeAddition(Addition a) async {
    final before = ledger.totalSaved;
    ledger.additions.removeWhere((x) => x.id == a.id);
    _applySavingsChange(before: before, goalId: a.goalId);
    await _commit();
  }

  Future<void> restoreAddition(Addition a) async {
    if (ledger.additions.any((x) => x.id == a.id)) return;
    final before = ledger.totalSaved;
    ledger.additions.add(a);
    _applySavingsChange(before: before, goalId: a.goalId);
    await _commit();
  }

  /// 新しい順
  List<Addition> additionsNewestFirst({String? envelopeId}) {
    final list = ledger.additions
        .where((a) => envelopeId == null || a.envelopeId == envelopeId)
        .toList();
    list.sort((a, b) {
      final c = b.on.compareTo(a.on);
      return c != 0 ? c : b.id.compareTo(a.id);
    });
    return list;
  }

  // ---- 袋 ----

  Future<Envelope> addEnvelope({
    required String name,
    required int budget,
    required EnvelopeTint tint,
    bool isSavings = false,
  }) async {
    final e = Envelope(
      id: _newId(),
      name: name.trim(),
      budget: budget,
      tint: tint,
      isSavings: isSavings,
    );
    // 貯金の袋は最後に足す（主な貯金の袋＝最初の貯金の袋を変えない）
    final savingsIndex = isSavings
        ? -1
        : ledger.envelopes.indexWhere((x) => x.isSavings);
    if (savingsIndex >= 0) {
      ledger.envelopes.insert(savingsIndex, e);
    } else {
      ledger.envelopes.add(e);
    }
    await _commit();
    return e;
  }

  Future<void> updateEnvelope(
    Envelope e, {
    String? name,
    int? budget,
    EnvelopeTint? tint,
  }) async {
    final before = ledger.totalSaved;
    if (name != null && name.trim().isNotEmpty) e.name = name.trim();
    if (budget != null) e.budget = budget;
    if (tint != null) e.tint = tint;
    _applySavingsChange(before: before);
    await _commit();
  }

  Future<void> removeEnvelope(Envelope e) async {
    // 貯金の袋は、最後の1つを残して消せる
    if (!ledger.canRemove(e)) return;
    final before = ledger.totalSaved;
    ledger.envelopes.removeWhere((x) => x.id == e.id);
    ledger.spends.removeWhere((s) => s.envelopeId == e.id);
    ledger.additions.removeWhere((a) => a.envelopeId == e.id);
    if (e.isSavings) _applySavingsChange(before: before);
    await _commit();
  }

  Future<void> reorderEnvelopes(int oldIndex, int newIndex) async {
    // newIndex は取り除いたあとの位置（onReorderItem）
    final list = ledger.envelopes;
    final e = list.removeAt(oldIndex);
    list.insert(newIndex, e);
    await _commit();
  }

  // ---- 給料日 ----

  Future<void> setRule(PaydayRule rule) async {
    ledger.rule = rule;
    // 期の初日を新しい決まりで今日以前の給料日に合わせ直す（記録は残す）
    final aligned = rule.latestOnOrBefore(today);
    if (!aligned.isBefore(ledger.periodStart) || ledger.spends.isEmpty) {
      ledger.periodStart = aligned;
    }
    await _commit();
  }

  bool get paydayDue => ledger.isPaydayDue(today);

  /// 締めたあとの新しい期の初日。何か月も開いていなくても今日以前の給料日。
  DateTime nextPeriodStart({bool early = false}) {
    if (early || !paydayDue) return today;
    return ledger.rule.latestOnOrBefore(today);
  }

  Future<ClosedPeriod> closePeriod(
    Map<String, Leftover> choices, {
    bool early = false,
    String? savingsGoalId,
    String? savingsEnvelopeId,
  }) async {
    final before = ledger.totalSaved;
    final closed = ledger.closePeriod(
      choices,
      nextPeriodStart(early: early),
      savedGoalId: savingsGoalId,
      savingsEnvelopeId: savingsEnvelopeId,
    );
    ledger.applySavingsDelta(ledger.totalSaved - before, goalId: savingsGoalId);
    await _commit();
    return closed;
  }

  // ---- 貯金の目標（プレミアム） ----

  List<GoalProgress> get goalProgress => ledger.goalProgress;

  /// 達成ずみの目標の id（締めの前後で比べて「いま達成した」を見つける）。
  Set<String> get reachedGoalIds => {
        for (final p in ledger.goalProgress)
          if (p.reached) p.goal.id,
      };

  Future<SavingsGoal> addGoal({
    required String name,
    required int target,
    String memo = '',
  }) async {
    final g = SavingsGoal(
      id: 'g${_newId()}',
      name: name.trim(),
      target: target,
      memo: memo.trim(),
    );
    ledger.goals.add(g);
    if (ledger.goals.length == 1) {
      ledger.absorbUnallocatedIfSingleGoal();
    }
    await _commit();
    return g;
  }

  Future<void> updateGoal(
    SavingsGoal g, {
    String? name,
    int? target,
    String? memo,
  }) async {
    if (name != null && name.trim().isNotEmpty) g.name = name.trim();
    if (target != null) g.target = target;
    if (memo != null) g.memo = memo.trim();
    await _commit();
  }

  Future<void> removeGoal(SavingsGoal g) async {
    ledger.goals.removeWhere((x) => x.id == g.id);
    ledger.absorbUnallocatedIfSingleGoal();
    await _commit();
  }

  Future<void> assignUnallocated(SavingsGoal g, {int? amount}) async {
    ledger.assignUnallocatedTo(g.id, amount);
    await _commit();
  }

  Future<void> moveGoal(int oldIndex, int newIndex) async {
    final list = ledger.goals;
    final g = list.removeAt(oldIndex);
    list.insert(newIndex.clamp(0, list.length), g);
    await _commit();
  }

  Future<void> wipeAll() async {
    await _repo.wipe();
    _ledger = null;
    notifyListeners();
    await HomeWidgetSync.clear();
  }
}
