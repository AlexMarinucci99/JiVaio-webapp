import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../i18n/app_language.dart';
import '../models/transit_models.dart';
import '../services/device_position.dart';
import '../services/line_map.dart';
import '../services/route_shapes.dart';
import '../theme/jivaio_theme.dart';

class LineMapCard extends StatelessWidget {
  const LineMapCard({
    required this.line,
    required this.lines,
    required this.stops,
    this.route,
    this.readPosition = readDevicePosition,
    this.openMaps = _openMaps,
    this.clock = DateTime.now,
    this.loadLocations = _loadLocations,
    super.key,
  });

  final TransitLine line;
  final List<TransitLine> lines;
  final List<TransitStopTime> stops;

  /// Le fermate di una corsa, in ordine: il percorso disegnato sulla mappa.
  final List<TransitStopTime>? route;
  final Future<LatLng?> Function() readPosition;
  final Future<bool> Function(Uri) openMaps;
  final DateTime Function() clock;
  final Future<(StopLocations, RouteShapes)> Function() loadLocations;

  static final _bundled =
      Future.wait<Object>([StopLocations.bundled, RouteShapes.bundled]).then(
        (values) => (values.first as StopLocations, values.last as RouteShapes),
      );
  static Future<(StopLocations, RouteShapes)> _loadLocations() => _bundled;
  static final _paths = Expando<({RouteShapes shapes, List<LatLng> path})>();
  List<LatLng> _path(RouteShapes shapes, List<LatLng> points) {
    final key = route!;
    final cached = _paths[key];
    if (cached != null && identical(shapes, cached.shapes)) return cached.path;
    final path = shapes.pathThrough(points);
    _paths[key] = (shapes: shapes, path: path);
    return path;
  }

  static Future<bool> _openMaps(Uri url) =>
      launchUrl(url, mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: loadLocations(),
    builder: (context, snapshot) {
      final locations = snapshot.data?.$1;
      final shapes = snapshot.data?.$2;
      final points = locations == null
          ? const <MappedStop>[]
          : mappedStops(stops, locations);
      final routePoints = locations == null
          ? const <LatLng>[]
          : [
              for (final stop
                  in (route == null || identical(stops, route)
                      ? points
                      : mappedStops(route!, locations)))
                stop.point,
            ];
      final path = shapes == null || route == null
          ? const <LatLng>[]
          : _path(shapes, routePoints);
      void open() => showDialog<void>(
        context: context,
        builder: (_) => _DirectionsDialog(
          line: line,
          lines: lines,
          stops: stops,
          locations: locations,
          readPosition: readPosition,
          openMaps: openMaps,
          clock: clock,
        ),
      );
      return Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (points.isNotEmpty)
              SizedBox(
                height: 180,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    IgnorePointer(
                      child: _StopMap(
                        key: ValueKey(
                          Object.hashAll([
                            ...points.map((s) => s.point),
                            ...path,
                          ]),
                        ),
                        points: points,
                        path: path,
                      ),
                    ),
                    Semantics(
                      label: tr(context, 'Mappa delle fermate'),
                      button: true,
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(onTap: open),
                      ),
                    ),
                    PositionedDirectional(
                      bottom: 3,
                      end: 5,
                      child: Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                        child: InkWell(
                          onTap: () => launchUrl(
                            Uri.https('www.openstreetmap.org', '/copyright'),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 3,
                            ),
                            child: Text(
                              '© OpenStreetMap',
                              style: TextStyle(
                                fontSize: 11,
                                color: JivaioColors.navy,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ListTile(
              onTap: snapshot.connectionState == ConnectionState.done
                  ? open
                  : null,
              leading: const Icon(Icons.map_outlined, color: JivaioColors.blue),
              title: const TText('Mappa delle fermate'),
              subtitle: const TText(
                'Trova le fermate vicine e apri Google Maps',
              ),
              trailing: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      );
    },
  );
}

/// Colore della grafite per il percorso a matita.
const pencilColor = Color(0xFF3A3D42);

class _StopMap extends StatelessWidget {
  const _StopMap({required this.points, required this.path, super.key});
  final List<MappedStop> points;
  final List<LatLng> path;

  @override
  Widget build(BuildContext context) {
    final coordinates = points.map((stop) => stop.point).toSet().toList();
    final framed = {...coordinates, ...path}.toList();
    return FlutterMap(
      options: MapOptions(
        initialCenter: framed.first,
        initialZoom: 15,
        initialCameraFit: framed.length == 1
            ? null
            : CameraFit.coordinates(
                coordinates: framed,
                padding: const EdgeInsets.fromLTRB(24, 34, 24, 20),
                maxZoom: 16,
              ),
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.none,
        ),
        backgroundColor: const Color(0xffe6edf2),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'it.jivaio.webapp',
          panBuffer: 0,
        ),
        if (path.length > 1)
          PolylineLayer(
            polylines: [
              // Due passate leggermente sfalsate imitano un tratto a matita.
              Polyline(
                points: sketchStroke(path, 5),
                strokeWidth: 1.1,
                color: pencilColor.withValues(alpha: 0.3),
                strokeCap: StrokeCap.round,
                strokeJoin: StrokeJoin.round,
              ),
              Polyline(
                points: path,
                strokeWidth: 1.8,
                color: pencilColor.withValues(alpha: 0.85),
                strokeCap: StrokeCap.round,
                strokeJoin: StrokeJoin.round,
              ),
            ],
          ),
        MarkerLayer(
          markers: [
            for (final point in coordinates)
              Marker(
                point: point,
                width: 7,
                height: 7,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(color: pencilColor, width: 1.2),
                  ),
                ),
              ),
            if (path.length > 1) ...[
              _pin(path.first, JivaioColors.blue),
              _pin(path.last, JivaioColors.danger),
            ],
          ],
        ),
      ],
    );
  }

