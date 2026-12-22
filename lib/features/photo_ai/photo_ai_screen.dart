import 'external_ai_screen.dart';
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/l10n/account_strings.dart';
import '../../core/l10n/photo_strings.dart';
import '../../core/ui/motion.dart';
import '../../data/local/app_providers.dart';
import '../../data/local/auth_providers.dart';
import '../../data/local/photo_usage_provider.dart';
import '../../data/models/models.dart';
import '../../data/models/meal_analysis.dart';
import '../../data/services/photo_ai_service.dart';
import '../../data/services/meal_camera.dart';
import '../auth/auth_screen.dart';
import 'capture_meal_screen.dart';
import 'meal_analysis_editor.dart';
import 'photo_ai_usage_card.dart';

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
  final String? date;
  final String initialSlot;
  final DailyLogEntry? replacing;
  final bool closeAfterSave;
  const PhotoAiScreen({
    super.key,
    this.date,
    this.initialSlot = 'lunch',
    this.replacing,
    this.closeAfterSave = false,
  });
  @override
  ConsumerState<PhotoAiScreen> createState() => _PhotoAiScreenState();
}

class _PhotoAiScreenState extends ConsumerState<PhotoAiScreen> {
  final _hint = TextEditingController();
  final _reviewKey = GlobalKey();
  MealPhoto? _photo;
  MealAnalysis? _result;
  String _plate = 'medium';
  String? _analysisDate, _analysisOwner;
  bool _loading = false;
  bool _checkingConnection = false;
  String? _error, _errorReference, _connectionNotice;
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
    _analysisDate = null;
    _analysisOwner = null;
    _error = null;
    _errorReference = null;
    _connectionNotice = null;
    _checkingConnection = false;
    _hint.clear();
  }

  Future<void> _pick(bool camera) async {
    final owner = ref.read(currentAccountProvider)?.id;
    if (owner == null || _loading || _checkingConnection) return;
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
          _errorReference = null;
          _analysisDate = null;
          _analysisOwner = null;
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
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      // Consume the selection before starting the request. Even a failed
      // attempt needs a new camera/gallery selection, never a repeated tap.
      _photo = null;
      _error = null;
      _errorReference = null;
      _connectionNotice = null;
      _result = null;
      _analysisDate = widget.date ?? ref.read(selectedDateProvider);
      _analysisOwner = owner;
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
          ref.read(currentAccountProvider)?.id == owner) {
        setState(() => _result = result);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final reviewContext = _reviewKey.currentContext;
          if (mounted && operation == _operation && reviewContext != null)
            Scrollable.ensureVisible(
              reviewContext,
              alignment: .02,
              duration: motionDuration(context, 300),
              curve: Curves.easeOutCubic,
            );
        });
      }
    } on PhotoAiFailure catch (error) {
      if (mounted && operation == _operation)
        setState(() {
          _error = error.code;
          _errorReference = error.reference;
        });
    } catch (_) {
      if (mounted && operation == _operation)
        setState(() => _error = 'analysis_failed');
    } finally {
      if (mounted && operation == _operation) {
        setState(() => _loading = false);
        ref.invalidate(photoAiUsageProvider);
      }
    }
  }

  Future<void> _checkConnection() async {
    if (_checkingConnection || _loading) return;
    final owner = ref.read(currentAccountProvider)?.id;
    if (owner == null) return;
    final operation = _operation;
    setState(() {
      _checkingConnection = true;
      _error = null;
      _errorReference = null;
      _connectionNotice = null;
    });
    try {
      await ref.read(photoAiServiceProvider).checkConnection();
      if (mounted &&
          operation == _operation &&
          ref.read(currentAccountProvider)?.id == owner) {
        setState(() => _connectionNotice = 'connection_ok');
      }
    } on PhotoAiFailure catch (error) {
      if (mounted &&
          operation == _operation &&
          ref.read(currentAccountProvider)?.id == owner) {
        setState(() {
          _error = error.code;
          _errorReference = error.reference;
        });
      }
    } finally {
      if (mounted && operation == _operation)
        setState(() => _checkingConnection = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang,
        account = ref.watch(currentAccountProvider);
    final selectedDate = ref.watch(selectedDateProvider);
    final usage = account == null
        ? null
        : ref.watch(photoAiUsageProvider).asData?.value;
    final String date = widget.date ?? _analysisDate ?? selectedDate;
    String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
    ref.listen<String?>(currentAccountProvider.select((value) => value?.id), (
        old,
        next,
        ) {
      if (old != next && mounted) setState(_clear);
    });
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.t(lang, 'tab_photo_ai')),
        actions: [
          IconButton(
            key: const Key('photo-external-ai'),
            tooltip: t(
              'Use my own AI chat',
              'Saját AI-csevegés',
              'Propriul chat AI',
            ),
            icon: const Icon(Icons.open_in_new_rounded),
            onPressed: () async {
              final saved = await Navigator.push<bool>(
                context,
                AppPageRoute(
                  builder: (_) => ExternalAiScreen(
                    date: date,
                    initialSlot: widget.initialSlot,
                    replacing: widget.replacing,
                  ),
                ),
              );
              if (saved == true && mounted && widget.closeAfterSave)
                Navigator.pop(context, true);
            },
          ),
        ],
      ),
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
          : SingleChildScrollView(
        key: const Key('photo-scroll'),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PhotoAiUsageCard(compact: true),
            const SizedBox(height: 20),
            Text(
              t(
                'Photograph your meal',
                'Fotózd le az ételt',
                'Fotografiază masa',
              ),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              t(
                'Take a photo or choose one. Review and edit the estimate, then add it to your diary.',
                'Készíts vagy válassz egy képet. Ellenőrizd és javítsd a becslést, majd mentsd a naplóba.',
                'Fă o fotografie sau alege una. Verifică și corectează estimarea, apoi salvează în jurnal.',
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: const Key('photo-camera'),
                  onPressed: _loading || _checkingConnection
                      ? null
                      : () => _pick(true),
                  icon: const Icon(Icons.camera_alt),
                  label: Text(AppStrings.t(lang, 'take_photo')),
                ),
                OutlinedButton.icon(
                  key: const Key('photo-gallery'),
                  onPressed: _loading || _checkingConnection
                      ? null
                      : () => _pick(false),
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
                  height: _result == null ? 200 : 100,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                ),
              ),
            if (_result == null) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final size in ['small', 'medium', 'large'])
                    ChoiceChip(
                      label: Text(AppStrings.t(lang, 'plate_$size')),
                      selected: _plate == size,
                      onSelected: _loading
                          ? null
                          : (_) => setState(() => _plate = size),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _hint,
                enabled: !_loading,
                maxLength: 1000,
                minLines: 1,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: AppStrings.t(lang, 'hint_placeholder'),
                  border: const OutlineInputBorder(),
                ),
              ),
              FilledButton(
                key: const Key('analyze-photo'),
                onPressed:
                _photo == null ||
                    _loading ||
                    _checkingConnection ||
                    usage?.allowed != true
                    ? null
                    : _analyze,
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
            ] else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  t(
                    'Analysis complete. Review the result below. Select a new photo for another analysis.',
                    'Az elemzés elkészült. Ellenőrizd az eredményt alább. Új elemzéshez készíts vagy válassz új képet.',
                    'Analiza este gata. Verifică rezultatul de mai jos. Pentru altă analiză, fă sau selectează o fotografie nouă.',
                  ),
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
            if (_errorReference != null)
              SelectableText(
                '${t('Reference', 'Hibakód', 'Referință')}: $_errorReference',
                key: const Key('photo-ai-error-reference'),
              ),
            OutlinedButton.icon(
              key: const Key('check-ai-server'),
              onPressed: _loading || _checkingConnection
                  ? null
                  : _checkConnection,
              icon: const Icon(Icons.network_check),
              label: Text(
                _checkingConnection
                    ? t('Checking…', 'Ellenőrzés…', 'Se verifică…')
                    : t(
                  'Check AI server',
                  'AI-szerver ellenőrzése',
                  'Verifică serverul AI',
                ),
              ),
            ),
            if (_connectionNotice != null)
              Text(photoMessage(lang, _connectionNotice!)),
            if (_result != null)
              AppReveal(
                child: MealAnalysisEditor(
                  key: _reviewKey,
                  initial: _result!,
                  lang: lang,
                  date: date,
                  initialSlot: widget.initialSlot,
                  onSave: (result, slot) => _save(result, slot, date),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _save(MealAnalysis result, String slot, String date) async {
    final owner = ref.read(currentAccountProvider)?.id;
    if (owner == null || owner != _analysisOwner)
      throw const PhotoAiFailure('login_required');
    final operation = _operation;
    final notifier = ref.read(dailyLogsProvider.notifier);
    final entry = DailyLogEntry(
      id: widget.replacing?.id ?? const Uuid().v4(),
      logDate: date,
      mealSlot: slot,
      source: 'photo_ai',
      title: result.title,
      calories: result.calories,
      protein: result.protein,
      carbs: result.carbs,
      fat: result.fat,
      consumed: true,
    );
    if (widget.replacing == null) {
      await notifier.addEntry(entry);
    } else {
      await notifier.replaceEntry(entry.id, entry);
    }
    if (!mounted ||
        operation != _operation ||
        ref.read(currentAccountProvider)?.id != owner)
      return;
    if (widget.closeAfterSave) Navigator.of(context).pop(true);
  }
}
