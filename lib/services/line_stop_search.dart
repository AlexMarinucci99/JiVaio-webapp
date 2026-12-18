import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/transit_models.dart';

enum LineMatchKind { line, direction, stop, historicalStop, itinerary }

class LineSearchMatch {
  const LineSearchMatch(
    this.kind, {
    this.value,
    this.direction,
    this.trip,
    this.stopIndex,
    this.sourceUrl,
    this.reviewedAt,
  });
  final LineMatchKind kind;
  final String? value;
  final TransitDirection? direction;
  final TransitTrip? trip;
  final int? stopIndex;

  TransitStopTime? get stop =>
      stopIndex == null ? null : (trip?.stops ?? direction!.stops)[stopIndex!];
  final String? sourceUrl;
  final String? reviewedAt;
}

class SupplementalLine {
  const SupplementalLine({
    required this.code,
    required this.lineId,
    required this.roads,
    required this.historicalStops,
    required this.sourceUrl,
    this.additionalSource,
  });
  final String code, lineId, sourceUrl;
  final String? additionalSource;
  final List<String> roads, historicalStops;

  factory SupplementalLine.fromJson(Map<String, dynamic> row) =>
      SupplementalLine(
        code: row['code'] as String,
        lineId: row['lineId'] as String,
        sourceUrl: row['sourceUrl'] as String,
        additionalSource: row['additionalSource'] as String?,
        roads: (row['roads'] as List).cast<String>(),
        historicalStops: (row['historicalStops'] as List).cast<String>(),
      );
}

class LineSearchIndex {
  const LineSearchIndex(this.lines, {this.reviewedAt}) : isAvailable = true;
  const LineSearchIndex.empty()
    : lines = const [],
      isAvailable = true,
      reviewedAt = null;
  const LineSearchIndex.unavailable()
    : lines = const [],
      isAvailable = false,
      reviewedAt = null;
  final List<SupplementalLine> lines;
  final bool isAvailable;
  final String? reviewedAt;

  static Future<LineSearchIndex>? _pending;
  static Future<LineSearchIndex> load() => _pending ??= _read();
  static Future<LineSearchIndex> _read() async {
    try {
      final data = jsonDecode(
        await rootBundle.loadString('assets/search/ama_search_index.json'),
      ) as Map<String, dynamic>;
      return LineSearchIndex(
        (data['lines'] as List)
            .map(
              (row) => SupplementalLine.fromJson(
                Map<String, dynamic>.from(row as Map),
              ),
            )
            .toList(),
        reviewedAt: data['reviewedAt'] as String?,
      );
    } catch (_) {
      _pending = null;
      // Search remains available for the live stops if the supplement fails.
      return const LineSearchIndex.unavailable();
    }
  }

  SupplementalLine? forLine(TransitLine line) {
    for (final item in lines) {
      if (item.lineId == line.id &&
          item.code.toLowerCase() == line.code.trim().toLowerCase()) {
        return item;
      }
    }
    return null;
  }
}

String _normalise(String value) {
  var text = value.toLowerCase();
  const replacements = {
    'à': 'a',
    'á': 'a',
    'â': 'a',
    'ä': 'a',
    'è': 'e',
    'é': 'e',
    'ê': 'e',
    'ë': 'e',
    'ì': 'i',
    'í': 'i',
    'î': 'i',
    'ï': 'i',
    'ò': 'o',
    'ó': 'o',
    'ô': 'o',
    'ö': 'o',
    'ù': 'u',
    'ú': 'u',
    'û': 'u',
    'ü': 'u',
    'ç': 'c',
  };
  text = text.split('').map((c) => replacements[c] ?? c).join();
  text = text.replaceAll(RegExp(r'\bc\s*\.\s*a\s*\.\s*s\s*\.\s*e\.?'), 'case ');
  text = text.replaceAllMapped(
    RegExp(r'\bs\s*\.\s*s\s*\.?\s*(\d+)', caseSensitive: false),
    (m) => 'ss${m[1]}',
  );
  text = text.replaceAllMapped(
    RegExp(r'\bs\s*\.\s*p\s*\.?\s*(\d+)', caseSensitive: false),
    (m) => 'sp${m[1]}',
  );
  text = text.replaceAllMapped(
    RegExp(r'\b(ss|sp)\s+(\d+)'),
    (m) => '${m[1]}${m[2]}',
  );
  text = text.replaceAll(RegExp(r'[^a-z0-9]+'), ' ');
  return text.trim().replaceAll(RegExp(r'\s+'), ' ');
}

bool searchTextMatches(String text, String query) =>
    _normalisedTextMatches(_normalise(text), _normalise(query));

bool _normalisedTextMatches(String target, String normalisedQuery) {
  if (normalisedQuery.isEmpty) return false;
  if (target.contains(normalisedQuery)) return true;
  const generic = {
    'via',
    'viale',
    'v',
    'vle',
    'piazza',
    'piazzale',
    'strada',
    'fermata',
    'stop',
    'della',
    'delle',
    'del',
    'di',
  };
  final expandedQuery = normalisedQuery.replaceAll(
    RegExp(r'\bleonardo\s+da\s+vinci\b'),
    'da vinci',
  );
  final terms = expandedQuery
      .split(' ')
      .where((term) => !generic.contains(term))
      .toList();
  if (terms.isEmpty) return target.contains(normalisedQuery);
  final words = target.split(' ');
  return terms.every((term) => words.any((word) => word.startsWith(term)));
}

