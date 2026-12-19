/// Ordering hours for one branch, in Saudi time (UTC+3 all year).
///
/// Stored in the `weekly_hours` column of `branches` as
/// `{"mon": {"open": "14:00", "close": "03:00"}, "fri": null, ...}`.
/// A missing or null day is closed all day. A closing time earlier than the
/// opening time runs past midnight into the next day, and the same opening
/// and closing time means open all day. The database uses the same rules
/// (`public.branch_is_open`) and refuses orders when a branch is closed.
library;

/// Saudi Arabia has no daylight saving time.
const Duration saudiUtcOffset = Duration(hours: 3);

/// The Saudi wall clock time for [moment], as a UTC [DateTime] whose fields
/// read like the clock in Hail.
DateTime saudiWallClock(DateTime moment) => moment.toUtc().add(saudiUtcOffset);

/// Day keys in the order of [DateTime.weekday] (Monday is 1).
const List<String> weekdayKeys = [
  'mon',
  'tue',
  'wed',
  'thu',
  'fri',
  'sat',
  'sun',
];

/// The days in the order a Saudi week is shown, Sunday first.
const List<String> saudiWeekOrder = [
  'sun',
  'mon',
  'tue',
  'wed',
  'thu',
  'fri',
  'sat',
];

/// A time of day in minutes after midnight.
class TimeOfDayMinutes implements Comparable<TimeOfDayMinutes> {
  const TimeOfDayMinutes(this.minutes);

  const TimeOfDayMinutes.hm(int hour, int minute)
    : minutes = hour * 60 + minute;

  /// Reads "14:30". Returns null for anything else.
  static TimeOfDayMinutes? tryParse(Object? value) {
    final match = RegExp(
      r'^([01]\d|2[0-3]):([0-5]\d)$',
    ).firstMatch(value?.toString() ?? '');
    if (match == null) return null;
    return TimeOfDayMinutes.hm(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
    );
  }

  final int minutes;

  int get hour => minutes ~/ 60;
  int get minute => minutes % 60;

  /// "14:05", as saved in the database.
  String get storage =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  /// "2:05 PM" or "٢:٠٥ م".
  String label({required bool arabic}) {
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    final text = '$h12:${minute.toString().padLeft(2, '0')}';
    if (!arabic) return '$text ${hour < 12 ? 'AM' : 'PM'}';
    return '${_arabicDigits(text)} ${hour < 12 ? 'ص' : 'م'}';
  }

  @override
  int compareTo(TimeOfDayMinutes other) => minutes.compareTo(other.minutes);

  @override
  bool operator ==(Object other) =>
      other is TimeOfDayMinutes && other.minutes == minutes;

  @override
  int get hashCode => minutes.hashCode;
}

String _arabicDigits(String text) {
  const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return text.replaceAllMapped(
    RegExp(r'\d'),
    (match) => digits[int.parse(match.group(0)!)],
  );
}

/// One day's ordering hours.
class DayHours {
  const DayHours({required this.open, required this.close});

  final TimeOfDayMinutes open;
  final TimeOfDayMinutes close;

  bool get isAllDay => open == close;
  bool get runsPastMidnight => close.minutes < open.minutes;

  /// Whether these hours cover [minute] of their own day.
  bool coversSameDay(int minute) {
    if (isAllDay) return true;
    if (runsPastMidnight) return minute >= open.minutes;
    return minute >= open.minutes && minute < close.minutes;
  }

  /// Whether these hours, from the day before, still cover [minute] after
  /// midnight.
  bool coversNextDay(int minute) => runsPastMidnight && minute < close.minutes;

  Map<String, String> toMap() => {'open': open.storage, 'close': close.storage};

  static DayHours? fromMap(Object? value) {
    if (value is! Map) return null;
    final open = TimeOfDayMinutes.tryParse(value['open']);
    final close = TimeOfDayMinutes.tryParse(value['close']);
    if (open == null || close == null) return null;
    return DayHours(open: open, close: close);
  }

  String label({required bool arabic}) {
    if (isAllDay) return arabic ? 'طوال اليوم' : 'Open 24 hours';
    return '${open.label(arabic: arabic)} - ${close.label(arabic: arabic)}';
  }
}

/// The hours a branch takes orders on each day of the week.
class WeeklyHours {
  const WeeklyHours(this.days);

  /// The same hours every day.
  factory WeeklyHours.everyDay(DayHours hours) =>
      WeeklyHours({for (final key in weekdayKeys) key: hours});

