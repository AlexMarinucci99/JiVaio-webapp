import '../models/transit_models.dart';
import 'italian_holidays.dart';

/// Clock used by the public pages; tests may replace it.
DateTime Function() currentInstant = DateTime.now;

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
/// current minute. [directions] are the timetables of one direction: only
/// the timetable chosen for the service day by [scheduleForDay] (plus any
/// night supplement) contributes. Unrecognized calendars are never assumed
/// to run daily, and identical times of one timetable are shown once.
UpcomingDepartures upcomingDepartures(
  Iterable<TransitDirection> directions,
  DateTime instant, {
  int limit = 4,
}) {
  final now = romeWallTime(instant);
  final siblings = directions.toList();
  final matches = <({int minute, int order, UpcomingDeparture departure})>[];
  final seen = <String>{};
  var hasTimes = false;
  var hasUnknownCalendar = false;
  var order = 0;

  // Resolve each service day just once for all departures on the card.
  final today = serviceDayOf(now);
  final active = schedulesForDay(siblings, today).map((d) => d.id).toSet();
  Set<String>? previous;
  for (final direction in siblings) {
    final kind = _scheduleKind(direction);
    for (final raw in direction.departures) {
      final time = raw.trim();
      final parsed = _serviceTime(time);
      if (parsed == null) continue;
      hasTimes = true;
      if (kind == _ScheduleKind.unknown) {
        hasUnknownCalendar = true;
        continue;
      }
      final minute = parsed % 1440;
      if (minute < now.hour * 60 + now.minute) continue;
      final overnight =
          parsed >= 1440 || (kind == _ScheduleKind.night && parsed < 720);
      final ids = overnight
          ? (previous ??= schedulesForDay(
              siblings,
              today.subtract(const Duration(days: 1)),
            ).map((d) => d.id).toSet())
          : active;
      if (!ids.contains(direction.id)) continue;
      if (!seen.add('${direction.id}|$parsed')) continue;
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
        : hasUnknownCalendar && matches.isEmpty
        ? UpcomingEmptyReason.calendarUnknown
        : UpcomingEmptyReason.noneToday,
  );
}

/// Rome civil date of [romeNow], as a UTC midnight usable as service day.
DateTime serviceDayOf(DateTime romeNow) =>
    DateTime.utc(romeNow.year, romeNow.month, romeNow.day);

/// Rome service day for an instant.
DateTime romeServiceDay(DateTime instant) =>
    serviceDayOf(romeWallTime(instant));

enum _ScheduleKind { manual, gtfs, night, unknown }

_ScheduleKind _scheduleKind(TransitDirection direction) {
  if (direction.gtfsCalendar != null) return _ScheduleKind.gtfs;
  final service = _effectiveService(direction);
  if (service == null) return _ScheduleKind.unknown;
  return service == 'NIGHT_THSAT' ? _ScheduleKind.night : _ScheduleKind.manual;
}

/// Manual timetables saved without a service id keep their label.
String? _effectiveService(TransitDirection direction) {
  final service = direction.serviceId.trim();
  if (_knownService(service)) return service;
  if (service.isNotEmpty) return null;
  final label = direction.serviceLabel.trim().toLowerCase();
  if (label.startsWith('feriale')) return '1';
  if (label.startsWith('sabato')) return '2';
  if (label.startsWith('festiv')) return 'FESTIVO';
  if (label.startsWith('notturno')) return 'NIGHT_THSAT';
  return null;
}

String _isoDate(DateTime day) => day.toIso8601String().substring(0, 10);

bool _withinRange(GtfsServiceCalendar calendar, DateTime day) {
  final date = _isoDate(day);
  return date.compareTo(calendar.startDate) >= 0 &&
      date.compareTo(calendar.endDate) <= 0;
}

/// Weekdays on which a dated GTFS calendar actually ran.
Set<int> _calendarWeekdays(GtfsServiceCalendar calendar) => {
  ...calendar.weekdays,
  for (final entry in calendar.exceptions.entries)
    if (entry.value)
      if (DateTime.tryParse(entry.key) case final date?) date.weekday,
};

/// The kind of day a GTFS calendar represents, used as an ordinary weekly
/// timetable outside its dates: Tue–Fri becomes Mon–Fri, Saturday stays
/// Saturday, Sunday also covers public holidays.
bool _recurringRunsOn(GtfsServiceCalendar calendar, DateTime day) {
  final weekdays = _calendarWeekdays(calendar);
  if (weekdays.isEmpty) return false;
  final holiday = italianHolidayOn(day) != null;
  if (weekdays.every((weekday) => weekday <= DateTime.friday)) {
    return !holiday && day.weekday <= DateTime.friday;
  }
  if (weekdays.length == 1 && weekdays.first == DateTime.sunday) {
    return holiday || day.weekday == DateTime.sunday;
  }
  return !holiday && weekdays.contains(day.weekday);
}

/// Lower is better; null when the timetable does not apply to [day].
int? _scheduleRank(
  TransitDirection direction,
  DateTime day,
  Iterable<TransitDirection> siblings,
) {
  switch (_scheduleKind(direction)) {
    case _ScheduleKind.manual:
      return _runsOn(_effectiveService(direction)!, day) ? 0 : null;
    case _ScheduleKind.gtfs:
      final calendar = direction.gtfsCalendar!;
      if (calendar.runsOn(day)) return 1;
      // A feed is authoritative for its own dates, so its timetables become
      // a recurring base only outside every imported period.
      final covered = siblings.any(
        (sibling) =>
            sibling.gtfsCalendar != null &&
            _withinRange(sibling.gtfsCalendar!, day),
      );
      if (covered) return null;
      return _recurringRunsOn(calendar, day) ? 2 : null;
    case _ScheduleKind.night:
    case _ScheduleKind.unknown:
      return null;
  }
}

/// Chooses the one timetable of a direction that applies to a service day.
/// Curated timetables of the gestionale come first, then GTFS dates that
/// match exactly, then imported GTFS timetables reused as ordinary weekly
/// base. Night supplements are separate and never replace the day timetable.
TransitDirection? scheduleForDay(
  Iterable<TransitDirection> schedules,
  DateTime serviceDay,
) {
  final day = serviceDayOf(serviceDay);
  TransitDirection? best;
  int? bestRank;
  for (final direction in schedules) {
    final rank = _scheduleRank(direction, day, schedules);
    if (rank == null) continue;
    if (bestRank == null || rank < bestRank) {
      best = direction;
      bestRank = rank;
    }
  }
  return best;
}

/// Timetables valid on [serviceDay]: the chosen one and night supplements.
List<TransitDirection> schedulesForDay(
  Iterable<TransitDirection> schedules,
  DateTime serviceDay,
) {
  final day = serviceDayOf(serviceDay);
  final main = scheduleForDay(schedules, day);
  return [
    ?main,
    for (final direction in schedules)
      if (_scheduleKind(direction) == _ScheduleKind.night &&
          _runsOn('NIGHT_THSAT', day))
        direction,
  ];
}

/// The first day after [serviceDay], within a week, with a timetable.
({DateTime day, TransitDirection direction})? nextScheduledDay(
  Iterable<TransitDirection> schedules,
  DateTime serviceDay, {
  int days = 7,
}) {
  final day = serviceDayOf(serviceDay);
  for (var offset = 1; offset <= days; offset++) {
    final candidate = DateTime.utc(day.year, day.month, day.day + offset);
    final direction = scheduleForDay(schedules, candidate);
    if (direction != null &&
        (direction.departures.isNotEmpty || direction.trips.isNotEmpty)) {
      return (day: candidate, direction: direction);
    }
  }
  return null;
}

/// First departure of the next day with service, for empty cards.
({DateTime day, String time, TransitDirection direction})? nextDeparture(
  Iterable<TransitDirection> schedules,
  DateTime instant,
) {
  final next = nextScheduledDay(schedules, romeServiceDay(instant));
  if (next == null) return null;
  final sources = next.direction.departures.isNotEmpty
      ? next.direction.departures
      : [for (final trip in next.direction.trips) trip.departureTime];
  String? first;
  int? firstMinute;
  for (final time in sources) {
    final minute = _serviceTime(time);
    if (minute == null || minute >= 24 * 60) continue;
    if (firstMinute == null || minute < firstMinute) {
      first = time.trim();
      firstMinute = minute;
    }
  }
  return first == null
      ? null
      : (day: next.day, time: first, direction: next.direction);
}

/// Short calendar name of a timetable for the public pages.
String scheduleDayLabel(TransitDirection direction) {
  final calendar = direction.gtfsCalendar;
  if (calendar == null) {
    final label = direction.serviceLabel.trim();
    return label.isNotEmpty ? label : transitServiceLabel(direction.serviceId);
  }
  final weekdays = _calendarWeekdays(calendar);
  if (weekdays.isEmpty) return direction.serviceLabel;
  if (weekdays.every((weekday) => weekday <= DateTime.friday)) {
    return 'Feriale (lun–ven)';
  }
  if (weekdays.length == 1 && weekdays.first == DateTime.saturday) {
    return 'Sabato';
  }
  if (weekdays.length == 1 && weekdays.first == DateTime.sunday) {
    return 'Festivo';
  }
  return direction.serviceLabel;
}

/// Splits the timetables of a line into Andata and Ritorno, or into the
/// single circuits of a circular line.
List<({String title, List<TransitDirection> schedules})> directionSlots(
  TransitLine line,
  List<TransitDirection> directions,
) {
  if (directions.isEmpty) return [];
  if (line.isCircular) {
    return [
      for (final direction in directions)
        (title: direction.id, schedules: [direction]),
    ];
  }
  final outbound = <TransitDirection>[];
  final inbound = <TransitDirection>[];
  for (final (index, direction) in directions.indexed) {
    (isReturnDirection(direction, index) ? inbound : outbound).add(direction);
  }
  return [
    (title: 'Andata', schedules: outbound),
    (title: 'Ritorno', schedules: inbound),
  ];
}

bool isReturnDirection(TransitDirection direction, int index) {
  final id = direction.id.toLowerCase();
  final isReturn =
      id.contains('return') || id.contains('inbound') || id.startsWith('1');
  final isOutbound = id.contains('outbound') || id.startsWith('0');
  return isReturn || (!isOutbound && index.isOdd);
}

/// Trips of a timetable without exact copies: the same departure serving the
/// same stops at the same times is listed once. Indexes refer to
/// [TransitDirection.trips].
List<int> distinctTripIndexes(TransitDirection direction) {
  final seen = <String>{};
  return [
    for (final (index, trip) in direction.trips.indexed)
      if (seen.add(
        [
          trip.departureTime.trim(),
          for (final stop in trip.stops)
            '${stop.stopId}@${stop.gtfs?['arrivalTime'] ?? stop.time}/'
                '${stop.gtfs?['departureTime'] ?? stop.time}',
        ].join('|'),
      ))
        index,
  ];
}

final _timePattern = RegExp(r'^(\d{1,2}):([0-5]\d)(?::[0-5]\d)?$');

int? _serviceTime(String time) {
  final match = _timePattern.firstMatch(time.trim());
  if (match == null) return null;
  final hour = int.parse(match.group(1)!);
  return hour < 48 ? hour * 60 + int.parse(match.group(2)!) : null;
}

/// Civil minute of a scheduled departure or stop passage later today in Rome.
/// [siblings] are the other timetables of the same direction: the passage
/// counts only when [direction] is the timetable chosen for its service day.
int? upcomingServiceMinute(
  TransitDirection direction,
  String time,
  DateTime romeNow, {
  Iterable<TransitDirection>? siblings,
}) {
  final parsed = _serviceTime(time);
  return parsed == null
      ? null
      : _upcomingMinute(direction, parsed, romeNow, siblings ?? [direction]);
}

int? _upcomingMinute(
  TransitDirection direction,
  int serviceMinute,
  DateTime now,
  Iterable<TransitDirection> siblings,
) {
  final minute = serviceMinute % (24 * 60);
  if (minute < now.hour * 60 + now.minute) return null;
  final previousDay =
      serviceMinute >= 24 * 60 ||
      (_scheduleKind(direction) == _ScheduleKind.night &&
          serviceMinute < 12 * 60);
  final day = DateTime.utc(
    now.year,
    now.month,
    now.day - (previousDay ? 1 : 0),
  );
  final runs = schedulesForDay(siblings, day).any(
    (candidate) =>
        identical(candidate, direction) || candidate.id == direction.id,
  );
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
      !holiday &&
          (weekday == DateTime.thursday || weekday == DateTime.saturday),
    _ => false,
  };
}
