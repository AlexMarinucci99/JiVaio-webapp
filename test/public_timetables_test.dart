import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/data/public_timetables.dart';
import 'package:master_lines/models/transit_models.dart';
import 'package:master_lines/services/line_stop_search.dart';
import 'package:master_lines/services/upcoming_departures.dart';

void main() {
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
