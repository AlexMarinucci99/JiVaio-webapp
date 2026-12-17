import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/models/transit_models.dart';
import 'package:master_lines/theme/jivaio_theme.dart';
import 'package:master_lines/ui/calendar_style.dart';

TransitDirection _direction(String serviceId, [String label = '']) =>
    TransitDirection(
      id: serviceId,
      serviceId: serviceId,
      serviceLabel: label,
      originName: 'A',
      destinationName: 'B',
      departures: const [],
      stops: const [],
    );

void main() {
  test('ogni tipo di giorno ha il suo colore', () {
    expect(calendarKindOf(_direction('1')), CalendarKind.weekday);
    expect(calendarKindOf(_direction('2')), CalendarKind.saturday);
    expect(calendarKindOf(_direction('FESTIVO')), CalendarKind.holiday);
    expect(calendarKindOf(_direction('NIGHT_THSAT')), CalendarKind.night);
    expect(
      calendarKindOf(_direction('', 'Festivo (domeniche e festività)')),
      CalendarKind.holiday,
    );
    expect(calendarKindOf(_direction('', 'Orari generali')), isNull);
    expect(calendarColorOf(_direction('2')), JivaioColors.saturday);
    expect(calendarColorOf(null), JivaioColors.blue);
    final colors = CalendarKind.values.map((kind) => kind.color).toSet();
    expect(colors, hasLength(CalendarKind.values.length));
  });
}
