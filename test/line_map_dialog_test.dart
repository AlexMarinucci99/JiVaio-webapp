import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:master_lines/i18n/app_language.dart';
import 'package:master_lines/models/transit_models.dart';
import 'package:master_lines/services/line_map.dart';
import 'package:master_lines/services/route_shapes.dart';
import 'package:master_lines/ui/line_map_card.dart';

void main() {
  for (final allowPosition in [true, false]) {
    testWidgets(
      'Maps gestisce posizione ${allowPosition ? 'consentita' : 'negata'}',
      (tester) async {
        final language = AppLanguage.forTesting();
        addTearDown(language.dispose);
        final opened = <Uri>[];
        var permissionRequests = 0;
        final locations = Future.value((
          StopLocations([]),
          RouteShapes.fromPoints(const []),
        ));
        const line = TransitLine(
          id: 'a',
          code: 'A',
          name: 'Linea A',
          stopCount: 1,
          directions: [],
        );
        await tester.pumpWidget(
          LanguageScope(
            language: language,
            child: MaterialApp(
              home: Scaffold(
                body: LineMapCard(
                  line: line,
                  lines: const [line],
                  stops: const [
                    TransitStopTime(
                      stopId: 'x',
                      name: 'Terminalbus',
                      time: '10:00',
                    ),
                  ],
                  loadLocations: () => locations,
                  readPosition: () async {
                    permissionRequests++;
                    return allowPosition ? const LatLng(42.34, 13.4) : null;
                  },
                  openMaps: (uri) async {
                    opened.add(uri);
                    return true;
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(permissionRequests, 0);
        await tester.tap(find.text('Mappa delle fermate').last);
        await tester.pumpAndSettle();
        expect(permissionRequests, 0);
        expect(find.text('Usa la tua posizione').last, findsOneWidget);
        await tester.tap(find.text('Consenti posizione').last);
        await tester.pumpAndSettle();
        expect(permissionRequests, 1);
        expect(opened, isEmpty);
        final label = allowPosition
            ? 'Apri Maps · Trasporto pubblico'
            : 'Apri Maps senza posizione';
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
        expect(
          opened.single.queryParameters['origin'],
          allowPosition ? '42.340000,13.400000' : null,
        );
        expect(
          opened.single.queryParameters['destination'],
          'Terminalbus, L’Aquila, Italia',
        );
        expect(opened.single.queryParameters['travelmode'], 'transit');
      },
    );
  }
}
