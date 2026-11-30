import 'dart:math' as math;

enum PrayerName { fajr, sunrise, dhuhr, asr, maghrib, isha }

class PrayerCity {
  final String id;
  final String nameAr;
  final String nameEn;
  final double lat;
  final double lng;
  final double tzOffsetHours;

  const PrayerCity({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.lat,
    required this.lng,
    required this.tzOffsetHours,
  });
}

/// Offline astronomical prayer times calculator (Egyptian General Authority of Survey:
/// Fajr 19.5°, Isha 17.5°, Shafi Asr factor 1).
class PrayerTimesCalculator {
  static const List<PrayerCity> cities = [
    PrayerCity(id: 'cairo', nameAr: 'القاهرة', nameEn: 'Cairo', lat: 30.0444, lng: 31.2357, tzOffsetHours: 2.0),
    PrayerCity(id: 'alex', nameAr: 'الإسكندرية', nameEn: 'Alexandria', lat: 31.2001, lng: 29.9187, tzOffsetHours: 2.0),
    PrayerCity(id: 'makkah', nameAr: 'مكة المكرمة', nameEn: 'Makkah', lat: 21.4225, lng: 39.8262, tzOffsetHours: 3.0),
    PrayerCity(id: 'riyadh', nameAr: 'الرياض', nameEn: 'Riyadh', lat: 24.7136, lng: 46.6753, tzOffsetHours: 3.0),
    PrayerCity(id: 'dubai', nameAr: 'دبي', nameEn: 'Dubai', lat: 25.2048, lng: 55.2708, tzOffsetHours: 4.0),
    PrayerCity(id: 'amman', nameAr: 'عمّان', nameEn: 'Amman', lat: 31.9454, lng: 35.9284, tzOffsetHours: 3.0),
  ];

  static String labelAr(PrayerName p) {
    switch (p) {
      case PrayerName.fajr:
        return 'الفجر';
      case PrayerName.sunrise:
        return 'الشروق';
      case PrayerName.dhuhr:
        return 'الظهر';
      case PrayerName.asr:
        return 'العصر';
      case PrayerName.maghrib:
        return 'المغرب';
      case PrayerName.isha:
        return 'العشاء';
    }
  }

  static String labelEn(PrayerName p) {
    switch (p) {
      case PrayerName.fajr:
        return 'Fajr';
      case PrayerName.sunrise:
        return 'Sunrise';
      case PrayerName.dhuhr:
        return 'Dhuhr';
      case PrayerName.asr:
        return 'Asr';
      case PrayerName.maghrib:
        return 'Maghrib';
      case PrayerName.isha:
        return 'Isha';
    }
  }

  static Map<PrayerName, DateTime> computeForDate(
    DateTime localDate, {
    PrayerCity? city,
  }) {
    final c = city ?? cities.first;
    final tz = localDate.timeZoneOffset.inMinutes / 60.0;
    final effectiveTz = city == null ? tz : c.tzOffsetHours;

    final jd = _julianDate(localDate.year, localDate.month, localDate.day) -
        c.lng / (15.0 * 24.0);
    final d = jd - 2451545.0;

    final g = _fixAngle(357.529 + 0.98560028 * d);
    final q = _fixAngle(280.459 + 0.98564736 * d);
    final l = _fixAngle(q + 1.915 * _dsin(g) + 0.020 * _dsin(2 * g));
    final e = 23.439 - 0.00000036 * d;

    final ra = _darctan2(_dcos(e) * _dsin(l), _dcos(l)) / 15.0;
    final decl = _darcsin(_dsin(e) * _dsin(l));
    final eqT = q / 15.0 - _fixHour(ra);

    final dhuhrHours = _fixHour(12.0 + effectiveTz - c.lng / 15.0 - eqT);

    double hourAngle(double angleDeg) {
      final num = -_dsin(angleDeg) - _dsin(c.lat) * _dsin(decl);
      final den = _dcos(c.lat) * _dcos(decl);
      final ratio = (num / den).clamp(-1.0, 1.0);
      return _darccos(ratio) / 15.0;
    }

    final fajrHours = dhuhrHours - hourAngle(19.5);
    final sunriseHours = dhuhrHours - hourAngle(0.833);
    final maghribHours = dhuhrHours + hourAngle(0.833);
    final ishaHours = dhuhrHours + hourAngle(17.5);

    // Asr (Shafi: shadow factor 1)
    final asrAngle = -_darccot(1.0 + _dtan((c.lat - decl).abs()));
    final asrHours = dhuhrHours + hourAngle(asrAngle);

    DateTime toDt(double hours) {
      final fixed = _fixHour(hours);
      final h = fixed.floor();
      final m = ((fixed - h) * 60.0).round().clamp(0, 59);
      return DateTime(localDate.year, localDate.month, localDate.day, h, m);
    }

    return {
      PrayerName.fajr: toDt(fajrHours),
      PrayerName.sunrise: toDt(sunriseHours),
      PrayerName.dhuhr: toDt(dhuhrHours),
      PrayerName.asr: toDt(asrHours),
      PrayerName.maghrib: toDt(maghribHours),
      PrayerName.isha: toDt(ishaHours),
    };
  }

  static double _julianDate(int y, int m, int d) {
    if (m <= 2) {
      y -= 1;
      m += 12;
    }
    final a = (y / 100.0).floor();
    final b = 2 - a + (a / 4.0).floor();
    return (365.25 * (y + 4716)).floor() +
        (30.6001 * (m + 1)).floor() +
        d +
        b -
        1524.5;
  }

  static double _dtr(double deg) => deg * math.pi / 180.0;
  static double _rtd(double rad) => rad * 180.0 / math.pi;
  static double _dsin(double deg) => math.sin(_dtr(deg));
  static double _dcos(double deg) => math.cos(_dtr(deg));
  static double _dtan(double deg) => math.tan(_dtr(deg));
  static double _darcsin(double x) => _rtd(math.asin(x));
  static double _darccos(double x) => _rtd(math.acos(x));
  static double _darctan2(double y, double x) => _rtd(math.atan2(y, x));
  static double _darccot(double x) => _rtd(math.atan2(1.0, x));
  static double _fixAngle(double a) => a - 360.0 * (a / 360.0).floor();
  static double _fixHour(double h) => h - 24.0 * (h / 24.0).floor();
}
