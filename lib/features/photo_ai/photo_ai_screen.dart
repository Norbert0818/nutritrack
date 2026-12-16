import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/l10n/account_strings.dart';
import '../../core/l10n/photo_strings.dart';
import '../../data/local/app_providers.dart';
import '../../data/local/auth_providers.dart';
import '../../data/models/models.dart';
import '../../data/models/meal_analysis.dart';
import '../../data/services/photo_ai_service.dart';
import '../../data/services/meal_camera.dart';
import '../auth/auth_screen.dart';
import 'capture_meal_screen.dart';

final mealGalleryPickerProvider = Provider<Future<MealPhoto?> Function()>(
      (ref) => () async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    return file == null
        ? null
        : MealPhoto(File(file.path), await file.readAsBytes());
  },
);

class PhotoAiScreen extends ConsumerStatefulWidget {
  const PhotoAiScreen({super.key});
  @override
  ConsumerState<PhotoAiScreen> createState() => _PhotoAiScreenState();
}

class _PhotoAiScreenState extends ConsumerState<PhotoAiScreen> {
  final _hint = TextEditingController();
  MealPhoto? _photo;
  MealAnalysis? _result;
  String _plate = 'medium', _slot = 'lunch';
  double _multiplier = 1;
  bool _loading = false, _saved = false;
  String? _error;
  int _operation = 0;
  @override
  void dispose() {
    _operation++;
    _hint.dispose();
    super.dispose();
  }

  void _clear() {
    _operation++;
    _photo = null;
    _result = null;
    _loading = false;
    _saved = false;
    _error = null;
    _hint.clear();
  }

  Future<void> _pick(bool camera) async {
    final owner = ref.read(currentAccountProvider)?.id;
    if (owner == null || _loading) return;
    final lang = ref.read(profileProvider).lang, operation = ++_operation;
    setState(() => _loading = true);
    try {
      final photo = camera
          ? await Navigator.of(context).push<MealPhoto>(
        MaterialPageRoute(builder: (_) => CaptureMealScreen(lang: lang)),
      )
          : await ref.read(mealGalleryPickerProvider)();
      if (!mounted ||
          operation != _operation ||
          ref.read(currentAccountProvider)?.id != owner)
        return;
      if (photo != null)
        setState(() {
          _photo = photo;
          _result = null;
          _error = null;
          _multiplier = 1;
          _saved = false;
        });
    } catch (_) {
      if (mounted && operation == _operation)
        setState(() => _error = 'invalid_image');
    } finally {
      if (mounted && operation == _operation) setState(() => _loading = false);
    }
  }

