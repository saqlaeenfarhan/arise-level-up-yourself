/// Pure date-key utilities using local calendar dates (`YYYY-MM-DD`).
class SystemDateUtils {
  SystemDateUtils._();

  static DateTime dateOnly(DateTime dt) {
    final local = dt.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  static String toDateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime parseDateKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) {
      throw FormatException('Invalid date key: $key');
    }
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  static DateTime addDays(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  static int daysBetween(DateTime from, DateTime to) {
    final a = DateTime.utc(from.year, from.month, from.day);
    final b = DateTime.utc(to.year, to.month, to.day);
    return b.difference(a).inDays;
  }

  /// Bitmask for DateTime.weekday (1 = Mon .. 7 = Sun).
  static int weekdayBit(int weekday) => 1 << (weekday - 1);

  static const int allWeekdaysMask = 0x7F; // Mon..Sun

  static List<int> maskToWeekdays(int mask) {
    final days = <int>[];
    for (var day = 1; day <= 7; day++) {
      if ((mask & weekdayBit(day)) != 0) {
        days.add(day);
      }
    }
    return days;
  }

  static int weekdaysToMask(Iterable<int> weekdays) {
    var mask = 0;
    for (final day in weekdays) {
      if (day >= 1 && day <= 7) {
        mask |= weekdayBit(day);
      }
    }
    return mask;
  }

  static String weekdayShortLabel(int weekday) {
    const labels = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    return labels[(weekday - 1).clamp(0, 6)];
  }
}
