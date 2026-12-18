import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/transit_models.dart';

typedef PublicVersion = ({int revision, String updated});

/// A bundled timetable is usable only after checking its live visibility and
/// version. Administrative reads never use this cache.
class PublicTimetables {
  final Map<String, ({PublicVersion version, TransitLine line})> _cache = {};

  static PublicVersion version(Map<String, dynamic> row) =>
      (revision: row['revision'] as int, updated: row['updated_at'] as String);

  TransitLine? lookup(Map<String, dynamic> row) {
    final hit = _cache[row['id']];
    return hit != null && hit.version == version(row) ? hit.line : null;
  }

  void remember(Map<String, dynamic> row, TransitLine line) {
    if (line.isVisible) _cache[line.id] = (version: version(row), line: line);
  }

  late final Future<void> ready = _read();
  Future<void> _read() async {
    try {
      final data = jsonDecode(
        await rootBundle.loadString('assets/search/public_lines.json'),
      ) as List;
      final slice = Stopwatch()..start();
      for (final row in data.cast<Map<String, dynamic>>()) {
        remember(row, TransitLine.fromJson(unpackLine(row)));
        if (slice.elapsedMilliseconds > 7) {
          await Future<void>.delayed(Duration.zero);
          slice.reset();
        }
      }
    } catch (_) {
      // The cloud remains authoritative when an asset is missing or stale.
      _cache.clear();
    }
  }
}

Map<String, dynamic> unpackLine(Map<String, dynamic> row) {
  final payload = row['payload'] as Map<String, dynamic>;
  final templates = row['templates'] as List;
  for (final d in payload['directions'] as List) {
    for (final t in d['trips'] as List) {
      final stops = t['stops'] as List;
      for (var i = 0; i < stops.length; i++) {
        final entry = stops[i];
        if (entry is! List) continue;
        final base = templates[entry[0] as int] as Map<String, dynamic>;
        final time = entry[1] as String;
        final gtfs = base['gtfs'] as Map<String, dynamic>?;
        stops[i] = <String, dynamic>{
          ...base,
          'time': time,
          if (gtfs != null && gtfs['sequence'] == 0)
            'gtfs': <String, dynamic>{
              ...gtfs,
              'sequence': i + 1,
              'arrivalTime': '$time:00',
              'departureTime': '$time:00',
            },
        };
      }
    }
  }
  return payload;
}
