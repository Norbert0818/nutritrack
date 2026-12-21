class GoalSchedule {
  final DateTime targetDate;
  final int days;
  final double requestedPace;
  const GoalSchedule._(this.targetDate, this.days, this.requestedPace);
  double get boundedPace => requestedPace.clamp(-1.0, .5);
  bool get paceLimited => (requestedPace - boundedPace).abs() > .00001;
  static DateTime calendarDay(DateTime d) =>
      DateTime.utc(d.year, d.month, d.day);
  static String dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  factory GoalSchedule.calculate({
    required double currentKg,
    required double targetKg,
    required DateTime targetDate,
    DateTime? today,
  }) {
    final start = calendarDay(today ?? DateTime.now()),
        end = calendarDay(targetDate);
    final days = end.difference(start).inDays;
    if (!currentKg.isFinite ||
        !targetKg.isFinite ||
        currentKg < 30 ||
        targetKg < 30 ||
        currentKg > 350 ||
        targetKg > 350 ||
        days < 1 ||
        days > 1095 ||
        (targetKg - currentKg).abs() < .01)
      throw ArgumentError('goal_schedule');
    return GoalSchedule._(end, days, (targetKg - currentKg) * 7 / days);
  }
}
