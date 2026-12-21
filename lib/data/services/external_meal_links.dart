import 'package:app_links/app_links.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/external_meal.dart';

class ExternalMealLinkSource {
  Future<Uri?> initial() => AppLinks().getInitialLink();
  Stream<Uri> get stream => AppLinks().uriLinkStream;
}

final externalMealLinkSourceProvider = Provider(
      (ref) => ExternalMealLinkSource(),
);

/// A currently open import screen keeps its date, slot and replacement context.
/// No diary identifiers or account information are embedded in public links.
class ExternalMealInbox {
  bool Function(ExternalMeal)? receive;
}

final externalMealInboxProvider = Provider((ref) => ExternalMealInbox());
