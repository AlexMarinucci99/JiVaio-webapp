import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/services/italian_holidays.dart';
import 'package:master_lines/services/upcoming_departures.dart';

void main() {
  test('riconosce le festività fisse', () {
    for (final (month, day) in [
      (1, 1),
      (1, 6),
      (4, 25),
      (5, 1),
      (6, 2),
      (8, 15),
      (10, 4),
      (11, 1),
      (12, 8),
      (12, 25),
      (12, 26),
    ]) {
      expect(italianHolidayOn(DateTime(2026, month, day))?.isLocal, false);
    }
    expect(italianHolidayOn(DateTime(2025, 10, 4)), isNull);
    expect(italianHolidayOn(DateTime(2027, 3, 29)), isNull);
    expect(
      italianHolidayOn(DateTime(2026, 6, 10))?.isLocal,
      includeLocalPatron ? true : null,
    );
    expect(holidayToday(DateTime.utc(2026, 12, 24, 23))?.name, 'Natale');
  });
}
