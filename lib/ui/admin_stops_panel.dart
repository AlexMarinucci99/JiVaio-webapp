import 'package:flutter/material.dart';

import '../i18n/app_language.dart';
import '../models/transit_models.dart';
import '../services/stop_names.dart';

class AdminStopsPanel extends StatefulWidget {
  const AdminStopsPanel({
    super.key,
    required this.registry,
    required this.lines,
    required this.onRename,
    required this.onMerge,
  });

  final Map<String, RegistryStop> registry;
  final List<TransitLine> lines;
  final Future<void> Function(String id, String name) onRename;
  final Future<void> Function(String keep, String drop) onMerge;

  @override
  State<AdminStopsPanel> createState() => _AdminStopsPanelState();
}

class _AdminStopsPanelState extends State<AdminStopsPanel> {
  String _query = '';
  bool _busy = false;

  Map<String, Set<String>> _lineIdsByStop() {
    final result = <String, Set<String>>{};
    for (final line in widget.lines) {
      for (final direction in line.directions) {
        for (final stops in [
          direction.stops,
          ...direction.trips.map((trip) => trip.stops),
        ]) {
          for (final stop in stops) {
            (result[stop.stopId] ??= {}).add(line.id);
          }
        }
      }
    }
    return result;
  }

  String _affected(BuildContext ctx, int count) =>
      trFormat(ctx, 'Linee interessate: {count}', {'count': '$count'});

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rename(RegistryStop stop, int count) async {
    var name = stop.name;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const TText('Rinomina fermata'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_affected(ctx, count)),
            TextFormField(
              autofocus: true,
              initialValue: stop.name,
              onChanged: (value) => name = value,
              decoration: InputDecoration(labelText: tr(ctx, 'Nome fermata')),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const TText('Annulla'),
          ),
          FilledButton(
            onPressed: () {
              if (stopNameKey(name).isNotEmpty) Navigator.pop(ctx, name.trim());
            },
            child: const TText('Rinomina'),
          ),
        ],
      ),
    );
    if (mounted && result != null && result != stop.name) {
      await _run(() => widget.onRename(stop.id, result));
    }
  }

  Future<void> _merge(
    RegistryStop drop,
    List<RegistryStop> stops,
    int count,
  ) async {
    final keep = await showDialog<RegistryStop>(
      context: context,
      builder: (ctx) => _MergeStopDialog(
        drop: drop,
        stops: stops,
        affected: _affected(ctx, count),
      ),
    );
    if (mounted && keep != null) {
      await _run(() => widget.onMerge(keep.id, drop.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final stops = widget.registry.values.toSet().toList()
      ..sort((a, b) => stopNameKey(a.name).compareTo(stopNameKey(b.name)));
    final ids = _lineIdsByStop();
    final selected = widget.registry.entries
        .where(
          (entry) =>
              entry.key.contains(_query) ||
              stopNameKey(entry.value.name).contains(_query),
        )
        .map((entry) => entry.value.id)
        .toSet();
    return Column(
      children: [
        TextField(
          onChanged: (value) => setState(() => _query = stopNameKey(value)),
          decoration: InputDecoration(
            labelText: tr(context, 'Cerca fermata'),
            prefixIcon: const Icon(Icons.search),
          ),
        ),
        if (_busy) const LinearProgressIndicator(),
        if (selected.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: TText('Nessuna fermata trovata.'),
          ),
        for (final stop in stops)
          if (selected.contains(stop.id))
            ListTile(
              title: Text(
                stop.id.startsWith('ama:')
                    ? '${stop.name} · ${stop.id.substring(4)}'
                    : stop.name,
              ),
              subtitle: Text(_affected(context, ids[stop.id]?.length ?? 0)),
              trailing: PopupMenuButton<String>(
                key: ValueKey('stop-menu-${stop.id}'),
                enabled: !_busy,
                onSelected: (action) async {
                  final count = ids[stop.id]?.length ?? 0;
                  if (action == 'rename') {
                    await _rename(stop, count);
                  } else {
                    await _merge(stop, stops, count);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'rename',
                    child: TText('Rinomina'),
                  ),
                  if (stops.length > 1)
                    const PopupMenuItem(
                      value: 'merge',
                      child: TText('Unisci con…'),
                    ),
                ],
              ),
            ),
      ],
    );
  }
}

class _MergeStopDialog extends StatefulWidget {
  const _MergeStopDialog({
    required this.drop,
    required this.stops,
    required this.affected,
  });

  final RegistryStop drop;
  final List<RegistryStop> stops;
  final String affected;

  @override
  State<_MergeStopDialog> createState() => _MergeStopDialogState();
}

class _MergeStopDialogState extends State<_MergeStopDialog> {
  RegistryStop? _keep;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      trFormat(context, 'Unisci «{name}»', {'name': widget.drop.name}),
    ),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(widget.affected),
        DropdownButton<RegistryStop>(
          key: const ValueKey('merge-stop-choice'),
          isExpanded: true,
          hint: const TText('Fermata da mantenere'),
          value: _keep,
          onChanged: (value) => setState(() => _keep = value),
          items: [
            for (final stop in widget.stops)
              if (stop.id != widget.drop.id)
                DropdownMenuItem(
                  value: stop,
                  child: Text(
                    stop.id.startsWith('ama:')
                        ? '${stop.name} · ${stop.id.substring(4)}'
                        : stop.name,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
          ],
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const TText('Annulla'),
      ),
      FilledButton(
        onPressed: _keep == null ? null : () => Navigator.pop(context, _keep),
        child: const TText('Unisci'),
      ),
    ],
  );
}
