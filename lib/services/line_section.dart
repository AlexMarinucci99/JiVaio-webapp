import '../models/transit_models.dart';
import 'school_trips.dart';

/// AMA Elenco linee and Punti di interesse (pdi_160926.pdf).
/// A category is a view of trips, never a new line in the gestionale.
enum LineSection {
  station('Stazione FS'),
  school('Scuole'),
  coppito('Università Coppito'),
  roio('Università Roio'),
  centro('Università Centro');

  static const campuses = [coppito, roio, centro];
  bool get isCampus => campuses.contains(this);

  // The main stops in AMA's Punti di interesse, under Univaq. Do not
  // match the whole district, the Conservatorio, or unrelated offices.
  bool servesCampusStop(String code, TransitStopTime stop) {
    final name = stop.name.trim().toLowerCase();
    return switch (this) {
      coppito =>
        name == "universita' via vetoio" ||
            name == 'università via vetoio' ||
            name == 'università coppito' ||
            name == 'ospedale via vetoio' ||
            name.startsWith('ospedale/università') ||
            (code == '1' && name == 'università') ||
            // In the 2UF PDF the column headed Ospedale is the combined stop.
            (code == '2U' && name == 'ospedale'),
      roio => name == 'monteluco ingegneria' || name == 'università roio',
      centro =>
        name.startsWith('fontana luminosa') ||
            name.startsWith('viale gran sasso') ||
            name == 'viale croce rossa bivio viale ovidio' ||
            name == 'viale nizza',
      _ => false,
    };
  }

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
    coppito ||
    roio ||
    centro => trip.stops.any((s) => servesCampusStop(code, s)),
  };

  static final _cache = Expando<Map<LineSection, TransitLine>>();
  TransitLine select(TransitLine line) {
    final views = _cache[line] ??= {};
    return views.putIfAbsent(this, () {
      // TAS is an index of existing bus services, not another bus at a stop.
      if (line.code == 'TAS') {
        return line.copyWith(directions: const [], stopCount: 0);
      }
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
