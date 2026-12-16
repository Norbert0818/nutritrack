import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/catalogue_offer.dart';

class CatalogueDownload {
  final List<CatalogueOffer> offers;
  final List<CatalogueStatus> sources;
  const CatalogueDownload(this.offers, this.sources);
}

class CatalogueService {
  final SupabaseClient client;
  const CatalogueService(this.client);

  // Reads the shared snapshot. Phones never scrape a shop or trigger a worker.
  Future<CatalogueDownload> download() async {
    final rows = await client
        .from('catalogue_sources')
        .select(
      'id,store,status,checked_at,changed_at,source_url,message,offers',
    )
        .timeout(const Duration(seconds: 20));
    final offers = <CatalogueOffer>[];
    final sources = <CatalogueStatus>[];
    for (final row in rows) {
      sources.add(CatalogueStatus.fromJson(row));
      for (final raw in row['offers'] as List? ?? []) {
        offers.add(CatalogueOffer.fromJson(Map<String, dynamic>.from(raw)));
      }
    }
    return CatalogueDownload(offers, sources);
  }
}
