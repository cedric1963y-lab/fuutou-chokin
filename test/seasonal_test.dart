import 'package:flutter_test/flutter_test.dart';
import 'package:fuutou_chokin/premium/seasonal.dart';

void main() {
  test('季節の切り替わり', () {
    expect(seasonFor(DateTime(2026, 11, 30)), PremiumSeason.normal);
    expect(seasonFor(DateTime(2026, 12, 1)), PremiumSeason.yearEnd);
    expect(seasonFor(DateTime(2026, 12, 25)), PremiumSeason.yearEnd);
    expect(seasonFor(DateTime(2026, 12, 26)), PremiumSeason.newYear);
    expect(seasonFor(DateTime(2027, 1, 15)), PremiumSeason.newYear);
    expect(seasonFor(DateTime(2027, 1, 16)), PremiumSeason.normal);
  });

  test('文言は季節ごとにあり、値段は書かない', () {
    for (final s in PremiumSeason.values) {
      final n = nudgeCopy(s);
      for (final text in [
        n.title,
        n.body,
        goalTeaserBody(s),
        heroLine(s),
        goalFeatureBody(s),
      ]) {
        expect(text.isNotEmpty, isTrue);
        expect(text.contains('円') && text.contains('300'), isFalse);
      }
    }
  });

  test('目標の候補は10個までで重複なし、季節のものが先頭', () {
    final y = goalIdeasFor(PremiumSeason.yearEnd);
    expect(y.first, 'ボーナス貯金');
    expect(y.length <= 10, isTrue);
    expect(y.toSet().length, y.length);
    expect(goalIdeasFor(PremiumSeason.newYear).first, 'お年玉');
    expect(goalIdeasFor(PremiumSeason.normal).first, '旅行');
  });
}
