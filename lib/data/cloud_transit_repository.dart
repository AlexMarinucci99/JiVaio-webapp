import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/transit_models.dart';
import '../services/stop_names.dart';
import 'public_timetables.dart';

class CloudSnapshot {
  const CloudSnapshot({
    required this.lines,
    required this.alerts,
    required this.lineRevisions,
    required this.alertRevisions,
  });

  final List<TransitLine> lines;
  final List<ServiceAlert> alerts;
  final Map<String, int> lineRevisions;
  final Map<String, int> alertRevisions;
}

class CloudConflict implements Exception {
  const CloudConflict();
  @override
  String toString() =>
      'I dati sono cambiati in un altro browser. Ricarica e confronta le modifiche prima di salvare.';
}

class StopNameInUse implements Exception {
  const StopNameInUse();
}

class CloudTransitRepository {
  CloudTransitRepository(this.client);
  final SupabaseClient client;

  Future<Map<String, RegistryStop>> loadStopRegistry() async {
    const pageSize = 500;
    final registry = <String, RegistryStop>{};
    for (var offset = 0; ; offset += pageSize) {
      final rows = await client
          .rpc<List<dynamic>>('jivaio_stop_registry')
          .order('name_key')
          .order('stop_id')
          .range(offset, offset + pageSize - 1);
      for (final row in rows) {
        registry[row['name_key'] as String] = (
          id: row['stop_id'] as String,
          name: row['name'] as String,
        );
      }
      if (rows.length < pageSize) return registry;
    }
  }

  Future<void> renameStop(String id, String name) =>
      _editStop('jivaio_rename_stop', {'p_stop_id': id, 'p_new_name': name});

  Future<void> mergeStops(String keep, String drop) =>
      _editStop('jivaio_merge_stops', {'p_keep': keep, 'p_drop': drop});

  Future<void> _editStop(String rpc, Map<String, String> params) async {
    try {
      await client.rpc(rpc, params: params);
    } on PostgrestException catch (error) {
      if (rpc == 'jivaio_rename_stop' && error.code == 'J0001') {
        throw const StopNameInUse();
      }
      if (const {'40001', 'P0002'}.contains(error.code)) {
        throw const CloudConflict();
      }
      rethrow;
    }
  }

  final _public = PublicTimetables();

  Future<List<Map<String, dynamic>>> _lineRows(bool useBundle) async {
    const cols = 'id,revision,updated_at';
    if (!useBundle) {
      return client.from('app_lines').select('id,payload,revision');
    }
    final ready = _public.ready;
    final rows = await client
        .from('app_lines')
        .select(cols)
        .eq('is_visible', true);
    await ready;
    final missing = <String>[];
    for (final row in rows) {
      final hit = _public.lookup(row);
      if (hit == null) {
        missing.add(row['id'] as String);
      } else {
        row['cached'] = hit;
      }
    }
    if (missing.isEmpty) return rows;
    final changed = await client
        .from('app_lines')
        .select('$cols,payload')
        .eq('is_visible', true)
        .inFilter('id', missing);
    return [...rows.where((r) => !missing.contains(r['id'])), ...changed];
  }

  Future<CloudSnapshot> load() async {
    final useBundle = client.auth.currentSession == null;
    final rows = await Future.wait([
      _lineRows(useBundle),
      client.from('app_alerts').select('id,payload,revision'),
    ]);
    final lines = <TransitLine>[];
    final alerts = <ServiceAlert>[];
    final lineRevisions = <String, int>{};
    final alertRevisions = <String, int>{};
    for (final row in rows[0]) {
      final line = row.containsKey('payload')
          ? TransitLine.fromJson(row['payload'] as Map<String, dynamic>)
          : row['cached'] as TransitLine;
      if (useBundle && row.containsKey('payload')) _public.remember(row, line);
      lines.add(line);
      lineRevisions[line.id] = (row['revision'] as num).toInt();
    }
    for (final row in rows[1]) {
      final alert = ServiceAlert.fromJson(
        Map<String, dynamic>.from(row['payload'] as Map),
      );
      alerts.add(alert);
      alertRevisions[alert.id] = (row['revision'] as num).toInt();
    }
    lines.sort((a, b) => a.code.toLowerCase().compareTo(b.code.toLowerCase()));
    return CloudSnapshot(
      lines: lines,
      alerts: alerts,
      lineRevisions: lineRevisions,
      alertRevisions: alertRevisions,
    );
  }

  Future<bool> hasChanges(
    Map<String, int> lines,
    Map<String, int> alerts,
  ) async {
    final rows = await Future.wait([
      client.from('app_lines').select('id,revision'),
      client.from('app_alerts').select('id,revision'),
    ]);
    bool differs(
      List<Map<String, dynamic>> records,
      Map<String, int> revisions,
    ) =>
        records.length != revisions.length ||
        records.any(
          (row) => revisions[row['id']] != (row['revision'] as num).toInt(),
        );
    return differs(rows[0], lines) || differs(rows[1], alerts);
  }

  Future<int> saveLine(TransitLine line, {required int? expectedRevision}) =>
      _save('app_lines', {
        'id': line.id,
        'payload': line.toJson(),
        'is_visible': line.isVisible,
      }, expectedRevision);

  Future<int> saveAlert(ServiceAlert alert, {required int? expectedRevision}) =>
      _save('app_alerts', {
        'id': alert.id,
        'payload': alert.toJson(),
        'is_published': alert.isPublished,
        'ends_at': alert.endsAt?.toUtc().toIso8601String(),
      }, expectedRevision);

  Future<int> _save(
    String table,
    Map<String, Object?> values,
    int? revision,
  ) async {
    if (revision == null) {
      try {
        final row = await client
            .from(table)
            .insert(values)
            .select('revision')
            .single();
        return (row['revision'] as num).toInt();
      } on PostgrestException catch (error) {
        if (error.code == '23505') throw const CloudConflict();
        rethrow;
      }
    }
    final rows = await client
        .from(table)
        .update(values)
        .eq('id', values['id'] as String)
        .eq('revision', revision)
        .select('revision');
    if (rows.length != 1) throw const CloudConflict();
    return (rows.single['revision'] as num).toInt();
  }

  Future<void> remove(String table, String id, int? revision) async {
    if (revision == null) throw const CloudConflict();
    final rows = await client
        .from(table)
        .delete()
        .eq('id', id)
        .eq('revision', revision)
        .select('id');
    if (rows.length != 1) throw const CloudConflict();
  }

  Future<void> importBackup({
    required List<TransitLine> lines,
    required List<ServiceAlert> alerts,
    required Map<String, int> lineRevisions,
    required Map<String, int> alertRevisions,
  }) async {
    try {
      await client.rpc(
        'jivaio_import_backup',
        params: {
          'p_lines': [
            for (final line in lines)
              {
                'payload': line.toJson(),
                'expectedRevision': lineRevisions[line.id],
              },
          ],
          'p_alerts': [
            for (final alert in alerts)
              {
                'payload': {
                  ...alert.toJson(),
                  'endsAt': alert.endsAt?.toUtc().toIso8601String(),
                },
                'expectedRevision': alertRevisions[alert.id],
              },
          ],
        },
      );
    } on PostgrestException catch (error) {
      if (error.code == '40001' || error.code == '23505') {
        throw const CloudConflict();
      }
      rethrow;
    }
  }
}
