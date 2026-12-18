import '../models/transit_models.dart';

/// AMA, Elenco linee > Scuole, eight school sheets checked 18 Dec 2026.
/// A sheet can give the departure at the school instead of the terminus
/// (e.g. M6 at Colle Sapone). Require both a time and a matching itinerary.
/// Sheet codes 4 and 19 are now included in lines 1 and 2, respectively.
final _schools = <({RegExp stops, Map<String, List<String>> times})>[
  // Carducci
  (
    stops: RegExp(
      'puccini giacomo|silone.*scuol|colle sapone scuole',
      caseSensitive: false,
    ),
    times: {
      '10': ['14:05'],
      '11': ['13:05', '13:40'],
      '12': ['06:50', '07:30'],
      '12A': ['07:05'],
      '13': ['06:55', '07:20', '13:35', '13:40'],
      '15': ['07:15'],
      '16': ['14:05'],
      '16A': ['13:07'],
      '2U': ['13:08'],
      '6D': ['07:10'],
      '6S': ['13:40', '14:05'],
      '7': ['14:10'],
      '8': ['07:30', '14:07'],
      '9': ['13:40'],
    },
  ),
  // ColleSapone
  (
    stops: RegExp(
      'colle sapone scuole|silone.*collesapone|via colle sapone retro',
      caseSensitive: false,
    ),
    times: {
      '1': ['12:30', '13:50'],
      '10': ['14:05'],
      '11': ['13:05', '13:40'],
      '12': ['06:50', '07:30', '13:45', '14:03'],
      '12A': ['07:05', '13:30', '14:10'],
      '13': ['06:55', '07:05', '07:20', '13:35', '13:40', '14:05'],
      '15': ['07:15', '12:45', '13:50', '14:05'],
      '16': ['14:05'],
      '16A': ['12:17', '13:07'],
      '2': ['07:50', '12:35', '13:50'],
      '2U': ['13:08'],
      '3': ['13:35'],
      '5': ['07:40', '12:25', '13:45'],
      '6': ['12:20', '14:10'],
      '6D': ['07:10'],
      '6S': ['13:40', '14:05'],
      '7': ['14:10'],
      '8': ['07:30'],
    },
  ),
  // Cotugno
  (
    stops: RegExp('da vinci|ficara|via carducci', caseSensitive: false),
    times: {
      '1': [
        '07:15',
        '07:25',
        '07:35',
        '07:40',
        '07:43',
        '07:56',
        '12:15',
        '12:17',
        '13:15',
        '13:17',
        '13:20',
      ],
      '11': ['07:10'],
      '12': ['07:30'],
      '13': ['13:30'],
      '3': ['07:30', '07:35', '07:50', '12:15', '13:15'],
      '6S': ['13:17', '13:55'],
    },
  ),
  // DaVinci
  (
    stops: RegExp(
      'colle sapone scuole|via silone|via puccini giacomo|croce rossa|de gasperi',
      caseSensitive: false,
    ),
    times: {
      '1': ['13:50'],
      '12': ['06:50', '13:15', '13:45', '14:03'],
      '12A': ['07:05', '13:30', '14:10'],
      '13': ['06:55', '07:05', '13:15', '13:35', '13:40', '14:00', '14:05'],
      '15': ['12:45', '14:05'],
      '2': ['07:50', '13:50'],
      '2U': ['13:15'],
      '3': ['13:35'],
    },
  ),
  // Mazzini
  (
    stops: RegExp('mazzini|mulino di pile|variante pile', caseSensitive: false),
    times: {
      '11': ['07:10'],
      '12A': ['07:35'],
      '2': ['07:50', '07:52', '08:00', '13:15', '14:05'],
    },
  ),
  // Pettino
  (
    stops: RegExp('pettino.*scuol|ficara|via carducci', caseSensitive: false),
    times: {
      '1': ['07:25', '07:43', '13:15'],
      '11': ['07:10'],
      '13': ['13:30'],
      '14D': ['07:15'],
      '15': ['07:05', '13:30'],
      '3': ['07:30', '07:50', '08:00', '13:20', '13:30', '14:07', '14:10'],
    },
  ),
  // Sassa
  (
    stops: RegExp('scuola media sassa|pianola', caseSensitive: false),
    times: {
      '10': ['07:10'],
      '12': ['07:25'],
      '13': ['14:08'],
    },
  ),
  // Paganica
  (
    stops: RegExp(
      'via onna paganica|scuola media paganica',
      caseSensitive: false,
    ),
    times: {
      '6D': ['14:05'],
      '6S': ['07:30', '14:05'],
    },
  ),
];

bool servesSchool(String code, TransitTrip trip) {
  final note = '${trip.headsign} ${trip.note}'.toLowerCase();
  if (note.contains('non scolastica') ||
      note.contains('solo nei giorni di chiusura')) {
    return false;
  }
  if (note.contains('scolastica') ||
      note.contains('durante i giorni di apertura delle scuole') ||
      note.contains('colle sapone')) {
    return true;
  }
  for (final school in _schools) {
    final times = school.times[code];
    if (times == null) continue;
    final fromTerminus = times.contains(trip.departureTime);
    if (trip.stops.any(
      (s) =>
          (fromTerminus || times.contains(s.time)) &&
          school.stops.hasMatch(s.name),
    )) {
      return true;
    }
  }
  return false;
}
