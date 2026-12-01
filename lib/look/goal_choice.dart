import 'package:flutter/material.dart';

import '../domain/goals.dart';
import '../domain/yen.dart';
import 'kraft_theme.dart';

/// 貯金をどの目標に入れるか選ぶ（目標が2つ以上のときだけ使う）。
/// [selectedId] が null のときは、まだ振り分けない。
class GoalChoiceBar extends StatelessWidget {
  const GoalChoiceBar({
    super.key,
    required this.goals,
    required this.selectedId,
    required this.onChanged,
    this.adding = true,
    this.allowUnallocated = true,
  });

  final List<SavingsGoal> goals;
  final String? selectedId;
  final ValueChanged<String?> onChanged;
  final bool adding;
  final bool allowUnallocated;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          adding ? 'どの目標に入れる？' : 'どの目標から減らす？',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: Kraft.inkSoft,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final g in goals)
              _GoalChip(
                label: g.name,
                selected: selectedId == g.id,
                onTap: () => onChanged(g.id),
              ),
            if (allowUnallocated)
              _GoalChip(
                label: adding ? 'まだ振り分けない' : '振り分けていない分から',
                selected: selectedId == null,
                onTap: () => onChanged(null),
                muted: true,
              ),
          ],
        ),
      ],
    );
  }
}

class _GoalChip extends StatelessWidget {
  const _GoalChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.muted = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final fill = !selected
        ? const Color(0xFFFBF6EC)
        : const Color(0xFFE4EBD8);
    final border = !selected ? Kraft.line : Kraft.leaf;
    return Material(
      color: fill,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border, width: selected ? 2 : 1),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
              color: selected
                  ? Kraft.leaf
                  : (muted ? Kraft.inkSoft : Kraft.ink),
            ),
          ),
        ),
      ),
    );
  }
}

/// 振り分けていない貯金を、目標へ移すときの短い案内。
class UnallocatedCard extends StatelessWidget {
  const UnallocatedCard({
    super.key,
    required this.amount,
    required this.goals,
    required this.onAssign,
  });

  final int amount;
  final List<SavingsGoal> goals;
  final ValueChanged<SavingsGoal> onAssign;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '振り分けていない貯金 ${yen(amount)}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
            ),
            const SizedBox(height: 4),
            const Text(
              'どの目標に入れますか？',
              style: TextStyle(fontSize: 12.5, color: Kraft.inkSoft),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in goals)
                  _GoalChip(
                    label: g.name,
                    selected: false,
                    onTap: () => onAssign(g),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
