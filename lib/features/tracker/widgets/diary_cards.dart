import '../../../core/l10n/account_strings.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/food_strings.dart';
import '../../../core/ui/app_theme.dart';
import '../../../core/ui/motion.dart';
import '../../../data/models/models.dart';

class MacroMiniCard extends StatelessWidget {
  final String label;
  final double current;
  final int target;
  final Color color;
  const MacroMiniCard({
    super.key,
    required this.label,
    required this.current,
    required this.target,
    required this.color,
  });
  @override
  Widget build(BuildContext context) => Semantics(
    label: '$label: ${FoodStrings.number(current)} / $target g',
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: NutriColors.muted),
            ),
            const SizedBox(height: 8),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: current),
              duration: motionDuration(context, 480),
              curve: Curves.easeOutCubic,
              builder: (_, value, __) => FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${value.round()} g',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '/ $target g',
              style: const TextStyle(fontSize: 11, color: NutriColors.muted),
            ),
            const SizedBox(height: 10),
            SmoothProgress(
              value: current / target.clamp(1, 99999),
              color: color,
              height: 4,
            ),
          ],
        ),
      ),
    ),
  );
}

class WaterDiaryCard extends StatelessWidget {
  final String lang;
  final int currentMl, targetMl;
  final ValueChanged<int> onAdd;
  const WaterDiaryCard({
    super.key,
    required this.lang,
    required this.currentMl,
    required this.targetMl,
    required this.onAdd,
  });
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.water_drop_outlined,
                    color: NutriColors.water,
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      AppStrings.t(lang, 'water_tracker'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              Text(
                '${(currentMl / 1000).toStringAsFixed(2)} / ${(targetMl / 1000).toStringAsFixed(1)} L',
                style: const TextStyle(
                  color: NutriColors.water,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SmoothProgress(
            value: currentMl / targetMl.clamp(1, 10000),
            color: NutriColors.water,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final amount in [-250, 250, 500])
                PressScale(
                  child: ActionChip(
                    label: Text('${amount > 0 ? '+' : ''}$amount ml'),
                    onPressed: amount < 0 && currentMl == 0
                        ? null
                        : () => onAdd(amount),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class MealDiarySection extends StatelessWidget {
  final String slot, lang;
  final List<DailyLogEntry> entries;
  final VoidCallback onAdd;
  final ValueChanged<DailyLogEntry> onToggle,
      onDetails,
      onSwap,
      onReplace,
      onDelete;
  const MealDiarySection({
    super.key,
    required this.slot,
    required this.lang,
    required this.entries,
    required this.onAdd,
    required this.onToggle,
    required this.onDetails,
    required this.onSwap,
    required this.onReplace,
    required this.onDelete,
  });
  IconData get _icon => switch (slot) {
    'breakfast' => Icons.wb_twilight_rounded,
    'lunch' => Icons.wb_sunny_outlined,
    'dinner' => Icons.nights_stay_outlined,
    'snack' || 'morning_snack' => Icons.cookie_outlined,
    _ => Icons.add_circle_outline_rounded,
  };
  @override
  Widget build(BuildContext context) {
    String t(String key) => FoodStrings.t(lang, key);
    final consumed = entries
        .where((e) => e.consumed)
        .fold<int>(0, (sum, e) => sum + e.calories);
    return AppReveal(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 10, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(_icon, color: NutriColors.secondary, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppStrings.t(lang, slot),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (entries.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            '$consumed kcal',
                            style: const TextStyle(
                              fontSize: 12,
                              color: NutriColors.muted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    key: ValueKey('add-to-$slot'),
                    tooltip: '${t('add_food')} · ${AppStrings.t(lang, slot)}',
                    onPressed: onAdd,
                    icon: const Icon(
                      Icons.add_circle_outline_rounded,
                      color: NutriColors.primary,
                    ),
                  ),
                ],
              ),
              AnimatedSize(
                duration: motionDuration(context, 300),
                alignment: Alignment.topCenter,
                child: Column(
                  children: [
                    if (entries.isEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(0, 5, 6, 8),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            t('empty_meal'),
                            style: const TextStyle(
                              color: NutriColors.muted,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    for (final entry in entries)
                      AppReveal(
                        key: ValueKey(entry.id),
                        child: AnimatedContainer(
                          duration: motionDuration(context, 260),
                          margin: const EdgeInsets.only(top: 7),
                          decoration: BoxDecoration(
                            color: entry.consumed
                                ? NutriColors.primary.withValues(alpha: .06)
                                : NutriColors.raised.withValues(alpha: .5),
                            borderRadius: BorderRadius.circular(17),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(17),
                            onTap: entry.recipeId == null
                                ? null
                                : () => onDetails(entry),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Checkbox(
                                    value: entry.consumed,
                                    semanticLabel:
                                    '${entry.title} · ${t('eaten')}',
                                    onChanged: (_) => onToggle(entry),
                                  ),
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 5),
                                      child: Column(
                                        crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            entry.title,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 4,
                                            children: [
                                              Text(
                                                '${entry.calories} kcal',
                                                style: const TextStyle(
                                                  color: NutriColors.primary,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              Text(
                                                t(
                                                  entry.consumed
                                                      ? 'eaten'
                                                      : 'planned',
                                                ),
                                                style: const TextStyle(
                                                  color: NutriColors.muted,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'P ${FoodStrings.number(entry.protein)}  ·  C ${FoodStrings.number(entry.carbs)}  ·  F ${FoodStrings.number(entry.fat)} g'
                                                '${entry.fiber == null ? '' : ' · ${accountText(lang, 'Fiber', 'Rost', 'Fibre')} ${FoodStrings.number(entry.fiber!)} g'}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: NutriColors.muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  PopupMenuButton<String>(
                                    onSelected: (action) {
                                      switch (action) {
                                        case 'details':
                                          onDetails(entry);
                                        case 'swap':
                                          onSwap(entry);
                                        case 'edit':
                                          onReplace(entry);
                                        case 'delete':
                                          onDelete(entry);
                                      }
                                    },
                                    itemBuilder: (_) => [
                                      if (entry.recipeId != null)
                                        PopupMenuItem(
                                          value: 'details',
                                          child: Text(
                                            AppStrings.t(
                                              lang,
                                              'view_recipe_btn',
                                            ),
                                          ),
                                        ),
                                      if (entry.source == 'plan' &&
                                          entry.recipeId != null)
                                        PopupMenuItem(
                                          value: 'swap',
                                          child: Text(
                                            AppStrings.t(lang, 'swap'),
                                          ),
                                        ),
                                      PopupMenuItem(
                                        value: 'edit',
                                        child: Text(t('edit')),
                                      ),
                                      PopupMenuItem(
                                        value: 'delete',
                                        child: Text(t('delete')),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
