import 'package:flutter_test/flutter_test.dart';
import 'package:master_lines/models/transit_models.dart';

void main() {
  test('conserva ID stabile e grafia inserita nel gestionale', () {
    const stop = TransitStopTime(
      stopId: 's-0123456789',
      name: 'piazza  duomo',
      time: '--:--',
    );
    const line = TransitLine(
      id: '1',
      code: '1',
      name: 'Linea 1',
      stopCount: 1,
      directions: [
        TransitDirection(
          id: '0',
          originName: 'Piazza Duomo',
          destinationName: 'Terminalbus',
          departures: ['10:00'],
          stops: [stop],
          trips: [
            TransitTrip(id: '1', departureTime: '10:00', stops: [stop]),
          ],
        ),
      ],
    );
    // Converti anche le mappe annidate nel formato di un payload decodificato.
    final actual = TransitLine.fromJson(line.toJson().cast<String, dynamic>());
    expect(
      actual.directions.single.trips.single.stops.single.toJson(),
      stop.toJson(),
    );
  });
}
