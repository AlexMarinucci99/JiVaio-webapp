import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/data/gtfs_repository.dart';

void main() {
  test('esporta esempi GTFS per i test SQL', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final lines = await const GtfsRepository().loadLines();
    final samples = lines
        .where((line) => ['1', 'A'].contains(line.code))
        .take(2)
        .map(
          (line) => line
              .copyWith(
                directions: line.directions
                    .take(2)
                    .map(
                      (direction) => direction.copyWith(
                        trips: direction.trips.take(2).toList(),
                      ),
                    )
                    .toList(),
              )
              .toJson(),
        )
        .toList();
    File('supabase/tests/fixtures/gtfs.json').writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(samples)}\n',
    );
  }, skip: Platform.environment['JIVAIO_EXPORT_FIXTURE'] != '1');
}
