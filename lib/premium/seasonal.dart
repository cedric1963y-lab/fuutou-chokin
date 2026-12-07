/// 季節に合わせたプレミアムの見せ方（文言だけ。機能の出し分けや値段は変えない）。
enum PremiumSeason { yearEnd, newYear, normal }

/// 今の日時（テストで差し替えられる）。
DateTime Function() seasonClock = DateTime.now;

/// 12/1〜12/25 は年末（ボーナス・クリスマス・帰省）、12/26〜1/15 は新年（お年玉・新しい目標）。
PremiumSeason seasonFor(DateTime now) {
  final m = now.month;
  final d = now.day;
  if (m == 12) return d <= 25 ? PremiumSeason.yearEnd : PremiumSeason.newYear;
  if (m == 1 && d <= 15) return PremiumSeason.newYear;
  return PremiumSeason.normal;
}

/// 案内カード（封筒の一覧の上）の文言。
({String title, String body}) nudgeCopy(PremiumSeason s) => switch (s) {
  PremiumSeason.yearEnd => (
    title: 'ボーナス・年末の出費に、貯金の目標を',
    body: '「来年の旅行 10万円」あと◯円が見えます（買い切り）',
  ),
  PremiumSeason.newYear => (
    title: 'お年玉・新年の貯金目標に',
    body: '「夏の旅行 10万円」あと◯円と進み具合が見えます（買い切り）',
  ),
  PremiumSeason.normal => (
    title: '広告なしで、もっと便利に',
    body: '貯金の目標・月ごとのグラフ・CSV書き出し（買い切り）',
  ),
};

/// 「貯金と履歴」タブの、目標のお知らせ文。
String goalTeaserBody(PremiumSeason s) => switch (s) {
  PremiumSeason.yearEnd => 'ボーナスや帰省の分を、目標ごとに「あと◯円」で見られます',
  PremiumSeason.newYear => 'お年玉や新年の目標を、「あと◯円」で見られます',
  PremiumSeason.normal => '「旅行 10万円まで あと◯円」を表示できます',
};

/// プレミアム案内画面の見出しの一文。
String heroLine(PremiumSeason s) => switch (s) {
  PremiumSeason.yearEnd => 'ボーナスと年末の出費を、目標つきで見える形に',
  PremiumSeason.newYear => '新しい年の貯金を、目標つきではじめよう',
  PremiumSeason.normal => '貯めるのが、もっと楽しくなる4つの道具',
};

/// 目標の例（案内画面の説明）。
String goalFeatureBody(PremiumSeason s) => switch (s) {
  PremiumSeason.yearEnd =>
    '「来年の旅行 10万円」「帰省 5万円」のように目標を決めると、貯金するとき入れる先を選べて、「あと◯円」と進み具合が見えます。',
  PremiumSeason.newYear =>
    '「お年玉 3万円」「春の旅行 10万円」のように目標を決めると、貯金するとき入れる先を選べて、「あと◯円」と進み具合が見えます。',
  PremiumSeason.normal =>
    '「旅行 10万円」のように目標を決めると、貯金するとき入れる先を選べて、「あと◯円」と進み具合が見えます。',
};

/// 目標名の候補（シーズンのものを先頭に）。
List<String> goalIdeasFor(PremiumSeason s) {
  const base = ['旅行', '車検', '引っ越し', '家電', '帰省', '誕生日', '入学準備', '推し活'];
  final first = switch (s) {
    PremiumSeason.yearEnd => ['ボーナス貯金', '帰省', '来年の旅行'],
    PremiumSeason.newYear => ['お年玉', '春の旅行', '新生活'],
    PremiumSeason.normal => <String>[],
  };
  return [...first, ...base.where((e) => !first.contains(e))].take(10).toList();
}
