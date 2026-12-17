import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../i18n/app_language.dart';

import '../data/jivaio_store.dart';
import '../features/home/presentation/widgets/home_hero.dart';
import '../models/transit_models.dart';
import '../services/line_code_order.dart';
import '../services/upcoming_departures.dart';
import '../services/timetable_order.dart';
import '../services/line_stop_search.dart';
import '../theme/jivaio_theme.dart';
import 'holiday_notice.dart';
import 'jivaio_app.dart';
import 'line_map_card.dart';

class HomePage extends StatelessWidget {
  const HomePage({required this.store, super.key});
  final JivaioStore store;

  @override
  Widget build(BuildContext context) {
    return PublicScaffold(
      store: store,
      showBrandMark: false,
      child: AnimatedBuilder(
        animation: store,
        builder: (context, _) => PageFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HomeHero(
                onOpenLines: () => Navigator.of(context).pushNamed('/lines'),
              ),
              const SizedBox(height: 32),
              PreviewNotice(store: store),
              const HolidayNotice(),
              const SizedBox(height: 32),
              LayoutBuilder(
                builder: (context, constraints) {
                  final lines = _HomePanel(
                    title: 'Linee',
                    icon: Icons.directions_bus_outlined,
                    action: 'Elenco completo',
                    onAction: () => Navigator.of(context).pushNamed('/lines'),
                    children: [
                      if (store.isLoading)
                        const Center(child: CircularProgressIndicator())
                      else if (store.visibleLines.isEmpty)
                        const TText('Nessuna linea disponibile')
                      else
                        for (final pair in _directionPairs(
                          store.visibleLines,
                        ).take(4))
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: _LineBadge(code: pair.line.code, size: 48),
                            title: Text(
                              LanguageScope.of(context)
                                  .routeName(pair.line.name, pair.line.id),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: TText('Linea ${pair.line.code}'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.of(context).pushNamed(
                              '/line/${Uri.encodeComponent(pair.line.id)}',
                              arguments: pair.direction.id,
                            ),
                          ),
                    ],
                  );
                  final alerts = _HomePanel(
                    title: 'Avvisi di servizio',
                    icon: Icons.notifications_none_outlined,
                    action: 'Tutti gli avvisi',
                    onAction: () => Navigator.of(context).pushNamed('/alerts'),
                    children: [
                      if (store.visibleAlerts.isEmpty)
                        const TText('Nessun avviso disponibile')
                      else
                        for (final alert in store.visibleAlerts.take(2))
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.info_outline,
                              color: JivaioColors.blue,
                            ),
                            title: Text(
                              LanguageScope.of(context)
                                  .alertField(alert, 'title', alert.title),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: _NoticePreviewSummary(alert: alert),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () =>
                                Navigator.of(context).pushNamed('/alerts'),
                          ),
                    ],
                  );
                  if (constraints.maxWidth < 750) {
                    return Column(
                      children: [lines, const SizedBox(height: 16), alerts],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: lines),
                      const SizedBox(width: 20),
                      Expanded(child: alerts),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              const _LocalDataCaption(),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoticePreviewSummary extends StatelessWidget {
  const _NoticePreviewSummary({required this.alert});
  final ServiceAlert alert;

  @override
  Widget build(BuildContext context) {
    final language = LanguageScope.of(context);
    final summary = language.alertField(alert, 'summary', alert.summary);
    final fields = [('title', alert.title), ('summary', alert.summary)];
    final automatic = fields.any(
      (entry) => language.isAutomatic(alert, entry.$1, entry.$2),
    );
    final pending = fields.any(
      (entry) => language.translationPending(alert, entry.$2),
    );
    final unavailable = fields.any(
      (entry) => language.translationUnavailable(alert, entry.$1, entry.$2),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(summary, maxLines: 2, overflow: TextOverflow.ellipsis),
        if (pending) const TText('Traduzione in corso…'),
        if (unavailable)
          const TText(
            'Traduzione non disponibile: viene mostrato il testo originale.',
          ),
        if (automatic)
          const TText('Traduzione automatica: verifica il testo originale.'),
      ],
    );
  }
}

class _HomePanel extends StatelessWidget {
  const _HomePanel({
    required this.title,
    required this.icon,
    required this.action,
    required this.onAction,
    required this.children,
  });
  final String title, action;
  final IconData icon;
  final VoidCallback onAction;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: JivaioColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: JivaioColors.navy),
            const SizedBox(width: 12),
            Expanded(
              child: TText(
                title,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            TextButton(onPressed: onAction, child: TText(action)),
          ],
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const Divider(),
          children[i],
        ],
      ],
    ),
  );
}

class LinesPage extends StatefulWidget {
  const LinesPage({required this.store, this.loadSearchIndex, super.key});
  final JivaioStore store;
  final Future<LineSearchIndex> Function()? loadSearchIndex;

  @override
  State<LinesPage> createState() => _LinesPageState();
}

class _LinesPageState extends State<LinesPage> {
  late final TextEditingController _search = TextEditingController();
  bool _routeArgumentRead = false;
  LineSearchIndex _searchIndex = const LineSearchIndex.empty();
  bool _searchIndexLoading = true;

  @override
  void initState() {
    super.initState();
    (widget.loadSearchIndex ?? LineSearchIndex.load)().then((index) {
      if (!mounted) return;
      setState(() {
        _searchIndex = index;
        _searchIndexLoading = false;
      });
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_routeArgumentRead) return;
    _routeArgumentRead = true;
    final arg = ModalRoute.of(context)?.settings.arguments;
    if (arg is String) _search.text = arg;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PublicScaffold(
      store: widget.store,
      showBrandMark: false,
      child: AnimatedBuilder(
        animation: widget.store,
        builder: (context, _) {
          final query = _search.text.trim().toLowerCase();
          final lines = widget.store.visibleLines
            ..sort((a, b) => compareLineCodes(a.code, b.code));
          final pairs = <_LineDirectionPair>[];
          for (final line in lines) {
            final directions = _publicDirections(line);
            if (directions.isEmpty) continue;
            final match = query.isEmpty
                ? null
                : searchLine(line, directions, query, _searchIndex);
            if (query.isEmpty || match != null) {
              pairs.add(
                _LineDirectionPair(
                  line,
                  match?.direction ?? directions.first,
                  match: match,
                ),
              );
            }
          }
          return PageFrame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PageHeading(
                  title: 'Elenco linee',
                  subtitle: 'Consulta le linee disponibili e apri il dettaglio completo.',
                ),
                const SizedBox(height: 24),
                PreviewNotice(store: widget.store),
                const HolidayNotice(compact: true),
                const SizedBox(height: 18),
                _LineFilters(
                  controller: _search,
                  onSearchChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 20),
                if (query.isNotEmpty &&
                    !_searchIndexLoading &&
                    !_searchIndex.isAvailable) ...[
                  const TText(
                    'Ricerca limitata: dati aggiuntivi non disponibili.',
                  ),
                  const SizedBox(height: 12),
                ],
                if (widget.store.isLoading ||
                    (query.isNotEmpty && _searchIndexLoading)) ...[
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(48),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                ] else if (pairs.isEmpty) ...[
                  _EmptyState(
                    title: 'Nessuna linea trovata',
                    subtitle: 'Prova a cambiare la ricerca.',
                    icon: Icons.search_off,
                  ),
                ] else ...[
                  TText(
                    '${pairs.length} ${pairs.length == 1 ? 'linea' : 'linee'}',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  _LineGrid(pairs: pairs, store: widget.store),
                ],
                const SizedBox(height: 24),
                const _LocalDataCaption(),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _LineFilters extends StatelessWidget {
  const _LineFilters({required this.controller, required this.onSearchChanged});
  final TextEditingController controller;
  final ValueChanged<String> onSearchChanged;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: onSearchChanged,
    decoration: InputDecoration(
      prefixIcon: const Icon(Icons.search),
      hintText: tr(context, 'Cerca linea, fermata o destinazione'),
    ),
  );
}

class _LineGrid extends StatefulWidget {
  const _LineGrid({required this.pairs, required this.store});
  final List<_LineDirectionPair> pairs;
  final JivaioStore store;

  @override
  State<_LineGrid> createState() => _LineGridState();
}

class _LineGridState extends State<_LineGrid> with WidgetsBindingObserver {
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleClockUpdate();
  }

  void _scheduleClockUpdate() {
    _clockTimer?.cancel();
    final now = DateTime.now();
    final remaining =
        const Duration(minutes: 1) -
        Duration(
          seconds: now.second,
          milliseconds: now.millisecond,
          microseconds: now.microsecond,
        );
    _clockTimer = Timer(remaining, () {
      if (!mounted) return;
      setState(() {});
      _scheduleClockUpdate();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() {});
      _scheduleClockUpdate();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clockTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1000 ? 2 : 1;
        final width = columns == 2
            ? (constraints.maxWidth - 18) / 2
            : constraints.maxWidth;
        return Column(
          children: [
            for (var i = 0; i < widget.pairs.length; i += columns) ...[
              if (i > 0) const SizedBox(height: 18),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (
                      var j = i;
                      j < i + columns && j < widget.pairs.length;
                      j++
                    ) ...[
                      if (j > i) const SizedBox(width: 18),
                      SizedBox(
                        width: width.clamp(0.0, 520.0),
                        child: _LineCard(
                          pair: widget.pairs[j],
                          store: widget.store,
                          now: now,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _LineBadge extends StatelessWidget {
  const _LineBadge({required this.code, required this.size});
  final String code;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: JivaioColors.blue,
      borderRadius: BorderRadius.circular(size * .29),
    ),
    child: code.trim().length > 6
        ? const Icon(
            Icons.directions_bus_rounded,
            color: Colors.white,
            size: 28,
          )
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                code,
                maxLines: 1,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
  );
}

class _LineCard extends StatelessWidget {
  const _LineCard({required this.pair, required this.store, required this.now});
  final _LineDirectionPair pair;
  final JivaioStore store;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final line = pair.line;
    final direction = pair.direction;
    final directionIndex = _publicDirections(line).indexOf(direction);
    final matchingDirections = directionsForCard(line, direction);
    final upcoming = upcomingDepartures(matchingDirections, now);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _LineBadge(code: line.code, size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        LanguageScope.of(context).routeName(line.name, line.id),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (line.code.trim().length <= 6) ...[
                        const SizedBox(height: 3),
                        TText(
                          'Linea ${line.code}',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _SmallPill(
                            icon: Icons.location_on,
                            label:
                                '${direction.stops.isEmpty ? line.stopCount : direction.stops.length} fermate',
                          ),
                          if (direction.serviceLabel.isNotEmpty ||
                              line.isCircular)
                            _SmallPill(
                              icon: Icons.calendar_month_outlined,
                              label: line.isCircular
                                  ? _directionServiceTitle(
                                      line,
                                      direction,
                                      directionIndex,
                                    )
                                  : direction.gtfsCalendar != null
                                  ? direction.serviceLabel
                                  : matchingDirections.length > 1
                                  ? 'Calendari diversi'
                                  : direction.serviceLabel,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (pair.match?.value != null) ...[
              const SizedBox(height: 10),
              Text(
                '${tr(context, switch (pair.match!.kind) {
                  LineMatchKind.stop => 'Fermata nei dati disponibili',
                  LineMatchKind.historicalStop => 'Fermata da verificare (dati precedenti)',
                  LineMatchKind.itinerary => 'Località nell’itinerario AMA',
                  _ => '',
                })}: ${pair.match!.value}',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (pair.match!.kind == LineMatchKind.itinerary ||
                  pair.match!.kind == LineMatchKind.historicalStop ||
                  pair.match!.kind == LineMatchKind.stop) ...[
                const SizedBox(height: 4),
                if (pair.match!.kind == LineMatchKind.itinerary)
                  const TText(
                    'Una via nel percorso non conferma una fermata: verifica con AMA.',
                  )
                else if (pair.match!.kind == LineMatchKind.historicalStop)
                  const TText(
                    'Dati precedenti: fermata e servizio sono da verificare con AMA.',
                  )
                else
                  const TText(
                    'Il percorso può variare: verifica fermata e corse con AMA.',
                  ),
                if (pair.match!.trip case final trip?
                    when trip.departureTime.isNotEmpty)
                  Text(
                    trFormat(
                      context,
                      'Corsa delle {departure} · {origin} → {destination}',
                      {
                        'departure': _serviceTimeLabel(
                          direction,
                          trip.departureTime,
                        ),
                        'origin': trip.stops.first.name,
                        'destination': trip.stops.last.name,
                      },
                    ),
                  ),
                if (pair.match!.trip != null && pair.match!.stop != null)
                  Text(
                    _matchedStopTime(
                      context,
                      line,
                      direction,
                      pair.match!.trip!,
                      pair.match!.stop!,
                    ),
                  )
                else
                  const TText(
                    'Gli orari indicano partenze della linea, non passaggi alla fermata.',
                  ),
                if (pair.match!.reviewedAt != null)
                  Text(
                    trFormat(context, 'Fonti consultate il {date}', {
                      'date': pair.match!.reviewedAt!,
                    }),
                  ),
                if (pair.match!.sourceUrl != null)
                  TextButton.icon(
                    onPressed: () => launchUrl(
                      Uri.parse(pair.match!.sourceUrl!),
                      mode: LaunchMode.externalApplication,
                    ),
                    icon: const Icon(Icons.open_in_new, size: 16),
                    label: const TText('Fonte AMA'),
                  ),
              ],
            ],
            const SizedBox(height: 10),
            TText(
              pair.match?.trip == null
                  ? 'Prossime partenze'
                  : 'Prossime partenze dal capolinea',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: JivaioColors.muted,
              ),
            ),
            const SizedBox(height: 6),
            if (upcoming.departures.isEmpty)
              TText(
                switch (upcoming.emptyReason) {
                  UpcomingEmptyReason.noTimes => 'Orari da aggiornare',
                  UpcomingEmptyReason.calendarUnknown =>
                    'Calendario da verificare',
                  UpcomingEmptyReason.noneToday =>
                    'Nessuna partenza prevista oggi',
                },
                style: const TextStyle(
                  color: JivaioColors.secondary,
                  fontSize: 14,
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final departure in upcoming.departures)
                    _TimePill(
                      time: _departureLabel(
                        line,
                        departure.direction,
                        departure.time,
                      ),
                    ),
                ],
              ),
            const SizedBox(height: 10),
            const Spacer(),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                onPressed: () => Navigator.of(context).pushNamed(
                  '/line/${Uri.encodeComponent(line.id)}',
                  arguments: pair.match?.kind == LineMatchKind.stop
                      ? pair.match
                      : upcoming.departures.isEmpty
                      ? direction.id
                      : upcoming.departures.first.direction.id,
                ),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: TText(
                  pair.match?.trip == null
                      ? 'Apri linea completa'
                      : 'Apri corsa con questa fermata',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LineDetailPage extends StatefulWidget {
  const LineDetailPage({required this.store, required this.lineId, super.key});
  final JivaioStore store;
  final String lineId;

  @override
  State<LineDetailPage> createState() => _LineDetailPageState();
}

class _LineDetailPageState extends State<LineDetailPage> {
  final _selectedTrips = ValueNotifier<Map<String, int>>({});
  final _selectedSchedules = ValueNotifier<Map<String, String>>({});

  @override
  void didUpdateWidget(LineDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lineId != widget.lineId) {
      _selectedTrips.value = {};
      _selectedSchedules.value = {};
    }
  }

  @override
  void dispose() {
    _selectedTrips.dispose();
    _selectedSchedules.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PublicScaffold(
      store: widget.store,
      showBrandMark: false,
      child: AnimatedBuilder(
        animation: widget.store,
        builder: (context, _) {
          final line = widget.store.visibleLineById(widget.lineId);
          if (line == null) {
            return PageFrame(
              child: _EmptyState(
                title: 'Linea non trovata',
                subtitle: 'Potrebbe essere stata rimossa dal gestionale.',
                icon: Icons.route_outlined,
              ),
            );
          }
          final arguments = ModalRoute.of(context)?.settings.arguments;
          final stopMatch = arguments is LineSearchMatch ? arguments : null;
          final requestedDirection =
              stopMatch?.direction?.id ??
              (arguments is String ? arguments : null);
          final directions = _publicDirections(line);
          final groups = _directionGroups(line, directions);
          final initial = groups.indexWhere(
            (group) => group.schedules.any((d) => d.id == requestedDirection),
          );
          return DefaultTabController(
            key: ValueKey(line.id),
            length: groups.length,
            initialIndex: initial < 0 ? 0 : initial,
            child: PageFrame(
              width: 1040,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextButton.icon(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back),
                    label: const TText('Torna alle linee'),
                  ),
                  const SizedBox(height: 12),
                  PreviewNotice(store: widget.store),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      _LineBadge(code: line.code, size: 68),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              LanguageScope.of(context)
                                  .routeName(line.name, line.id),
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            TText(
                              line.code.trim().length > 6
                                  ? (line.isCircular
                                        ? 'Circolare · ${line.stopCount} fermate'
                                        : '${line.stopCount} fermate')
                                  : (line.isCircular
                                        ? 'Linea ${line.code} · circolare · ${line.stopCount} fermate'
                                        : 'Linea ${line.code} · ${line.stopCount} fermate'),
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                            _SelectedTripNote(
                              groups: groups,
                              selectedSchedules: _selectedSchedules,
                              selectedTrips: _selectedTrips,
                              requestedDirection: requestedDirection,
                              stopMatch: stopMatch,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  if (line.dataWarning != null) ...[
                    _PublicDataWarning(text: line.dataWarning!),
                    const SizedBox(height: 16),
                  ],
                  if (directions.isEmpty) ...[
                    LineMapCard(
                      line: line,
                      lines: widget.store.visibleLines,
                      stops: const [],
                    ),
                    const SizedBox(height: 12),
                    const _EmptyState(
                      title: 'Orari non disponibili',
                      subtitle: 'Gli orari della linea sono in aggiornamento.',
                      icon: Icons.schedule_outlined,
                    ),
                  ] else
                    Builder(
                      builder: (context) {
                        final tabs = [
                          for (final group in groups)
                            Tab(text: tr(context, group.title)),
                        ];
                        final controller = DefaultTabController.of(context);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TabBar(isScrollable: true, tabs: tabs),
                            const SizedBox(height: 18),
                            AnimatedBuilder(
                              animation: Listenable.merge([
                                controller,
                                _selectedSchedules,
                              ]),
                              builder: (context, _) {
                                final group = groups[controller.index];
                                final direction = _activeSchedule(
                                  group,
                                  _selectedSchedules.value,
                                  requestedDirection,
                                );
                                if (direction == null) {
                                  return const _EmptyState(
                                    title: 'Orari non disponibili',
                                    subtitle: 'Nessun orario disponibile per questa direzione.',
                                    icon: Icons.schedule_outlined,
                                  );
                                }
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (group.schedules.length > 1) ...[
                                      _SchedulePicker(
                                        schedules: group.schedules,
                                        current: direction,
                                        onChanged: (id) {
                                          _selectedSchedules.value = {
                                            ..._selectedSchedules.value,
                                            group.title: id,
                                          };
                                        },
                                      ),
                                      const SizedBox(height: 12),
                                    ],
                                    _DirectionDetail(
                                      key: ValueKey(direction.id),
                                      direction: direction,
                                      line: line,
                                      publicLines: widget.store.visibleLines,
                                      isCircular: line.isCircular,
                                      initialTripIndex:
                                          _selectedTrips.value[direction.id] ??
                                          _initialTripIndex(
                                            direction,
                                            stopMatch,
                                          ),
                                      stopMatch: stopMatch,
                                      onTripSelected: (index) {
                                        _selectedTrips.value = {
                                          ..._selectedTrips.value,
                                          direction.id: index,
                                        };
                                      },
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        );
                      },
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

int _firstTripIndex(TransitDirection direction) {
  if (direction.trips.isEmpty) return 0;
  return timetableOrder(
    direction.trips.map((trip) => trip.departureTime).toList(),
  ).first;
}

int _initialTripIndex(TransitDirection direction, LineSearchMatch? match) {
  if (match?.direction?.id == direction.id &&
      match?.kind == LineMatchKind.stop) {
    if (match!.trip == null) return -1;
    final index = direction.trips.indexWhere(
      (trip) => trip.id == match.trip!.id,
    );
    if (index >= 0) return index;
  }
  return _firstTripIndex(direction);
}

class _SelectedTripNote extends StatelessWidget {
  const _SelectedTripNote({
    required this.groups,
    required this.selectedSchedules,
    required this.selectedTrips,
    required this.requestedDirection,
    this.stopMatch,
  });

  final List<_DirectionGroup> groups;
  final ValueNotifier<Map<String, String>> selectedSchedules;
  final LineSearchMatch? stopMatch;
  final ValueNotifier<Map<String, int>> selectedTrips;
  final String? requestedDirection;

  @override
  Widget build(BuildContext context) {
    final tabs = DefaultTabController.of(context);
    return AnimatedBuilder(
      animation: Listenable.merge([tabs, selectedSchedules, selectedTrips]),
      builder: (context, _) {
        if (groups.isEmpty) return const SizedBox.shrink();
        final direction = _activeSchedule(
          groups[tabs.index],
          selectedSchedules.value,
          requestedDirection,
        );
        if (direction == null || direction.trips.isEmpty) {
          return const SizedBox.shrink();
        }
        final activeIndex =
            selectedTrips.value[direction.id] ??
            _initialTripIndex(direction, stopMatch);
        if (activeIndex < 0) return const SizedBox.shrink();
        final index = activeIndex.clamp(0, direction.trips.length - 1);
        final note = direction.trips[index].note.trim();
        if (note.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: TText(
            note,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: JivaioColors.blue,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      },
    );
  }
}

class _SchedulePicker extends StatelessWidget {
  const _SchedulePicker({
    required this.schedules,
    required this.current,
    required this.onChanged,
  });

  final List<TransitDirection> schedules;
  final TransitDirection current;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: InputDecorator(
        decoration: InputDecoration(labelText: tr(context, 'Calendario')),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            isExpanded: true,
            isDense: true,
            value: current.id,
            items: [
              for (final schedule in schedules)
                DropdownMenuItem(
                  value: schedule.id,
                  child: TText(
                    schedule.serviceLabel.isEmpty
                        ? 'Orari generali'
                        : schedule.serviceLabel,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (id) {
              if (id != null) onChanged(id);
            },
          ),
        ),
      ),
    ),
  );
}

class _DirectionDetail extends StatefulWidget {
  const _DirectionDetail({
    required this.direction,
    required this.line,
    required this.publicLines,
    required this.isCircular,
    required this.initialTripIndex,
    required this.onTripSelected,
    this.stopMatch,
    super.key,
  });
  final TransitDirection direction;
  final TransitLine line;
  final List<TransitLine> publicLines;
  final bool isCircular;
  final int initialTripIndex;
  final ValueChanged<int> onTripSelected;
  final LineSearchMatch? stopMatch;

  @override
  State<_DirectionDetail> createState() => _DirectionDetailState();
}

class _DirectionDetailState extends State<_DirectionDetail> {
  late int _selectedTripIndex;
  final _matchedRow = GlobalKey();

  @override
  void initState() {
    super.initState();
    _selectedTripIndex = widget.initialTripIndex;
  }

  @override
  Widget build(BuildContext context) {
    final direction = widget.direction;
    final trips = direction.trips;
    final tripOrder = timetableOrder(
      trips.map((trip) => trip.departureTime).toList(),
    );
    final departureOrder = timetableOrder(direction.departures);
    final selectedTrip = trips.isEmpty || _selectedTripIndex < 0
        ? null
        : trips[_selectedTripIndex.clamp(0, trips.length - 1).toInt()];
    final stops = selectedTrip?.stops ?? direction.stops;
    final match = widget.stopMatch;
    final matchedIndex =
        match?.direction?.id == direction.id &&
            match?.trip?.id == selectedTrip?.id
        ? match?.stopIndex
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LineMapCard(
          line: widget.line,
          lines: widget.publicLines,
          stops: stops.isEmpty
              ? trips.expand((trip) => trip.stops).toList()
              : stops,
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TText(
                  direction.serviceLabel.isEmpty
                      ? 'Orari di partenza'
                      : 'Orari di partenza · ${direction.serviceLabel}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 14),
                if (trips.isEmpty && direction.departures.isEmpty)
                  const TText('Nessun orario disponibile per questa direzione.')
                else
                  Wrap(
                    spacing: 9,
                    runSpacing: 9,
                    children: trips.isEmpty
                        ? departureOrder
                              .map(
                                (index) => _TimePill(
                                  time: _departureLabel(
                                    widget.line,
                                    direction,
                                    direction.departures[index],
                                  ),
                                  large: true,
                                ),
                              )
                              .toList()
                        : [
                            for (final i in tripOrder)
                              ChoiceChip(
                                label: TText(
                                  _tripDepartureLabel(
                                    widget.line,
                                    direction,
                                    trips[i],
                                  ),
                                ),
                                selected: i == _selectedTripIndex,
                                onSelected: (_) {
                                  setState(() => _selectedTripIndex = i);
                                  widget.onTripSelected(i);
                                },
                              ),
                          ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        TText(
          selectedTrip == null || selectedTrip.departureTime.isEmpty
              ? 'Percorso e orari di una corsa'
              : 'Corsa delle ${_tripDepartureLabel(widget.line, direction, selectedTrip)}',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (selectedTrip != null && _isSchoolTrip(selectedTrip)) ...[
          const SizedBox(height: 6),
          TText(
            selectedTrip.headsign,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
        if (matchedIndex != null && matchedIndex < stops.length)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () {
                final target = _matchedRow.currentContext;
                if (target != null) {
                  Scrollable.ensureVisible(target, alignment: .35);
                }
              },
              icon: const Icon(Icons.place_outlined),
              label: Text(
                trFormat(context, 'Vai alla fermata {stop}', {
                  'stop': stops[matchedIndex].name,
                }),
              ),
            ),
          ),
        const SizedBox(height: 12),
        if (direction.dataWarning != null &&
            !_hideLineAReviewWarning(widget.line, direction.dataWarning!)) ...[
          _PublicDataWarning(text: direction.dataWarning!),
          const SizedBox(height: 12),
        ],
        if (stops.isEmpty)
          const _EmptyState(
            title: 'Fermate non disponibili',
            subtitle: 'Aggiungi il percorso dal gestionale.',
            icon: Icons.location_off_outlined,
          )
        else ...[
          TText(
            'Fermate e orari della corsa',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < stops.length; i++)
                  _StopRow(
                    key: i == matchedIndex ? _matchedRow : null,
                    highlighted: i == matchedIndex,
                    stop: stops[i],
                    first: i == 0,
                    last: i == stops.length - 1,
                    timeLabel: _stopTimeLabel(
                      widget.line,
                      direction,
                      selectedTrip,
                      stops[i],
                      context,
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        TText(
          widget.isCircular
              ? 'Il percorso selezionato segue il circuito per questa partenza. Verifica sempre l’ultima pubblicazione AMA prima di partire.'
              : 'Il percorso selezionato corrisponde alla partenza scelta. Verifica sempre l’ultima pubblicazione AMA prima di partire.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }
}

class AlertsPage extends StatelessWidget {
  const AlertsPage({required this.store, super.key});
  final JivaioStore store;

  @override
  Widget build(BuildContext context) {
    return PublicScaffold(
      store: store,
      showBrandMark: false,
      child: AnimatedBuilder(
        animation: store,
        builder: (context, _) => PageFrame(
          width: 1000,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PageHeading(
                title: 'Avvisi di servizio',
                subtitle: 'Aggiornamenti e variazioni del servizio pubblicati da JiVaio.',
              ),
              const SizedBox(height: 22),
              PreviewNotice(store: store),
              const SizedBox(height: 20),
              if (store.visibleAlerts.isEmpty)
                const _EmptyState(
                  title: 'Nessun avviso attivo',
                  subtitle: 'Al momento non risultano comunicazioni in corso.',
                  icon: Icons.campaign_outlined,
                )
              else
                ...store.visibleAlerts.map(
                  (alert) => Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: AlertCard(alert: alert),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class AlertCard extends StatelessWidget {
  const AlertCard({required this.alert, super.key, this.compact = false});
  final ServiceAlert alert;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final critical = alert.severity == 'critical';
    final color = critical
        ? JivaioColors.danger
        : alert.severity == 'warning'
        ? JivaioColors.warning
        : JivaioColors.blue;
    final label = critical
        ? 'Importante'
        : alert.severity == 'warning'
        ? 'Modifica servizio'
        : 'Informazione';
    final date = compact
        ? null
        : MaterialLocalizations.of(context).formatMediumDate(alert.startsAt);
    final language = LanguageScope.of(context);
    final title = language.alertField(alert, 'title', alert.title);
    final summary = language.alertField(alert, 'summary', alert.summary);
    final details = compact
        ? ''
        : language.alertField(alert, 'details', alert.details);
    final fields = <(String, String)>[
      ('title', alert.title),
      ('summary', alert.summary),
      if (!compact) ('details', alert.details),
    ];
    final automatic = fields.any(
      (item) => language.isAutomatic(alert, item.$1, item.$2),
    );
    final pending = fields.any(
      (item) => language.translationPending(alert, item.$2),
    );
    final unavailable = fields.any(
      (item) => language.translationUnavailable(alert, item.$1, item.$2),
    );
    return Card(
      child: Padding(
        padding: EdgeInsets.all(compact ? 18 : 22),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                critical
                    ? Icons.priority_high_rounded
                    : Icons.campaign_outlined,
                color: color,
              ),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 9,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      _SmallPill(icon: Icons.circle, label: label, tint: color),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    summary,
                    style: Theme.of(context).textTheme.bodyLarge
                        ?.copyWith(fontSize: 15),
                  ),
                  if (!compact) ...[
                    const SizedBox(height: 11),
                    Text(
                      details,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                  if (pending) ...[
                    const SizedBox(height: 8),
                    const TText('Traduzione in corso…'),
                  ],
                  if (unavailable) ...[
                    const SizedBox(height: 8),
                    const TText(
                      'Traduzione non disponibile: viene mostrato il testo originale.',
                    ),
                    TextButton(
                      onPressed: () => language.retryAutomatic(alert),
                      child: const TText('Riprova traduzione'),
                    ),
                  ],
                  if (automatic) ...[
                    const SizedBox(height: 8),
                    const TText(
                      'Traduzione automatica: verifica il testo originale.',
                    ),
                    if (!compact)
                      ExpansionTile(
                        title: const TText('Mostra testo originale'),
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(alert.title),
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(alert.summary),
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(alert.details),
                          ),
                        ],
                      ),
                  ],
                  if (!compact ||
                      alert.affectedLines.isNotEmpty ||
                      alert.sourceName != null) ...[
                    const SizedBox(height: 11),
                    Wrap(
                      spacing: 12,
                      runSpacing: 7,
                      children: [
                        if (date != null)
                          TText(
                            'Dal $date',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        if (alert.affectedLines.isNotEmpty)
                          TText(
                            'Linee ${alert.affectedLines.join(', ')}',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        if (alert.sourceName != null)
                          Text(
                            alert.sourceName!,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                      ],
                    ),
                  ],
                  if (alert.sourceUrl != null && !compact) ...[
                    const SizedBox(height: 7),
                    SelectableText(
                      alert.sourceUrl!,
                      style: const TextStyle(
                        color: JivaioColors.blue,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SmallPill extends StatelessWidget {
  const _SmallPill({
    required this.icon,
    required this.label,
    this.tint = JivaioColors.secondary,
  });
  final IconData icon;
  final String label;
  final Color tint;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: tint.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: tint.withValues(alpha: .16)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: tint),
        const SizedBox(width: 5),
        Flexible(
          child: TText(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: tint,
            ),
          ),
        ),
      ],
    ),
  );
}

class _TimePill extends StatelessWidget {
  const _TimePill({required this.time, this.large = false});
  final String time;
  final bool large;
  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(
      horizontal: large ? 14 : 10,
      vertical: large ? 9 : 6,
    ),
    decoration: BoxDecoration(
      color: JivaioColors.blue,
      borderRadius: BorderRadius.circular(12),
    ),
    child: TText(
      time,
      style: TextStyle(
        color: Colors.white,
        fontSize: large ? 15 : 14,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _StopRow extends StatelessWidget {
  const _StopRow({
    required this.stop,
    required this.first,
    required this.last,
    this.timeLabel,
    this.highlighted = false,
    super.key,
  });
  final TransitStopTime stop;
  final bool first;
  final bool last;
  final String? timeLabel;
  final bool highlighted;
  @override
  Widget build(BuildContext context) {
    return Container(
      color: highlighted ? JivaioColors.blueLight : null,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            height: 58,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (!first)
                  Positioned(
                    top: 0,
                    bottom: 29,
                    child: Container(width: 2, color: JivaioColors.border),
                  ),
                if (!last)
                  Positioned(
                    top: 29,
                    bottom: 0,
                    child: Container(width: 2, color: JivaioColors.border),
                  ),
                Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: first || last ? JivaioColors.blue : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: JivaioColors.blue, width: 2),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              stop.name,
              style: const TextStyle(
                fontSize: 14,
                color: JivaioColors.text,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: TText(
              stop.time.isEmpty || stop.time == '--:--'
                  ? 'Orario non disponibile'
                  : timeLabel ?? stop.time,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 14,
                color: JivaioColors.navy,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.title,
    required this.subtitle,
    required this.icon,
  });
  final String title;
  final String subtitle;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(32),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: JivaioColors.border),
    ),
    child: Column(
      children: [
        Icon(icon, size: 34, color: JivaioColors.muted),
        const SizedBox(height: 10),
        TText(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        TText(
          subtitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    ),
  );
}

class _LocalDataCaption extends StatelessWidget {
  const _LocalDataCaption();
  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Expanded(
        child: TText(
          'JiVaio è un progetto indipendente. Verifica sempre gli orari ufficiali AMA prima di partire.',
          style: TextStyle(color: JivaioColors.muted, fontSize: 12),
        ),
      ),
    ],
  );
}

class _LineDirectionPair {
  const _LineDirectionPair(this.line, this.direction, {this.match});
  final LineSearchMatch? match;
  final TransitLine line;
  final TransitDirection direction;
}

bool _isLineAWeekday(TransitLine line, TransitDirection direction) =>
    line.code.trim().toUpperCase() == 'A' &&
    (direction.serviceId == '1' || direction.serviceId.isEmpty);

String _serviceTimeLabel(TransitDirection direction, String time) {
  final match = RegExp(r'^(\d{1,2}):([0-5]\d)(?::[0-5]\d)?$')
      .firstMatch(time.trim());
  if (match == null) return time;
  final hour = int.parse(match.group(1)!);
  if (hour < 24 || hour > 47) return time;
  return '${(hour - 24).toString().padLeft(2, '0')}:${match.group(2)}';
}

String _departureLabel(
  TransitLine line,
  TransitDirection direction,
  String time,
) =>
    _isLineAWeekday(line, direction) &&
        (time.trim() == '06:30' || time.trim() == '6:30')
    ? '$time (6S)'
    : _serviceTimeLabel(direction, time);

bool _isSchoolTrip(TransitTrip trip) =>
    trip.headsign.trim().toLowerCase().startsWith('corsa scolastica');

String _tripDepartureLabel(
  TransitLine line,
  TransitDirection direction,
  TransitTrip trip,
) {
  final time = _departureLabel(line, direction, trip.departureTime);
  return _isSchoolTrip(trip) ? '$time (scolastica)' : time;
}

bool _hideLineAReviewWarning(TransitLine line, String warning) =>
    line.code.trim().toUpperCase() == 'A' &&
    warning.contains('La corsa delle 06:30 ha un orario stimato:');

String _matchedStopTime(
  BuildContext context,
  TransitLine line,
  TransitDirection direction,
  TransitTrip trip,
  TransitStopTime stop,
) {
  if (stop.time.isEmpty || stop.time == '--:--') {
    return tr(context, 'Orario non disponibile');
  }
  final time = _stopTimeLabel(line, direction, trip, stop, context);
  if (stop.gtfs?['arrivalTime'] != stop.gtfs?['departureTime'] &&
      stop.gtfs?['arrivalTime'] != null &&
      stop.gtfs?['departureTime'] != null) {
    return time;
  }
  return trFormat(context, 'Orario alla fermata {time}', {'time': time});
}

String _stopTimeLabel(
  TransitLine line,
  TransitDirection direction,
  TransitTrip? trip,
  TransitStopTime stop,
  BuildContext context,
) {
  final arrival = stop.gtfs?['arrivalTime'] as String?;
  final departure = stop.gtfs?['departureTime'] as String?;
  if (arrival != null && departure != null && arrival != departure) {
    String hhmm(String time) =>
        time.endsWith(':00') ? time.substring(0, time.length - 3) : time;
    return trFormat(context, 'Arrivo {arrival} · Partenza {departure}', {
      'arrival': _serviceTimeLabel(direction, hhmm(arrival)),
      'departure': _serviceTimeLabel(direction, hhmm(departure)),
    });
  }
  final isLineAEstimate =
      _isLineAWeekday(line, direction) &&
      (trip?.departureTime == '06:30' || trip?.departureTime == '6:30') &&
      (direction.dataWarning?.contains('S.S. 80 alle 06:47') ?? false) &&
      stop.name.toUpperCase().replaceAll(' ', '').contains('S.S.80') &&
      stop.time == '06:47';
  final time = _serviceTimeLabel(direction, stop.time);
  if (stop.isEstimated &&
      (line.code.trim().toUpperCase() == 'NB' ||
          direction.serviceId == 'NIGHT_THSAT')) {
    return '$time\norario previsto (stima)';
  }
  return stop.isEstimated || isLineAEstimate ? '$time (stimato)' : time;
}

List<_LineDirectionPair> _directionPairs(List<TransitLine> lines) => [
  for (final line in lines)
    if (_publicDirections(line).isNotEmpty)
      _LineDirectionPair(line, _publicDirections(line).first),
];

List<TransitDirection> _publicDirections(TransitLine line) {
  if (line.code.trim().toUpperCase() != 'B') return line.directions;
  return line.directions.where((direction) {
    final serviceId = direction.serviceId.trim();
    final label = direction.serviceLabel.trim().toLowerCase();
    return serviceId.isNotEmpty && label != 'orari generali';
  }).toList();
}

typedef _DirectionGroup = ({String title, List<TransitDirection> schedules});

List<_DirectionGroup> _directionGroups(
  TransitLine line,
  List<TransitDirection> directions,
) {
  if (directions.isEmpty) return [];
  if (line.isCircular) {
    return [
      for (final (index, direction) in directions.indexed)
        (
          title: _directionServiceTitle(line, direction, index),
          schedules: [direction],
        ),
    ];
  }
  final outbound = <TransitDirection>[];
  final inbound = <TransitDirection>[];
  for (final (index, direction) in directions.indexed) {
    (_isReturnDirection(direction, index) ? inbound : outbound).add(direction);
  }
  return [
    (title: 'Andata', schedules: outbound),
    (title: 'Ritorno', schedules: inbound),
  ];
}

TransitDirection? _activeSchedule(
  _DirectionGroup group,
  Map<String, String> selected,
  String? requested,
) {
  final id = selected[group.title] ?? requested;
  for (final direction in group.schedules) {
    if (direction.id == id) return direction;
  }
  return group.schedules.firstOrNull;
}

bool _isReturnDirection(TransitDirection direction, int index) {
  final id = direction.id.toLowerCase();
  final isReturn =
      id.contains('return') || id.contains('inbound') || id.startsWith('1');
  final isOutbound = id.contains('outbound') || id.startsWith('0');
  return isReturn || (!isOutbound && index.isOdd);
}

String _directionServiceTitle(
  TransitLine line,
  TransitDirection direction,
  int directionIndex,
) {
  final sameCalendar = _publicDirections(line)
      .asMap()
      .entries
      .where((entry) => entry.value.serviceId == direction.serviceId)
      .toList();
  final variant =
      sameCalendar.indexWhere((entry) => entry.key == directionIndex) + 1;
  final calendar = direction.serviceLabel.isEmpty
      ? 'Orari generali'
      : direction.serviceLabel;
  return sameCalendar.length > 1
      ? 'Circuito $variant · $calendar'
      : 'Circuito · $calendar';
}

class _PublicDataWarning extends StatelessWidget {
  const _PublicDataWarning({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF7E8),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFF2DDAE)),
    ),
    child: TText(
      text,
      style: const TextStyle(color: Color(0xFF755214), height: 1.4),
    ),
  );
}
