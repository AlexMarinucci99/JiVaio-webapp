@TestOn('browser')
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/data/jivaio_store.dart';
import 'package:master_lines/features/home/presentation/widgets/home_hero.dart';
import 'package:master_lines/i18n/app_language.dart';
import 'package:master_lines/models/transit_models.dart';
import 'package:master_lines/services/line_stop_search.dart';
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
  testWidgets('una fermata intermedia apre la variante che la serve', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final language = AppLanguage.forTesting();
    final store = JivaioStore()..isLoading = false;
    addTearDown(store.dispose);
    addTearDown(language.dispose);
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
    const intermediate = TransitStopTime(
      stopId: 'mid',
      name: 'Via Amiternum',
      time: '09:15',
    );
    store.lines = const [
      TransitLine(
        id: '10',
        code: '1',
        name: 'Terminalbus – Aquilone',
        stopCount: 3,
        directions: [
          TransitDirection(
            id: '0',
            serviceId: '1',
            originName: 'Terminalbus',
            destinationName: 'Aquilone',
            departures: ['08:00', '09:00'],
            stops: [],
            trips: [
              TransitTrip(
                id: 'prima',
                departureTime: '08:00',
                stops: [origin, destination],
              ),
              TransitTrip(
                id: 'variante',
                departureTime: '09:00',
                stops: [origin, intermediate, destination],
              ),
            ],
          ),
        ],
      ),
    ];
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
    await tester.enterText(find.byType(TextField), 'amiternum');
    await tester.pumpAndSettle();
    expect(find.text('Orario alla fermata 09:15'), findsOneWidget);
    final open = find.ancestor(
      of: find.text('Apri corsa con questa fermata').last,
      matching: find.byType(FilledButton),
    );
    await tester.ensureVisible(open);
    await tester.tap(open);
    await tester.pumpAndSettle();
    expect(find.text('Corsa delle 09:00'), findsWidgets);
    expect(find.text('Fermate e orari della corsa'), findsWidgets);
    final jump = find.text('Vai alla fermata Via Amiternum');
    await tester.ensureVisible(jump);
    await tester.tap(jump);
    await tester.pumpAndSettle();
    expect(find.text('Via Amiternum'), findsOneWidget);
    expect(find.text('09:15').hitTestable(), findsWidgets);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'una linea pubblica mantiene consultabile il calendario GTFS passato',
    (tester) async {
      tester.view.physicalSize = const Size(800, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const line = TransitLine(
        id: 'gtfs-test',
        code: '2',
        name: 'Linea di prova',
        stopCount: 2,
        directions: [
          TransitDirection(
            id: '0-gtfs',
            originName: 'Terminalbus',
            destinationName: 'Aquilone',
            serviceLabel: 'GTFS · 2000-11-07',
            gtfsCalendar: GtfsServiceCalendar(
              startDate: '2000-11-03',
              endDate: '2000-11-07',
              weekdays: [],
              exceptions: {'2000-11-07': true},
            ),
            departures: ['09:00'],
            stops: [],
            trips: [
              TransitTrip(
                id: 'old',
                departureTime: '09:00',
                stops: [
                  TransitStopTime(
                    stopId: 'old-stop',
                    name: 'Via Amiternum',
                    time: '09:15',
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      final store = JivaioStore()
        ..isLoading = false
        ..lines = [line];
      final language = AppLanguage.forTesting();
      addTearDown(store.dispose);
      addTearDown(language.dispose);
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
              builder: (context) =>
                  LineDetailPage(store: store, lineId: line.id),
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'amiternum');
      await tester.pumpAndSettle();
      expect(
        find.text('Fermata nei dati disponibili: Via Amiternum'),
        findsOneWidget,
      );
      expect(find.text('Orario alla fermata 09:15'), findsOneWidget);
      expect(find.text('Nessuna partenza prevista oggi'), findsOneWidget);
      final open = find.ancestor(
        of: find.text('Apri corsa con questa fermata').last,
        matching: find.byType(FilledButton),
      );
      await tester.ensureVisible(open);
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(find.byType(TabBar), findsOneWidget);
      expect(find.text('Andata\nGTFS · 2000-11-07'), findsOneWidget);
      expect(find.text('09:00'), findsOneWidget);
      final jump = find.text('Vai alla fermata Via Amiternum');
      await tester.ensureVisible(jump);
      await tester.tap(jump);
      await tester.pumpAndSettle();
      expect(find.text('Via Amiternum').hitTestable(), findsOneWidget);
      expect(find.text('09:15').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
