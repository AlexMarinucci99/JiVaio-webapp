import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/models/transit_models.dart';
import 'package:master_lines/services/upcoming_departures.dart';

void main() {
  test('applies explicit GTFS dates to the service day after midnight', () {
    const calendar = GtfsServiceCalendar(
      startDate: '2026-11-03',
      endDate: '2026-11-07',
      weekdays: [],
      exceptions: {'2026-11-03': true, '2026-11-04': false},
    );
    final direction = TransitDirection.fromJson(
      const TransitDirection(
        id: '0-gtfs',
        originName: 'Terminalbus',
        destinationName: 'Aquilone',
        departures: ['24:30'],
        stops: [],
        serviceId: 'gtfs-ama-20261103-1',
        gtfsCalendar: calendar,
      ).toJson(),
    );
    expect(
      upcomingDepartures([
        direction,
      ], DateTime.utc(2026, 11, 3, 23)).departures.single.time,
      '24:30',
    );
    expect(
      upcomingDepartures([direction], DateTime.utc(2026, 11, 4, 23)).departures,
      isEmpty,
    );
    expect(
      upcomingDepartures([
        direction,
      ], DateTime.utc(2026, 11, 10, 23)).departures,
      isEmpty,
    );
  });

  test('public direction lists only departures on the current Rome day', () {
    const direction = TransitDirection(
      id: '0',
      originName: 'Terminalbus',
      destinationName: 'Aquilone',
      departures: ['08:00', '24:30'],
      stops: [],
      trips: [
        TransitTrip(id: 'day', departureTime: '08:00', stops: []),
        TransitTrip(id: 'night', departureTime: '24:30', stops: []),
      ],
      gtfsCalendar: GtfsServiceCalendar(
        startDate: '2026-11-03',
        endDate: '2026-11-07',
        weekdays: [],
        exceptions: {'2026-11-07': true},
      ),
    );
    final saturday = datedDirectionForToday(
      direction,
      DateTime.utc(2026, 11, 7, 11),
    )!;
    expect(saturday.departures, ['08:00']);
    expect(saturday.trips.single.id, 'day');
    final sunday = datedDirectionForToday(
      direction,
      DateTime.utc(2026, 11, 7, 23),
    )!;
    expect(sunday.departures, ['24:30']);
    expect(sunday.trips.single.id, 'night');
    expect(
      datedDirectionForToday(direction, DateTime.utc(2026, 12, 17)),
      isNull,
    );
  });

  test(
    'round trips GTFS stop metadata and keeps dated directions distinct',
    () {
      const stop = TransitStopTime(
        stopId: 'ama:8',
        name: 'Terminalbus',
        time: '10:01',
        gtfs: {
          'stopId': 'ama:8',
          'arrivalTime': '10:00:00',
          'departureTime': '10:01:00',
        },
      );
      expect(TransitStopTime.fromJson(stop.toJson()).gtfs, stop.gtfs);
      const first = TransitDirection(
        id: '0-gtfs',
        originName: 'Terminalbus',
        destinationName: 'Stazione',
        departures: [],
        stops: [],
        gtfsCalendar: GtfsServiceCalendar(
          startDate: '2026-11-03',
          endDate: '2026-11-07',
          weekdays: [],
          exceptions: {'2026-11-03': true},
        ),
      );
      expect(
        mergeCircularDirections([first, first.copyWith(id: '1-gtfs')])
            .map((d) => d.id),
        ['0-gtfs', '1-gtfs'],
      );
    },
  );
}
