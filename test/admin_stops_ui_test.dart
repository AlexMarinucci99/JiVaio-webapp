@TestOn('browser')
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/data/jivaio_store.dart';
import 'package:master_lines/i18n/app_language.dart';
import 'package:master_lines/models/transit_models.dart';
import 'package:master_lines/ui/admin_page.dart';

void main() {
  testWidgets(
    'il gestionale conta le fermate e propone la correzione di un refuso',
    (tester) async {
      final store = JivaioStore()
        ..stopRegistry = const {
          'piazza duomo': (id: 'duomo', name: 'Piazza Duomo'),
        }
        ..lines = const [
          TransitLine(
            id: '1',
            code: '1',
            name: 'Linea di prova',
            stopCount: 17,
            directions: [
              TransitDirection(
                id: '0',
                serviceId: '1',
                originName: 'Piazza',
                destinationName: 'Duomo',
                departures: ['09:00'],
                stops: [],
                trips: [
                  TransitTrip(
                    id: '1',
                    departureTime: '09:00',
                    stops: [
                      TransitStopTime(
                        stopId: 'duomo',
                        name: 'Piazza Duomo',
                        time: '09:00',
                      ),
                      TransitStopTime(
                        stopId: 'duomo',
                        name: 'piazza  duomo',
                        time: '09:10',
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ];
      addTearDown(store.dispose);
      final language = AppLanguage.forTesting();
      addTearDown(language.dispose);
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        LanguageScope(
          language: language,
          child: MaterialApp(
            home: AdminPage(store: store, onSignOut: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Modifica').first);
      await tester.pumpAndSettle();
      final count = find.widgetWithText(TextField, 'Numero fermate');
      expect(tester.widget<TextField>(count).readOnly, isTrue);
      expect(tester.widget<TextField>(count).controller!.text, '1');
      final route = find.text('Modifica percorso (2 fermate)').last;
      await tester.ensureVisible(route);
      await tester.tap(route);
      await tester.pumpAndSettle();
      final input = find.widgetWithText(
        TextFormField,
        'Fermate e orari intermedi',
      );
      await tester.enterText(input, 'Piaza Duomo | 09:00');
      await tester.pumpAndSettle();
      expect(find.text('Nuova fermata: «Piaza Duomo».'), findsOneWidget);
      final use = find.text('Usa «Piazza Duomo»');
      await tester.ensureVisible(use);
      await tester.tap(use);
      await tester.pumpAndSettle();
      expect(find.text('Piazza Duomo | 09:00'), findsOneWidget);
    },
  );
}
