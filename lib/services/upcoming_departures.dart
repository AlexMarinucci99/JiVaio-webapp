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

/// The public timetable includes dated schedules only on their service days.
/// A departure after 24:00 belongs to the preceding civil day's service.
TransitDirection? datedDirectionForToday(
  TransitDirection direction,
  DateTime instant,
) {
  final calendar = direction.gtfsCalendar;
  if (calendar == null) return direction;
  final wallTime = romeWallTime(instant);
  final today = DateTime.utc(wallTime.year, wallTime.month, wallTime.day);
  final previous = today.subtract(const Duration(days: 1));
  final runsToday = calendar.runsOn(today);
  final runsPrevious = calendar.runsOn(previous);
  if (!runsToday && !runsPrevious) return null;

  bool isToday(String time) {
    final hour = int.tryParse(time.split(':').first.trim());
    if (hour == null || hour < 0 || hour >= 48) return false;
    return hour >= 24 ? runsPrevious : runsToday;
  }

  final trips = direction.trips
      .where((trip) => isToday(trip.departureTime))
      .toList();
  final departures = direction.departures.where(isToday).toList();
  if (trips.isEmpty && departures.isEmpty) return null;
  if (trips.length == direction.trips.length &&
      departures.length == direction.departures.length) {
    return direction;
  }
  return direction.copyWith(
    trips: trips,
    departures: departures,
    stops: trips.isEmpty ? const [] : trips.first.stops,
  );
}

/// Returns only departures on the current Rome civil day, at or after the
/// current minute. Unrecognized calendars are never assumed to run daily.
UpcomingDepartures upcomingDepartures(
  Iterable<TransitDirection> directions,
  DateTime instant, {
  int limit = 4,
}) {
  final now = romeWallTime(instant);
  final today = DateTime.utc(now.year, now.month, now.day);
  final currentMinute = now.hour * 60 + now.minute;
  final matches = <({int minute, int order, UpcomingDeparture departure})>[];
  var hasTimes = false;
  var hasUnknownCalendar = false;
  var order = 0;

  for (final direction in directions) {
    final service = direction.serviceId.trim();
    final gtfs = direction.gtfsCalendar;
    for (final raw in direction.departures) {
      final time = raw.trim();
      final parsed = RegExp(r'^(\d{1,2}):([0-5]\d)(?::[0-5]\d)?$')
          .firstMatch(time);
      if (parsed == null) continue;
      final hour = int.parse(parsed.group(1)!);
      if (hour >= 48) continue;
      hasTimes = true;
      if (gtfs == null && !_knownService(service)) {
        hasUnknownCalendar = true;
        continue;
      }
      final minute = (hour % 24) * 60 + int.parse(parsed.group(2)!);
      final previousDay =
          hour >= 24 || (gtfs == null && service == 'NIGHT_THSAT' && hour < 12);
      final serviceDay = previousDay
          ? today.subtract(const Duration(days: 1))
          : today;
      final runs = gtfs?.runsOn(serviceDay) ?? _runsOn(service, serviceDay);
      if (minute < currentMinute || !runs) {
        continue;
      }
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