  static Marker _pin(LatLng point, Color color) => Marker(
    point: point,
    width: 28,
    height: 28,
    alignment: Alignment.topCenter,
    child: Icon(
      Icons.push_pin,
      size: 26,
      color: color,
      shadows: const [
        Shadow(color: Color(0x55000000), blurRadius: 3, offset: Offset(1, 2)),
      ],
    ),
  );
}

/// Il percorso spostato di pochi metri in modo regolare ma non uniforme,
/// per la seconda passata della matita.
List<LatLng> sketchStroke(List<LatLng> path, double meters) => [
  for (var i = 0; i < path.length; i++)
    LatLng(
      path[i].latitude + math.sin(i * 1.7) * meters / 110540.0,
      path[i].longitude +
          math.cos(i * 2.3) *
              meters /
              (111320.0 * math.cos(path[i].latitude * math.pi / 180)),
    ),
];

class _DirectionsDialog extends StatefulWidget {
  const _DirectionsDialog({
    required this.line,
    required this.lines,
    required this.stops,
    required this.locations,
    required this.readPosition,
    required this.openMaps,
    required this.clock,
  });

  final TransitLine line;
  final List<TransitLine> lines;
  final List<TransitStopTime> stops;
  final StopLocations? locations;
  final Future<LatLng?> Function() readPosition;
  final Future<bool> Function(Uri) openMaps;
  final DateTime Function() clock;

  @override
  State<_DirectionsDialog> createState() => _DirectionsDialogState();
}

class _DirectionsDialogState extends State<_DirectionsDialog> {
  LatLng? _position;
  bool _locating = false;
  bool _positionUnavailable = false;
  bool _mapsUnavailable = false;
  final _destinations = <String, String>{};
  String? _destination;
  List<NearbyStop> _nearby = [];

