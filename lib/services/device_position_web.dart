import 'dart:async';
import 'dart:js_interop';

import 'package:latlong2/latlong.dart';
import 'package:web/web.dart' as web;

Future<LatLng?> readDevicePosition() async {
  final result = Completer<LatLng?>();
  try {
    web.window.navigator.geolocation.getCurrentPosition(
      (web.GeolocationPosition position) {
        if (result.isCompleted) return;
        final coordinates = position.coords;
        result.complete(LatLng(coordinates.latitude, coordinates.longitude));
      }.toJS,
      (web.GeolocationPositionError _) {
        if (!result.isCompleted) result.complete(null);
      }.toJS,
      web.PositionOptions(
        enableHighAccuracy: false,
        timeout: 10000,
        maximumAge: 0,
      ),
    );
  } catch (_) {
    return null;
  }
  return result.future.timeout(
    const Duration(seconds: 15),
    onTimeout: () => null,
  );
}
