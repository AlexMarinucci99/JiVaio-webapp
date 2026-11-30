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
}
