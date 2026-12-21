import 'macro_style_picker.dart';
import '../../../core/ui/app_select_field.dart';

import 'package:material_ui/material_ui.dart';

import '../../../core/utils/macro_calc.dart';
import '../../../core/utils/profile_targets.dart';
import '../../../core/utils/goal_schedule.dart';
import '../../../data/models/models.dart';
import 'nutrition_summary.dart';
import 'weekly_pace_control.dart';
import 'activity_guide.dart';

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
  late String _macroStyle, _goalMethod;
  late double _proteinPerKg;
  late final TextEditingController _weeks;
  DateTime? _deadline;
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
    _macroStyle = ['balanced', 'protein_focus'].contains(p.macroStyle)
        ? p.macroStyle
        : 'protein_focus';
    _proteinPerKg =
    p.proteinPerKg.isFinite &&
        p.proteinPerKg >= 1.2 &&
        p.proteinPerKg <= 2.2
        ? p.proteinPerKg
        : 1.6;
    _deadline = p.requestedGoalDate == null
        ? null
        : DateTime.tryParse(p.requestedGoalDate!);
    _goalMethod = _deadline == null ? 'pace' : 'date';
    _weeks = TextEditingController();
    if (_deadline != null) {
      final remaining =
          GoalSchedule.calendarDay(
            _deadline!,
          ).difference(GoalSchedule.calendarDay(DateTime.now())).inDays /
              7;
      if (remaining >= 1 && remaining <= 156)
        _weeks.text = remaining == remaining.roundToDouble()
            ? remaining.toInt().toString()
            : remaining.toStringAsFixed(1);
    }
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
    for (final ctrl in [
      _height,
      _weight,
      _target,
      _age,
      _water,
      _bodyFat,
      _weeks,
    ]) {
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
    GoalSchedule? schedule;
    if (_goalMethod == 'date' && _pace != 0) {
      try {
        if (_deadline == null || _number(_target.text) == null)
          throw ArgumentError('missing');
        schedule = GoalSchedule.calculate(
          currentKg: _number(_weight.text)!,
          targetKg: _number(_target.text)!,
          targetDate: _deadline!,
        );
        if (schedule.requestedPace * _pace <= 0)
          throw ArgumentError('direction');
      } on ArgumentError {
        setState(
              () => _error = t(
            'Set a matching target weight and a future date (within 3 years).',
            'A határidőhöz adj meg a cél irányának megfelelő célsúlyt és jövőbeli dátumot (3 éven belül).',
            'Pentru termen, introdu o greutate țintă în direcția aleasă și o dată viitoare (în 3 ani).',
          ),
        );
        return null;
      }
    }
    final p = widget.initialProfile.copyWith(
      gender: _gender,
      heightCm: _number(_height.text)!.round(),
      weightKg: _number(_weight.text)!,
      targetWeightKg: _number(_target.text),
      clearTargetWeight: _target.text.trim().isEmpty,
      age: _number(_age.text)!.round(),
      activityLevel: _activity,
      paceKgPerWeek: schedule?.boundedPace ?? _pace,
      macroStyle: _macroStyle,
      proteinPerKg: _proteinPerKg,
      requestedGoalDate: schedule == null
          ? null
          : GoalSchedule.dateKey(schedule.targetDate),
      requestedGoalPace: schedule?.requestedPace,
      clearGoalSchedule: schedule == null,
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
        TextButton.icon(
          key: const Key('activity-guide'),
          onPressed: _saving
              ? null
              : () async {
            final activity = await showActivityGuide(
              context,
              lang: widget.initialProfile.lang,
              selected: _activity,
            );
            if (mounted && activity != null)
              setState(() {
                _activity = activity;
                _preview = null;
              });
          },
          icon: const Icon(Icons.info_outline_rounded),
          label: Text(
            t(
              'Help me choose activity',
              'Segítség az aktivitás kiválasztásához',
              'Ajutor pentru alegerea activității',
            ),
          ),
        ),
        const SizedBox(height: 12),
        WeeklyPaceControl(
          key: _goalSection,
          lang: widget.initialProfile.lang,
          value: _pace,
          goalSelected: _goalSelected,
          showPace: _goalMethod == 'pace',
          onChanged: _saving
              ? null
              : (value) => setState(() {
            _pace = value;
            _goalSelected = true;
            if (value == 0) _goalMethod = 'pace';
            _preview = null;
          }),
        ),
        if (_goalSelected && _pace != 0) ...[
          const SizedBox(height: 16),
          AppChoiceGroup<String>(
            segments: [
              ButtonSegment(
                value: 'pace',
                label: Text(t('Weekly pace', 'Heti ütem', 'Ritm săptămânal')),
              ),
              ButtonSegment(
                value: 'date',
                label: Text(
                  t('Time or date', 'Időtartam / dátum', 'Durată / dată'),
                ),
              ),
            ],
            selected: {_goalMethod},
            onSelectionChanged: _saving
                ? null
                : (s) => setState(() {
              _goalMethod = s.first;
              _preview = null;
            }),
          ),
          if (_goalMethod == 'date') ...[
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('goal-duration-weeks'),
              controller: _weeks,
              enabled: !_saving,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: t(
                  'In how many weeks?',
                  'Hány hét alatt?',
                  'În câte săptămâni?',
                ),
                helperText: t(
                  'Enter a duration, or choose a date below. A target weight is needed for this mode.',
                  'Adj meg időtartamot, vagy válassz lent dátumot. Ehhez a módhoz célsúly szükséges.',
                  'Introdu durata sau alege o dată mai jos. Acest mod necesită greutatea țintă.',
                ),
              ),
              validator: (text) {
                if (text == null || text.trim().isEmpty) return null;
                final n = _number(text);
                return n == null || !n.isFinite || n < 1 || n > 156
                    ? t(
                  'Use 1–156 weeks.',
                  '1–156 hetet adj meg.',
                  'Introdu 1–156 săptămâni.',
                )
                    : null;
              },
              onChanged: (text) {
                final n = _number(text);
                setState(() {
                  if (n != null && n.isFinite && n >= 1 && n <= 156) {
                    final today = GoalSchedule.calendarDay(DateTime.now());
                    _deadline = today.add(Duration(days: (n * 7).round()));
                  }
                  _preview = null;
                });
              },
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('choose-goal-date'),
              onPressed: _saving
                  ? null
                  : () async {
                final today = DateUtils.dateOnly(DateTime.now()),
                    first = DateUtils.dateOnly(
                      DateTime.now(),
                    ).add(const Duration(days: 1));
                final last = today.add(const Duration(days: 1095));
                final initial =
                _deadline != null &&
                    _deadline!.isAfter(today) &&
                    !_deadline!.isAfter(last)
                    ? DateTime(
                  _deadline!.year,
                  _deadline!.month,
                  _deadline!.day,
                )
                    : today.add(const Duration(days: 84));
                final chosen = await showDatePicker(
                  context: context,
                  initialDate: initial,
                  firstDate: first,
                  lastDate: last,
                );
                if (mounted && chosen != null)
                  setState(() {
                    _deadline = chosen;
                    _weeks.clear();
                    _preview = null;
                  });
              },
              icon: const Icon(Icons.event_outlined),
              label: Text(
                _deadline == null
                    ? t(
                  'Choose target date',
                  'Céldátum kiválasztása',
                  'Alege data țintă',
                )
                    : '${t('Desired date', 'Kívánt időpont', 'Data dorită')}: ${GoalSchedule.dateKey(_deadline!)}',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              t(
                'The date is a planning estimate. If the required pace is too fast, the app keeps its calorie limits and shows a later estimate.',
                'A dátum tervezési becslés. Túl gyors kérésnél az app megtartja a kalóriakorlátokat, és későbbi becsült időpontot mutat.',
                'Data este o estimare de planificare. Dacă ritmul cerut este prea rapid, aplicația păstrează limitele calorice și arată o estimare mai târzie.',
              ),
            ),
          ],
        ],
        const SizedBox(height: 20),
        MacroStylePicker(
          key: const Key('macro-style'),
          lang: widget.initialProfile.lang,
          value: _macroStyle,
          onChanged: _saving
              ? null
              : (value) => setState(() {
            _macroStyle = value;
            _preview = null;
          }),
        ),
        if (widget.initialProfile.useManualTargets)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              t(
                'Your saved daily gram targets are active. These calculation settings are saved for calculated mode. Switch modes under Daily targets.',
                'A saját napi grammcéljaid aktívak. Ezeket a számítási beállításokat a számított módhoz mentjük. Váltani a Napi céloknál tudsz.',
                'Țintele tale zilnice în grame sunt active. Aceste setări sunt păstrate pentru modul calculat. Schimbă modul la Obiective zilnice.',
              ),
            ),
          ),
        if (_macroStyle == 'protein_focus') ...[
          const SizedBox(height: 16),
          AppSelectField<double>(
            key: const Key('protein-per-kg'),
            lang: widget.initialProfile.lang,
            initialValue: _proteinPerKg,
            decoration: InputDecoration(
              labelText: t(
                'Protein per kg of current weight',
                'Fehérje a jelenlegi testsúly kg-jára',
                'Proteine per kg de greutate actuală',
              ),
            ),
            items: [
              for (final n in (<double>{
                1.2,
                1.4,
                1.6,
                1.8,
                2.0,
                2.2,
                _proteinPerKg,
              }.toList()..sort()))
                DropdownMenuItem(
                  value: n,
                  child: Text('${n.toStringAsFixed(1)} g / kg'),
                ),
            ],
            onChanged: _saving
                ? null
                : (n) => setState(() {
              _proteinPerKg = n!;
              _preview = null;
            }),
          ),
          const SizedBox(height: 8),
          Text(
            t(
              'Editable planning choice, initially 1.6 g/kg. Higher values are mainly used with resistance training. The app caps protein at 35% of the calorie budget.',
              'Állítható tervezési érték, kezdetben 1,6 g/kg. A magasabb értékeket főleg erőedzés mellett használják. Az app a keret 35%-ában korlátozza a fehérjét.',
              'Valoare editabilă de planificare, inițial 1,6 g/kg. Valorile mai mari se folosesc mai ales cu antrenamente de forță. Aplicația limitează proteinele la 35% din calorii.',
            ),
          ),
        ],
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
