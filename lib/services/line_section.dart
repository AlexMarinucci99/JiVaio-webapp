import '../models/transit_models.dart';
import 'school_trips.dart';

/// AMA Elenco linee and Punti di interesse (pdi_160926.pdf).
/// A category is a view of trips, never a new line in the gestionale.
enum LineSection {
  station('Stazione FS'),
  university('Università'),
  school('Scuole');

  const LineSection(this.label);
  final String label;

  bool includes(String code, TransitTrip trip) => switch (this) {
    // The railway stop in L'Aquila is distinct from Sassa, Fossa and Paganica.
    // 2UF marks the detour with T, without giving a time at the station.
    station =>
      trip.stops.any(
            (s) => const {
              'piazzale stazione f.s.',
              'stazione f.s.',
              'stazione treni',
              'stazione fs',
            }.contains(s.name.toLowerCase().trim()),
          ) ||
          trip.note.toLowerCase().contains('via stazione f.s.'),
    school => servesSchool(code, trip),
    university =>
      trip.stops.any((s) => _campus(code, s.name.toLowerCase().trim())) ||
          // 2UF calls the shared stop Ospedale. The M14F outbound route
          // continues from there past Reiss Romoli and Optimes to L'Aquilone.
          (trip.headsign == '2UF' &&
              trip.stops.any((s) => s.name == 'Ospedale')) ||
          (trip.headsign == 'M14F' &&
              trip.stops.any((s) => s.name == "L'Aquilone")),
  };

  static bool _campus(String code, String name) {
    if (name.contains('universit') || name == 'monteluco ingegneria') {
      return true;
    }
    // For indirect access use both the actual stop and the AMA list for
    // that campus. Former line 19 is now a variant of line 2.
    if (name.startsWith('fontana luminosa') ||
        name.startsWith('viale gran sasso')) {
      return const {'A', 'B', '1', '3'}.contains(code);
    }
    if (name.contains('bivio viale ovidio')) {
      return const {'A', 'B', '1', '2U', '12', '12A', '15', '2'}.contains(code);
    }
    if (name.contains('optimes')) {
      return const {'1', '2', '14D', '11', '12', '12A'}.contains(code);
    }
    if (name.contains('centi colella')) {
      return const {'A', 'B', '2', '12', '12A', '13', '15'}.contains(code);
    }
    return name.contains('conservatorio') &&
        const {
          '8',
          '9',
          '6S',
          '6D',
          '5',
          '10',
          '11',
          '12',
          '13',
          '15',
          '16',
          '2',
          '3',
        }.contains(code);
  }

  static final _cache = Expando<Map<LineSection, TransitLine>>();
  TransitLine select(TransitLine line) {
    final views = _cache[line] ??= {};
    return views.putIfAbsent(this, () {
      final directions = <TransitDirection>[];
      final stops = <String>{};
      for (final d in line.directions) {
        if (this == school &&
            const {'FESTIVO', 'NIGHT_THSAT'}.contains(d.serviceId)) {
          continue;
        }
        final trips = d.trips.where((t) => includes(line.code, t)).toList();
        if (trips.isEmpty) continue;
        final served = {
          for (final t in trips)
            for (final s in t.stops) s.stopId,
        };
        stops.addAll(served);
        directions.add(
          d.copyWith(
            trips: trips,
            departures: [for (final t in trips) t.departureTime],
            stops: d.stops.where((s) => served.contains(s.stopId)).toList(),
          ),
        );
      }
      return line.copyWith(directions: directions, stopCount: stops.length);
    });
  }
}
