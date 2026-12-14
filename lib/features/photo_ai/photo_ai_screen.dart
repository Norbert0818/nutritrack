import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../core/l10n/app_strings.dart';
import '../../data/local/app_providers.dart';
import '../../data/models/models.dart';

class PhotoAiScreen extends ConsumerStatefulWidget {
  const PhotoAiScreen({super.key});

  @override
  ConsumerState<PhotoAiScreen> createState() => _PhotoAiScreenState();
}

class _PhotoAiScreenState extends ConsumerState<PhotoAiScreen> {
  final _picker = ImagePicker();
  final _hintCtrl = TextEditingController();

  File? _imageFile;
  String _plateSize = 'medium';
  String _mealSlot = 'lunch';
  double _portionMultiplier = 1.0;
  bool _loading = false;
  Map<String, dynamic>? _result;
  String? _error;

  @override
  void dispose() {
    _hintCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final picked = await _picker.pickImage(source: source);
    if (picked == null) return;
    setState(() {
      _imageFile = File(picked.path);
      _result = null;
      _error = null;
      _portionMultiplier = 1.0;
    });
  }

  Future<void> _analyze() async {
    if (_imageFile == null) return;
    final lang = ref.read(profileProvider).lang;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final data = await ref
          .read(photoAiServiceProvider)
          .analyzeMeal(
        imageFile: _imageFile!,
        plateSize: _plateSize,
        lang: lang,
        userHint: _hintCtrl.text.trim(),
      );
      setState(() => _result = Map<String, dynamic>.from(data as Map));
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openApiKeyDialog() async {
    final box = Hive.box('nutritrack_cache');
    final ctrl = TextEditingController(
      text: (box.get('gemini_api_key') as String?) ?? '',
    );

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Gemini API Key'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            hintText: 'AIzaSy...',
            labelText: 'Google AI Studio API Key',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              await box.put('gemini_api_key', ctrl.text.trim());
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                setState(() {});
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('API key saved')));
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang;
    final selectedDate = ref.watch(selectedDateProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text('${AppStrings.t(lang, 'tab_photo_ai')} ($selectedDate)'),
        actions: [
          IconButton(
            tooltip: 'Gemini API Key',
            icon: const Icon(Icons.key),
            onPressed: _openApiKeyDialog,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _pickImage(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt),
                  label: Text(AppStrings.t(lang, 'take_photo')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library),
                  label: Text(AppStrings.t(lang, 'pick_gallery')),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_imageFile != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.file(_imageFile!, height: 220, fit: BoxFit.cover),
            ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(
                value: 'small',
                label: Text(AppStrings.t(lang, 'plate_small')),
              ),
              ButtonSegment(
                value: 'medium',
                label: Text(AppStrings.t(lang, 'plate_medium')),
              ),
              ButtonSegment(
                value: 'large',
                label: Text(AppStrings.t(lang, 'plate_large')),
              ),
            ],
            selected: {_plateSize},
            onSelectionChanged: (s) => setState(() => _plateSize = s.first),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _hintCtrl,
            decoration: InputDecoration(
              hintText: AppStrings.t(lang, 'hint_placeholder'),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: (_imageFile == null || _loading) ? null : _analyze,
            child: _loading
                ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
                : Text(AppStrings.t(lang, 'analyze_meal')),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Colors.redAccent)),
          ],
          if (_result != null) _buildResultCard(lang, selectedDate),
        ],
      ),
    );
  }

  Widget _buildResultCard(String lang, String selectedDate) {
    final res = _result!;
    final kcal = ((res['total_calories'] as num? ?? 0) * _portionMultiplier)
        .round();
    final protein = (res['total_protein'] as num? ?? 0) * _portionMultiplier;
    final carbs = (res['total_carbs'] as num? ?? 0) * _portionMultiplier;
    final fat = (res['total_fat'] as num? ?? 0) * _portionMultiplier;
    final items = (res['items'] as List? ?? []);

    return Card(
      margin: const EdgeInsets.only(top: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              res['meal_title']?.toString() ?? 'Meal',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              '$kcal kcal • P: ${protein.round()}g | C: ${carbs.round()}g | F: ${fat.round()}g',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [0.75, 1.0, 1.25, 1.5].map((m) {
                return ChoiceChip(
                  label: Text('${m}x'),
                  selected: _portionMultiplier == m,
                  onSelected: (_) => setState(() => _portionMultiplier = m),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['breakfast', 'lunch', 'snack', 'dinner', 'extra']
                    .map((slot) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(AppStrings.t(lang, slot)),
                      selected: _mealSlot == slot,
                      onSelected: (_) => setState(() => _mealSlot = slot),
                    ),
                  );
                })
                    .toList(),
              ),
            ),
            const Divider(height: 20),
            ...items.map((item) {
              final map = Map<String, dynamic>.from(item as Map);
              final g = ((map['grams'] as num? ?? 0) * _portionMultiplier)
                  .round();
              final c = ((map['calories'] as num? ?? 0) * _portionMultiplier)
                  .round();
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text('• ${map['name']} (${g}g) — $c kcal'),
              );
            }),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  ref
                      .read(dailyLogsProvider.notifier)
                      .addEntry(
                    DailyLogEntry(
                      id: const Uuid().v4(),
                      logDate: selectedDate,
                      mealSlot: _mealSlot,
                      source: 'photo_ai',
                      title: res['meal_title']?.toString() ?? 'AI Meal',
                      calories: kcal,
                      protein: double.parse(protein.toStringAsFixed(1)),
                      carbs: double.parse(carbs.toStringAsFixed(1)),
                      fat: double.parse(fat.toStringAsFixed(1)),
                      consumed: true,
                    ),
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '${AppStrings.t(lang, 'add_to_today')} ($selectedDate)',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.check),
                label: Text(
                  '${AppStrings.t(lang, 'add_to_today')} ($selectedDate)',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
