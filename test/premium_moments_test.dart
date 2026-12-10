import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuutou_chokin/app.dart';
import 'package:fuutou_chokin/domain/ledger.dart';
import 'package:fuutou_chokin/domain/payday.dart';
import 'package:fuutou_chokin/feedback/moment_gate.dart';
import 'package:fuutou_chokin/feedback/rating_ask.dart';
import 'package:fuutou_chokin/monetization/ad_service.dart';
import 'package:fuutou_chokin/persistence/ledger_repository.dart';
import 'package:fuutou_chokin/premium/premium_moments.dart';
import 'package:fuutou_chokin/premium/premium_store.dart';
import 'package:fuutou_chokin/premium/seasonal.dart';
import 'package:fuutou_chokin/state/ledger_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 12, 20, 20, 0);

  bool ok({
    MomentKind kind = MomentKind.payday,
    bool optedOut = false,
    DateTime? lastAt,
    List<String> shown = const [],
    int launches = 5,
    String? firstDay = '2026-12-10',
    int spends = 12,
    int spendDays = 3,
    DateTime? lastAd,
    bool review = false,
    bool invite = false,
  }) => PremiumMoments.shouldShow(
    now: now,
    kind: kind,
    optedOut: optedOut,
    lastAtMs: lastAt?.millisecondsSinceEpoch,
    shown: shown,
    launches: launches,
    firstDay: firstDay,
    spends: spends,
    spendDays: spendDays,
    lastInterstitialMs: lastAd?.millisecondsSinceEpoch,
    reviewAskedThisSession: review,
    inviteShownThisSession: invite,
  );

  group('出してよいかの判定', () {
    test('条件がそろえば出る', () {
      for (final k in MomentKind.values) {
        expect(ok(kind: k), isTrue, reason: k.name);
      }
    });
    test('「今後は表示しない」を選んだ人には出さない', () => expect(ok(optedOut: true), isFalse));
    test('前の案内から3日あけないと出さない', () {
      expect(
        ok(lastAt: now.subtract(const Duration(days: 2, hours: 23))),
        isFalse,
      );
      expect(ok(lastAt: now.subtract(const Duration(days: 3))), isTrue);
    });
    test('ぜんぶで4回まで', () {
      expect(
        ok(shown: ['payday', 'envelopeAdded', 'spendMilestone', 'payday']),
        isFalse,
      );
      expect(ok(shown: ['payday', 'envelopeAdded', 'spendMilestone']), isTrue);
    });
    test('給料日の締めは2回まで、ほかは種類ごとに1回まで', () {
      expect(ok(kind: MomentKind.payday, shown: ['payday']), isTrue);
      expect(ok(kind: MomentKind.payday, shown: ['payday', 'payday']), isFalse);
      expect(
        ok(kind: MomentKind.envelopeAdded, shown: ['envelopeAdded']),
        isFalse,
      );
      expect(
        ok(kind: MomentKind.spendMilestone, shown: ['spendMilestone']),
        isFalse,
      );
    });
    test('評価のお願いが出た起動・案内が出た起動では出さない', () {
      expect(ok(review: true), isFalse);
      expect(ok(invite: true), isFalse);
    });
    test('全画面広告から2分以内は出さない', () {
      expect(ok(lastAd: now.subtract(const Duration(seconds: 50))), isFalse);
      expect(ok(lastAd: now.subtract(const Duration(minutes: 5))), isTrue);
    });
    test('給料日の締め以外は、起動1回目・初日・初日不明では出さない', () {
      for (final k in [MomentKind.envelopeAdded, MomentKind.spendMilestone]) {
        expect(ok(kind: k, launches: 1), isFalse, reason: k.name);
        expect(
          ok(kind: k, firstDay: '2026-12-20'),
          isFalse,
          reason: k.name,
        );
        expect(ok(kind: k, firstDay: null), isFalse, reason: k.name);
      }
      // 給料日の締めは、初日でも節目なので出せる
      expect(
        ok(kind: MomentKind.payday, launches: 1, firstDay: '2026-12-20'),
        isTrue,
      );
    });
    test('記録の案内は、7件以上・2日以上に分けて記録した人だけ', () {
      expect(ok(kind: MomentKind.spendMilestone, spends: 6), isFalse);
      expect(ok(kind: MomentKind.spendMilestone, spendDays: 1), isFalse);
      expect(
        ok(kind: MomentKind.spendMilestone, spends: 7, spendDays: 2),
        isTrue,
      );
    });
  });

  group('文言', () {
    test('値段・無料・割引の言葉を使わない', () {
      for (final k in MomentKind.values) {
        for (final s in PremiumSeason.values) {
          for (final first in [true, false]) {
            for (final moved in [0, 12000]) {
              final c = PremiumMoments.copyFor(
                k,
                season: s,
                moved: moved,
                first: first,
              );
              final text = '${c.title}${c.body}';
              for (final bad in [
                '無料',
                'フリー',
                '割引',
                'セール',
                '円で',
                '¥300',
                '300円',
                '500円',
              ]) {
                expect(text.contains(bad), isFalse, reason: '$k $s $bad');
              }
            }
          }
        }
      }
    });
    test('貯金できた締めは金額を出す', () {
      final c = PremiumMoments.copyFor(
        MomentKind.payday,
        season: PremiumSeason.normal,
        moved: 12000,
      );
      expect(c.title, contains('¥12,000'));
    });
    test('はじめての締めは専用の見出し', () {
      final c = PremiumMoments.copyFor(
        MomentKind.payday,
        season: PremiumSeason.normal,
        first: true,
      );
      expect(c.title, contains('はじめて'));
    });
  });

  group('評価のお願いとの重なり', () {
    final base = DateTime(2026, 11, 2, 20, 0);
    bool ask({bool invite = false, bool strong = false}) => RatingAsk.shouldAsk(
      now: base,
      openedAt: base.subtract(const Duration(minutes: 3)),
      launches: 5,
      firstDay: '2026-10-30',
      askedFor: null,
      lastInterstitialMs: null,
      strongMoment: strong,
      inviteShownThisSession: invite,
    );
    test('案内が出た起動では、評価のお願いは出さない（次の機会に回る）', () {
      expect(ask(), isTrue);
      expect(ask(invite: true), isFalse);
    });
    testWidgets('テスト・撮影モードでは案内を出さない', (tester) async {
      late BuildContext ctx;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(
        await const PremiumMoments().invite(
          ctx,
          MomentKind.payday,
          unlocked: false,
        ),
        isFalse,
      );
      expect(
        await const PremiumMoments(enabled: false)
            .invite(ctx, MomentKind.payday, unlocked: false),
        isFalse,
      );
    });
  });

  group('画面', () {
    setUp(() {
      MomentGate.reset();
      SharedPreferences.setMockInitialValues({
        'fuutou.rating.launches': 5,
        'fuutou.rating.firstDay': '2026-12-01',
      });
    });

    Future<BuildContext> pump(
      WidgetTester tester, {
      bool premium = false,
    }) async {
      final c = LedgerController(
        MemoryLedgerRepository(),
        clock: () => DateTime(2026, 12, 20),
      );
      await c.load();
      await c.finishSetup(
        rule: const PaydayRule(day: 25),
        picks: starterEnvelopes.where((e) => e.onByDefault).toList(),
      );
      late BuildContext ctx;
      await tester.pumpWidget(
        FuutouApp(
          controller: c,
          ads: AdService(enabled: false),
          premium: PremiumStore(enabled: false, unlocked: premium),
          moments: const PremiumMoments(testMode: true),
        ),
      );
      await tester.pumpAndSettle();
      ctx = tester.element(find.byType(Scaffold).first);
      return ctx;
    }

    testWidgets('「あとで」で閉じられ、3日あくまで次は出ない', (tester) async {
      final ctx = await pump(tester);
      final f = const PremiumMoments(testMode: true).invite(
        ctx,
        MomentKind.payday,
        unlocked: false,
        first: true,
        delay: Duration.zero,
      );
      await tester.pumpAndSettle();
      expect(find.text('はじめての袋分け、おつかれさまでした'), findsOneWidget);
      expect(find.text('くわしく見る'), findsOneWidget);
      expect(find.text('あとで'), findsOneWidget);
      await tester.ensureVisible(find.text('あとで'));
      await tester.tap(find.text('あとで'));
      await tester.pumpAndSettle();
      expect(await f, isTrue);
      expect(find.text('はじめての袋分け、おつかれさまでした'), findsNothing);
      // 同じ起動では、もう出ない
      expect(
        await const PremiumMoments(
          testMode: true,
        ).invite(ctx, MomentKind.payday, unlocked: false, delay: Duration.zero),
        isFalse,
      );
      // 次の起動になっても3日以内は出ない
      MomentGate.reset();
      expect(
        await const PremiumMoments(
          testMode: true,
        ).invite(ctx, MomentKind.payday, unlocked: false, delay: Duration.zero),
        isFalse,
      );
    });

    testWidgets('外をタップして閉じてもよい', (tester) async {
      final ctx = await pump(tester);
      final f = const PremiumMoments(
        testMode: true,
      ).invite(ctx, MomentKind.payday, unlocked: false, delay: Duration.zero);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(await f, isTrue);
      expect(find.text('くわしく見る'), findsNothing);
    });

    testWidgets('「くわしく見る」でプレミアムの案内画面が開く', (tester) async {
      final ctx = await pump(tester);
      // ignore: unused_local_variable
      final f = const PremiumMoments(testMode: true).invite(
        ctx,
        MomentKind.payday,
        unlocked: false,
        moved: 12000,
        delay: Duration.zero,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('くわしく見る'));
      await tester.tap(find.text('くわしく見る'));
      await tester.pumpAndSettle();
      expect(find.text('貯金の目標'), findsWidgets);
      expect(find.text('広告なし'), findsWidgets);
    });

    testWidgets('「今後は表示しない」を選ぶと、3日たっても出ない', (tester) async {
      final ctx = await pump(tester);
      final f = const PremiumMoments(
        testMode: true,
      ).invite(ctx, MomentKind.payday, unlocked: false, delay: Duration.zero);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('今後は表示しない'));
      await tester.tap(find.text('今後は表示しない'));
      await tester.pumpAndSettle();
      expect(await f, isTrue);
      final p = await SharedPreferences.getInstance();
      await p.setInt(PremiumMoments.kLastAt, 0);
      MomentGate.reset();
      expect(
        await const PremiumMoments(
          testMode: true,
        ).invite(ctx, MomentKind.payday, unlocked: false, delay: Duration.zero),
        isFalse,
      );
    });

    testWidgets('購入済みの人には出ない', (tester) async {
      final ctx = await pump(tester, premium: true);
      expect(
        await const PremiumMoments(
          testMode: true,
        ).invite(ctx, MomentKind.payday, unlocked: true, delay: Duration.zero),
        isFalse,
      );
      expect(find.text('くわしく見る'), findsNothing);
    });
  });
}
