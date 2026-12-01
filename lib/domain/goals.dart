/// 貯金の目標（プレミアム）。例: 「旅行」10万円。
///
/// 貯金を記録するとき、目標が複数あれば「どの目標に入れるか」を選べる。
/// 選んだ目標の [allocated] だけが増え、進捗（%）に反映される。
/// 目標が1つだけのときは、貯金の合計をその目標にあてる（従来どおり）。
class SavingsGoal {
  SavingsGoal({
    required this.id,
    required this.name,
    required this.target,
    this.memo = '',
    this.allocated = 0,
  });

  final String id;
  String name;

  /// 目標額（円）
  int target;
  String memo;

  /// この目標に振り分けた額（円）。目標額を超えてもそのまま持つ。
  int allocated;

  Map<String, Object> toJson() => {
        'id': id,
        'name': name,
        'target': target,
        'memo': memo,
        'allocated': allocated,
      };

  static SavingsGoal fromJson(Map<String, dynamic> j) => SavingsGoal(
        id: j['id'] as String,
        name: j['name'] as String,
        target: (j['target'] as num).toInt(),
        memo: j['memo'] as String? ?? '',
        allocated: (j['allocated'] as num?)?.toInt() ?? 0,
      );
}

/// 目標ひとつ分の進み具合。
class GoalProgress {
  const GoalProgress(this.goal, this.covered);
  final SavingsGoal goal;

  /// この目標にあてられた額（0以上。目標を超えることもある）
  final int covered;

  int get remaining {
    final left = goal.target - covered;
    return left < 0 ? 0 : left;
  }

  bool get reached => goal.target > 0 && covered >= goal.target;

  /// 0.0〜1.0
  double get ratio =>
      goal.target <= 0 ? 0 : (covered / goal.target).clamp(0.0, 1.0);
}

/// 旧データ移行用。貯金の合計 [saved] を、並び順に目標へあてる。
List<GoalProgress> fillGoals(List<SavingsGoal> goals, int saved) {
  var pool = saved < 0 ? 0 : saved;
  final out = <GoalProgress>[];
  for (final g in goals) {
    final need = g.target < 0 ? 0 : g.target;
    final take = pool >= need ? need : pool;
    pool -= take;
    out.add(GoalProgress(g, take));
  }
  return out;
}

/// 振り分け済みの額から、目標ごとの進み具合を出す。
List<GoalProgress> progressForAllocations(List<SavingsGoal> goals) {
  return [
    for (final g in goals) GoalProgress(g, g.allocated < 0 ? 0 : g.allocated),
  ];
}

/// 貯金するときの初期選択。未達成の目標があれば先頭の未達成、なければ先頭。
/// 目標が1つ、または空のときはその id / null。
String? defaultSaveGoalId(List<SavingsGoal> goals) {
  if (goals.isEmpty) return null;
  if (goals.length == 1) return goals.first.id;
  for (final g in goals) {
    if (g.allocated < g.target) return g.id;
  }
  return goals.first.id;
}
