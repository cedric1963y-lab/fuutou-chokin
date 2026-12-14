import 'package:flutter/material.dart';

import '../app.dart';
import '../domain/ledger.dart';
import '../domain/yen.dart';
import '../look/envelope_card.dart';
import '../look/kraft_paper.dart';
import '../look/kraft_theme.dart';
import 'spend_sheet.dart';

/// 袋ひとつ分の、使ったものの一覧。期間（給料日〜次の給料日の前日）を前後に切り替えて見られる。
/// 今の期間は、タップして直したり消したりもできる。締めた期間は見るだけ。
class EnvelopeHistoryScreen extends StatefulWidget {
  const EnvelopeHistoryScreen({
    super.key,
    required this.envelopeId,
    this.periodIndex = 0,
  });

  final String envelopeId;

  /// 0 = 今の期間、1 = ひとつ前に締めた期間、…
  final int periodIndex;

  @override
  State<EnvelopeHistoryScreen> createState() => _EnvelopeHistoryScreenState();
}

class _EnvelopeHistoryScreenState extends State<EnvelopeHistoryScreen> {
  late int _index = widget.periodIndex;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context).controller;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final l = c.ledger;
        final env = l.byId(widget.envelopeId);
        if (env == null) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('袋の履歴'),
              backgroundColor: Kraft.paper,
            ),
            body: const KraftPaper(child: SizedBox.expand()),
          );
        }
        final maxIndex = l.history.length;
        final index = _index.clamp(0, maxIndex);
        final current = index == 0;
        final closed = current ? null : l.history[index - 1];
        final start = current ? l.periodStart : closed!.start;
        final end = current ? l.periodEnd : closed!.end;

        final spends = (current ? l.spends : closed!.spends)
            .where((s) => s.envelopeId == env.id)
            .toList();
        final additions = (current ? l.additions : closed!.additions)
            .where((a) => a.envelopeId == env.id)
            .toList();
        final lines =
            <_Line>[
              for (final s in spends) _Line.spend(s),
              for (final a in additions) _Line.addition(a),
            ]..sort((a, b) {
              final d = b.on.compareTo(a.on);
              return d != 0 ? d : b.id.compareTo(a.id);
            });

        var spent = spends.fold<int>(0, (s, x) => s + x.amount);
        final added = additions.fold<int>(0, (s, x) => s + x.amount);
        // 入っていた額（持ち越し＋予算＋追加）。締めた期は当時の記録から。
        int? funded;
        var noDetail = false;
        if (current) {
          funded = l.fundedIn(env);
        } else {
          for (final r in closed!.results) {
            if (r.name == env.name) {
              funded = r.carriedIn + r.budget + r.added;
              // 古い記録で、一覧が残っていない期は、締めたときの合計を出す
              if (spends.isEmpty && r.spent > 0) {
                spent = r.spent;
                noDetail = true;
              }
              break;
            }
          }
        }

        return Scaffold(
          appBar: AppBar(
            title: Text('${env.name}の履歴'),
            backgroundColor: Kraft.paper,
          ),
          body: KraftPaper(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
              children: [
                _PeriodBar(
                  label: current
                      ? '今の期間 ${md(start)}〜${md(end)}'
                      : '${md(start)}〜${md(end)}',
                  canOlder: index < maxIndex,
                  canNewer: index > 0,
                  onOlder: () => setState(() => _index = index + 1),
                  onNewer: () => setState(() => _index = index - 1),
                ),
                const SizedBox(height: 10),
                _Summary(env: env, spent: spent, added: added, funded: funded),
                const SizedBox(height: 14),
                if (lines.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        noDetail ? 'この期間は、ひとつずつの記録が残っていません' : 'この期間の記録はありません',
                        style: const TextStyle(color: Kraft.inkSoft),
                      ),
                    ),
                  )
                else
                  Card(
                    margin: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (var i = 0; i < lines.length; i++) ...[
                          if (i > 0) const Divider(height: 1, indent: 16),
                          _LineTile(
                            line: lines[i],
                            envName: env.name,
                            editable: current,
                          ),
                        ],
                      ],
                    ),
                  ),
                if (current && lines.isNotEmpty)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(4, 10, 4, 0),
                    child: Text(
                      '行をタップすると、直したり消したりできます。',
                      style: TextStyle(fontSize: 12, color: Kraft.inkSoft),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Line {
  _Line.spend(Spend s) : spend = s, addition = null;
  _Line.addition(Addition a) : addition = a, spend = null;
  final Spend? spend;
  final Addition? addition;
  DateTime get on => spend?.on ?? addition!.on;
  String get id => spend?.id ?? addition!.id;
}

class _PeriodBar extends StatelessWidget {
  const _PeriodBar({
    required this.label,
    required this.canOlder,
    required this.canNewer,
    required this.onOlder,
    required this.onNewer,
  });
  final String label;
  final bool canOlder;
  final bool canNewer;
  final VoidCallback onOlder;
  final VoidCallback onNewer;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Row(
        children: [
          IconButton(
            tooltip: '前の期間',
            icon: const Icon(Icons.chevron_left),
            onPressed: canOlder ? onOlder : null,
          ),
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
          ),
          IconButton(
            tooltip: '次の期間',
            icon: const Icon(Icons.chevron_right),
            onPressed: canNewer ? onNewer : null,
          ),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.env,
    required this.spent,
    required this.added,
    required this.funded,
  });
  final Envelope env;
  final int spent;
  final int added;
  final int? funded;

  @override
  Widget build(BuildContext context) {
    final f = funded;
    final showBudget = f != null && !env.isSavings;
    final over = showBudget && spent > f;
    final left = showBudget ? f - spent : null;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Kraft.tint(env.tint),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFC9B08A), width: 1.2),
      ),
      child: Row(
        children: [
          MiniEnvelope(tint: env.tint, size: 40, savings: env.isSavings),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '使った金額',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Kraft.inkSoft,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    yen(spent),
                    style: const TextStyle(
                      fontFamily: Kraft.display,
                      fontSize: 32,
                      height: 1.15,
                    ),
                  ),
                ),
                if (showBudget)
                  Text(
                    over
                        ? '入っていた ${yen(f)} より ${yen(spent - f)} 多い'
                        : '入っていた ${yen(f)}・のこり ${yen(left!)}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: over ? Kraft.stamp : Kraft.ink,
                    ),
                  ),
                if (added != 0)
                  Text(
                    '臨時収入 ${yen(added, sign: true)}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Kraft.leaf,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LineTile extends StatelessWidget {
  const _LineTile({
    required this.line,
    required this.envName,
    required this.editable,
  });
  final _Line line;
  final String envName;
  final bool editable;

  @override
  Widget build(BuildContext context) {
    final s = line.spend;
    final a = line.addition;
    final isSpend = s != null;
    final memo = isSpend ? s.memo : a!.memo;
    return ListTile(
      dense: true,
      title: Text(
        memo.isEmpty ? (isSpend ? envName : '臨時収入') : memo,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
      ),
      subtitle: Text(
        isSpend ? mdW(line.on) : '${mdW(line.on)}・追加',
        style: const TextStyle(fontSize: 12, color: Kraft.inkSoft),
      ),
      trailing: Text(
        isSpend ? yen(s.amount) : yen(a!.amount, sign: true),
        style: TextStyle(
          fontFamily: Kraft.display,
          fontSize: 17,
          color: isSpend ? Kraft.ink : Kraft.leaf,
        ),
      ),
      onTap: !editable
          ? null
          : () => isSpend
                ? openSpendSheet(context, editing: s)
                : openSpendSheet(context, editingAddition: a),
    );
  }
}
