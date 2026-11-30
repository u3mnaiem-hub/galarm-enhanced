/// Lightweight offline Hijri (Islamic) calendar converter (Kuwaiti algorithm).
class HijriDate {
  final int year;
  final int month; // 1..12
  final int day; // 1..30

  const HijriDate(this.year, this.month, this.day);

  static const List<String> monthsAr = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  static const List<String> monthsEn = [
    'Muharram',
    'Safar',
    'Rabi I',
    'Rabi II',
    'Jumada I',
    'Jumada II',
    'Rajab',
    'Shaban',
    'Ramadan',
    'Shawwal',
    'Dhul-Qadah',
    'Dhul-Hijjah',
  ];

  String formatAr() => '$day ${monthsAr[(month - 1).clamp(0, 11)]} $year هـ';
  String formatEn() => '$day ${monthsEn[(month - 1).clamp(0, 11)]} $year AH';

  /// Converts a Gregorian [date] to [HijriDate].
  static HijriDate fromGregorian(DateTime date) {
    final jd = _gregorianToJdn(date.year, date.month, date.day);
    return _jdnToHijri(jd);
  }

  /// Finds the next Gregorian date on or after [fromLocal] matching [hijriDay]
  /// (and optionally [hijriMonth]; if null, matches any upcoming Hijri month).
  static DateTime nextGregorianForHijri({
    required int hijriDay,
    int? hijriMonth,
    DateTime? fromLocal,
  }) {
    final base = fromLocal ?? DateTime.now();
    var cursor = DateTime(base.year, base.month, base.day);
    for (int i = 0; i < 380; i++) {
      final h = fromGregorian(cursor);
      if (h.day == hijriDay && (hijriMonth == null || h.month == hijriMonth)) {
        return cursor;
      }
      cursor = cursor.add(const Duration(days: 1));
    }
    return cursor;
  }

  static int _gregorianToJdn(int year, int month, int day) {
    final a = (14 - month) ~/ 12;
    final y = year + 4800 - a;
    final m = month + 12 * a - 3;
    return day +
        ((153 * m + 2) ~/ 5) +
        365 * y +
        (y ~/ 4) -
        (y ~/ 100) +
        (y ~/ 400) -
        32045;
  }

  static HijriDate _jdnToHijri(int jd) {
    var l = jd - 1948440 + 10632;
    final n = (l - 1) ~/ 10631;
    l = l - 10631 * n + 354;
    final j = ((10985 - l) ~/ 5316) * ((50 * l) ~/ 17719) +
        (l ~/ 5670) * ((43 * l) ~/ 15238);
    l = l -
        ((30 - j) ~/ 15) * ((17719 * j) ~/ 50) -
        (j ~/ 16) * ((15238 * j) ~/ 43) +
        29;
    final month = (24 * l) ~/ 709;
    final day = l - (709 * month) ~/ 24;
    final year = 30 * n + j - 30;
    return HijriDate(year, month.clamp(1, 12), day.clamp(1, 30));
  }
}
