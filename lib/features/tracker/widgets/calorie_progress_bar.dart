import 'package:flutter/material.dart';

class CalorieProgressBar extends StatelessWidget {
  final int consumedKcal;
  final int targetKcal;

  const CalorieProgressBar({
    super.key,
    required this.consumedKcal,
    required this.targetKcal,
  });

  Color get _statusColor {
    final remaining = targetKcal - consumedKcal;
    if (remaining < 0) return const Color(0xFFEF4444);      // Piros: túllépve
    if (remaining <= 200) return const Color(0xFF22C55E);   // Zöld: célzónában (0..-200)
    return const Color(0xFFF59E0B);                         // Narancssárga: >200 kcal hátra
  }

  @override
  Widget build(BuildContext context) {
    final remaining = targetKcal - consumedKcal;
    final progress = (consumedKcal / targetKcal.clamp(1, 99999)).clamp(0.0, 1.0);
    final color = _statusColor;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.4),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$consumedKcal / $targetKcal kcal',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  remaining < 0 ? '+${remaining.abs()} kcal' : '-$remaining kcal',
                  style: TextStyle(color: color, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress),
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              builder: (_, value, __) => LinearProgressIndicator(
                value: value,
                minHeight: 12,
                backgroundColor: Colors.grey.withOpacity(0.2),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}