@TestOn('browser')
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/data/jivaio_store.dart';
import 'package:master_lines/features/home/presentation/widgets/home_hero.dart';
import 'package:master_lines/i18n/app_language.dart';
import 'package:master_lines/models/transit_models.dart';
import 'package:master_lines/services/line_stop_search.dart';
import 'package:master_lines/services/upcoming_departures.dart';
import 'package:master_lines/ui/public_pages.dart';

void main() {
  testWidgets('la ricerca home trova una fermata storica, segnalandola', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final language = AppLanguage.forTesting();
    final store = JivaioStore()..isLoading = false;
    store.lines = [
      const TransitLine(
        id: '28',
        code: 'B',
        name: 'Linea B',
        stopCount: 2,
        directions: [
          TransitDirection(
            id: 'outbound',
            originName: 'Terminalbus',
            destinationName: 'Ospedale',
            serviceId: '1',
            serviceLabel: 'Feriale',
            departures: [],
            stops: [],
          ),
        ],
      ),
    ];
    const index = LineSearchIndex([
      SupplementalLine(
        code: 'B',
        lineId: '28',
        sourceUrl: 'https://www.ama.laquila.it/',
        roads: [],
        historicalStops: ['Viale XXV Aprile fronte Via Carabba'],
      ),
    ], reviewedAt: '2026-11-30');
    await tester.pumpWidget(
      LanguageScope(
        language: language,
        child: MaterialApp(
          onGenerateRoute: (settings) => MaterialPageRoute<void>(
            settings: settings,
            builder: (context) => settings.name == '/lines'
                ? LinesPage(store: store, loadSearchIndex: () async => index)
                : Scaffold(body: HomeHero(onOpenLines: () {})),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'via carabba');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(TextField)).width, 520);
    expect(
      find.text(
        'Fermata da verificare (dati precedenti): Viale XXV Aprile fronte Via Carabba',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'Dati precedenti: fermata e servizio sono da verificare con AMA.',
      ),
      findsWidgets,
    );
    expect(find.text('Fonte AMA'), findsWidgets);
    expect(find.text('Fonti consultate il 2026-11-30'), findsOneWidget);
  });
  group('orario del giorno senza menu del calendario', () {
    const origin = TransitStopTime(
      stopId: 'origin',
      name: 'Terminalbus',
      time: '09:00',
    );
    const destination = TransitStopTime(
      stopId: 'dest',
      name: 'Aquilone',
      time: '09:30',
    );
    TransitStopTime intermediate(String time) =>
        TransitStopTime(stopId: 'mid', name: 'Via Amiternum', time: time);
    GtfsServiceCalendar calendar(String date) => GtfsServiceCalendar(
      startDate: '2026-11-03',
      endDate: '2026-11-07',
      weekdays: const [],
      exceptions: {date: true},
    );
    final line = TransitLine(
      id: '10',
      code: '1',
      name: 'Terminalbus – Aquilone',
      stopCount: 3,
      directions: [
        const TransitDirection(
          id: '0',
          serviceId: '1',
          serviceLabel: 'Feriale (lun–ven)',
          originName: 'Terminalbus',
          destinationName: 'Aquilone',
          departures: ['07:00'],
          stops: [],
        ),
        const TransitDirection(
          id: '1',
          serviceId: '1',
          serviceLabel: 'Feriale (lun–ven)',
          originName: 'Aquilone',
          destinationName: 'Terminalbus',
          departures: ['10:00'],
          stops: [],
        ),
        TransitDirection(
          id: '0-gtfs-ama-20261103-1',
          serviceId: 'gtfs-ama-20261103-1',
          serviceLabel: 'GTFS · 2026-11-03 / 2026-11-06',
          gtfsCalendar: calendar('2026-11-04'),
          originName: 'Terminalbus',
          destinationName: 'Aquilone',
          departures: const ['09:00'],
          stops: const [],
          trips: [
            TransitTrip(
              id: 'feriale',
              departureTime: '09:00',
              stops: [origin, intermediate('09:15'), destination],
            ),
          ],
        ),
        TransitDirection(
          id: '0-gtfs-ama-20261103-2',
          serviceId: 'gtfs-ama-20261103-2',
          serviceLabel: 'GTFS · 2026-11-07',
          gtfsCalendar: calendar('2026-11-07'),
          originName: 'Terminalbus',
          destinationName: 'Aquilone',
          departures: const ['11:00', '11:00'],
          stops: const [],
          trips: [
            for (final id in ['sabato', 'sabato-bis'])
              TransitTrip(
                id: id,
                departureTime: '11:00',
                stops: [
                  origin,
                  intermediate('11:15'),
                  const TransitStopTime(
                    stopId: 'dest',
                    name: 'Aquilone',
                    time: '11:30',
                  ),
                ],
              ),
          ],
        ),
      ],
    );

    Future<JivaioStore> pumpLines(
      WidgetTester tester,
      DateTime now, {
      TransitLine? source,
    }) async {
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
      store.lines = [source ?? line];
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
      return store;
    }

    Future<void> openLine(WidgetTester tester, String label) async {
      final open = find.ancestor(
        of: find.text(label).last,
        matching: find.byType(FilledButton),
      );
      await tester.ensureVisible(open);
      await tester.pumpAndSettle();
      await tester.tap(open);
      await tester.pumpAndSettle();
    }

    testWidgets('Università cambia polo e apre la corsa con la fermata utile', (
      tester,
    ) async {
      final source = line.copyWith(
        directions: [
          line.directions.first.copyWith(
            departures: const ['09:00'],
            trips: [
              TransitTrip(
                id: 'roio',
                departureTime: '09:00',
                stops: [
                  origin,
                  const TransitStopTime(
                    name: 'MONTELUCO INGEGNERIA',
                    stopId: 'x',
                    time: '09:15',
                  ),
                  destination,
                ],
              ),
            ],
          ),
        ],
      );
      await pumpLines(tester, DateTime.utc(2026, 12, 17, 5), source: source);
      tester.view.physicalSize = const Size(950, 1500);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Università').first);
      await tester.pumpAndSettle();
      expect(find.text('Coppito · 0'), findsOneWidget);
      expect(find.text('Centro · 0'), findsOneWidget);
      await tester.tap(find.text('Roio · 1'));
      await tester.pumpAndSettle();
      await openLine(tester, 'Vedi orari e fermate');
      expect(find.textContaining('Fermata per il polo'), findsWidgets);
      expect(find.text('Orario alla fermata 09:15'), findsWidgets);
    });

    testWidgets(
      'il filtro del sabato vale anche nel dettaglio aperto di giovedì',
      (tester) async {
        await pumpLines(tester, DateTime.utc(2026, 12, 17, 5));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Festivo').first);
        await tester.pumpAndSettle();
        expect(find.text('07:00'), findsNothing);
        await tester.tap(find.text('Sabato').first);
        await tester.pumpAndSettle();
        expect(find.text('11:00'), findsWidgets);
        await openLine(tester, 'Vedi orari e fermate');
        expect(find.text('Corsa delle 11:00'), findsWidgets);
        expect(find.text('07:00'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('nei feriali vale la tabella curata e la fermata GTFS resta '
        'reperibile senza orari attuali', (tester) async {
      // Thursday 17 December 2026, 06:00 in L'Aquila.
      await pumpLines(tester, DateTime.utc(2026, 12, 17, 5));
      expect(find.text('Oggi · Feriale (lun–ven)'), findsWidgets);
      expect(find.text('07:00'), findsWidgets);
      await tester.enterText(find.byType(TextField), 'amiternum');
      await tester.pumpAndSettle();
      expect(
        find.text('Fermata da verificare (dati precedenti): Via Amiternum'),
        findsOneWidget,
      );
      expect(find.textContaining('Orario alla fermata'), findsNothing);
      await openLine(tester, 'Vedi orari e fermate');
      expect(find.byType(DropdownButton<String>), findsNothing);
      expect(tester.widget<TabBar>(find.byType(TabBar)).tabs, hasLength(2));
      expect(find.text('Orario di oggi · Feriale (lun–ven)'), findsWidgets);
      expect(find.text('07:00'), findsWidgets);
      expect(find.text('09:00'), findsNothing);
      final inbound = find.widgetWithText(Tab, 'Ritorno');
      await tester.ensureVisible(inbound);
      await tester.pumpAndSettle();
      await tester.tap(inbound);
      await tester.pumpAndSettle();
      expect(find.text('10:00'), findsWidgets);
      expect(find.byType(DropdownButton<String>), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('il sabato usa l’orario GTFS del sabato e apre la corsa '
        'con la fermata cercata, senza doppioni', (tester) async {
      // Saturday 19 December 2026, 06:00 in L'Aquila.
      await pumpLines(tester, DateTime.utc(2026, 12, 19, 5));
      expect(find.text('Oggi · Sabato'), findsWidgets);
      // The duplicated 11:00 trip is listed once.
      expect(
        find.byWidgetPredicate((w) => w is TText && w.data == '11:00'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField), 'amiternum');
      await tester.pumpAndSettle();
      expect(find.text('Orario alla fermata 11:15'), findsOneWidget);
      await openLine(tester, 'Apri corsa con questa fermata');
      expect(find.byType(DropdownButton<String>), findsNothing);
      expect(find.text('Orario di oggi · Sabato'), findsWidgets);
      expect(find.byType(ChoiceChip), findsOneWidget);
      expect(find.text('Corsa delle 11:00'), findsWidgets);
      expect(find.text('Vai alla fermata Via Amiternum'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('la domenica dichiara l’assenza di corse e mostra il '
        'prossimo giorno con servizio', (tester) async {
      // Sunday 20 December 2026, 08:00 in L'Aquila.
      await pumpLines(tester, DateTime.utc(2026, 12, 20, 7));
      expect(find.text('Nessun servizio oggi'), findsWidgets);
      expect(find.text('Prima partenza domani alle 07:00'), findsOneWidget);
      await openLine(tester, 'Vedi orari e fermate');
      expect(
        find.text('Nessuna corsa oggi nei dati disponibili'),
        findsWidgets,
      );
      expect(find.text('Orari ufficiali AMA'), findsWidgets);
      expect(find.text('07:00'), findsWidgets);
      expect(find.byType(DropdownButton<String>), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
