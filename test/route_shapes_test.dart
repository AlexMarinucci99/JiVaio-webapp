import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:master_lines/services/route_shapes.dart';

void main() {
  test('decodifica una polilinea Google', () {
    final points = decodePolyline('_p~iF~ps|U_ulLnnqC_mqNvxq`@');
    expect(points.length, 3);
    expect(points.first.latitude, closeTo(38.5, 1e-6));
    expect(points.last.longitude, closeTo(-126.453, 1e-6));
  });

  test('segue la strada tra le fermate e taglia ai capolinea', () {
    final shapes = RouteShapes.fromPoints([
      const [
        LatLng(42.3500, 13.4000),
        LatLng(42.3500, 13.4100),
        LatLng(42.3600, 13.4100),
        LatLng(42.3600, 13.4200),
      ],
    ]);
    final path = shapes.pathThrough(const [
      LatLng(42.3500, 13.4050),
      LatLng(42.3550, 13.4100),
      LatLng(42.3600, 13.4150),
    ]);
    expect(path.first.longitude, closeTo(13.4050, 1e-5));
    expect(path.last.longitude, closeTo(13.4150, 1e-5));
    expect(path, contains(const LatLng(42.3500, 13.4100)));
    expect(path, contains(const LatLng(42.3600, 13.4100)));
  });

  test('senza tracciato unisce le fermate in ordine', () {
    final shapes = RouteShapes.fromPoints(const []);
    const stops = [LatLng(42.35, 13.40), LatLng(42.36, 13.41)];
    expect(shapes.pathThrough(stops), stops);
  });

  test('rifiuta un tracciato percorso al contrario', () {
    final shapes = RouteShapes.fromPoints([
      const [LatLng(42.35, 13.40), LatLng(42.35, 13.42)],
    ]);
    const stops = [LatLng(42.35, 13.415), LatLng(42.35, 13.405)];
    expect(shapes.pathThrough(stops), stops);
  });

  test('il file dei tracciati AMA è leggibile', () {
    final encoded = (jsonDecode(
      File('assets/gtfs/shapes.json').readAsStringSync(),
    ) as Map).cast<String, String>();
    expect(encoded.length, greaterThan(100));
    for (final line in encoded.values) {
      final points = decodePolyline(line);
      expect(points.length, greaterThan(1));
      for (final point in points) {
        expect(point.latitude, inInclusiveRange(41.5, 43.0));
        expect(point.longitude, inInclusiveRange(12.8, 14.2));
      }
    }
  });
}