  Future<void> _analyze() async {
    final owner = ref.read(currentAccountProvider)?.id, photo = _photo;
    if (owner == null || photo == null || _loading) return;
    final lang = ref.read(profileProvider).lang,
        operation = ++_operation,
        service = ref.read(photoAiServiceProvider);
    setState(() {
      _loading = true;
      _error = null;
      _saved = false;
      _result = null;
    });
    try {
      final result = await service.analyzeMeal(
        imageFile: photo.file,
        plateSize: _plate,
        lang: lang,
        userHint: _hint.text.trim(),
      );
      if (mounted &&
          operation == _operation &&
          ref.read(currentAccountProvider)?.id == owner)
        setState(() => _result = result);
    } on PhotoAiFailure catch (error) {
      if (mounted && operation == _operation)
        setState(() => _error = error.code);
    } catch (_) {
      if (mounted && operation == _operation)
        setState(() => _error = 'analysis_failed');
    } finally {
      if (mounted && operation == _operation) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang,
        account = ref.watch(currentAccountProvider),
        date = ref.watch(selectedDateProvider);
    String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
    ref.listen<String?>(currentAccountProvider.select((value) => value?.id), (
        old,
        next,
        ) {
      if (old != next && mounted) setState(_clear);
    });
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.t(lang, 'tab_photo_ai'))),
      body: account == null
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 48),
              const SizedBox(height: 16),
              Text(
                photoMessage(lang, 'login_required'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                icon: const Icon(Icons.login),
                label: Text(
                  t(
                    'Sign in / Register',
                    'Bejelentkezés / Regisztráció',
                    'Autentificare / Înregistrare',
                  ),
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AuthScreen(),
                  ),
                ),
              ),
            ],
          ),
        ),
      )
          : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                key: const Key('photo-camera'),
                onPressed: _loading ? null : () => _pick(true),
                icon: const Icon(Icons.camera_alt),
                label: Text(AppStrings.t(lang, 'take_photo')),
              ),
              OutlinedButton.icon(
                key: const Key('photo-gallery'),
                onPressed: _loading ? null : () => _pick(false),
                icon: const Icon(Icons.photo_library),
                label: Text(AppStrings.t(lang, 'pick_gallery')),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_photo != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.memory(
                _photo!.bytes,
                key: const Key('selected-meal-photo'),
                height: 240,
                fit: BoxFit.contain,
                gaplessPlayback: true,
              ),
            ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: [
              for (final size in ['small', 'medium', 'large'])
                ButtonSegment(
                  value: size,
                  label: Text(AppStrings.t(lang, 'plate_$size')),
                ),
            ],
            selected: {_plate},
            onSelectionChanged: _loading
                ? null
                : (value) => setState(() => _plate = value.first),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _hint,
            enabled: !_loading,
            maxLength: 1000,
            decoration: InputDecoration(
              hintText: AppStrings.t(lang, 'hint_placeholder'),
              border: const OutlineInputBorder(),
            ),
          ),
          FilledButton(
            key: const Key('analyze-photo'),
            onPressed: _photo == null || _loading ? null : _analyze,
            child: Text(
              _loading
                  ? t(
                'Please wait…',
                'Kérlek, várj…',
                'Te rugăm să aștepți…',
              )
                  : AppStrings.t(lang, 'analyze_meal'),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                photoMessage(lang, _error!),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          if (_result != null) _resultCard(lang, date),
        ],
      ),
    );
  }

  Widget _resultCard(String lang, String date) {
    final result = _result!;
    String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
    final kcal = (result.calories * _multiplier).round(),
        protein = result.protein * _multiplier,
        carbs = result.carbs * _multiplier,
        fat = result.fat * _multiplier;
    return Card(
      margin: const EdgeInsets.only(top: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              result.title,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
            ),
            Text(
              '$kcal kcal • P: ${protein.round()} g • C: ${carbs.round()} g • F: ${fat.round()} g',
            ),
            const SizedBox(height: 8),
            Text(
              t(
                'Photo-based estimate. Check the portion before saving.',
                'Fotó alapján készült becslés. Mentés előtt ellenőrizd az adagot.',
                'Estimare pe baza fotografiei. Verifică porția înainte de salvare.',
              ),
            ),
            Wrap(
              spacing: 6,
              children: [
                for (final amount in [.75, 1.0, 1.25, 1.5])
                  ChoiceChip(
                    label: Text('${amount}×'),
                    selected: _multiplier == amount,
                    onSelected: _saved
                        ? null
                        : (_) => setState(() => _multiplier = amount),
                  ),
              ],
            ),
            Wrap(
              spacing: 6,
              children: [
                for (final slot in [
                  'breakfast',
                  'lunch',
                  'snack',
                  'dinner',
                  'extra',
                ])
                  ChoiceChip(
                    label: Text(AppStrings.t(lang, slot)),
                    selected: _slot == slot,
                    onSelected: _saved
                        ? null
                        : (_) => setState(() => _slot = slot),
                  ),
              ],
            ),
            const Divider(),
            for (final item in result.items)
              Text(
                '${item.name}: ${(item.grams * _multiplier).round()} g • ${(item.calories * _multiplier).round()} kcal',
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _saved
                  ? null
                  : () async {
                if (ref.read(currentAccountProvider) == null) return;
                final notifier = ref.read(dailyLogsProvider.notifier);
                setState(() => _saved = true);
                try {
                  await notifier.addEntry(
                    DailyLogEntry(
                      id: const Uuid().v4(),
                      logDate: date,
                      mealSlot: _slot,
                      source: 'photo_ai',
                      title: result.title,
                      calories: kcal,
                      protein: (protein * 10).round() / 10,
                      carbs: (carbs * 10).round() / 10,
                      fat: (fat * 10).round() / 10,
                      consumed: true,
                    ),
                  );
                } catch (_) {
                  if (mounted)
                    setState(() {
                      _saved = false;
                      _error = 'analysis_failed';
                    });
                }
              },
              icon: const Icon(Icons.check),
              label: Text(
                _saved
                    ? t('Saved', 'Mentve', 'Salvat')
                    : '${AppStrings.t(lang, 'add_to_today')} ($date)',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
