import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/models/transit_models.dart';
import 'package:master_lines/services/upcoming_departures.dart';

// The imported feed: service 1 ran Tue–Fri 3–6 Nov 2026, service 2 on Sat 7.
const _weekday = GtfsServiceCalendar(
  startDate: '2026-11-03',
  endDate: '2026-11-07',
  weekdays: [],
  exceptions: {
    '2026-11-03': true,
    '2026-11-04': true,
    '2026-11-05': true,
    '2026-11-06': true,
  },
);
const _saturday = GtfsServiceCalendar(
  startDate: '2026-11-03',
  endDate: '2026-11-07',
  weekdays: [],
  exceptions: {'2026-11-07': true},
);

TransitDirection _gtfs(String id, GtfsServiceCalendar calendar) =>
    TransitDirection(
      id: id,
      originName: 'Terminalbus',
      destinationName: 'Aquilone',
      departures: const ['07:00', '08:00'],
      stops: const [],
      serviceId: 'gtfs-ama-20261103-$id',
      gtfsCalendar: calendar,
    );

const _curated = TransitDirection(
  id: '0',
  originName: 'Terminalbus',
  destinationName: 'Aquilone',
  departures: ['06:30'],
  stops: [],
  serviceId: '1',
  serviceLabel: 'Feriale (lun–ven)',
);

void main() {
  final weekday = _gtfs('0-1', _weekday);
  final saturday = _gtfs('0-2', _saturday);

  test('usa gli orari importati come base feriale e del sabato', () {
    final schedules = [weekday, saturday];
    // Monday 21 Dec 2026 was not in the feed but is an ordinary weekday.
    expect(scheduleForDay(schedules, DateTime.utc(2026, 12, 21)), weekday);
    expect(scheduleForDay(schedules, DateTime.utc(2026, 12, 19)), saturday);
    // Sundays and public holidays have no imported timetable.
    expect(scheduleForDay(schedules, DateTime.utc(2026, 12, 20)), isNull);
    expect(scheduleForDay(schedules, DateTime.utc(2026, 12, 25)), isNull);
    expect(scheduleForDay(schedules, DateTime.utc(2026, 12, 8)), isNull);
  });

  test('nelle date del feed vale solo il calendario esatto', () {
    final schedules = [weekday, saturday];
    expect(scheduleForDay(schedules, DateTime.utc(2026, 11, 4)), weekday);
    expect(scheduleForDay(schedules, DateTime.utc(2026, 11, 7)), saturday);
    // Monday 2 Nov is outside the feed; inside it nothing runs on Sunday.
    expect(scheduleForDay(schedules, DateTime.utc(2026, 11, 2)), weekday);
  });

  test('la tabella feriale curata ha la precedenza (linee 1 e 14D)', () {
    final schedules = [_curated, weekday, saturday];
    expect(scheduleForDay(schedules, DateTime.utc(2026, 12, 17)), _curated);
    expect(scheduleForDay(schedules, DateTime.utc(2026, 11, 4)), _curated);
    expect(scheduleForDay(schedules, DateTime.utc(2026, 12, 19)), saturday);
    expect(scheduleForDay(schedules, DateTime.utc(2026, 12, 20)), isNull);
  });

  test('un nuovo feed copre le sue date senza la base precedente', () {
    const newer = GtfsServiceCalendar(
      startDate: '2027-01-01',
      endDate: '2027-06-30',
      weekdays: [1, 2, 3, 4, 5],
      exceptions: {'2027-01-06': false},
    );
    final current = _gtfs('0-new', newer);
    final schedules = [weekday, current];
    expect(scheduleForDay(schedules, DateTime.utc(2027, 1, 4)), current);
    // 6 January is a holiday excluded by the new feed: no older fallback.
    expect(scheduleForDay(schedules, DateTime.utc(2027, 1, 6)), isNull);
    expect(scheduleForDay(schedules, DateTime.utc(2026, 12, 21)), weekday);
  });

  test('le partenze del giorno seguono la stessa scelta', () {
    final schedules = [_curated, weekday, saturday];
    final thursday = upcomingDepartures(
      schedules,
      DateTime.utc(2026, 12, 17, 5),
    );
    expect(thursday.departures.map((d) => d.time), ['06:30']);
    final sunday = upcomingDepartures(schedules, DateTime.utc(2026, 12, 20, 5));
    expect(sunday.departures, isEmpty);
    final next = nextDeparture(schedules, DateTime.utc(2026, 12, 20, 5));
    expect(next?.day, DateTime.utc(2026, 12, 21));
    expect(next?.time, '06:30');
  });

  test('etichette leggibili per i calendari importati', () {
    expect(scheduleDayLabel(weekday), 'Feriale (lun–ven)');
    expect(scheduleDayLabel(saturday), 'Sabato');
    expect(scheduleDayLabel(_curated), 'Feriale (lun–ven)');
  });

  test('le corse identiche compaiono una sola volta', () {
    const a = TransitStopTime(
      stopId: 'ama:1',
      name: 'Terminalbus',
      time: '17:20',
    );
    const b = TransitStopTime(stopId: 'ama:2', name: 'Roio', time: '17:40');
    const direction = TransitDirection(
      id: '0',
      originName: 'Terminalbus',
      destinationName: 'Roio',
      departures: ['17:20', '17:20', '18:00'],
      stops: [],
      trips: [
        TransitTrip(id: '60', departureTime: '17:20', stops: [a, b]),
        TransitTrip(id: '61', departureTime: '17:20', stops: [a, b]),
        TransitTrip(
          id: '62',
          departureTime: '17:20',
          stops: [
            a,
            TransitStopTime(stopId: 'ama:3', name: 'Altro', time: '17:45'),
          ],
        ),
      ],
    );
    expect(distinctTripIndexes(direction), [0, 2]);
  });

  test('Andata e Ritorno raccolgono tutti i calendari della direzione', () {
    final back = _gtfs('1-1', _weekday);
    const line = TransitLine(
      id: '10',
      code: '1',
      name: 'Linea 1',
      stopCount: 2,
      directions: [],
    );
    final slots = directionSlots(line, [_curated, weekday, back, saturday]);
    expect(slots.map((slot) => slot.title), ['Andata', 'Ritorno']);
    expect(slots.first.schedules, [_curated, weekday, saturday]);
    expect(slots.last.schedules, [back]);
  });
}
