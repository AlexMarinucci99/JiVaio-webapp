import '../models/transit_models.dart';
import 'italian_holidays.dart';

/// Converts an instant to the civil clock used by the L'Aquila timetable.
/// The returned UTC value is a wall-clock representation, not a new instant.
DateTime romeWallTime(DateTime instant) {
  final utc = instant.toUtc();
  DateTime lastSunday(int month) {
    final lastDay = DateTime.utc(utc.year, month + 1, 0, 1);
    return lastDay.subtract(Duration(days: lastDay.weekday % 7));
  }

  final summer = !utc.isBefore(lastSunday(3)) && utc.isBefore(lastSunday(10));
  return utc.add(Duration(hours: summer ? 2 : 1));
}

class UpcomingDeparture {
  const UpcomingDeparture({required this.direction, required this.time});
  final TransitDirection direction;
  final String time;
}

enum UpcomingEmptyReason { noTimes, calendarUnknown, noneToday }

class UpcomingDepartures {
  const UpcomingDepartures({
    required this.departures,
    required this.emptyReason,
  });
  final List<UpcomingDeparture> departures;
  final UpcomingEmptyReason emptyReason;
}

/// Non-circular cards combine calendars with the same origin and destination.
/// Circular cards already represent a specific calendar and route variant.
List<TransitDirection> directionsForCard(
  TransitLine line,
  TransitDirection direction,
) {
  if (line.isCircular) return [direction];
  String normalized(String name) => name.trim().toLowerCase();
  return line.directions
      .where(
        (candidate) =>
            normalized(candidate.originName) ==
                normalized(direction.originName) &&
            normalized(candidate.destinationName) ==
                normalized(direction.destinationName),
      )
      .toList();
}

/// Returns only departures on the current Rome civil day, at or after the
/// current minute. Unrecognized calendars are never assumed to run daily.
UpcomingDepartures upcomingDepartures(
  Iterable<TransitDirection> directions,
  DateTime instant, {
  int limit = 4,
}) {
  final now = romeWallTime(instant);
  final matches = <({int minute, int order, UpcomingDeparture departure})>[];
  var hasTimes = false;
  var hasUnknownCalendar = false;
  var order = 0;

  for (final direction in directions) {
    final service = direction.serviceId.trim();
    final gtfs = direction.gtfsCalendar;
    for (final raw in direction.departures) {
      final time = raw.trim();
      final parsed = _serviceTime(time);
      if (parsed == null) continue;
      hasTimes = true;
      if (gtfs == null && !_knownService(service)) {
        hasUnknownCalendar = true;
        continue;
      }
      final minute = _upcomingMinute(direction, parsed, now);
      if (minute == null) continue;
      matches.add((
        minute: minute,
        order: order++,
        departure: UpcomingDeparture(direction: direction, time: time),
      ));
    }
  }
  matches.sort((a, b) {
    final comparison = a.minute.compareTo(b.minute);
    return comparison == 0 ? a.order.compareTo(b.order) : comparison;
  });
  return UpcomingDepartures(
    departures: matches.take(limit).map((match) => match.departure).toList(),
    emptyReason: !hasTimes
        ? UpcomingEmptyReason.noTimes
        : hasUnknownCalendar
        ? UpcomingEmptyReason.calendarUnknown
        : UpcomingEmptyReason.noneToday,
  );
}

final _timePattern = RegExp(r'^(\d{1,2}):([0-5]\d)(?::[0-5]\d)?$');

int? _serviceTime(String time) {
  final match = _timePattern.firstMatch(time.trim());
  if (match == null) return null;
  final hour = int.parse(match.group(1)!);
  return hour < 48 ? hour * 60 + int.parse(match.group(2)!) : null;
}

/// Civil minute of a scheduled departure or stop passage later today in Rome.
int? upcomingServiceMinute(
  TransitDirection direction,
  String time,
  DateTime romeNow,
) {
  final parsed = _serviceTime(time);
  return parsed == null ? null : _upcomingMinute(direction, parsed, romeNow);
}

int? _upcomingMinute(
  TransitDirection direction,
  int serviceMinute,
  DateTime now,
) {
  final minute = serviceMinute % (24 * 60);
  if (minute < now.hour * 60 + now.minute) return null;
  final calendar = direction.gtfsCalendar;
  final service = direction.serviceId.trim();
  final previousDay =
      serviceMinute >= 24 * 60 ||
      (calendar == null && service == 'NIGHT_THSAT' && serviceMinute < 12 * 60);
  final day = DateTime.utc(
    now.year,
    now.month,
    now.day - (previousDay ? 1 : 0),
  );
  final runs = calendar?.runsOn(day) ?? _runsOn(service, day);
  return runs ? minute : null;
}

bool _knownService(String service) =>
    const {'1', '2', 'FESTIVO', 'NIGHT_THSAT'}.contains(service);

ItalianHoliday? holidayToday(DateTime instant) =>
    italianHolidayOn(romeWallTime(instant));

bool _runsOn(String service, DateTime serviceDay) {
  final weekday = serviceDay.weekday;
  final holiday = italianHolidayOn(serviceDay) != null;
  return switch (service) {
    '1' => !holiday && weekday >= DateTime.monday && weekday <= DateTime.friday,
    '2' => !holiday && weekday == DateTime.saturday,
    'FESTIVO' => holiday || weekday == DateTime.sunday,
    'NIGHT_THSAT' =>
      weekday == DateTime.thursday || weekday == DateTime.saturday,
    _ => false,
  };
}