  @override
  void initState() {
    super.initState();
    for (final stop in widget.stops) {
      final point = widget.locations?.forStop(stop);
      if (stop.gtfs?['dropOffType'] == 1 ||
          stop.name.trim().isEmpty ||
          stop.name.toUpperCase().contains('DISMESSA')) {
        continue;
      }
      final key = point == null
          ? '${stop.name}, L’Aquila, Italia'
          : coordinateLabel(point);
      _destinations[key] = stop.name;
      _destination = key;
    }
  }

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _positionUnavailable = false;
    });
    LatLng? position;
    try {
      position = await widget.readPosition();
    } catch (_) {
      position = null;
    }
    if (!mounted) return;
    final locations = widget.locations;
    final nearby = position == null || locations == null
        ? const <NearbyStop>[]
        : nearbyLineStops(
            lines: widget.lines,
            selectedLine: widget.line,
            locations: locations,
            origin: position,
            instant: widget.clock(),
          );
    setState(() {
      _locating = false;
      _positionUnavailable = position == null;
      _position = position;
      _nearby = nearby;
    });
  }

  Future<void> _launch({String? destination, bool walking = false}) async {
    final url = mapsDirections(
      origin: _position,
      destination: destination ?? _destination ?? '',
      walking: walking,
    );
    var opened = false;
    try {
      opened = await widget.openMaps(url);
    } catch (_) {
      opened = false;
    }
    if (mounted) setState(() => _mapsUnavailable = !opened);
  }

  String _passageLabel(BuildContext context, StopPassage passage) {
    final hour = (passage.minute ~/ 60).toString().padLeft(2, '0');
    final minute = (passage.minute % 60).toString().padLeft(2, '0');
    return trFormat(
      context,
      passage.estimated
          ? 'Linea {code} · {time} (stimato)'
          : 'Linea {code} · {time}',
      {'code': passage.code, 'time': '$hour:$minute'},
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    icon: Icon(
      _position == null ? Icons.my_location : Icons.directions_bus_outlined,
    ),
    title: TText(
      _position == null ? 'Usa la tua posizione' : 'Fermate AMA vicine',
    ),
    content: SizedBox(
      width: 400,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_position == null)
            const TText(
              'La posizione serve a trovare le fermate più vicine e a impostare la partenza in Google Maps. JiVaio non la salva.',
            ),
          if (_locating) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],
          if (_positionUnavailable) ...[
            const SizedBox(height: 12),
            const TText(
              'Posizione non disponibile. Puoi scegliere la partenza in Google Maps.',
            ),
          ],
          if (_position != null && _nearby.isEmpty)
            const TText(
              'Coordinate delle fermate non disponibili per questa linea.',
            ),
          if (_nearby.isNotEmpty) ...[
            const TText('Distanze in linea d’aria · Orari programmati'),
            const SizedBox(height: 10),
            for (final stop in _nearby) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(stop.stop.stop.name),
                subtitle: Text(
                  [
                    trFormat(context, '{distance} m', {
                      'distance': '${stop.meters}',
                    }),
                    if (stop.passages.isEmpty)
                      tr(context, 'Nessun altro passaggio previsto oggi')
                    else
                      stop.passages
                          .take(4)
                          .map((p) => _passageLabel(context, p))
                          .join('  ·  '),
                  ].join('\n'),
                ),
                trailing: IconButton(
                  tooltip: tr(context, 'Raggiungi la fermata a piedi'),
                  icon: const Icon(Icons.directions_walk),
                  onPressed: () => _launch(
                    destination: coordinateLabel(stop.stop.point),
                    walking: true,
                  ),
                ),
              ),
              const Divider(height: 1),
            ],
          ],
          if (_destinations.isNotEmpty &&
              (_position != null || _positionUnavailable)) ...[
            const SizedBox(height: 16),
            InputDecorator(
              decoration: InputDecoration(
                labelText: tr(context, 'Destinazione in Google Maps'),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: _destination,
                  items: [
                    for (final entry in _destinations.entries)
                      DropdownMenuItem(
                        value: entry.key,
                        child: Text(
                          entry.value,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) => setState(() => _destination = value),
                ),
              ),
            ),
          ],
          if (_mapsUnavailable) ...[
            const SizedBox(height: 12),
            const TText('Google Maps non si è aperto. Riprova.'),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const TText('Chiudi'),
      ),
      if (_position == null && !_locating)
        TextButton(
          onPressed: () => _launch(),
          child: const TText('Apri Maps senza posizione'),
        ),
      if (_position == null)
        FilledButton.icon(
          onPressed: _locating ? null : _locate,
          icon: const Icon(Icons.my_location),
          label: const TText('Consenti posizione'),
        )
      else
        FilledButton.icon(
          onPressed: () => _launch(),
          icon: const Icon(Icons.open_in_new),
          label: const TText('Apri Maps · Trasporto pubblico'),
        ),
    ],
  );
}
