import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/data/public_timetables.dart';
import 'package:master_lines/models/transit_models.dart';
import 'package:master_lines/services/line_section.dart';

void main() {
  final rows = jsonDecode(
    File('assets/search/public_lines.json').readAsStringSync(),
  ) as List;
  final lines = [for (final row in rows) TransitLine.fromJson(unpackLine(row))];
  Set<String> codes(LineSection section, {String? service}) => {
    for (final source in lines)
      if (section
          .select(source)
          .directions
          .any((d) => service == null || d.serviceId == service))
        source.code,
  };
  test('stazione centrale, senza omonime, comprese le deviazioni 2UF', () {
    expect(codes(LineSection.station), {
      'A',
      'B',
      '1',
      '2',
      '2U',
      '11',
      '11A',
      '12A',
      '15',
      '17',
    });
    expect(codes(LineSection.station, service: 'FESTIVO'), {'1', '2U', '11'});
    final live = lines.singleWhere((l) => l.code == '2U');
    final view = LineSection.station.select(live);
    expect(
      view.directions
          .where((d) => d.serviceId == 'FESTIVO')
          .expand((d) => d.trips),
      hasLength(5),
    );
    expect(
      live.directions
          .where((d) => d.serviceId == 'FESTIVO')
          .expand((d) => d.trips),
      hasLength(22),
    );
  });

  test(
    'Coppito, Roio e Centro mostrano solo le corse con fermate del polo',
    () {
      expect(LineSection.campuses, [
        LineSection.coppito,
        LineSection.roio,
        LineSection.centro,
      ]);
      expect(
        codes(LineSection.coppito),
        containsAll(['A', 'B', '1', '2U', '14D']),
      );
      expect(codes(LineSection.roio), {'11', '11A'});
      expect(
        codes(LineSection.centro),
        containsAll(['A', 'B', '1', 'NC', 'CR']),
      );
      expect(codes(LineSection.roio, service: 'FESTIVO'), isEmpty);
      expect(codes(LineSection.coppito, service: 'FESTIVO'), {'2U'});
      expect(codes(LineSection.centro, service: 'FESTIVO'), {'2U', 'NC'});
      for (final section in LineSection.campuses) {
        expect(codes(section), isNot(contains('TAS')));
        for (final line in lines) {
          for (final d in section.select(line).directions) {
            expect(d.departures, d.trips.map((t) => t.departureTime));
            for (final trip in d.trips) {
              expect(
                trip.stops.any((s) => section.servesCampusStop(line.code, s)),
                isTrue,
              );
            }
          }
        }
      }
    },
  );

  test('ex Caserma Rossi mantiene i passaggi non pubblicati senza stime', () {
    final cr = lines.singleWhere((l) => l.code == 'CR');
    expect(cr.directions.map((d) => d.serviceId), ['1', '2']);
    for (final d in cr.directions) {
      expect(d.trips, hasLength(45));
      expect(d.departures.first, '07:30');
      expect(d.departures.last, '20:30');
      expect(d.trips[1].stops, hasLength(5));
      expect(d.trips[1].stops[1].time, '--:--');
      expect(d.trips.last.stops.last.time, '20:40');
    }
  });

  test('Thales distingue le partenze dei due sensi e il sabato', () {
    final tas = lines.singleWhere((l) => l.code == 'TAS');
    List<String> departures(String id) =>
        tas.directions.singleWhere((d) => d.id == id).departures;
    expect(departures('0-1'), ['07:30', '07:35', '08:20', '09:51', '15:45']);
    expect(departures('0-2'), departures('0-1'));
    expect(departures('1-1'), ['16:20', '17:25', '17:55', '18:15']);
    expect(departures('1-2'), ['16:20']);
  });

  test('scuole, orari ai plessi, esclusioni e assenza di festivi', () {
    expect(
      codes(LineSection.school),
      containsAll(['1', 'B', '14D', '6', '9', '6S']),
    );
    expect(codes(LineSection.school), isNot(contains('LN')));
    expect(codes(LineSection.school, service: 'FESTIVO'), isEmpty);
    final m6 = LineSection.school.select(
      lines.singleWhere((l) => l.code == '6'),
    );
    expect(m6.directions.first.departures, containsAll(['12:10', '14:05']));
    for (final l in lines) {
      for (final d in LineSection.school.select(l).directions) {
        expect(
          d.trips.any((t) => t.note.toLowerCase().contains('non scolastica')),
          isFalse,
        );
        expect(d.departures, d.trips.map((t) => t.departureTime));
      }
    }
  });
}
