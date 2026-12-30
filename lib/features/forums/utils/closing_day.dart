import 'package:latinterritory/features/forums/data/models/forum_models.dart';

/// Forums that closed on the same Brisbane day.
class ClosingDay {
  ClosingDay({required this.day, required this.daysAgo});

  /// Brisbane calendar day, stored as midnight UTC. Format it as is.
  final DateTime day;
  final int daysAgo;
  final List<Forum> forums = [];
}

/// Daily forums open and close on Brisbane time, which is UTC+10 all year.
DateTime _brisbaneDay(DateTime date) {
  final local = date.toUtc().add(const Duration(hours: 10));
  return DateTime.utc(local.year, local.month, local.day);
}

/// Groups [forums] by the day they closed, keeping their order.
List<ClosingDay> groupByClosingDay(List<Forum> forums, {required DateTime now}) {
  final today = _brisbaneDay(now);
  final groups = <DateTime, ClosingDay>{};
  for (final forum in forums) {
    final day = _brisbaneDay(forum.endDate);
    groups
        .putIfAbsent(day, () => ClosingDay(day: day, daysAgo: today.difference(day).inDays))
        .forums
        .add(forum);
  }
  return groups.values.toList();
}
