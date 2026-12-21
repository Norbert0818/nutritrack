import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/photo_ai_usage.dart';
import '../services/photo_ai_service.dart';
import 'app_providers.dart';
import 'auth_providers.dart';

final photoAiUsageProvider = FutureProvider.autoDispose<PhotoAiUsage>((
    ref,
    ) async {
  if (ref.watch(currentAccountProvider) == null)
    throw const PhotoAiFailure('login_required');
  return ref.watch(photoAiServiceProvider).getUsage();
});
