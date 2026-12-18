import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/models/transit_models.dart';
import 'package:master_lines/services/line_stop_search.dart';

void main() {
  const line = TransitLine(
    id: '1',
    code: 'A',
    name: 'Linea A',
    stopCount: 2,
    directions: [
      TransitDirection(
        id: '1',
        originName: 'Centro',
        destinationName: 'Stazione',
        departures: [],
        stops: [TransitStopTime(stopId: '1', name: 'Via Roma', time: '')],
        trips: [
          TransitTrip(
            id: '1',
            departureTime: '',
            stops: [TransitStopTime(stopId: '2', name: 'Via Verdi', time: '')],
          ),
        ],
      ),
    ],
  );
  test('cerca nelle fermate della direzione e nelle varianti delle corse', () {
    expect(lineHasMatchingStop(line, '  ROMA '), isTrue);
    expect(lineHasMatchingStop(line, 'verdi'), isTrue);
    expect(lineHasMatchingStop(line, 'milano'), isFalse);
    expect(lineHasMatchingStop(line, ''), isFalse);
  });

  test('normalizza maiuscole, accenti, tipo di strada e varianti comuni', () {
    expect(
      searchTextMatches('Via Comunità Europea', 'VIA COMUNITA EUROPEA'),
      isTrue,
    );
    expect(
      searchTextMatches('VIA DA VINCI fronte Regione', 'via leonardo da vinci'),
      isTrue,
    );
    expect(searchTextMatches('Via Leonardo da Vinci', 'leonardo'), isTrue);
    expect(
      searchTextMatches('Viale XXV Aprile fronte Via Carabba', 'via carabba'),
      isTrue,
    );
    expect(searchTextMatches("Via dell'Aringo", 'dell aringo'), isTrue);
    expect(searchTextMatches('S.S. 17', 'ss 17'), isTrue);
    expect(searchTextMatches('C.A.S.E.Coppito 3', 'case coppito 3'), isTrue);
    expect(searchTextMatches('Via Roma', 'Pettino'), isFalse);
    expect(searchTextMatches('Via Roma', ''), isFalse);
  });

  test('trova la direzione che contiene la fermata cercata', () {
    const other = TransitDirection(
      id: '2',
      originName: 'Stazione',
      destinationName: 'Centro',
      departures: [],
      stops: [TransitStopTime(stopId: '3', name: 'Via Alighieri', time: '')],
    );
    final found = directionWithMatchingStop([
      line.directions.first,
      other,
    ], 'alighieri');
    expect(found, same(other));
  });

  test(
    'distingue fermate storiche e itinerario, rispettando identità della linea',
    () {
      const supplement = LineSearchIndex([
        SupplementalLine(
          code: 'A',
          lineId: '1',
          sourceUrl: 'https://example.com/ama',
          roads: ['Via Vetoio'],
          historicalStops: ['Viale XXV Aprile fronte Via Carabba'],
        ),
      ]);
      final old = searchLine(line, line.directions, 'via carabba', supplement)!;
      expect(old.kind, LineMatchKind.historicalStop);
      expect(old.value, contains('Carabba'));
      final road = searchLine(line, line.directions, 'via vetoio', supplement)!;
      expect(road.kind, LineMatchKind.itinerary);
      final different = TransitLine(
        id: 'different',
        code: 'A',
        name: 'Linea A',
        stopCount: 0,
        directions: line.directions,
      );
      expect(
        searchLine(different, different.directions, 'vetoio', supplement),
        isNull,
      );
      expect(
        searchLine(line, line.directions, 'linea A', supplement)!.kind,
        LineMatchKind.line,
      );
    },
  );

  test(
    'l’indice mantiene priorità, ordine a parità di punteggio e aggiornamenti',
    () {
      TransitStopTime stop(String name) =>
          TransitStopTime(stopId: name, name: name, time: '08:15');
      final d = line.directions.first.copyWith(
        trips: [
          TransitTrip(
            id: 't',
            departureTime: '08:00',
            stops: [
              stop('Roma Nord'),
              stop('Roma Sud'),
              stop('Roma Nord'),
              stop('Fine'),
            ],
          ),
        ],
      );
      LineSearchMatch? match(TransitDirection direction, String term) =>
          searchLine(line, [direction], term, const LineSearchIndex.empty());
      expect(match(d, 'Roma')!.stopIndex, 1);
      expect(match(d, 'Roma Nord')!.stopIndex, 2);
      expect(
        match(d.copyWith(trips: const [], stops: const []), 'Roma'),
        isNull,
      );
    },
  );

  testWidgets(
    'indice verificato include dati AMA e candidati per le linee previste',
    (tester) async {
      final index = await LineSearchIndex.load();
      expect(
        index.lines.map((entry) => entry.code),
        containsAll(['A', 'B', '1', '14D']),
      );
      final b = index.lines.singleWhere((entry) => entry.code == 'B');
      expect(
        b.historicalStops.any((name) => searchTextMatches(name, 'via carabba')),
        isTrue,
      );
      final line14d = index.lines.singleWhere((entry) => entry.code == '14D');
      expect(
        line14d.roads.any((name) => searchTextMatches(name, 'via aringo')),
        isTrue,
      );
      expect(
        line14d.roads.any((name) => searchTextMatches(name, 'sassa scalo')),
        isFalse,
      );
    },
  );
}
