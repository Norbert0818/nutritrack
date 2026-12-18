import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'hive_cache.dart';

class AppLanguageNotifier extends StateNotifier<String> {
  static const supported = {'hu', 'en', 'ro'};
  final HiveCache storage;
  Future<void> _writes = Future.value();
  AppLanguageNotifier(this.storage) : super(_initial(storage));

  static String _initial(HiveCache storage) {
    final saved = storage.loadAppLanguage();
    final old = saved ?? storage.loadProfile().lang;
    return supported.contains(old) ? old : 'hu';
  }

  Future<void> setLanguage(String lang) {
    if (!supported.contains(lang)) throw ArgumentError.value(lang, 'lang');
    if (mounted) state = lang;
    // Apply instantly; serialize disk writes so rapid HU/EN/RO taps persist
    // the final choice. No profile recalculation or cloud request is involved.
    final write = _writes
        .catchError((Object _) {})
        .then((_) => storage.saveAppLanguage(lang));
    _writes = write;
    return write;
  }
}
