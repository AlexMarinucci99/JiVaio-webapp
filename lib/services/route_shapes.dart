import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

/// Tracciati stradali AMA (shapes.txt del GTFS), già semplificati.
///
/// [pathThrough] sceglie il tracciato che tocca tutte le fermate di una
/// corsa nell'ordine giusto e lo taglia tra il primo e l'ultimo capolinea.
class RouteShapes {
  RouteShapes(Map<String, String> encoded)
    : _shapes = [
        for (final line in encoded.values)
          if (decodePolyline(line) case final points when points.length > 1)
            _Shape(points),
      ];

  RouteShapes.fromPoints(Iterable<List<LatLng>> shapes)
    : _shapes = [
        for (final points in shapes)
          if (points.length > 1) _Shape(points),
      ];

  final List<_Shape> _shapes;

  /// Distanza massima, in metri, tra una fermata e il tracciato.
  static const toleranceMeters = 45.0;

  /// Quota massima di fermate fuori tracciato, e la penalità per ognuna.
  static const maxMissedShare = 0.25;
  static const missPenalty = 200.0;

  static final Future<RouteShapes> bundled = _load();

  static Future<RouteShapes> _load() async {
    try {
      final text = await rootBundle.loadString('assets/gtfs/shapes.json');
      return RouteShapes(
        (jsonDecode(text) as Map<String, dynamic>).cast<String, String>(),
      );
    } catch (_) {
      return RouteShapes(const {});
    }
  }

  /// Il percorso stradale tra le fermate, o le fermate unite in linea
  /// retta se nessun tracciato le tocca tutte.
  List<LatLng> pathThrough(List<LatLng> stops) {
    final points = <LatLng>[];
    for (final point in stops) {
      if (points.isEmpty || points.last != point) points.add(point);
    }
    if (points.length < 2) return points;
    List<LatLng>? best;
    var bestScore = double.infinity;
    for (final shape in _shapes) {
      final match = shape.match(points);
      if (match == null) continue;
      if (match.score < bestScore) {
        bestScore = match.score;
        best = match.path;
      }
    }
    return best ?? points;
  }
}

class _Shape {
  _Shape(this.points)
    : _origin = points.first.latitude,
      _xy = [for (final p in points) _project(p, points.first.latitude)] {
    var minX = double.infinity, minY = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity;
    for (final (x, y) in _xy) {
      minX = math.min(minX, x);
      minY = math.min(minY, y);
      maxX = math.max(maxX, x);
      maxY = math.max(maxY, y);
    }
    _bounds = (minX, minY, maxX, maxY);
  }

  final List<LatLng> points;
  final double _origin;
  final List<(double, double)> _xy;
  late final (double, double, double, double) _bounds;

  ({List<LatLng> path, double score})? match(List<LatLng> stops) {
    const tolerance = RouteShapes.toleranceMeters;
    const maxMissedShare = RouteShapes.maxMissedShare;
    const missPenalty = RouteShapes.missPenalty;
    final (minX, minY, maxX, maxY) = _bounds;
    final projected = [for (final s in stops) _project(s, _origin)];
    for (final (x, y) in projected) {
      if (x < minX - tolerance ||
          x > maxX + tolerance ||
          y < minY - tolerance ||
          y > maxY + tolerance) {
        return null;
      }
    }
    // Ogni fermata deve cadere sul tracciato dopo la precedente.
    var segment = 0;
    var position = 0.0;
    var total = 0.0;
    var missed = 0;
    final hits = <({int segment, double t, (double, double) point})>[];
    for (final stop in projected) {
      ({int segment, double t, double distance, (double, double) point})? hit;
      for (var i = segment; i < _xy.length - 1; i++) {
        final candidate = _closest(stop, _xy[i], _xy[i + 1]);
        if (i == segment && candidate.t < position) continue;
        if (candidate.distance <= tolerance &&
            (hit == null || candidate.distance < hit.distance)) {
          hit = (
            segment: i,
            t: candidate.t,
            distance: candidate.distance,
            point: candidate.point,
          );
        } else if (hit != null && candidate.distance > tolerance) {
          break;
        }
      }
      if (hit == null) {
        // Una fermata curata a mano può stare fuori dal tracciato:
        // si salta, ma poche volte.
        missed++;
        continue;
      }
      segment = hit.segment;
      position = hit.t;
      total += hit.distance;
      hits.add((segment: hit.segment, t: hit.t, point: hit.point));
    }
    if (hits.length < 2 || missed > stops.length * maxMissedShare) {
      return null;
    }
    final first = hits.first;
    final last = hits.last;
    final path = <LatLng>[
      _unproject(first.point, _origin),
      for (var i = first.segment + 1; i <= last.segment; i++) points[i],
      _unproject(last.point, _origin),
    ];
    // A parità di vicinanza vince il tracciato più corto.
    final extra = (last.segment - first.segment) * 0.5;
    return (
      path: path,
      score: total / hits.length + extra + missed * missPenalty,
    );
  }
}

(double, double) _project(LatLng point, double originLat) => (
  point.longitude * 111320.0 * math.cos(originLat * math.pi / 180),
  point.latitude * 110540.0,
);

LatLng _unproject((double, double) point, double originLat) => LatLng(
  point.$2 / 110540.0,
  point.$1 / (111320.0 * math.cos(originLat * math.pi / 180)),
);

({double t, double distance, (double, double) point}) _closest(
  (double, double) p,
  (double, double) a,
  (double, double) b,
) {
  final dx = b.$1 - a.$1;
  final dy = b.$2 - a.$2;
  final length = dx * dx + dy * dy;
  final t = length == 0
      ? 0.0
      : (((p.$1 - a.$1) * dx + (p.$2 - a.$2) * dy) / length).clamp(0.0, 1.0);
  final x = a.$1 + t * dx;
  final y = a.$2 + t * dy;
  final distance = math.sqrt((p.$1 - x) * (p.$1 - x) + (p.$2 - y) * (p.$2 - y));
  return (t: t, distance: distance, point: (x, y));
}

/// Decodifica una polilinea Google con precisione 5.
List<LatLng> decodePolyline(String encoded) {
  final points = <LatLng>[];
  var index = 0, lat = 0, lon = 0;
  int next() {
    var result = 0, shift = 0, byte = 0;
    do {
      byte = encoded.codeUnitAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20 && index < encoded.length);
    // Niente operatore ~: sul web darebbe un intero senza segno.
    return (result & 1) != 0 ? -((result >> 1) + 1) : result >> 1;
  }

  while (index < encoded.length) {
    lat += next();
    if (index >= encoded.length) break;
    lon += next();
    points.add(LatLng(lat / 1e5, lon / 1e5));
  }
  return points;
}
