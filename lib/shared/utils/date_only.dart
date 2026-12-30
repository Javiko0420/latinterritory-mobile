/// Serializes a calendar date (such as a birthday) as UTC midnight.
///
/// Converting with `toUtc()` instead would send the previous day from any
/// zone ahead of UTC, like Australia.
String dateOnlyToIso(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).toIso8601String();