  /// Keyed by [weekdayKeys]. A missing day is closed.
  final Map<String, DayHours> days;

  DayHours? operator [](String key) => days[key];

  static WeeklyHours? fromJson(Object? value) {
    if (value is! Map) return null;
    final days = <String, DayHours>{};
    for (final key in weekdayKeys) {
      final hours = DayHours.fromMap(value[key]);
      if (hours != null) days[key] = hours;
    }
    return WeeklyHours(days);
  }

  /// Every day is listed, with null for a closed day.
  Map<String, Object?> toJson() => {
    for (final key in weekdayKeys) key: days[key]?.toMap(),
  };

  bool get isClosedEveryDay => days.isEmpty;

  /// Whether the branch takes orders at [moment].
  bool isOpenAt(DateTime moment) {
    final local = saudiWallClock(moment);
    final minute = local.hour * 60 + local.minute;
    final today = days[weekdayKeys[local.weekday - 1]];
    if (today != null && today.coversSameDay(minute)) return true;
    final yesterday = days[weekdayKeys[(local.weekday + 5) % 7]];
    return yesterday != null && yesterday.coversNextDay(minute);
  }

  /// When the branch next opens after [moment], as a Saudi wall clock time,
  /// or null when it never opens. Looks a week ahead.
  DateTime? nextOpening(DateTime moment) {
    if (isClosedEveryDay) return null;
    final local = saudiWallClock(moment);
    final midnight = DateTime.utc(local.year, local.month, local.day);
    for (var offset = 0; offset <= 7; offset++) {
      final day = midnight.add(Duration(days: offset));
      final hours = days[weekdayKeys[day.weekday - 1]];
      if (hours == null) continue;
      final opening = day.add(Duration(minutes: hours.open.minutes));
      if (opening.isAfter(local)) return opening;
    }
    return null;
  }
}

/// Text for when a closed branch opens again, such as "today at 2:00 PM".
String nextOpeningLabel(
  DateTime opening,
  DateTime now, {
  required bool arabic,
}) {
  final local = saudiWallClock(now);
  final today = DateTime.utc(local.year, local.month, local.day);
  final day = DateTime.utc(opening.year, opening.month, opening.day);
  final time = TimeOfDayMinutes.hm(
    opening.hour,
    opening.minute,
  ).label(arabic: arabic);
  final days = day.difference(today).inDays;
  if (days == 0) return arabic ? 'اليوم الساعة $time' : 'today at $time';
  if (days == 1) return arabic ? 'غدًا الساعة $time' : 'tomorrow at $time';
  final name = weekdayName(weekdayKeys[day.weekday - 1], arabic: arabic);
  return arabic ? '$name الساعة $time' : '$name at $time';
}

String weekdayName(String key, {required bool arabic}) {
  const english = {
    'mon': 'Monday',
    'tue': 'Tuesday',
    'wed': 'Wednesday',
    'thu': 'Thursday',
    'fri': 'Friday',
    'sat': 'Saturday',
    'sun': 'Sunday',
  };
  const arabicNames = {
    'mon': 'الاثنين',
    'tue': 'الثلاثاء',
    'wed': 'الأربعاء',
    'thu': 'الخميس',
    'fri': 'الجمعة',
    'sat': 'السبت',
    'sun': 'الأحد',
  };
  return (arabic ? arabicNames : english)[key] ?? key;
}

const List<String> _englishMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const List<String> _arabicMonths = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

/// The Saudi clock time of [moment], such as "3:05 PM".
String formatSaudiTime(DateTime moment, {required bool arabic}) {
  final local = saudiWallClock(moment);
  return TimeOfDayMinutes.hm(local.hour, local.minute).label(arabic: arabic);
}

/// The Saudi date of [moment], such as "19 Dec".
String formatSaudiDate(DateTime moment, {required bool arabic}) {
  final local = saudiWallClock(moment);
  final month = (arabic ? _arabicMonths : _englishMonths)[local.month - 1];
  return arabic
      ? '${_arabicDigits('${local.day}')} $month'
      : '${local.day} $month';
}

/// Such as "19 Dec, 3:05 PM".
String formatSaudiDateTime(DateTime moment, {required bool arabic}) =>
    '${formatSaudiDate(moment, arabic: arabic)}${arabic ? '، ' : ', '}'
    '${formatSaudiTime(moment, arabic: arabic)}';
