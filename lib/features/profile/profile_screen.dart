import '../../core/ui/app_select_field.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/l10n/app_strings.dart';
import '../auth/account_panel.dart';
import 'widgets/profile_settings_form.dart';
import 'widgets/nutrition_summary.dart';
import 'daily_targets_screen.dart';
import '../../data/local/auth_providers.dart';
import '../../data/local/app_providers.dart';
import '../../data/models/models.dart';
import "../tracker/widgets/weight_chart.dart";

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  String _tr(String lang, String en, String hu, String ro) => lang == 'hu'
      ? hu
      : lang == 'ro'
      ? ro
      : en;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider);
    final weightLogs = ref.watch(weightLogsProvider);
    final lang = profile.lang;
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.t(lang, 'profile_goals'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppChoiceGroup<String>(
            segments: const [
              ButtonSegment(value: 'hu', label: Text('HU')),
              ButtonSegment(value: 'en', label: Text('EN')),
              ButtonSegment(value: 'ro', label: Text('RO')),
            ],
            selected: {lang},
            onSelectionChanged: (s) =>
                ref.read(profileProvider.notifier).setLanguage(s.first),
          ),
          const SizedBox(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.account_circle_outlined),
            title: Text(
              ref.watch(currentAccountProvider)?.email ??
                  _tr(
                    lang,
                    'Guest profile on this device',
                    'Vendégprofil ezen a készüléken',
                    'Profil de invitat pe acest dispozitiv',
                  ),
            ),
            subtitle: Text(
              _tr(lang, 'Active profile', 'Aktív profil', 'Profil activ'),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${profile.gender == 'female' ? _tr(lang, 'Female', 'Nő', 'Femeie') : _tr(lang, 'Male', 'Férfi', 'Bărbat')} • ${profile.age} • ${profile.heightCm} cm',
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${profile.weightKg.toStringAsFixed(1)} kg${profile.targetWeightKg == null
                              ? ''
                              : profile.paceKgPerWeek == 0
                              ? ' • ${_tr(lang, 'saved target', 'mentett cél', 'țintă salvată')}: ${profile.targetWeightKg!.toStringAsFixed(1)} kg'
                              : ' • ${_tr(lang, 'target', 'cél', 'țintă')}: ${profile.targetWeightKg!.toStringAsFixed(1)} kg'}\n'
                              '${profile.mealsPerDay} ${_tr(lang, 'meals per day', 'étkezés naponta', 'mese pe zi')}',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: _tr(
                      lang,
                      'Edit profile',
                      'Profil szerkesztése',
                      'Editează profilul',
                    ),
                    onPressed: () => _editBodyStats(context, profile),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          NutritionSummary(
            profile: profile,
            onEditGoal: () =>
                _editBodyStats(context, profile, suggestGoal: true),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.tune),
            label: Text(
              _tr(
                lang,
                'Edit daily calories and macros',
                'Napi kalória- és makrócélok',
                'Editează caloriile și macronutrienții zilnici',
              ),
            ),
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => const DailyTargetsScreen()),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        _tr(
                          lang,
                          'Weight progress',
                          'Testsúly alakulása',
                          'Evoluția greutății',
                        ),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      FilledButton.icon(
                        onPressed: () => _showLogWeightDialog(context, profile),
                        icon: const Icon(Icons.monitor_weight_outlined),
                        label: Text(
                          _tr(
                            lang,
                            'Log weight',
                            'Súly rögzítése',
                            'Înregistrează greutatea',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  WeightChart(
                    lang: lang,
                    entries: weightLogs,
                    targetWeightKg: profile.targetWeightKg,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const AccountPanel(),
        ],
      ),
    );
  }

  Future<void> _showLogWeightDialog(
      BuildContext context,
      UserProfile profile,
      ) async {
    final weightCtrl = TextEditingController(
      text: profile.weightKg.toStringAsFixed(1),
    );
    final dateKey = DateFormat('yyyy-MM-dd').format(DateTime.now());

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          '${_tr(profile.lang, 'Log weight', 'Súly rögzítése', 'Înregistrează greutatea')} ($dateKey)',
        ),
        content: TextField(
          controller: weightCtrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: _tr(
              profile.lang,
              'Weight (kg)',
              'Testsúly (kg)',
              'Greutate (kg)',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_tr(profile.lang, 'Cancel', 'Mégse', 'Anulează')),
          ),
          FilledButton(
            onPressed: () async {
              final val = double.tryParse(
                weightCtrl.text.trim().replaceAll(',', '.'),
              );
              if (val == null || !val.isFinite || val < 30 || val > 350) return;

              await ref
                  .read(weightLogsProvider.notifier)
                  .logWeight(dateKey, val);
              if (!mounted) return;
              await ref
                  .read(profileProvider.notifier)
                  .update(
                profile.copyWith(
                  weightKg: val,
                  paceKgPerWeek:
                  profile.targetWeightKg != null &&
                      (profile.targetWeightKg! - val) *
                          profile.paceKgPerWeek <=
                          0
                      ? 0
                      : profile.paceKgPerWeek,
                ),
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(_tr(profile.lang, 'Save', 'Mentés', 'Salvează')),
          ),
        ],
      ),
    );
  }

  Future<void> _editBodyStats(
      BuildContext context,
      UserProfile profile, {
        bool suggestGoal = false,
      }) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: SizedBox(
          width: 560,
          height: MediaQuery.sizeOf(ctx).height * .85,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        AppStrings.t(profile.lang, 'profile_goals'),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ProfileSettingsForm(
                    initialProfile:
                    suggestGoal && profile.targetWeightKg != null
                        ? profile.copyWith(
                      paceKgPerWeek:
                      profile.targetWeightKg! < profile.weightKg
                          ? -.5
                          : .25,
                    )
                        : profile,
                    focusGoal: suggestGoal,
                    onSave: (updated) async {
                      await ref.read(profileProvider.notifier).update(updated);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
