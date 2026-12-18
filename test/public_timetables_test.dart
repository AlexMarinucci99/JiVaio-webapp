import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/data/public_timetables.dart';
import 'package:master_lines/models/transit_models.dart';
import 'package:master_lines/services/line_stop_search.dart';
import 'package:master_lines/services/upcoming_departures.dart';

void main() {
  test('passaggi con fermata condivisa conservano sequenza, tempi e GTFS', () {
    final row = jsonDecode(
      File('assets/search/public_lines.json').readAsStringSync(),
    ) as List;
    for (final line in row) {
      final templates = line['templates'] as List;
      final directions = line['payload']['directions'] as List;
      final trips = directions.expand((d) => d['trips'] as List).toList();
      final original = [for (final trip in trips) trip['stops'] as List];
      unpackLine(line);
      for (final (i, trip) in trips.indexed) {
        final stops = trip['stops'] as List<TransitStopTime>;
        expect(stops.length, original[i].length);
        for (final (j, stop) in stops.indexed) {
          final source = original[i][j];
          if (source is! List) {
            expect(stop.toJson(), TransitStopTime.fromJson(source).toJson());
            continue;
          }
          final base = templates[source[0]];
          final time = source[1];
          final gtfs = base['gtfs'];
          final expected = <String, dynamic>{
            ...base as Map<String, dynamic>,
            'time': time,
            if (gtfs?['sequence'] == 0)
              'gtfs': {
                ...gtfs as Map<String, dynamic>,
                'sequence': j + 1,
                'arrivalTime': '$time:00',
                'departureTime': '$time:00',
              },
          };
          expect(stop.toJson(), TransitStopTime.fromJson(expected).toJson());
        }
      }
    }
  });

  test(
    'il pacchetto pubblico conserva orari e scade al cambio di versione',
    () {
      final rows = (jsonDecode(
        File('assets/search/public_lines.json').readAsStringSync(),
      ) as List).cast<Map<String, dynamic>>();
      final cache = PublicTimetables();
      final codes = <String>{};
      for (final row in rows) {
        final line = TransitLine.fromJson(unpackLine(row));
        expect(line.id, row['id']);
        expect(line.isVisible, isTrue);
        expect(codes.add(line.code), isTrue);
        cache.remember(row, line);
        expect(cache.lookup(row), same(line));
        expect(cache.lookup({...row, 'revision': -1}), isNull);
        expect(cache.lookup({...row, 'updated_at': 'changed'}), isNull);
        if (line.code == 'LN') {
          expect(line.name, 'Linea Notturna');
          expect(line.id, '31');
          for (final query in ['LN', 'Linea Notturna', 'Navetta Notturna']) {
            expect(
              searchLine(
                line,
                line.directions,
                query,
                const LineSearchIndex.empty(),
              )?.kind,
              LineMatchKind.line,
              reason: query,
            );
          }
          expect(
            schedulesForDay(line.directions, DateTime.utc(2026, 12, 26)),
            isEmpty,
          );
          expect(
            schedulesForDay(
              line.directions,
              DateTime.utc(2026, 12, 19),
            ).expand((d) => d.departures),
            ['21:30', '23:30', '24:40', '25:30'],
          );
        }
      }
      expect(codes, containsAll(['A', 'B', 'NC', 'LN']));
    },
  );
}
