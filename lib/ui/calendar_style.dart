import 'package:flutter/material.dart';

import '../i18n/app_language.dart';
import '../models/transit_models.dart';
import '../services/upcoming_departures.dart';
import '../theme/jivaio_theme.dart';

/// The kind of day a timetable runs on. Each kind has its own colour, used
/// the same way everywhere (time pills, calendar labels, legend), so the
/// colour alone tells weekday, Saturday and holiday timetables apart, and
/// the written label is always next to it for who does not see colours.
enum CalendarKind {
  weekday('Feriale', JivaioColors.weekday),
  saturday('Sabato', JivaioColors.saturday),
  holiday('Festivo', JivaioColors.holiday),
  night('Notturno', JivaioColors.night);

  const CalendarKind(this.label, this.color);
  final String label;
  final Color color;
}

CalendarKind? calendarKindOf(TransitDirection direction) {
  final service = direction.serviceId.trim();
  switch (service) {
    case '1':
      return CalendarKind.weekday;
    case '2':
      return CalendarKind.saturday;
    case 'FESTIVO':
      return CalendarKind.holiday;
    case 'NIGHT_THSAT':
      return CalendarKind.night;
  }
  final label = scheduleDayLabel(direction).trim().toLowerCase();
  if (label.startsWith('feriale')) return CalendarKind.weekday;
  if (label.startsWith('sabato')) return CalendarKind.saturday;
  if (label.startsWith('festiv') || label.startsWith('domenic')) {
    return CalendarKind.holiday;
  }
  if (label.startsWith('nott')) return CalendarKind.night;
  return null;
}

Color calendarColorOf(TransitDirection? direction) =>
    (direction == null ? null : calendarKindOf(direction))?.color ??
    JivaioColors.blue;

/// A small coloured dot, the mark of a calendar kind.
class CalendarDot extends StatelessWidget {
  const CalendarDot({required this.color, this.size = 10, super.key});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    ),
  );
}

/// One quiet line that explains the colours. The calendar in use is
/// written in bold; the others stay light.
class CalendarLegend extends StatelessWidget {
  const CalendarLegend({this.active, super.key});
  final CalendarKind? active;

  @override
  Widget build(BuildContext context) {
    const kinds = [
      CalendarKind.weekday,
      CalendarKind.saturday,
      CalendarKind.holiday,
    ];
    return Semantics(
      container: true,
      child: Wrap(
        spacing: 14,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final kind in kinds)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CalendarDot(color: kind.color, size: 9),
                const SizedBox(width: 5),
                TText(
                  kind.label,
                  style: TextStyle(
                    fontSize: 13,
                    color: kind == active
                        ? JivaioColors.navy
                        : JivaioColors.muted,
                    fontWeight: kind == active
                        ? FontWeight.w800
                        : FontWeight.w500,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
