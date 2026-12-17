import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:master_lines/models/transit_models.dart';
import 'package:master_lines/services/line_map.dart';

void main() {
  const origin = LatLng(42.34, 13.40);
  const nearest = TransitStopTime(
    stopId: 'legacy',
    name: 'Cencioni',
    time: '10:10',
  );
  const second = TransitStopTime(stopId: 'ama:2', name: 'Altro', time: '10:25');
  const endpoint = TransitStopTime(
    stopId: 'ama:3',
    name: 'Arrivo',
    time: '10:50',
  );
  final locations = StopLocations([
    {
      'stop_id': '1',
      'stop_lat': '42.341',
      'stop_lon': '13.40',
      'stop_name': 'Cencioni',
    },
    {
      'stop_id': '2',
      'stop_lat': '42.351',
      'stop_lon': '13.42',
      'stop_name': 'Altro',
    },
    {
      'stop_id': '3',
      'stop_lat': '42.34',
      'stop_lon': '13.40',
      'stop_name': 'Arrivo',
    },
  ]);

  test(
    'ordina le fermate, mostra solo i passaggi successivi e rispetta i giorni',
    () {
      const current = TransitDirection(
        id: 'out',
        serviceId: '1',
        originName: 'Cencioni',
        destinationName: 'Arrivo',
        departures: ['10:10'],
        stops: [],
        trips: [
          TransitTrip(
            id: 'active',
            departureTime: '10:10',
            stops: [nearest, second, endpoint],
          ),
        ],
      );
      const expired = TransitDirection(
        id: 'out',
        originName: 'Cencioni',
        destinationName: 'Arrivo',
        gtfsCalendar: GtfsServiceCalendar(
          startDate: '2026-11-03',
          endDate: '2026-11-07',
          weekdays: [4],
          exceptions: {},
        ),
        departures: ['10:11'],
        stops: [],
        trips: [
          TransitTrip(
            id: 'old',
            departureTime: '10:11',
            stops: [
              TransitStopTime(stopId: 'ama:1', name: 'Cencioni', time: '10:11'),
              endpoint,
            ],
          ),
        ],
      );
      const line = TransitLine(
        id: 'a',
        code: 'A',
        name: 'Linea A',
        stopCount: 3,
        directions: [current],
      );
      const old = TransitLine(
        id: '2',
        code: '2',
        name: 'Linea 2',
        stopCount: 2,
        directions: [expired],
      );
      final result = nearbyLineStops(
        lines: [line, old],
        selectedLine: line,
        locations: locations,
        origin: origin,
        instant: DateTime.utc(2026, 12, 17, 9),
      );
      expect(result.map((r) => r.stop.stop.name), ['Cencioni', 'Altro']);
      expect(result.first.meters, lessThan(result.last.meters));
      // The imported GTFS week is reused as ordinary weekday timetable.
      expect(result.first.passages, [
        (code: 'A', minute: 610, estimated: false),
        (code: '2', minute: 611, estimated: false),
      ]);
      expect(
        nearbyLineStops(
          lines: [line, old],
          selectedLine: line,
          locations: locations,
          origin: origin,
          instant: DateTime.utc(2026, 12, 19, 9),
        ).first.passages,
        isEmpty,
      );
      expect(
        nearbyLineStops(
          lines: [line],
          selectedLine: line,
          locations: locations,
          origin: origin,
          instant: DateTime.utc(2026, 12, 17, 10),
        ).first.passages,
        isEmpty,
      );
    },
  );

  test('le coordinate di un nome ambiguo non vengono indovinate', () {
    final ambiguous = StopLocations([
      {
        'stop_id': '1',
        'stop_lat': 42.34,
        'stop_lon': 13.4,
        'stop_name': 'Cencioni',
      },
      {
        'stop_id': '2',
        'stop_lat': 42.35,
        'stop_lon': 13.4,
        'stop_name': 'Cencioni',
      },
    ]);
    expect(ambiguous.forStop(nearest), isNull);
  });

  test(
    'Maps apre il trasporto pubblico e riceve la posizione solo se disponibile',
    () {
      expect(
        mapsDirections(
          origin: origin,
          destination: '42.34,13.43',
        ).queryParameters,
        {
          'api': '1',
          'origin': '42.340000,13.400000',
          'destination': '42.34,13.43',
          'travelmode': 'transit',
        },
      );
      expect(
        mapsDirections(destination: 'Cencioni', walking: true).queryParameters,
        {'api': '1', 'destination': 'Cencioni', 'travelmode': 'walking'},
      );
    },
  );
}
