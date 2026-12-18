@TestOn('browser')
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/data/jivaio_store.dart';
import 'package:master_lines/i18n/app_language.dart';
import 'package:master_lines/models/transit_models.dart';
import 'package:master_lines/services/line_stop_search.dart';
import 'package:master_lines/services/upcoming_departures.dart';
import 'package:master_lines/ui/calendar_style.dart';
import 'package:master_lines/ui/public_pages.dart';

void main() {
  TransitTrip trip(String time, String arrival) => TransitTrip(
    id: 'trip-$time',
    departureTime: time,
    stops: [
      TransitStopTime(stopId: 'origin', name: 'Terminalbus', time: time),
      TransitStopTime(stopId: 'dest', name: 'Aquilone', time: arrival),
    ],
  );

  final line = TransitLine(
    id: '10',
    code: '1',
    name: 'Terminalbus – Aquilone',
    stopCount: 2,
    directions: [
      TransitDirection(
        id: '0',
        serviceId: '1',
        serviceLabel: 'Feriale (lun–ven)',
        originName: 'Terminalbus',
        destinationName: 'Aquilone',
        departures: const ['07:00', '08:00', '09:00'],
        stops: const [],
        trips: [
          trip('07:00', '07:30'),
          trip('08:00', '08:30'),
          trip('09:00', '09:30'),
        ],
      ),
    ],
  );

  Future<void> pump(WidgetTester tester, DateTime now) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    currentInstant = () => now;
    addTearDown(() => currentInstant = DateTime.now);
    final language = AppLanguage.forTesting();
    final store = JivaioStore()..isLoading = false;
    addTearDown(store.dispose);
    addTearDown(language.dispose);
    store.lines = [line];
    await tester.pumpWidget(
      LanguageScope(
        language: language,
        child: MaterialApp(
          home: LinesPage(
            store: store,
            loadSearchIndex: () async => const LineSearchIndex.empty(),
          ),
          onGenerateRoute: (settings) => MaterialPageRoute<void>(
            settings: settings,
            builder: (context) => LineDetailPage(store: store, lineId: '10'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('la stella salva e rimuove la linea senza aprire la scheda', (
    tester,
  ) async {
    await pump(tester, DateTime.utc(2026, 12, 17, 6, 45));
    final save = find.byTooltip('Salva linea');
    if (!const bool.fromEnvironment('JIVAIO_FAVORITES')) {
      expect(save, findsNothing);
      expect(find.byTooltip('Rimuovi dai preferiti'), findsNothing);
      return;
    }
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.byType(LineDetailPage), findsNothing);
    final remove = find.byTooltip('Rimuovi dai preferiti');
    expect(remove, findsOneWidget);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(save, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la scheda dice tra quanto parte il prossimo bus e si apre '
      'toccandola ovunque', (tester) async {
    // Thursday 17 December 2026, 07:45 in L'Aquila.
    await pump(tester, DateTime.utc(2026, 12, 17, 6, 45));
    expect(find.text('La prossima parte tra 15 min'), findsOneWidget);
    expect(find.byType(CalendarLegend), findsOneWidget);
    await tester.tap(find.text('Terminalbus – Aquilone').first);
    await tester.pumpAndSettle();
    expect(find.byType(LineDetailPage), findsOneWidget);
    expect(find.text('Verso Aquilone'), findsOneWidget);
    final legend = tester.widget<CalendarLegend>(
      find.byType(CalendarLegend).last,
    );
    expect(legend.active, CalendarKind.weekday);
    expect(
      find.text('Tocca un orario per vedere le fermate e i passaggi.'),
      findsWidgets,
    );
    // The trip still to come is open, not the first of the day.
    expect(find.text('Corsa delle 08:00'), findsWidgets);
    expect(find.text('Corsa delle 07:00'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dopo l’ultima corsa resta aperta la prima del giorno', (
    tester,
  ) async {
    // Thursday 17 December 2026, 22:00 in L'Aquila.
    await pump(tester, DateTime.utc(2026, 12, 17, 21));
    expect(find.text('Prima partenza domani alle 07:00'), findsOneWidget);
    await tester.ensureVisible(find.text('Vedi orari e fermate').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vedi orari e fermate').first);
    await tester.pumpAndSettle();
    expect(find.text('Corsa delle 07:00'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