/// Searches stored stops for every supplied direction and all trip variants.
TransitDirection? directionWithMatchingStop(
  Iterable<TransitDirection> directions,
  String query,
) {
  if (_normalise(query).isEmpty) return null;
  for (final direction in directions) {
    if (direction.stops.any((stop) => searchTextMatches(stop.name, query)) ||
        direction.trips.any(
          (trip) =>
              trip.stops.any((stop) => searchTextMatches(stop.name, query)),
        )) {
      return direction;
    }
  }
  return null;
}

bool lineHasMatchingStop(TransitLine line, String query) =>
    directionWithMatchingStop(line.directions, query) != null;

// Shared names recur in hundreds of trips. Cache only the normalized label,
// never trip references or user input, so timetable changes stay visible.
final _stopLabels = <String, String>{};
String _stopLabel(String name) {
  if (_stopLabels.length >= 4096) _stopLabels.clear();
  return _stopLabels.putIfAbsent(name, () => _normalise(name));
}

// Within one direction, equal names get the same query rank. Keep the
// strongest example of each name, in original order for ties. A timetable
// edit creates a new direction and releases its old index automatically.
typedef _StopCandidate = ({
  TransitTrip? trip,
  int index,
  String name,
  int score,
});
final _candidates = Expando<List<_StopCandidate>>();

List<_StopCandidate> _indexStops(TransitDirection direction) {
  final best = <String, _StopCandidate>{};
  void add(TransitTrip? trip) {
    final stops = trip?.stops ?? direction.stops;
    for (final (i, stop) in stops.indexed) {
      final score =
          (trip == null ? 0 : 4) +
          (trip != null && i > 0 && i < stops.length - 1 ? 2 : 0) +
          (stop.time.isNotEmpty && stop.time != '--:--' ? 1 : 0);
      if ((best[stop.name]?.score ?? -1) >= score) continue;
      best.remove(stop.name);
      best[stop.name] = (trip: trip, index: i, name: stop.name, score: score);
    }
  }

  for (final trip in direction.trips) {
    add(trip);
  }
  add(null);
  return best.values.toList(growable: false);
}

LineSearchMatch? searchLine(
  TransitLine line,
  List<TransitDirection> directions,
  String query,
  LineSearchIndex index,
) {
  final term = _normalise(query);
  if (term.isEmpty) return null;
  final code = _normalise(line.code);
  for (final direction in directions) {
    if (direction.serviceId != 'FESTIVO') continue;
    final alias = RegExp(r'\(([A-Za-z0-9]+)\)')
        .firstMatch(direction.serviceLabel)
        ?.group(1)
        ?.toLowerCase();
    if (alias != null &&
        (term == alias ||
            term == 'linea $alias' ||
            (alias == '2uf' && term == 'm2uf'))) {
      return LineSearchMatch(LineMatchKind.direction, direction: direction);
    }
  }
  if (code == 'ln' && term == 'navetta notturna') {
    return const LineSearchMatch(LineMatchKind.line);
  }
  if (term == code || term == 'linea $code') {
    return const LineSearchMatch(LineMatchKind.line);
  }
  if (RegExp(r'^(linea )?[0-9]+[a-z]?$').hasMatch(term)) return null;

  // A line can have dozens of trips through the same stop. Score each name once.
  final ranks = <String, int>{};
  int rankName(String name) => ranks.putIfAbsent(name, () {
    final target = _stopLabel(name);
    if (target == term) return 3;
    if (target.contains(term)) return 2;
    return _normalisedTextMatches(target, term) ? 1 : 0;
  });

  var best = 0;
  LineSearchMatch? match;
  for (final direction in directions) {
    final candidates = _candidates[direction] ??= _indexStops(direction);
    for (final item in candidates) {
      final rank = rankName(item.name);
      if (rank == 0) continue;
      final score = rank * 8 + item.score;
      if (score <= best) continue;
      best = score;
      match = LineSearchMatch(
        LineMatchKind.stop,
        value: item.name,
        direction: direction,
        trip: item.trip,
        stopIndex: item.index,
      );
      if (score == 31) return match;
    }
  }
  if (match != null) return match;

  if (searchTextMatches('Linea ${line.code} ${line.name}', query)) {
    return const LineSearchMatch(LineMatchKind.line);
  }
  for (final direction in directions) {
    if (searchTextMatches(
      '${direction.originName} ${direction.destinationName}',
      query,
    )) {
      return LineSearchMatch(LineMatchKind.direction, direction: direction);
    }
  }
  final extra = index.forLine(line);
  if (extra == null) return null;
  for (final stop in extra.historicalStops) {
    if (searchTextMatches(stop, query)) {
      return LineSearchMatch(
        LineMatchKind.historicalStop,
        value: stop,
        sourceUrl: extra.sourceUrl,
        reviewedAt: index.reviewedAt,
      );
    }
  }
  for (final road in extra.roads) {
    if (searchTextMatches(road, query)) {
      return LineSearchMatch(
        LineMatchKind.itinerary,
        value: road,
        reviewedAt: index.reviewedAt,
        sourceUrl: road == "Via dell'Aringo"
            ? extra.additionalSource
            : extra.sourceUrl,
      );
    }
  }
  return null;
}
