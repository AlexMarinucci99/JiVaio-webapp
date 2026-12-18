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

  test('poli Univaq, conservatorio e collegamenti del prospetto AMA', () {
    expect(
      codes(LineSection.university),
      containsAll(['A', 'B', '1', '11A', '2U', '14D', '8', '9']),
    );
    expect(codes(LineSection.university), isNot(contains('NB')));
    expect(codes(LineSection.university, service: 'FESTIVO'), {'2U', '14D'});
  });
}
