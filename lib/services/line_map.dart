import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import '../models/transit_models.dart';
import 'line_code_order.dart';
import 'upcoming_departures.dart';

class StopLocations {
  StopLocations(Iterable<Map<String, dynamic>> stops) {
    for (final stop in stops) {
      final point = _coordinates(
        double.tryParse('${stop['stop_lat']}'),
        double.tryParse('${stop['stop_lon']}'),
      );
      if (point == null) continue;
      _byId['ama:${stop['stop_id']}'] = point;
      final name = _stopName(stop['stop_name'] as String);
      (_byName[name] ??= {}).add(point);
    }
  }

  final _byId = <String, LatLng>{};
  final _byName = <String, Set<LatLng>>{};

  LatLng? forStop(TransitStopTime stop) {
    final actual = _coordinates(
      (stop.gtfs?['latitude'] as num?)?.toDouble(),
      (stop.gtfs?['longitude'] as num?)?.toDouble(),
    );
    final id = stop.gtfs?['stopId'] as String? ?? stop.stopId;
    if (actual != null) return actual;
    if (id.startsWith('ama:')) return _byId[id];

    final name = _stopName(stop.name);
    final alias = switch (name) {
      'stazione f s' || 'stazione treni' => 'piazzale stazione f s',
      'ospedale universita lato ospedale' => 'ospedale via vetoio',
      'ospedale universita lato universita' => 'universita via vetoio',
      'hotel my suite lato s s 17' => 'ss17 hotel mysuite lato sant antonio',
      _ => name,
    };
    final matches = _byName[alias];
    return matches?.length == 1 ? matches!.single : null;
  }

  static final Future<StopLocations> bundled = _load();

  static Future<StopLocations> _load() async {
    final text = await rootBundle.loadString('assets/gtfs/raw/stops.json');
    return StopLocations(
      (jsonDecode(text) as List).cast<Map<String, dynamic>>(),
    );
  }
}

String _stopName(String value) =>
    value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

LatLng? _coordinates(double? lat, double? lon) {
  if (lat == null ||
      lon == null ||
      !lat.isFinite ||
      !lon.isFinite ||
      lat.abs() > 90 ||
      lon.abs() > 180 ||
      (lat == 0 && lon == 0)) {
    return null;
  }
  return LatLng(lat, lon);
}

typedef MappedStop = ({TransitStopTime stop, LatLng point});

List<MappedStop> mappedStops(
  Iterable<TransitStopTime> stops,
  StopLocations locations,
) => [
  for (final stop in stops)
    if (locations.forStop(stop) case final point?) (stop: stop, point: point),
];

typedef StopPassage = ({String code, int minute, bool estimated});
typedef NearbyStop = ({
  MappedStop stop,
  int meters,
  List<StopPassage> passages,
});

bool _boardable(TransitStopTime stop) =>
    stop.gtfs?['pickupType'] != 1 &&
    !stop.name.toUpperCase().contains('DISMESSA');

String _physicalStopKey(MappedStop stop) {
  final id = stop.stop.gtfs?['stopId'] as String? ?? stop.stop.stopId;
  return id.startsWith('ama:') ? id : coordinateLabel(stop.point);
}

List<NearbyStop> nearbyLineStops({
  required Iterable<TransitLine> lines,
  required TransitLine selectedLine,
  required StopLocations locations,
  required LatLng origin,
  required DateTime instant,
  int limit = 5,
}) {
  final stops = <String, MappedStop>{};
  final gtfsPoints = <LatLng>{};
  for (final direction in selectedLine.directions) {
    final boardable = [
      ...direction.stops.take(math.max(0, direction.stops.length - 1)),
      for (final trip in direction.trips)
        ...trip.stops.take(math.max(0, trip.stops.length - 1)),
    ].where(_boardable);
    for (final stop in mappedStops(boardable, locations)) {
      final key = _physicalStopKey(stop);
      stops.putIfAbsent(key, () => stop);
      if (key.startsWith('ama:')) gtfsPoints.add(stop.point);
    }
  }
  stops.removeWhere(
    (key, stop) => !key.startsWith('ama:') && gtfsPoints.contains(stop.point),
  );
  final nearest =
      [
        for (final entry in stops.entries)
          (
            key: entry.key,
            stop: entry.value,
            distance: const Distance().as(
              LengthUnit.Meter,
              origin,
              entry.value.point,
            ),
          ),
      ]..sort((a, b) {
        final distance = a.distance.compareTo(b.distance);
        return distance == 0
            ? a.stop.stop.name.compareTo(b.stop.stop.name)
            : distance;
      });
  final selectedStops = nearest.take(limit).toList();
  final passages = {
    for (final entry in selectedStops) entry.key: <String, StopPassage>{},
  };
  final matches = <LatLng, List<String>>{};
  for (final stop in selectedStops) {
    (matches[stop.stop.point] ??= []).add(stop.key);
  }
  final now = romeWallTime(instant);
  for (final line in lines) {
    // The Thales timetable summarizes services already present in lines.
    if (line.code == 'TAS') continue;
    for (final slot in directionSlots(line, line.directions)) {
      for (final direction in slot.schedules) {
        for (final trip in direction.trips) {
          for (final stop in trip.stops.take(
            math.max(0, trip.stops.length - 1),
          )) {
            if (!_boardable(stop)) continue;
            final point = locations.forStop(stop);
            final matchingKeys = matches[point];
            if (matchingKeys == null) continue;
            final mapped = (stop: stop, point: point!);
            final key = _physicalStopKey(mapped);
            final minute = upcomingServiceMinute(
              direction,
              stop.gtfs?['departureTime'] as String? ?? stop.time,
              now,
              siblings: slot.schedules,
            );
            if (minute == null) continue;
            for (final matchingKey in matchingKeys) {
              // Different stops can share coordinates. A legacy name resolved to
              // those coordinates can match a GTFS stop, but two GTFS IDs cannot.
              if (key != matchingKey &&
                  key.startsWith('ama:') &&
                  matchingKey.startsWith('ama:')) {
                continue;
              }
              final byLine = passages[matchingKey]!;
              final current = byLine[line.code];
              if (current == null || minute < current.minute) {
                byLine[line.code] = (
                  code: line.code,
                  minute: minute,
                  estimated: stop.isEstimated,
                );
              }
            }
          }
        }
      }
    }
  }
  return [
    for (final item in selectedStops)
      (
        stop: item.stop,
        meters: item.distance.round(),
        passages: passages[item.key]!.values.toList()
          ..sort((a, b) {
            final time = a.minute.compareTo(b.minute);
            return time == 0 ? compareLineCodes(a.code, b.code) : time;
          }),
      ),
  ];
}

Uri mapsDirections({
  LatLng? origin,
  required String destination,
  bool walking = false,
}) => Uri.https('www.google.com', '/maps/dir/', {
  'api': '1',
  if (origin != null) 'origin': coordinateLabel(origin),
  if (destination.isNotEmpty) 'destination': destination,
  'travelmode': walking ? 'walking' : 'transit',
});

String coordinateLabel(LatLng point) =>
    '${point.latitude.toStringAsFixed(6)},${point.longitude.toStringAsFixed(6)}';
