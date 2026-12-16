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
    final progress = (consumedKcal / targetKcal.clamp(1, 99999)).clamp(
      0.0,
      1.0,
    );
    final color = remaining < 0 ? NutriColors.accent : NutriColors.primary;
    return Semantics(
      label: '$consumedKcal / $targetKcal kcal',
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF302A25), Color(0xFF252629)],
          ),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: NutriColors.primary.withValues(alpha: .13)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title ?? FoodStrings.t(lang, 'day_balance'),
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: NutriColors.foreground,
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        FoodStrings.t(
                          lang,
                          remaining < 0 ? 'over' : 'remaining',
                        ),
                        style: const TextStyle(
                          color: NutriColors.muted,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 2),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: remaining.abs().toDouble()),
                        duration: motionDuration(context, 550),
                        curve: Curves.easeOutCubic,
                        builder: (_, number, __) => FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '${number.round()}',
                            style: TextStyle(
                              fontSize: 44,
                              height: 1.2,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1.5,
                              color: color,
                            ),
                          ),
                        ),
                      ),
                      const Text(
                        'kcal',
                        style: TextStyle(color: NutriColors.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                SizedBox(
                  width: 86,
                  height: 86,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: progress),
                    duration: motionDuration(context, 650),
                    curve: Curves.easeOutCubic,
                    builder: (_, value, __) => Stack(
                      fit: StackFit.expand,
                      children: [
                        CircularProgressIndicator(
                          value: value,
                          strokeWidth: 7,
                          strokeCap: StrokeCap.round,
                          color: color,
                          backgroundColor: Colors.white.withValues(alpha: .08),
                        ),
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.local_fire_department_rounded,
                                color: color,
                                size: 23,
                              ),
                              Text(
                                '${(progress * 100).round()}%',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Text(
              '$consumedKcal / $targetKcal kcal',
              style: const TextStyle(fontSize: 13, color: NutriColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}
