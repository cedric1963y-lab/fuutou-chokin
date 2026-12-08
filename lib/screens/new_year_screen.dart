import 'package:flutter/material.dart';

import '../app.dart';
import '../domain/new_year_event.dart';
import '../look/kraft_paper.dart';
import '../look/kraft_theme.dart';
import 'envelope_editor_screen.dart';

/// ホームに出す、期間中だけの案内カード。
class NewYearBanner extends StatelessWidget {
  const NewYearBanner({super.key, required this.progress, required this.onTap});
  final NewYearProgress progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final done = (progress.hasEnvelope ? 1 : 0) + (progress.spendDone ? 1 : 0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
      child: Material(
        color: Kraft.stamp,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              children: [
                const Text('🎍', style: TextStyle(fontSize: 26)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '新年の袋分け',
                        style: TextStyle(fontFamily: Kraft.display, fontSize: 20, color: Colors.white),
                      ),
                      Text(
                        '1月31日まで ・ チャレンジ $done/2',
                        style: const TextStyle(fontSize: 12.5, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 「新年の袋分け」イベント画面。無料の袋・支出記録の機能だけで進められる（課金不要）。
class NewYearScreen extends StatelessWidget {
  const NewYearScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context).controller;
    return Scaffold(
      appBar: AppBar(title: const Text('新年の袋分け')),
      body: KraftPaper(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: c,
            builder: (context, _) {
              final phase = NewYearEvent.phaseAt(c.today);
              final p = NewYearEvent.progress(c.ledger);
              return ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                children: [
                  const Text('1月1日 〜 1月31日',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w800, color: Kraft.stamp, fontSize: 15)),
                  const SizedBox(height: 4),
                  const Text('新しい年の予算を、封筒に分けてはじめよう',
                      textAlign: TextAlign.center, style: TextStyle(fontFamily: Kraft.display, fontSize: 20)),
                  const SizedBox(height: 16),
                  if (phase == NewYearPhase.upcoming)
                    const _Note('1月1日からはじまります',
                        'お年玉やお正月の出費用の袋をつくって、新年の袋分けに備えましょう。袋は今からでもつくれます。')
                  else if (phase == NewYearPhase.ended)
                    const _Note('新年の袋分けは終了しました', 'ご参加ありがとうございました。袋分けはこれからもいつでも続けられます。')
                  else if (p.complete)
                    const _Note('チャレンジ達成です 🎉', '新年のスタートに、袋分けがしっかり習慣になっています。この調子で続けましょう。'),
                  if (phase != NewYearPhase.ended) ...[
                    const SizedBox(height: 12),
                    _Step(
                      done: p.hasEnvelope,
                      title: 'お年玉・お正月用の袋をつくる',
                      detail: '袋の名前に「お年玉」「お正月」「新年」のどれかを入れます。',
                      action: '袋を編集する',
                      onAction: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const EnvelopeEditorScreen()),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _Step(
                      done: p.spendDone,
                      title: '1月のうちに支出を${NewYearEvent.spendGoal}回記録する',
                      detail: phase == NewYearPhase.live
                          ? '記録した回数: ${p.spendsShown}/${NewYearEvent.spendGoal}'
                          : '1月1日から数えます。',
                      action: '封筒にもどる',
                      onAction: () => Navigator.of(context).popUntil((r) => r.isFirst),
                    ),
                  ],
                  const SizedBox(height: 20),
                  const Text(
                    'どちらも無料の機能でできます。進み具合は、この端末に記録された内容から数えます。',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: Kraft.inkSoft),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                    child: const Text('ホームにもどる'),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.title, this.body);
  final String title;
  final String body;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Kraft.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Kraft.line),
        ),
        child: Column(children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 6),
          Text(body, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.5, color: Kraft.inkSoft)),
        ]),
      );
}

class _Step extends StatelessWidget {
  const _Step({
    required this.done,
    required this.title,
    required this.detail,
    required this.action,
    required this.onAction,
  });
  final bool done;
  final String title;
  final String detail;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        decoration: BoxDecoration(
          color: Kraft.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: done ? Kraft.leaf : Kraft.line, width: done ? 2 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(done ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: done ? Kraft.leaf : Kraft.inkSoft),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
            ]),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 32),
              child: Text(detail, style: const TextStyle(fontSize: 13, color: Kraft.inkSoft)),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: onAction, child: Text(action)),
            ),
          ],
        ),
      );
}
