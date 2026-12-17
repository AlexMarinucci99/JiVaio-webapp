import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/services/line_code_order.dart';

void main() {
  test('A e B precedono i codici numerici e le loro varianti', () {
    final codes = [
      'NC',
      '6S',
      '11A',
      '  b ',
      '19',
      '1',
      '14D',
      '6',
      '2U',
      'A',
      '11',
      '2',
      '6D',
      '10',
      '7',
      '14',
    ];

    codes.sort(compareLineCodes);

    expect(codes, [
      'A',
      '  b ',
      '1',
      '2',
      '2U',
      '6',
      '6D',
      '6S',
      '7',
      '10',
      '11',
      '11A',
      '14',
      '14D',
      '19',
      'NC',
    ]);
  });
}
