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

// Almost every stop in the bundle is a (template, time) pair. Expand it
// directly into a stop, keeping the shared metadata until a map or trip
// actually needs the GTFS fields. The cloud/backup format stays unchanged.
Map<String, dynamic> unpackLine(Map<String, dynamic> row) {
  final payload = row['payload'] as Map<String, dynamic>;
  final templates = (row['templates'] as List)
      .cast<Map<String, dynamic>>()
      .map(TransitStopTime.fromJson)
      .toList(growable: false);
  for (final d in payload['directions'] as List) {
    for (final t in d['trips'] as List) {
      final stops = t['stops'] as List;
      t['stops'] = List<TransitStopTime>.generate(stops.length, (i) {
        final entry = stops[i];
        if (entry is! List) {
          return TransitStopTime.fromJson(entry as Map<String, dynamic>);
        }
        final base = templates[entry[0] as int];
        return _ScheduledStop(base, entry[1] as String, i + 1);
      }, growable: false);
    }
  }
  return payload;
}

class _ScheduledStop extends TransitStopTime {
  _ScheduledStop(TransitStopTime base, String time, this.sequence)
    : super(
        stopId: base.stopId,
        name: base.name,
        time: time,
        isEstimated: base.isEstimated,
        gtfs: base.gtfs,
      );

  final int sequence;

  late final Map<String, dynamic>? _expanded = _metadata();

  @override
  Map<String, dynamic>? get gtfs => _expanded;

  Map<String, dynamic>? _metadata() {
    final shared = super.gtfs;
    if (shared == null || shared['sequence'] != 0) return shared;
    final stamp = '$time:00';
    return <String, dynamic>{
      ...shared,
      'sequence': sequence,
      'arrivalTime': stamp,
      'departureTime': stamp,
    };
  }
}
