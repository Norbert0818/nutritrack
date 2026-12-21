import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/config/app_config.dart';
import '../../data/local/auth_providers.dart';
import '../../data/models/external_meal.dart';
import '../../data/services/external_meal_links.dart';
import 'external_ai_screen.dart';

class ExternalMealLinkBridge extends ConsumerStatefulWidget {
  final Widget child;
  final GlobalKey<NavigatorState> navigatorKey;
  final bool enabled;
  const ExternalMealLinkBridge({
    super.key,
    required this.child,
    required this.navigatorKey,
    this.enabled = true,
  });
  @override
  ConsumerState<ExternalMealLinkBridge> createState() =>
      _ExternalMealLinkBridgeState();
}

class _ExternalMealLinkBridgeState
    extends ConsumerState<ExternalMealLinkBridge> {
  StreamSubscription<Uri>? _subscription;
  String? _last;
  DateTime? _lastAt;
  bool _opening = false;
  Uri? _pending;
  int _generation = 0;
  @override
  void initState() {
    super.initState();
    final source = ref.read(externalMealLinkSourceProvider);
    try {
      _subscription = source.stream.listen(_accept, onError: (Object _) {});
    } catch (_) {
      /* Paste remains available when a native plugin is absent. */
    }
    _initial(source);
  }

  Future<void> _initial(ExternalMealLinkSource source) async {
    final generation = _generation;
    try {
      final uri = await source.initial();
      if (mounted && generation == _generation && uri != null) _accept(uri);
    } catch (_) {
      /* Unsupported platform or no native configuration. */
    }
  }

  void _accept(Uri uri) {
    if (!mounted) return;
    ExternalMeal meal;
    try {
      meal = ExternalMeal.fromUri(uri, bridge: AppConfig.externalMealBaseUrl);
    } on FormatException {
      return;
    }
    if (!widget.enabled) {
      _pending = uri;
      return;
    }
    final key = '${meal.appUri}', now = DateTime.now();
    if (_opening ||
        (_last == key &&
            _lastAt != null &&
            now.difference(_lastAt!) < const Duration(seconds: 2)))
      return;
    _last = key;
    _lastAt = now;
    final generation = _generation;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || generation != _generation) return;
      if (!widget.enabled) {
        _pending = uri;
        return;
      }
      if (ref.read(externalMealInboxProvider).receive?.call(meal) == true)
        return;
      final navigator = widget.navigatorKey.currentState;
      if (navigator == null || _opening) return;
      _opening = true;
      try {
        await navigator.push<bool>(
          MaterialPageRoute(
            builder: (_) => ExternalAiScreen(initialMeal: meal),
          ),
        );
      } finally {
        _opening = false;
      }
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  void didUpdateWidget(covariant ExternalMealLinkBridge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled && _pending != null) {
      final pending = _pending!;
      _pending = null;
      _last = null;
      _accept(pending);
    }
  }

  @override
  void dispose() {
    _generation++;
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(currentAccountProvider.select((a) => a?.id), (
        old,
        next,
        ) {
      if (old != next) {
        _generation++;
        _last = null;
        _pending = null;
        ref.read(externalMealInboxProvider).receive = null;
      }
    });
    return widget.child;
  }
}
