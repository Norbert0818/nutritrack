import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/utils/macro_calc.dart';
import '../../data/local/app_providers.dart';
import '../../data/models/models.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _syncing = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider);
    final lang = profile.lang;
    final user = Supabase.instance.client.auth.currentUser;

    final calc = MacroCalculator.calculate(
      heightCm: profile.heightCm,
      weightKg: profile.weightKg,
      targetWeightKg: profile.targetWeightKg,
      age: profile.age,
      gender: profile.gender,
      activityLevel: profile.activityLevel,
      paceKgPerWeek: profile.paceKgPerWeek,
    );

    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.t(lang, 'profile_goals'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Language selector
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'hu', label: Text('HU')),
              ButtonSegment(value: 'en', label: Text('EN')),
              ButtonSegment(value: 'ro', label: Text('RO')),
            ],
            selected: {profile.lang},
            onSelectionChanged: (s) =>
                ref.read(profileProvider.notifier).setLanguage(s.first),
          ),
          const SizedBox(height: 16),

          // Cloud Account Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: user != null
                  ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          user.email ?? 'Signed in',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () async {
                          await Supabase.instance.client.auth.signOut();
                          if (mounted) setState(() {});
                        },
                        child: Text(AppStrings.t(lang, 'sign_out')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _syncing ? null : _pullFromCloud,
                    icon: const Icon(Icons.cloud_download_outlined),
                    label: Text(
                      _syncing ? 'Syncing...' : 'Sync from Cloud',
                    ),
                  ),
                ],
              )
                  : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.t(lang, 'guest_mode'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  TextField(
                    controller: _passwordCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: _syncing
                              ? null
                              : () => _auth(signUp: false),
                          child: Text(AppStrings.t(lang, 'sign_in')),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _syncing
                              ? null
                              : () => _auth(signUp: true),
                          child: Text(AppStrings.t(lang, 'sign_up')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Goal & Pace Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '${profile.heightCm} cm • '
                              '${profile.weightKg.toStringAsFixed(1)} kg → '
                              '${profile.targetWeightKg.toStringAsFixed(1)} kg',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit body stats',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _editBodyStats(context, profile),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${AppStrings.t(lang, 'pace')}: ${profile.paceKgPerWeek} kg/week',
                  ),
                  Slider(
                    value: profile.paceKgPerWeek.clamp(-1.0, 0.5),
                    min: -1.0,
                    max: 0.5,
                    divisions: 6,
                    label: '${profile.paceKgPerWeek} kg/w',
                    onChanged: (v) {
                      final rounded = (v * 4).round() / 4.0;
                      ref.read(profileProvider.notifier).update(
                        profile.copyWith(paceKgPerWeek: rounded),
                      );
                    },
                  ),
                  if (calc.estimatedGoalDate != null)
                    Text(
                      'Estimated goal date: ${DateFormat('yyyy-MM-dd').format(calc.estimatedGoalDate!)}',
                      style: const TextStyle(color: Color(0xFF22C55E)),
                    ),
                  if (calc.isTooLow)
                    const Text(
                      'Warning: Daily calories below 1500 kcal are aggressive.',
                      style: TextStyle(color: Colors.amber),
                    ),
                  const SizedBox(height: 12),
                  Text(
                    'Active Targets: ${profile.targetKcal} kcal | '
                        'P: ${profile.targetProtein}g | C: ${profile.targetCarbs}g | F: ${profile.targetFat}g',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        ref.read(profileProvider.notifier).update(
                          profile.copyWith(
                            targetKcal: calc.kcal,
                            targetProtein: calc.protein,
                            targetCarbs: calc.carbs,
                            targetFat: calc.fat,
                          ),
                        );
                      },
                      child: Text(AppStrings.t(lang, 'recalculate')),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editBodyStats(BuildContext context, UserProfile profile) async {
    final heightCtrl = TextEditingController(text: '${profile.heightCm}');
    final weightCtrl = TextEditingController(
      text: profile.weightKg.toStringAsFixed(1),
    );
    final targetCtrl = TextEditingController(
      text: profile.targetWeightKg.toStringAsFixed(1),
    );
    final ageCtrl = TextEditingController(text: '${profile.age}');
    String activity = profile.activityLevel;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Body Stats'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: heightCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Height (cm)'),
                ),
                TextField(
                  controller: weightCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Current Weight (kg)',
                  ),
                ),
                TextField(
                  controller: targetCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Target Weight (kg)',
                  ),
                ),
                TextField(
                  controller: ageCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Age'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: activity,
                  decoration: const InputDecoration(
                    labelText: 'Activity Level',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'sedentary',
                      child: Text('Sedentary'),
                    ),
                    DropdownMenuItem(value: 'light', child: Text('Light')),
                    DropdownMenuItem(
                      value: 'moderate',
                      child: Text('Moderate (Gym 3-4x)'),
                    ),
                    DropdownMenuItem(value: 'active', child: Text('Active')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => activity = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final h = int.tryParse(heightCtrl.text.trim()) ?? profile.heightCm;
                final w =
                    double.tryParse(weightCtrl.text.trim()) ?? profile.weightKg;
                final tw = double.tryParse(targetCtrl.text.trim()) ??
                    profile.targetWeightKg;
                final a = int.tryParse(ageCtrl.text.trim()) ?? profile.age;

                final updated = profile.copyWith(
                  heightCm: h,
                  weightKg: w,
                  targetWeightKg: tw,
                  age: a,
                  activityLevel: activity,
                );
                final calc = MacroCalculator.calculate(
                  heightCm: updated.heightCm,
                  weightKg: updated.weightKg,
                  targetWeightKg: updated.targetWeightKg,
                  age: updated.age,
                  gender: updated.gender,
                  activityLevel: updated.activityLevel,
                  paceKgPerWeek: updated.paceKgPerWeek,
                );

                ref.read(profileProvider.notifier).update(
                  updated.copyWith(
                    targetKcal: calc.kcal,
                    targetProtein: calc.protein,
                    targetCarbs: calc.carbs,
                    targetFat: calc.fat,
                  ),
                );
                Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _auth({required bool signUp}) async {
    setState(() => _syncing = true);
    try {
      if (signUp) {
        await Supabase.instance.client.auth.signUp(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text.trim(),
        );
        await _pushLocalToCloud();
      } else {
        await Supabase.instance.client.auth.signInWithPassword(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text.trim(),
        );
        await _pullFromCloud();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Auth error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _pushLocalToCloud() async {
    final sync = ref.read(syncServiceProvider);
    final profile = ref.read(profileProvider);
    final prefs = ref.read(foodPrefsProvider);
    final logs = ref.read(dailyLogsProvider);

    await sync.syncProfile(profile);
    await sync.syncFoodPrefs(prefs.favorites, prefs.excluded);
    for (final entry in logs) {
      await sync.upsertDailyLog(entry);
    }
  }

  Future<void> _pullFromCloud() async {
    setState(() => _syncing = true);
    try {
      final sync = ref.read(syncServiceProvider);
      final cloudProfile = await sync.fetchProfile();
      if (cloudProfile != null) {
        await ref.read(profileProvider.notifier).update(cloudProfile);
      }
      final cloudPrefs = await sync.fetchFoodPrefs();
      if (cloudPrefs != null) {
        final cache = ref.read(hiveCacheProvider);
        await cache.saveFavoriteIds(cloudPrefs.favorites);
        await cache.saveExcludedIds(cloudPrefs.excluded);
        ref.invalidate(foodPrefsProvider);
      }
      final dateKey = ref.read(selectedDateProvider);
      final cloudLogs = await sync.fetchDailyLogs(dateKey);
      if (cloudLogs.isNotEmpty) {
        await ref.read(hiveCacheProvider).saveDailyLogs(dateKey, cloudLogs);
        ref.invalidate(dailyLogsProvider);
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }
}