import '../models/transit_models.dart';

/// AMA Elenco linee and Punti di interesse (pdi_160926.pdf).
/// A category is a view of trips, never a new line in the gestionale.
enum LineSection {
  station('Stazione FS');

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
  };

  static final _cache = Expando<Map<LineSection, TransitLine>>();
  TransitLine select(TransitLine line) {
    final views = _cache[line] ??= {};
    return views.putIfAbsent(this, () {
      final directions = <TransitDirection>[];
      final stops = <String>{};
      for (final d in line.directions) {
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
