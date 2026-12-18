import '../../../core/ui/app_select_field.dart';

import 'package:material_ui/material_ui.dart';

import '../../../core/utils/macro_calc.dart';
import '../../../core/utils/profile_targets.dart';
import '../../../data/models/models.dart';
import 'nutrition_summary.dart';
import 'weekly_pace_control.dart';

class ProfileSettingsForm extends StatefulWidget {
  final UserProfile initialProfile;
  final Future<void> Function(UserProfile) onSave;
  final String? submitLabel;
  final bool blank;
  final bool focusGoal;
  const ProfileSettingsForm({
    super.key,
    required this.initialProfile,
    required this.onSave,
    this.submitLabel,
    this.blank = false,
    this.focusGoal = false,
  });
  @override
  State<ProfileSettingsForm> createState() => _ProfileSettingsFormState();
}

class _ProfileSettingsFormState extends State<ProfileSettingsForm> {
  final _form = GlobalKey<FormState>();
  final _goalSection = GlobalKey();
  late final TextEditingController _height,
      _weight,
      _target,
      _age,
      _water,
      _bodyFat;
  late String _gender, _activity;
  late double _pace;
  late int _meals;
  bool _saving = false;
  bool _goalSelected = false;
  String? _error;
  UserProfile? _preview;
  String t(String en, String hu, String ro) =>
      widget.initialProfile.lang == 'hu'
          ? hu
          : widget.initialProfile.lang == 'ro'
          ? ro
          : en;
  @override
  void initState() {
    super.initState();
    final p = widget.initialProfile;
    _height = TextEditingController(text: widget.blank ? '' : '${p.heightCm}');
    _weight = TextEditingController(
      text: widget.blank ? '' : p.weightKg.toStringAsFixed(1),
    );
    _target = TextEditingController(
      text: widget.blank ? '' : p.targetWeightKg?.toStringAsFixed(1) ?? '',
    );
    _age = TextEditingController(text: widget.blank ? '' : '${p.age}');
    _bodyFat = TextEditingController(text: p.bodyFatPercent?.toString() ?? '');
    _water = TextEditingController(
      text: p.waterGoalMl == 0 ? '' : '${p.waterGoalMl}',
    );
    _gender = widget.blank
        ? ''
        : p.gender == 'female'
        ? 'female'
        : 'male';
    _activity = widget.blank
        ? ''
        : MacroCalculator.activityMultipliers.containsKey(p.activityLevel)
        ? p.activityLevel
        : 'moderate';
    _pace = p.paceKgPerWeek.isFinite
        ? p.paceKgPerWeek.clamp(-1, .5).toDouble()
        : 0;
    _goalSelected =
        !widget.blank &&
            !(_pace == 0 &&
                p.targetWeightKg != null &&
                (p.targetWeightKg! - p.weightKg).abs() > .1);
    _meals = [3, 4, 5].contains(p.mealsPerDay) ? p.mealsPerDay : 4;
    if (widget.focusGoal)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final goalContext = _goalSection.currentContext;
        if (mounted && goalContext != null)
          Scrollable.ensureVisible(goalContext, alignment: .05);
      });
  }

  @override
  void dispose() {
    for (final ctrl in [_height, _weight, _target, _age, _water, _bodyFat]) {
      ctrl.dispose();
    }
    super.dispose();
  }

  double? _number(String? text) =>
      double.tryParse((text ?? '').trim().replaceAll(',', '.'));
  Widget _numberField(
      TextEditingController controller,
      String label,
      double low,
      double high, {
        bool integer = false,
        bool optional = false,
        String? hint,
        required String fieldKey,
      }) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        Semantics(
          label: label,
          child: TextFormField(
            key: Key('profile-$fieldKey'),
            controller: controller,
            enabled: !_saving,
            keyboardType: TextInputType.numberWithOptions(decimal: !integer),
            decoration: InputDecoration(
              helperText: hint,
              helperMaxLines: 8,
              errorMaxLines: 4,
            ),
            onChanged: (_) => setState(() {
              _preview = null;
              _error = null;
            }),
            validator: (text) {
              if (optional && (text?.trim().isEmpty ?? true)) return null;
              final value = _number(text);
              if (value == null ||
                  !value.isFinite ||
                  value < low ||
                  value > high ||
                  (integer && value != value.roundToDouble())) {
                return t(
                  'Enter a value between $low and $high.',
                  'Adj meg egy értéket $low és $high között.',
                  'Introdu o valoare între $low și $high.',
                );
              }
              return null;
            },
          ),
        ),
      ],
    ),
  );
  UserProfile? _read() {
    if (!_form.currentState!.validate()) return null;
    if (!_goalSelected) {
      setState(
            () => _error = t(
          'Choose a weight goal before saving.',
          'Mentés előtt válassz testsúlycélt: fogyás, szintentartás vagy gyarapodás.',
          'Alege obiectivul de greutate înainte de salvare.',
        ),
      );
      return null;
    }
    if (_gender.isEmpty) {
      setState(
            () => _error = t(
          'Choose a calculation profile.',
          'Válaszd ki a számítási profilt.',
          'Alege profilul pentru calcul.',
        ),
      );
      return null;
    }
    final p = widget.initialProfile.copyWith(
      gender: _gender,
      heightCm: _number(_height.text)!.round(),
      weightKg: _number(_weight.text)!,
      targetWeightKg: _number(_target.text),
      clearTargetWeight: _target.text.trim().isEmpty,
      age: _number(_age.text)!.round(),
      activityLevel: _activity,
      paceKgPerWeek: _pace,
      mealsPerDay: _meals,
      waterGoalMl: _number(_water.text)?.round() ?? 0,
      bodyFatPercent: _number(_bodyFat.text),
      clearBodyFat: _bodyFat.text.trim().isEmpty,
    );
    final errors = MacroCalculator.validate(
      heightCm: p.heightCm,
      weightKg: p.weightKg,
      targetWeightKg: p.targetWeightKg,
      age: p.age,
      gender: p.gender,
      activityLevel: p.activityLevel,
      paceKgPerWeek: p.paceKgPerWeek,
      bodyFatPercent: p.bodyFatPercent,
    );
    if (errors.isNotEmpty) {
      setState(
            () => _error = errors.contains('pace_direction')
            ? t(
          'Your selected goal and target weight point in different directions. Check both.',
          'A kiválasztott cél és a célsúly iránya eltér. Ellenőrizd mindkettőt.',
          'Obiectivul selectat și greutatea țintă au direcții diferite. Verifică-le.',
        )
            : t(
          'Check the profile fields.',
          'Ellenőrizd a profil adatait.',
          'Verifică datele profilului.',
        ),
      );
      return null;
    }
    return ProfileTargets.recalculate(p);
  }

  Future<void> _save() async {
    final p = _read();
    if (p == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(p);
    } catch (_) {
      if (mounted)
        setState(
              () => _error = t(
            'Saving failed. Please try again.',
            'A mentés nem sikerült. Próbáld újra.',
            'Salvarea a eșuat. Încearcă din nou.',
          ),
        );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    autovalidateMode: AutovalidateMode.onUserInteraction,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          t(
            'Calculation profile',
            'Számításhoz használt profil',
            'Profil pentru calcul',
          ),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          key: const Key('profile-gender-choice'),
          spacing: 12,
          runSpacing: 12,
          children: [
            ChoiceChip(
              label: Text(t('Female', 'Nő', 'Femeie')),
              selected: _gender == 'female',
              onSelected: _saving
                  ? null
                  : (_) => setState(() {
                _gender = 'female';
                _preview = null;
              }),
            ),
            ChoiceChip(
              label: Text(t('Male', 'Férfi', 'Bărbat')),
              selected: _gender == 'male',
              onSelected: _saving
                  ? null
                  : (_) => setState(() {
                _gender = 'male';
                _preview = null;
              }),
            ),
          ],
        ),
        const SizedBox(height: 28),
        _numberField(
          _height,
          t('Height (cm)', 'Magasság (cm)', 'Înălțime (cm)'),
          120,
          230,
          integer: true,
          fieldKey: 'height',
        ),
        _numberField(
          _weight,
          t(
            'Current weight (kg)',
            'Jelenlegi testsúly (kg)',
            'Greutate actuală (kg)',
          ),
          30,
          350,
          fieldKey: 'weight',
        ),
        _numberField(
          _target,
          t(
            'Target weight (kg, optional)',
            'Célsúly (kg, opcionális)',
            'Greutate țintă (kg, opțional)',
          ),
          30,
          350,
          optional: true,
          fieldKey: 'target',
          hint: t(
            'Leave empty to plan using only a weekly pace. No goal date is calculated.',
            'Üresen a heti ütem alapján tervezünk, céldátum nélkül.',
            'Lasă gol pentru planificare doar după ritmul săptămânal, fără dată țintă.',
          ),
        ),
        _numberField(
          _age,
          t('Age (18+)', 'Életkor (18+)', 'Vârstă (18+)'),
          18,
          100,
          integer: true,
          fieldKey: 'age',
        ),
        _numberField(
          _bodyFat,
          t('Body fat (%)', 'Testzsír (%)', 'Grăsime corporală (%)'),
          MacroCalculator.minBodyFatPercent,
          MacroCalculator.maxBodyFatPercent,
          optional: true,
          fieldKey: 'body-fat',
          hint: t(
            'Optional. Leave empty if unknown. Provided: Katch–McArdle; empty: Mifflin–St Jeor.',
            'Nem kötelező. Ha nem tudod, hagyd üresen. Kitöltve: Katch–McArdle; üresen: Mifflin–St Jeor.',
            'Opțional. Lasă gol dacă nu știi. Completat: Katch–McArdle; gol: Mifflin–St Jeor.',
          ),
        ),
        AppSelectField<String>(
          lang: widget.initialProfile.lang,
          initialValue: _activity.isEmpty ? null : _activity,
          validator: (value) => value == null
              ? t(
            'Choose your activity level.',
            'Válassz aktivitási szintet.',
            'Alege nivelul de activitate.',
          )
              : null,

          decoration: InputDecoration(
            labelText: t('Activity', 'Aktivitás', 'Activitate'),
          ),
          items: [
            DropdownMenuItem(
              value: 'sedentary',
              child: Text(
                t(
                  'Mostly sitting',
                  'Többnyire ülő életmód',
                  'Mai mult sedentar',
                ),
              ),
            ),
            DropdownMenuItem(
              value: 'light',
              child: Text(
                t('Lightly active', 'Könnyű aktivitás', 'Ușor activ'),
              ),
            ),
            DropdownMenuItem(
              value: 'moderate',
              child: Text(
                t('Moderately active', 'Közepes aktivitás', 'Moderat activ'),
              ),
            ),
            DropdownMenuItem(
              value: 'active',
              child: Text(t('Very active', 'Magas aktivitás', 'Foarte activ')),
            ),
            DropdownMenuItem(
              value: 'athlete',
              child: Text(
                t(
                  'Athlete / very high activity',
                  'Sportoló / nagyon magas aktivitás',
                  'Sportiv / activitate foarte ridicată',
                ),
              ),
            ),
          ],
          onChanged: _saving
              ? null
              : (v) => setState(() {
            _activity = v!;
            _preview = null;
          }),
        ),
        const SizedBox(height: 20),
        WeeklyPaceControl(
          key: _goalSection,
          lang: widget.initialProfile.lang,
          value: _pace,
          goalSelected: _goalSelected,
          onChanged: _saving
              ? null
              : (value) => setState(() {
            _pace = value;
            _goalSelected = true;
            _preview = null;
          }),
        ),
        const SizedBox(height: 12),
        Text(t('Meals per day', 'Étkezések naponta', 'Mese pe zi')),
        const SizedBox(height: 8),
        AppChoiceGroup<int>(
          segments: [
            for (final count in [3, 4, 5])
              ButtonSegment(value: count, label: Text('$count')),
          ],
          selected: {_meals},
          onSelectionChanged: _saving
              ? null
              : (s) => setState(() {
            _meals = s.first;
            _preview = null;
          }),
        ),
        const SizedBox(height: 20),
        _numberField(
          _water,
          t(
            'Beverage goal (ml/day)',
            'Ivási cél (ml/nap)',
            'Țintă pentru băuturi (ml/zi)',
          ),
          500,
          6000,
          integer: true,
          optional: true,
          fieldKey: 'water',
          hint: t(
            'Leave empty for an editable app estimate: ${ProfileTargets.defaultDrinkGoalMl(_gender)} ml. Total water also includes food.',
            'Üresen az app állítható becslése: ${ProfileTargets.defaultDrinkGoalMl(_gender)} ml. Az összes vízbe az étel is beleszámít.',
            'Gol: estimarea editabilă a aplicației, ${ProfileTargets.defaultDrinkGoalMl(_gender)} ml. Apa totală include și alimentele.',
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        OutlinedButton(
          onPressed: _saving
              ? null
              : () {
            final p = _read();
            if (p != null) setState(() => _preview = p);
          },
          child: Text(
            t('Preview targets', 'Célok előnézete', 'Previzualizare obiective'),
          ),
        ),
        if (_preview != null) NutritionSummary(profile: _preview!),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(
            _saving
                ? t('Saving…', 'Mentés…', 'Se salvează…')
                : widget.submitLabel ??
                t(
                  'Save and recalculate',
                  'Mentés és újraszámolás',
                  'Salvează și recalculează',
                ),
          ),
        ),
      ],
    ),
  );
}
