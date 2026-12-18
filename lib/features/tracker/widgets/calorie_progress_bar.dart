import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/food_strings.dart';
import '../../../core/ui/app_theme.dart';
import '../../../core/ui/motion.dart';

class CalorieProgressBar extends StatelessWidget {
  final int consumedKcal, targetKcal;
  final String? title;
  final String lang;
  const CalorieProgressBar({
    super.key,
    required this.consumedKcal,
    required this.targetKcal,
    this.title,
    this.lang = 'hu',
  });
  @override
  Widget build(BuildContext context) {
    final remaining = targetKcal - consumedKcal;
    final progress = targetKcal > 0
        ? (consumedKcal / targetKcal).clamp(0.0, 1.0)
        : 0.0;
    final color = remaining < 0 ? NutriColors.accent : NutriColors.primary;
    return Semantics(
      label: '$consumedKcal / $targetKcal kcal',
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: NutriColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: NutriColors.primary.withValues(alpha: .16)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title ?? FoodStrings.t(lang, 'day_balance'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 20),
            Center(
              child: SizedBox(
                key: const Key('calorie-ring'),
                width: 132,
                height: 132,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: progress),
                  duration: motionDuration(context, 500),
                  curve: Curves.easeOutCubic,
                  builder: (_, amount, __) => Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: amount,
                        strokeWidth: 8,
                        strokeCap: StrokeCap.round,
                        color: color,
                        backgroundColor: NutriColors.raised,
                      ),
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '$consumedKcal',
                                    style: TextStyle(
                                      fontSize: 32,
                                      fontWeight: FontWeight.w800,
                                      color: color,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  'kcal',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: NutriColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              '$consumedKcal / $targetKcal kcal',
              key: const Key('calorie-total'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              '${remaining.abs()} kcal · ${FoodStrings.t(lang, remaining < 0 ? 'over' : 'remaining')}',
              key: const Key('calorie-remaining'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: remaining < 0 ? NutriColors.accent : NutriColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
