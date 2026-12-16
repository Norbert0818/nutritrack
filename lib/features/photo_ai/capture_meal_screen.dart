import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/account_strings.dart';
import '../../data/local/auth_providers.dart';
import '../../data/services/meal_camera.dart';

final mealCameraProvider = Provider<MealCamera Function()>(
      (ref) =>
      () => DeviceMealCamera(),
);

class CaptureMealScreen extends ConsumerStatefulWidget {
  final String lang;
  const CaptureMealScreen({super.key, required this.lang});
  @override
  ConsumerState<CaptureMealScreen> createState() => _CaptureMealScreenState();
}

class _CaptureMealScreenState extends ConsumerState<CaptureMealScreen>
    with WidgetsBindingObserver {
  MealCamera? _camera;
  MealPhoto? _photo;
  late final String? _owner;
  bool _ready = false, _taking = false;
  String? _error;
  int _generation = 0;
  bool get _allowed =>
      _owner != null && ref.read(currentAccountProvider)?.id == _owner;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _owner = ref.read(currentAccountProvider)?.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _open();
    });
  }

  Future<void> _open() async {
    if (!_allowed || _camera != null) return;
    final generation = ++_generation, camera = ref.read(mealCameraProvider)();
    _camera = camera;
    try {
      await camera.initialize();
      if (!mounted || generation != _generation || !_allowed) {
        await camera.dispose();
        return;
      }
      setState(() {
        _ready = true;
        _error = null;
      });
    } catch (_) {
      await camera.dispose();
      if (mounted && generation == _generation)
        setState(() {
          _camera = null;
          _error = 'camera_failed';
        });
    }
  }

  Future<void> _capture() async {
    if (!_allowed || !_ready || _taking || _camera == null) return;
    final camera = _camera!, generation = ++_generation;
    // Hide the moving preview on this frame. Pause only after the capture has
    // completed: pausing before takePicture can stall native capture pipelines.
    setState(() {
      _taking = true;
      _error = null;
    });
    try {
      final photo = await camera.takePicture();
      if (!mounted || generation != _generation || !_allowed) return;
      setState(() => _photo = photo);
      try {
        await camera.pausePreview();
      } catch (_) {
        /* Still image already replaces the preview. */
      }
    } catch (_) {
      if (mounted && generation == _generation)
        setState(() => _error = 'camera_failed');
    } finally {
      if (mounted && generation == _generation) setState(() => _taking = false);
    }
  }

  Future<void> _retake() async {
    if (!_allowed || _taking) return;
    try {
      await _camera?.resumePreview();
      if (mounted && _allowed) setState(() => _photo = null);
    } catch (_) {
      if (mounted) setState(() => _error = 'camera_failed');
    }
  }

  void _stop() {
    _generation++;
    final camera = _camera;
    _camera = null;
    _photo = null;
    _ready = false;
    _taking = false;
    if (camera != null) unawaited(camera.dispose());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _stop();
      if (mounted) setState(() {});
    }
    if (state == AppLifecycleState.resumed && mounted && _allowed) _open();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String hu, String ro) =>
        accountText(widget.lang, en, hu, ro);
    ref.listen<String?>(
      currentAccountProvider.select((account) => account?.id),
          (_, owner) {
        if (owner != _owner) {
          _stop();
          if (mounted) setState(() {});
        }
      },
    );
    final allowed = _allowed;
    return Scaffold(
      appBar: AppBar(
        title: Text(t('Meal photo', 'Étel fotózása', 'Fotografia mesei')),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ColoredBox(
                color: Colors.black,
                child: SizedBox.expand(
                  child: !allowed
                      ? Center(
                    child: Text(
                      t(
                        'Sign in to take a meal photo.',
                        'Az ételfotózáshoz jelentkezz be.',
                        'Autentifică-te pentru a fotografia masa.',
                      ),
                    ),
                  )
                      : _photo != null
                      ? Image.memory(
                    _photo!.bytes,
                    key: const Key('frozen-photo'),
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                  )
                      : _taking
                      ? Center(
                    key: const Key('capture-in-progress'),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.camera_alt, size: 52),
                        const SizedBox(height: 12),
                        Text(
                          t(
                            'Capturing photo…',
                            'Fotó rögzítése…',
                            'Se capturează fotografia…',
                          ),
                        ),
                      ],
                    ),
                  )
                      : _error != null
                      ? Center(
                    child: Text(
                      t(
                        'Camera unavailable. Check camera permission.',
                        'A kamera nem elérhető. Ellenőrizd a kameraengedélyt.',
                        'Camera nu este disponibilă. Verifică permisiunea.',
                      ),
                    ),
                  )
                      : _ready
                      ? Center(child: _camera!.preview())
                      : const Center(child: CircularProgressIndicator()),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: _photo != null
                  ? Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: _taking || !allowed ? null : _retake,
                    child: Text(
                      t('Retake', 'Újrafotózom', 'Refă fotografia'),
                    ),
                  ),
                  FilledButton.icon(
                    icon: const Icon(Icons.check),
                    onPressed: _taking || !allowed
                        ? null
                        : () => Navigator.pop(context, _photo),
                    label: Text(
                      t(
                        'Use photo',
                        'Kép használata',
                        'Folosește fotografia',
                      ),
                    ),
                  ),
                ],
              )
                  : _error != null
                  ? TextButton(
                onPressed: allowed ? _open : null,
                child: Text(t('Try again', 'Újra', 'Reîncearcă')),
              )
                  : FilledButton.icon(
                key: const Key('camera-shutter'),
                onPressed: !allowed || !_ready || _taking
                    ? null
                    : _capture,
                icon: const Icon(Icons.camera_alt),
                label: Text(t('Take photo', 'Fotózás', 'Fotografiază')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
