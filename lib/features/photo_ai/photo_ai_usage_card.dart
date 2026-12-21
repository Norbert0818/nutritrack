import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/l10n/account_strings.dart';
import '../../core/l10n/photo_strings.dart';
import '../../core/ui/app_theme.dart';
import '../../core/ui/motion.dart';
import '../../data/local/app_providers.dart';
import '../../data/local/auth_providers.dart';
import '../../data/local/photo_usage_provider.dart';
import '../../data/models/photo_ai_usage.dart';
import '../../data/services/photo_ai_service.dart';

class PhotoAiUsageCard extends ConsumerStatefulWidget {
  final bool compact;
  const PhotoAiUsageCard({super.key, this.compact = false});
  @override
  ConsumerState<PhotoAiUsageCard> createState() => _PhotoAiUsageCardState();
}

class _PhotoAiUsageCardState extends ConsumerState<PhotoAiUsageCard>
    with WidgetsBindingObserver {
  Timer? _reset;
  PhotoAiUsage? _scheduled;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _reset?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        ref.read(currentAccountProvider) != null)
      ref.invalidate(photoAiUsageProvider);
  }

  void schedule(PhotoAiUsage? usage) {
    if (identical(_scheduled, usage)) return;
    _scheduled = usage;
    _reset?.cancel();
    if (usage == null) return;
    final times = [
      usage.dayResetAt,
      usage.monthResetAt,
      if (usage.retryAt != null && usage.retryAt!.isAfter(usage.serverNow))
        usage.retryAt!,
    ];
    times.sort();
    final duration =
        times.first.difference(usage.serverNow) + const Duration(seconds: 1);
    _reset = Timer(
      duration.isNegative ? const Duration(seconds: 1) : duration,
          () {
        if (mounted) ref.invalidate(photoAiUsageProvider);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).lang;
    if (ref.watch(currentAccountProvider) == null) {
      schedule(null);
      return const SizedBox.shrink();
    }
    final usage = ref.watch(photoAiUsageProvider);
    schedule(usage.asData?.value);
    String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
    return Card(
      key: const Key('photo-ai-usage-card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  color: NutriColors.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    t('Your AI allowance', 'AI-kereted', 'Creditul tău AI'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  key: const Key('refresh-ai-usage'),
                  tooltip: t(
                    'Refresh usage',
                    'Keret frissítése',
                    'Actualizează utilizarea',
                  ),
                  onPressed: usage.isLoading
                      ? null
                      : () => ref.invalidate(photoAiUsageProvider),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            usage.when(
              skipLoadingOnRefresh: false,
              loading: () => Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: LinearProgressIndicator(
                  semanticsLabel: t(
                    'Loading allowance',
                    'Keret betöltése',
                    'Se încarcă limita',
                  ),
                ),
              ),
              error: (error, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    photoMessage(
                      lang,
                      error is PhotoAiFailure
                          ? error.code
                          : 'usage_unavailable',
                    ),
                  ),
                  TextButton(
                    onPressed: () => ref.invalidate(photoAiUsageProvider),
                    child: Text(
                      t('Try again', 'Újrapróbálás', 'Încearcă din nou'),
                    ),
                  ),
                  if (error is PhotoAiFailure && error.reference != null)
                    SelectableText(
                      '${t('Reference', 'Hibakód', 'Referință')}: ${error.reference}',
                    ),
                ],
              ),
              data: (u) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, box) {
                      final daily = _meter(
                        context,
                        t('Today', 'Ma', 'Astăzi'),
                        u.dayUsed,
                        u.dayLimit,
                        u.dayRemaining,
                        Icons.wb_sunny_outlined,
                        NutriColors.primary,
                        'daily',
                        lang,
                      );
                      final monthly = _meter(
                        context,
                        t('This month', 'Ebben a hónapban', 'Luna aceasta'),
                        u.monthUsed,
                        u.monthLimit,
                        u.monthRemaining,
                        Icons.calendar_month_outlined,
                        NutriColors.secondary,
                        'monthly',
                        lang,
                      );
                      return box.maxWidth < 320 ||
                          MediaQuery.textScalerOf(context).scale(14) > 18
                          ? Column(
                        children: [
                          daily,
                          const SizedBox(height: 12),
                          monthly,
                        ],
                      )
                          : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: daily),
                          const SizedBox(width: 12),
                          Expanded(child: monthly),
                        ],
                      );
                    },
                  ),
                  if (!widget.compact) ...[
                    const SizedBox(height: 12),
                    Text(
                      t(
                        'One analysis attempt uses one credit. Taking or editing a photo does not use a credit.',
                        'Egy elemzési próbálkozás egy keretet használ. A fotózás, képválasztás és szerkesztés nem fogyaszt belőle.',
                        'O încercare de analiză consumă un credit. Fotografierea, alegerea pozei și editarea nu consumă.',
                      ),
                    ),
                  ],
                  if (!u.allowed && u.blockedReason != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        photoMessage(lang, u.blockedReason!),
                        key: const Key('ai-budget-message'),
                        style: const TextStyle(color: NutriColors.secondary),
                      ),
                    ),
                  if (!widget.compact || !u.allowed) ...[
                    const SizedBox(height: 8),
                    Text(
                      '${t('Daily reset', 'Napi újulás', 'Resetare zilnică')}: ${DateFormat('MM.dd. HH:mm').format(u.dayResetAt.toLocal())}',
                      style: const TextStyle(
                        color: NutriColors.muted,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      '${t('Monthly reset', 'Havi újulás', 'Resetare lunară')}: ${DateFormat('MM.dd. HH:mm').format(u.monthResetAt.toLocal())}',
                      style: const TextStyle(
                        color: NutriColors.muted,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      t(
                        'Resets follow the Google quota; times shown in your local time.',
                        'Az újulás a Google keretéhez igazodik; az időpont helyi időben látszik.',
                        'Resetarea urmează cota Google; orele sunt afișate în ora locală.',
                      ),
                      style: const TextStyle(
                        color: NutriColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _meter(
      BuildContext context,
      String title,
      int used,
      int limit,
      int remaining,
      IconData icon,
      Color color,
      String name,
      String lang,
      ) {
    final fraction = limit <= 0 ? 0.0 : (used / limit).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: NutriColors.raised,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Row(
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 8),
                Expanded(child: Text(title)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '$used / $limit',
            key: Key('ai-$name-count'),
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 8),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: fraction),
            duration: motionDuration(context, 450),
            builder: (context, value, _) => LinearProgressIndicator(
              value: value,
              minHeight: 6,
              color: color,
              borderRadius: BorderRadius.circular(8),
              semanticsLabel: '$title, $used / $limit',
            ),
          ),
          const SizedBox(height: 10),
          Text(
            accountText(
              lang,
              '$remaining left',
              'Még $remaining',
              'Mai ai $remaining',
            ),
            key: Key('ai-$name-remaining'),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
