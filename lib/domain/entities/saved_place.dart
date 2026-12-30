import 'dart:convert';
import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';

class SavedPlace {
  final String id;
  final String name;
  final double lat;
  final double lng;
  final int radiusMeters;
  final DateTime createdAtUtc;

  const SavedPlace({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
    this.radiusMeters = 150,
    required this.createdAtUtc,
  });

  SavedPlace copyWith({
    String? name,
    double? lat,
    double? lng,
    int? radiusMeters,
  }) {
    return SavedPlace(
      id: id,
      name: name ?? this.name,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      radiusMeters: radiusMeters ?? this.radiusMeters,
      createdAtUtc: createdAtUtc,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'lat': lat,
        'lng': lng,
        'radiusMeters': radiusMeters,
        'createdAtUtc': createdAtUtc.toUtc().toIso8601String(),
      };

  factory SavedPlace.fromJson(Map<String, dynamic> json) => SavedPlace(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
        lat: (json['lat'] as num?)?.toDouble() ?? 0.0,
        lng: (json['lng'] as num?)?.toDouble() ?? 0.0,
        radiusMeters: (json['radiusMeters'] as num?)?.toInt() ?? 150,
        createdAtUtc: json['createdAtUtc'] != null
            ? DateTime.tryParse(json['createdAtUtc'] as String)?.toUtc() ??
                DateTime.now().toUtc()
            : DateTime.now().toUtc(),
      );
}

class SavedPlacesService {
  static const String _prefsKey = 'saved_places_json';

  static Future<List<SavedPlace>> loadPlaces() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(SavedPlace.fromJson)
          .where((p) => p.id.isNotEmpty && p.name.trim().isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<void> savePlaces(List<SavedPlace> places) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(places.map((p) => p.toJson()).toList());
    await prefs.setString(_prefsKey, encoded);
  }

  static Future<List<SavedPlace>> upsertPlace(SavedPlace place) async {
    final current = List<SavedPlace>.from(await loadPlaces());
    final idx = current.indexWhere((p) => p.id == place.id);
    if (idx >= 0) {
      current[idx] = place;
    } else {
      current.insert(0, place);
    }
    await savePlaces(current);
    return current;
  }

  static Future<List<SavedPlace>> deletePlace(String id) async {
    final current = List<SavedPlace>.from(await loadPlaces())
      ..removeWhere((p) => p.id == id);
    await savePlaces(current);
    return current;
  }

  /// Normalizes Arabic/English place names for fuzzy voice matching.
  static String normalizeName(String input) {
    var s = input.trim().toLowerCase();
    s = s
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '') // tashkeel
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي');
    if (s.startsWith('ال') && s.length > 3) {
      s = s.substring(2);
    }
    return s.trim();
  }

  /// Finds the best matching saved place mentioned inside [text].
  static SavedPlace? findMatchingPlace(
    String text,
    List<SavedPlace> places,
  ) {
    if (places.isEmpty || text.trim().isEmpty) return null;
    final normText = normalizeName(text);
    final rawLower = text.toLowerCase();

    // Sort longer names first so specific names win over short substrings.
    final sorted = List<SavedPlace>.from(places)
      ..sort((a, b) => b.name.length.compareTo(a.name.length));

    for (final p in sorted) {
      final pRaw = p.name.trim().toLowerCase();
      final pNorm = normalizeName(p.name);
      if (pRaw.isEmpty) continue;
      if (rawLower.contains(pRaw) ||
          (pNorm.length >= 2 && normText.contains(pNorm))) {
        return p;
      }
      // Common Egyptian alias for Work
      if ((pNorm == 'عمل' || pNorm == 'شغل' || pNorm == 'work') &&
          (normText.contains('شغل') ||
              normText.contains('عمل') ||
              normText.contains('مكتب') ||
              normText.contains('work') ||
              normText.contains('office'))) {
        return p;
      }
      // Common alias for Home
      if ((pNorm == 'بيت' || pNorm == 'منزل' || pNorm == 'home') &&
          (normText.contains('بيت') ||
              normText.contains('منزل') ||
              normText.contains('دار') ||
              normText.contains('home') ||
              normText.contains('house'))) {
        return p;
      }
    }
    return null;
  }

  /// Extracts `(lat, lng)` from coordinates, `geo:` URI, or Google Maps URL.
  static (double, double)? parseCoordinatesFromText(String input) {
    final text = input.trim();
    if (text.isEmpty) return null;

    bool isValid(double lat, double lng) =>
        lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180;

    final patterns = <RegExp>[
      // !3dLAT!4dLNG (Google Maps embed / place URLs)
      RegExp(r'!3d(-?\d+(?:\.\d+)?)!4d(-?\d+(?:\.\d+)?)'),
      // @LAT,LNG
      RegExp(r'@(-?\d+(?:\.\d+)?),\s*(-?\d+(?:\.\d+)?)'),
      // geo:LAT,LNG
      RegExp(r'geo:\s*(-?\d+(?:\.\d+)?),\s*(-?\d+(?:\.\d+)?)',
          caseSensitive: false),
      // ?q=LAT,LNG or &ll=LAT,LNG or ?center=LAT,LNG
      RegExp(
        r'[?&](?:q|query|ll|center|daddr|saddr)=(-?\d+(?:\.\d+)?)(?:,|%2C)\s*(-?\d+(?:\.\d+)?)',
        caseSensitive: false,
      ),
      // Plain "LAT, LNG" or "LAT LNG"
      RegExp(r'(-?\d{1,2}\.\d{3,})\s*[,\s]\s*(-?\d{1,3}\.\d{3,})'),
    ];

    for (final rx in patterns) {
      final m = rx.firstMatch(text);
      if (m != null) {
        final lat = double.tryParse(m.group(1) ?? '');
        final lng = double.tryParse(m.group(2) ?? '');
        if (lat != null && lng != null && isValid(lat, lng)) {
          return (lat, lng);
        }
      }
    }
    return null;
  }

  /// Parses coordinates directly or follows HTTP redirects for short links
  /// like `https://maps.app.goo.gl/...`.
  static Future<(double, double)?> resolveCoordinates(String input) async {
    final direct = parseCoordinatesFromText(input);
    if (direct != null) return direct;

    final urlMatch = RegExp(r'https?://\S+').firstMatch(input);
    if (urlMatch == null) return null;
    var currentUrl = urlMatch.group(0)!;

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 6);
    try {
      for (int hop = 0; hop < 5; hop++) {
        final parsedUri = Uri.tryParse(currentUrl);
        if (parsedUri == null) break;
        final req = await client.getUrl(parsedUri);
        req.followRedirects = false;
        req.headers.set('User-Agent', 'Mozilla/5.0');
        final res = await req.close();
        final loc = res.headers.value('location');
        await res.drain<void>();
        if (loc == null || loc.isEmpty) break;
        final nextCoords = parseCoordinatesFromText(loc);
        if (nextCoords != null) return nextCoords;
        currentUrl = Uri.parse(currentUrl).resolve(loc).toString();
        final resolvedCoords = parseCoordinatesFromText(currentUrl);
        if (resolvedCoords != null) return resolvedCoords;
      }
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
    return null;
  }
}
