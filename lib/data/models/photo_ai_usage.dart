class PhotoAiUsage {
  final int dayUsed, dayLimit, monthUsed, monthLimit;
  final bool allowed;
  final String? blockedReason;
  final DateTime serverNow, dayResetAt, monthResetAt;
  final DateTime? retryAt;
  const PhotoAiUsage({
    required this.dayUsed,
    required this.dayLimit,
    required this.monthUsed,
    required this.monthLimit,
    required this.allowed,
    required this.serverNow,
    required this.dayResetAt,
    required this.monthResetAt,
    this.blockedReason,
    this.retryAt,
  });
  int get dayRemaining => (dayLimit - dayUsed).clamp(0, dayLimit);
  int get monthRemaining => (monthLimit - monthUsed).clamp(0, monthLimit);
  factory PhotoAiUsage.fromJson(Map<String, dynamic> json) {
    int number(String key) {
      final value = json[key];
      if (value is! int || value < 0)
        throw const FormatException('Invalid usage count');
      return value;
    }

    DateTime date(String key) {
      final value = json[key];
      final parsed = value is String ? DateTime.tryParse(value) : null;
      if (parsed == null) throw const FormatException('Invalid usage period');
      return parsed.toUtc();
    }

    if (json['allowed'] is! bool ||
        (json['blockedReason'] != null && json['blockedReason'] is! String))
      throw const FormatException('Invalid usage state');
    return PhotoAiUsage(
      dayUsed: number('dayUsed'),
      dayLimit: number('dayLimit'),
      monthUsed: number('monthUsed'),
      monthLimit: number('monthLimit'),
      allowed: json['allowed'] as bool,
      blockedReason: json['blockedReason'] as String?,
      serverNow: date('serverNow'),
      dayResetAt: date('dayResetAt'),
      monthResetAt: date('monthResetAt'),
      retryAt: json['retryAt'] == null ? null : date('retryAt'),
    );
  }
}
