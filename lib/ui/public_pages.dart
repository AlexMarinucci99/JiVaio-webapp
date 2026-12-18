import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../i18n/app_language.dart';

import '../data/jivaio_store.dart';
import '../features/home/presentation/widgets/home_hero.dart';
import '../models/transit_models.dart';
import '../services/line_code_order.dart';
import '../services/line_section.dart';
import '../services/upcoming_departures.dart';
import '../services/timetable_order.dart';
import '../services/line_stop_search.dart';
import '../services/display_names.dart';
import '../theme/jivaio_theme.dart';
import 'calendar_style.dart';
import 'holiday_notice.dart';
import 'jivaio_app.dart';
import 'line_map_card.dart';
import 'report_issue.dart';
import 'reveal.dart';

// Keep stored stars intact while the feature is put aside.
const _showFavorites = bool.fromEnvironment('JIVAIO_FAVORITES');

class HomePage extends StatelessWidget {
  const HomePage({required this.store, super.key});
  final JivaioStore store;

  @override
  Widget build(BuildContext context) {
    return PublicScaffold(
      store: store,
      child: AnimatedBuilder(
        animation: store,
        builder: (context, _) => PageFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HomeHero(
                onOpenLines: () => Navigator.of(context).pushNamed('/lines'),
              ),
              const SizedBox(height: 18),
              PreviewNotice(store: store),
              const HolidayNotice(),
              const SizedBox(height: 18),
              LayoutBuilder(
                builder: (context, constraints) {
                  final ordered = store.visibleLines
                    ..sort((a, b) => compareLineCodes(a.code, b.code));
                  final favorites = _showFavorites
                      ? ordered
                            .where((line) => store.isFavorite(line.id))
                            .toList()
                      : const <TransitLine>[];
                  final saved = _HomePanel(
                    title: 'Salvate',
                    icon: Icons.star_rounded,
                    children: [
                      if (favorites.isNotEmpty)
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            for (final line in favorites)
                              ActionChip(
                                avatar: const Icon(
                                  Icons.star_rounded,
                                  size: 19,
                                  color: JivaioColors.blue,
                                ),
                                label: TText('Linea ${line.code}'),
                                onPressed: () => Navigator.of(context)
                                    .pushNamed(
                                      '/line/${Uri.encodeComponent(line.id)}',
                                    ),
                              ),
                          ],
                        )
                      else
                        const Padding(
                          padding: EdgeInsets.only(bottom: 6),
                          child: TText(
                            'Tocca la stella su una linea per ritrovarla qui.',
                          ),
                        ),
                    ],
                  );
                  final lines = _HomePanel(
                    title: 'Linee',
                    icon: Icons.format_list_bulleted_rounded,
                    action: 'Elenco completo',
                    onAction: () => Navigator.of(context).pushNamed('/lines'),
                    children: [
                      if (store.isLoading)
                        const Center(child: CircularProgressIndicator())
                      else if (store.visibleLines.isEmpty)
                        const TText('Nessuna linea disponibile')
                      else
                        for (final pair in _directionPairs(ordered).take(4))
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            minTileHeight: 62,
                            leading: _LineBadge(code: pair.line.code, size: 42),
                            title: Text(
                              _lineTitle(context, pair.line),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: _showFavorites
                                ? _SaveLine(store, pair.line)
                                : null,
                            onTap: () => Navigator.of(context).pushNamed(
                              '/line/${Uri.encodeComponent(pair.line.id)}',
                              arguments: pair.direction.id,
                            ),
                          ),
                    ],
                  );
                  final alerts = _HomePanel(
                    title: 'Avvisi di servizio',
                    icon: Icons.campaign_outlined,
                    action: 'Tutti gli avvisi',
                    onAction: () => Navigator.of(context).pushNamed('/alerts'),
                    children: [
                      if (store.isLoading)
                        const LinearProgressIndicator()
                      else if (store.visibleAlerts.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            children: [
                              Icon(
                                Icons.notifications_none_rounded,
                                color: JivaioColors.muted,
                              ),
                              SizedBox(width: 12),
                              Expanded(
                                child: TText('Nessun avviso disponibile'),
                              ),
                            ],
                          ),
                        )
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
                      children: [
                        if (favorites.isNotEmpty) ...[
                          saved,
                          const SizedBox(height: 14),
                        ],
                        lines,
                        const SizedBox(height: 14),
                        alerts,
                        if (_showFavorites && favorites.isEmpty) ...[
                          const SizedBox(height: 14),
                          saved,
                        ],
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: lines),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          children: [
                            if (_showFavorites) ...[
                              saved,
                              const SizedBox(height: 16),
                            ],
                            alerts,
                          ],
                        ),
                      ),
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
    this.action,
    this.onAction,
    required this.children,
  });
  final String title;
  final String? action;
  final IconData icon;
  final VoidCallback? onAction;
  final List<Widget> children;
  // A Material surface (not a decorated box) so the ListTile ink of each
  // row is painted and visible on tap and hover.
  @override
  Widget build(BuildContext context) => Reveal(
    delayMs: 60,
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: JivaioColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: JivaioColors.blue),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: TText(
                      title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ),
                if (action != null)
                  Flexible(
                    child: TextButton(
                      onPressed: onAction,
                      child: TText(action!, textAlign: TextAlign.end),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const Divider(),
              children[i],
            ],
          ],
        ),
      ),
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
  CalendarKind? _filter;
  LineSection? _section;
  Timer? _typing;
  bool _routeArgumentRead = false;
  LineSearchIndex _searchIndex = const LineSearchIndex.empty();
  bool _searchIndexLoading = true;

  @override
  void initState() {
    super.initState();
    (widget.loadSearchIndex ?? LineSearchIndex.load)().then((index) {
      if (!mounted) return;
      _searchIndex = index;
      _searchIndexLoading = false;
      if (_search.text.trim().isNotEmpty) setState(() {});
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
    _typing?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PublicScaffold(
      store: widget.store,
      child: AnimatedBuilder(
        animation: widget.store,
        builder: (context, _) {
          final query = _search.text.trim().toLowerCase();
          final now = currentInstant();
          final lines = widget.store.visibleLines
            ..sort((a, b) => compareLineCodes(a.code, b.code));
          List<_LineDirectionPair> matches(LineSection? section) {
            final pairs = <_LineDirectionPair>[];
            for (final source in lines) {
              final line = section?.select(source) ?? source;
              final directions = _publicDirections(line);
              if (directions.isEmpty) continue;
              final current = <TransitDirection>[
                for (final slot in directionSlots(line, directions))
                  if (_filter == null)
                    ?_scheduleFor(slot.schedules, now).direction
                  else
                    ?_forFilter(slot.schedules, _filter!),
              ];
              if (_filter == null && line.isCircular) {
                final day = romeServiceDay(now);
                final active = current
                    .where((d) => scheduleForDay([d], day) != null)
                    .toList();
                if (active.isNotEmpty) {
                  current
                    ..clear()
                    ..addAll(active);
                }
              }
              if (_filter != null && current.isEmpty) continue;
              final match = query.isEmpty
                  ? null
                  : const {'CR', 'TAS'}.contains(line.code) &&
                        searchTextMatches(line.name, query)
                  ? const LineSearchMatch(LineMatchKind.line)
                  : _filter == null && section == null
                  ? _currentMatch(
                      line,
                      current,
                      directions,
                      query,
                      _searchIndex,
                    )
                  : searchLine(
                      line,
                      current,
                      query,
                      const LineSearchIndex.empty(),
                    );
              if (query.isEmpty || match != null) {
                pairs.add(
                  _LineDirectionPair(
                    line,
                    match?.direction ??
                        (current.isEmpty ? directions.first : current.first),
                    match: match,
                    filter: _filter,
                    section: section,
                  ),
                );
              }
            }

            // An exact destination should be easier to reach than a stop
            // bearing the same words on another line.
            if (query.isNotEmpty) {
              final first = pairs.indexWhere(
                (p) =>
                    const {'CR', 'TAS'}.contains(p.line.code) &&
                    searchTextMatches(p.line.name, query),
              );
              if (first > 0) pairs.insert(0, pairs.removeAt(first));
            }
            return pairs;
          }

          final campusGroups = <LineSection, List<_LineDirectionPair>>{
            if (_section?.isCampus == true)
              for (final campus in LineSection.campuses)
                campus: matches(campus),
          };
          final pairs = campusGroups[_section] ?? matches(_section);
          final padding = MediaQuery.sizeOf(context).width < 650 ? 14.0 : 24.0;
          return LayoutBuilder(
            builder: (context, box) {
              final side = ((box.maxWidth - 1200) / 2).clamp(
                padding,
                double.infinity,
              );
              return CustomScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(side, padding, side, 0),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (box.maxWidth < 650)
                            Semantics(
                              header: true,
                              child: TText(
                                'Elenco linee',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium,
                              ),
                            )
                          else
                            const PageHeading(
                              title: 'Elenco linee',
                              subtitle: 'Consulta le linee disponibili e apri il dettaglio completo.',
                            ),
                          const SizedBox(height: 12),
                          PreviewNotice(store: widget.store),
                          if (_filter == null)
                            const HolidayNotice(compact: true),
                          const SizedBox(height: 18),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 520),
                            child: _LineFilters(
                              controller: _search,
                              onSearchChanged: (value) {
                                _typing?.cancel();
                                if (value.isEmpty) {
                                  setState(() {});
                                  return;
                                }
                                _typing = Timer(
                                  const Duration(milliseconds: 80),
                                  () => setState(() {}),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 12),
                          CalendarLegend(
                            active: _filter,
                            onChanged: (value) =>
                                setState(() => _filter = value),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              for (final section in [
                                LineSection.station,
                                LineSection.coppito,
                                LineSection.school,
                              ])
                                FilterChip(
                                  visualDensity: VisualDensity.compact,
                                  labelPadding: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  label: TText(
                                    section.isCampus
                                        ? 'Università'
                                        : section.label,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                  selected: section.isCampus
                                      ? _section?.isCampus == true
                                      : _section == section,
                                  onSelected: (yes) => setState(
                                    () => _section = yes ? section : null,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (campusGroups.isNotEmpty)
                            _CampusPicker(
                              groups: campusGroups,
                              selected: _section!,
                              onSelect: (campus) =>
                                  setState(() => _section = campus),
                            ),
                          if (_section == null)
                            if (box.maxWidth < 650)
                              TextButton.icon(
                                icon: const Icon(
                                  Icons.confirmation_number_outlined,
                                  size: 18,
                                ),
                                label: const TText(
                                  'Navette gratuite e tariffe',
                                ),
                                onPressed: () => showModalBottomSheet<void>(
                                  context: context,
                                  showDragHandle: true,
                                  useSafeArea: true,
                                  builder: (_) => const SafeArea(
                                    child: SingleChildScrollView(
                                      padding: EdgeInsets.fromLTRB(
                                        20,
                                        0,
                                        20,
                                        24,
                                      ),
                                      child: FareKey(),
                                    ),
                                  ),
                                ),
                              )
                            else
                              const FareKey(),
                          if (_section == LineSection.school)
                            const TText(
                              'Corse per le scuole. Verifica le note nei giorni di chiusura.',
                            ),
                          const SizedBox(height: 14),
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
                              subtitle: _section == null
                                  ? 'Prova a cambiare la ricerca.'
                                  : 'Prova un altro giorno o deseleziona la sezione.',
                              icon: Icons.search_off,
                            ),
                          ] else ...[
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              spacing: 16,
                              runSpacing: 6,
                              children: [
                                TText(
                                  '${pairs.length} ${pairs.length == 1 ? 'linea' : 'linee'}',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (!widget.store.isLoading &&
                      !(query.isNotEmpty && _searchIndexLoading) &&
                      pairs.isNotEmpty)
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: side),
                      sliver: _LineGrid(
                        pairs: pairs,
                        store: widget.store,
                        width: box.maxWidth - 2 * side,
                      ),
                    ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        side,
                        24,
                        side,
                        44 + MediaQuery.paddingOf(context).bottom,
                      ),
                      child: const _LocalDataCaption(),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _CampusPicker extends StatelessWidget {
  const _CampusPicker({
    required this.groups,
    required this.selected,
    required this.onSelect,
  });
  final Map<LineSection, List<_LineDirectionPair>> groups;
  final LineSection selected;
  final ValueChanged<LineSection> onSelect;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final campus in groups.keys)
            ChoiceChip(
              selected: selected == campus,
              showCheckmark: false,
              selectedColor: JivaioColors.navy,
              labelStyle: TextStyle(
                color: selected == campus ? Colors.white : JivaioColors.navy,
                fontWeight: FontWeight.w600,
              ),
              labelPadding: const EdgeInsets.symmetric(horizontal: 3),
              label: Text(
                '${tr(context, switch (campus) {
                  LineSection.coppito => "Coppito",
                  LineSection.roio => "Roio",
                  _ => "Centro",
                })} · ${groups[campus]!.length}',
              ),
              onSelected: (_) => onSelect(campus),
            ),
        ],
      ),
      const SizedBox(height: 8),
      Semantics(
        header: true,
        child: TText(
          selected.label,
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
      const SizedBox(height: 4),
      TText(
        switch (selected) {
          LineSection.coppito => 'Via Vetoio · Ospedale e Università',
          LineSection.roio => 'Monteluco · Ingegneria',
          _ => 'Viale Nizza · Fontana Luminosa e bivio Viale Ovidio',
        },
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: JivaioColors.secondary),
      ),
    ],
  );
}

/// Searches today's timetables first. A stop found only in a timetable that
/// is not in use stays findable, without its times being shown as current.
LineSearchMatch? _currentMatch(
  TransitLine line,
  List<TransitDirection> current,
  List<TransitDirection> all,
  String query,
  LineSearchIndex index,
) {
  final match = searchLine(line, current, query, index);
  if (match != null ||
      all.length == current.length && all.every(current.contains)) {
    return match;
  }
  final other = searchLine(line, all, query, index);
  if (other?.direction?.serviceId == 'FESTIVO' &&
      other?.kind == LineMatchKind.direction) {
    return null;
  }
  if (other == null || other.kind != LineMatchKind.stop) return other;
  return LineSearchMatch(
    LineMatchKind.historicalStop,
    value: other.value,
    sourceUrl: _amaTimetablesUrl,
  );
}

class _LineFilters extends StatelessWidget {
  const _LineFilters({required this.controller, required this.onSearchChanged});
  final TextEditingController controller;
  final ValueChanged<String> onSearchChanged;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: onSearchChanged,
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      prefixIcon: const Icon(Icons.search),
      hintText: tr(context, 'Cerca linea, fermata o destinazione'),
      suffixIcon: controller.text.isEmpty
          ? null
          : IconButton(
              tooltip: tr(context, 'Cancella ricerca'),
              icon: const Icon(Icons.close),
              onPressed: () {
                controller.clear();
                onSearchChanged('');
              },
            ),
    ),
  );
}

class _LineGrid extends StatefulWidget {
  const _LineGrid({
    required this.pairs,
    required this.store,
    required this.width,
  });
  final double width;
  final List<_LineDirectionPair> pairs;
  final JivaioStore store;

  @override
  State<_LineGrid> createState() => _LineGridState();
}

class _LineGridState extends State<_LineGrid> with WidgetsBindingObserver {
  Timer? _clockTimer;
  final _shownRows = <int>{};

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
    final now = currentInstant();
    // The width comes from the viewport, so scrolling doesn't recreate
    // the delegate or rebuild the cards that are already on screen.
    final width = widget.width;
    final columns = width >= 1110
        ? 3
        : width >= 740
        ? 2
        : 1;
    Widget card(int i) => _LineCard(
      pair: widget.pairs[i],
      store: widget.store,
      now: now,
      alignButtons: columns > 1,
    );
    return SliverList.builder(
      itemCount: (widget.pairs.length + columns - 1) ~/ columns,
      itemBuilder: (context, row) {
        final start = row * columns;
        final content = Padding(
          padding: EdgeInsets.only(bottom: columns == 1 ? 12 : 18),
          child: columns == 1
              ? card(start)
              : IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var j = 0; j < columns; j++) ...[
                        if (j > 0) const SizedBox(width: 18),
                        Expanded(
                          child: start + j < widget.pairs.length
                              ? card(start + j)
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ),
        );
        if (columns == 1) return content;
        return Reveal(
          alreadyShown: _shownRows.contains(row),
          delayMs: row < 3 ? 55 * row : 0,
          onShown: () => _shownRows.add(row),
          child: content,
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

class _SaveLine extends StatelessWidget {
  const _SaveLine(this.store, this.line);
  final JivaioStore store;
  final TransitLine line;
  @override
  Widget build(BuildContext context) {
    final saved = store.isFavorite(line.id);
    return IconButton(
      tooltip: tr(context, saved ? 'Rimuovi dai preferiti' : 'Salva linea'),
      onPressed: () => store.toggleFavorite(line.id),
      color: saved ? JivaioColors.blue : JivaioColors.muted,
      icon: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        transitionBuilder: (child, animation) =>
            ScaleTransition(scale: animation, child: child),
        child: Icon(
          saved ? Icons.star_rounded : Icons.star_border_rounded,
          key: ValueKey(saved),
        ),
      ),
    );
  }
}

String? _specialServiceNote(TransitLine line) => switch (line.code) {
  'TAS' => 'Collegamenti per Thales. La sigla accanto all’orario indica il bus da prendere.',
  'CR' => 'Navetta gratuita ogni 10 minuti nelle fasce 07:30–09:30, 12:30–14:30 e 17:30–20:30.',
  _ => null,
};

/// This AMA summary covers several lines and two different starting points.
class _ThalesPreview extends StatelessWidget {
  const _ThalesPreview({required this.directions});
  final Iterable<TransitDirection> directions;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (index, direction) in directions.indexed) ...[
        if (index > 0) const SizedBox(height: 10),
        TText(
          isReturnDirection(direction, index) ? 'Da Thales' : 'Verso Thales',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        for (final trip in direction.trips.where((t) => t.stops.isNotEmpty))
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Row(
              children: [
                _TimePill(
                  time: trip.departureTime,
                  color: calendarColorOf(direction),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isReturnDirection(direction, index)
                            ? '${trip.headsign} → ${displayStopName(trip.stops.last.name)}'
                            : '${trip.headsign} · ${displayStopName(trip.stops.first.name)}',
                      ),
                      if (trip.note == 'Solo nel periodo scolastico.')
                        TText(
                          trip.note,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    ],
  );
}

class _LineCard extends StatelessWidget {
  const _LineCard({
    required this.pair,
    required this.store,
    required this.now,
    required this.alignButtons,
  });
  final bool alignButtons;
  final _LineDirectionPair pair;
  final JivaioStore store;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final line = pair.line;
    final direction = pair.direction;
    final publicDirections = _publicDirections(line);
    final directionIndex = publicDirections.indexOf(direction);
    final schedules = _slotOf(line, publicDirections, direction);
    final preview = pair.filter != null || direction.serviceId == 'NIGHT_THSAT';
    final upcoming = preview
        ? UpcomingDepartures(
            departures: [
              for (final source
                  in direction.serviceId == 'NIGHT_THSAT'
                      ? publicDirections
                      : [direction])
                for (final time in source.departures.toSet().take(4))
                  UpcomingDeparture(direction: source, time: time),
            ],
            emptyReason: UpcomingEmptyReason.noTimes,
          )
        : upcomingDepartures(schedules, now);
    final today = preview
        ? direction
        : scheduleForDay(schedules, romeServiceDay(now));
    final next = !preview && upcoming.departures.isEmpty
        ? nextDeparture(schedules, now)
        : null;
    final today0 = romeServiceDay(now);
    final nextIsTomorrow =
        next != null &&
        next.day == DateTime.utc(today0.year, today0.month, today0.day + 1);
    final minutesToFirst = preview || upcoming.departures.isEmpty
        ? null
        : _minutesUntil(upcoming.departures.first.time, now);
    void open() => Navigator.of(context).pushNamed(
      '/line/${Uri.encodeComponent(line.id)}',
      arguments: pair.filter != null || pair.section != null
          ? pair
          : pair.match?.kind == LineMatchKind.stop
          ? pair.match
          : (today ?? direction).id,
    );
    // The whole card opens the line: a large target is easier to hit than
    // the button alone. The button stays as the visible call to action.
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: open,
        excludeFromSemantics: true,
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
                          _lineTitle(context, line),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (_showsCodeLabel(context, line)) ...[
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
                              label: '${line.stopCount} fermate',
                            ),
                            _SmallPill(
                              icon: Icons.calendar_month_outlined,
                              tint: line.isCircular
                                  ? calendarColorOf(direction)
                                  : today == null
                                  ? JivaioColors.secondary
                                  : calendarColorOf(today),
                              label: preview
                                  ? scheduleDayLabel(direction)
                                  : line.isCircular
                                  ? _directionServiceTitle(
                                      line,
                                      direction,
                                      directionIndex,
                                    )
                                  : today == null
                                  ? 'Nessun servizio oggi'
                                  : trFormat(context, 'Oggi · {calendar}', {
                                      'calendar': tr(
                                        context,
                                        scheduleDayLabel(today),
                                      ),
                                    }),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (_showFavorites) _SaveLine(store, line),
                ],
              ),
              if (_specialServiceNote(line) case final note?)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: TText(note),
                ),
              if (line.code == 'LN')
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: TText('Notturno (gio e sab)'),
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
              if (line.code == 'TAS' && today != null)
                _ThalesPreview(
                  directions: publicDirections.where(
                    (d) => d.serviceId == today.serviceId,
                  ),
                )
              else ...[
                TText(
                  preview
                      ? 'Partenze'
                      : pair.match?.trip == null
                      ? 'Prossime partenze'
                      : 'Prossime partenze dal capolinea',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: JivaioColors.muted,
                  ),
                ),
                const SizedBox(height: 6),
                if (upcoming.departures.isEmpty) ...[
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
                  ),
                  if (next != null &&
                      upcoming.emptyReason ==
                          UpcomingEmptyReason.noneToday) ...[
                    const SizedBox(height: 4),
                    Text(
                      nextIsTomorrow
                          ? trFormat(
                              context,
                              'Prima partenza domani alle {time}',
                              {
                                'time': _departureLabel(
                                  line,
                                  next.direction,
                                  next.time,
                                ),
                              },
                            )
                          : trFormat(
                              context,
                              'Prima partenza {day} alle {time}',
                              {
                                'day': _dayName(context, next.day),
                                'time': _departureLabel(
                                  line,
                                  next.direction,
                                  next.time,
                                ),
                              },
                            ),
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ] else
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
                          color: calendarColorOf(departure.direction),
                        ),
                    ],
                  ),
              ],
              if (line.code != 'TAS' &&
                  minutesToFirst != null &&
                  minutesToFirst < 120) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.schedule,
                      size: 18,
                      color: JivaioColors.success,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        minutesToFirst == 0
                            ? tr(context, 'La prossima parte adesso')
                            : trFormat(
                                context,
                                'La prossima parte tra {minutes} min',
                                {'minutes': '$minutesToFirst'},
                              ),
                        style: const TextStyle(
                          color: JivaioColors.success,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              if (alignButtons) const Spacer(),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  onPressed: open,
                  icon: const Icon(Icons.arrow_forward, size: 20),
                  label: TText(
                    pair.match?.trip == null
                        ? 'Vedi orari e fermate'
                        : 'Apri corsa con questa fermata',
                  ),
                ),
              ),
            ],
          ),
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

class _LineDetailPageState extends State<LineDetailPage>
    with WidgetsBindingObserver {
  final _selectedTrips = ValueNotifier<Map<String, int>>({});
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleClockUpdate();
  }

  /// The timetable follows the day: refresh every minute and on resume.
  void _scheduleClockUpdate() {
    _clockTimer?.cancel();
    final now = DateTime.now();
    final remaining =
        const Duration(minutes: 1) -
        Duration(seconds: now.second, milliseconds: now.millisecond);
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
  void didUpdateWidget(LineDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lineId != widget.lineId) {
      _selectedTrips.value = {};
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clockTimer?.cancel();
    _selectedTrips.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PublicScaffold(
      store: widget.store,
      child: AnimatedBuilder(
        animation: widget.store,
        builder: (context, _) {
          final source = widget.store.visibleLineById(widget.lineId);
          final arguments = ModalRoute.of(context)?.settings.arguments;
          final selection = arguments is _LineDirectionPair ? arguments : null;
          final section = selection?.section;
          final line = source == null
              ? null
              : section?.select(source) ?? source;
          if (line == null && widget.store.isLoading) {
            return Center(
              child: CircularProgressIndicator(
                semanticsLabel: tr(context, 'Caricamento linea'),
              ),
            );
          }
          if (line == null) {
            return PageFrame(
              child: _EmptyState(
                title: 'Linea non trovata',
                subtitle: 'Potrebbe essere stata rimossa dal gestionale.',
                icon: Icons.route_outlined,
              ),
            );
          }
          final filter = selection?.filter;
          final stopMatch = arguments is LineSearchMatch
              ? arguments
              : selection?.match;
          final requestedDirection =
              stopMatch?.direction?.id ??
              selection?.direction.id ??
              (arguments is String ? arguments : null);
          final directions = _publicDirections(line);
          final groups = _directionGroups(line, directions);
          if (section != null) groups.removeWhere((g) => g.schedules.isEmpty);
          if (line.isCircular && filter == null) {
            final active = groups
                .where(
                  (g) =>
                      scheduleForDay(
                        g.schedules,
                        romeServiceDay(currentInstant()),
                      ) !=
                      null,
                )
                .toList();
            if (active.isNotEmpty) groups.retainWhere(active.contains);
          }
          if (filter != null) {
            groups.removeWhere((g) => _forFilter(g.schedules, filter) == null);
          }
          final now = currentInstant();
          final daySchedules = [
            for (final group in groups)
              if (filter == null)
                _scheduleFor(group.schedules, now)
              else
                (direction: _forFilter(group.schedules, filter), day: null),
          ];
          final initial = groups.indexWhere(
            (group) => group.schedules.any((d) => d.id == requestedDirection),
          );
          return DefaultTabController(
            key: ValueKey((line.id, filter, groups.length)),
            length: groups.length,
            initialIndex: initial < 0 ? 0 : initial,
            child: PageFrame(
              width: 1040,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: TextButton.icon(
                          // Opened from a shared link there is nothing to go
                          // back to: the button then opens the list of lines.
                          onPressed: () {
                            final navigator = Navigator.of(context);
                            if (navigator.canPop()) {
                              navigator.pop();
                            } else {
                              navigator.pushReplacementNamed('/lines');
                            }
                          },
                          icon: const Icon(Icons.arrow_back),
                          label: const TText('Torna alle linee'),
                        ),
                      ),
                      if (_showFavorites) _SaveLine(widget.store, line),
                    ],
                  ),
                  const SizedBox(height: 12),
                  PreviewNotice(store: widget.store),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      _LineBadge(code: line.code, size: 68),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Reveal(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Semantics(
                                header: true,
                                child: Text(
                                  _lineTitle(context, line),
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall,
                                ),
                              ),
                              TText(
                                line.code.trim().length > 6 ||
                                        !_showsCodeLabel(context, line)
                                    ? (line.isCircular
                                          ? 'Circolare · ${line.stopCount} fermate'
                                          : '${line.stopCount} fermate')
                                    : (line.isCircular
                                          ? 'Linea ${line.code} · circolare · ${line.stopCount} fermate'
                                          : 'Linea ${line.code} · ${line.stopCount} fermate'),
                                style: Theme.of(context).textTheme.bodyLarge,
                              ),
                              if (section != null)
                                TText(
                                  section.label,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              _SelectedTripNote(
                                schedules: [
                                  for (final day in daySchedules) day.direction,
                                ],
                                selectedTrips: _selectedTrips,
                                stopMatch: stopMatch,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  if (_specialServiceNote(line) case final note?) ...[
                    TText(note),
                    const SizedBox(height: 12),
                  ],
                  if (line.code == 'LN' || line.code == 'NC') ...[
                    FareKey(code: line.code),
                    const SizedBox(height: 12),
                  ],
                  if (line.dataWarning != null) ...[
                    _PublicDataWarning(text: line.dataWarning!),
                    const SizedBox(height: 16),
                  ],
                  if (groups.isEmpty) ...[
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
                            // A single circuit needs no tab to choose.
                            if (tabs.length > 1) ...[
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: JivaioColors.blueLight,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: TabBar(
                                  isScrollable:
                                      tabs.length > 2 ||
                                      MediaQuery.textScalerOf(context)
                                              .scale(16) >
                                          20,
                                  dividerHeight: 0,
                                  indicatorSize: TabBarIndicatorSize.tab,
                                  indicator: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0x16132f54),
                                        blurRadius: 6,
                                        offset: Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  labelColor: JivaioColors.blue,
                                  unselectedLabelColor: JivaioColors.secondary,
                                  labelStyle: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  tabs: tabs,
                                ),
                              ),
                              const SizedBox(height: 18),
                            ],
                            AnimatedBuilder(
                              animation: controller,
                              builder: (context, _) {
                                final group = groups[controller.index];
                                final schedule = daySchedules[controller.index];
                                final direction = schedule.direction;
                                if (direction == null) {
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      LineMapCard(
                                        line: line,
                                        lines: widget.store.visibleLines,
                                        stops: [
                                          for (final candidate
                                              in group.schedules)
                                            for (final trip
                                                in candidate.trips.take(1))
                                              ...trip.stops,
                                        ],
                                        route: group.schedules
                                            .expand((c) => c.trips)
                                            .firstOrNull
                                            ?.stops,
                                      ),
                                      const SizedBox(height: 12),
                                      const _NoServiceNotice(
                                        title: 'Orari non disponibili',
                                        subtitle: 'Nessun orario disponibile per questa direzione.',
                                      ),
                                    ],
                                  );
                                }
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (filter == null &&
                                        direction.serviceId != 'NIGHT_THSAT')
                                      _ScheduleBanner(schedule: schedule),
                                    const SizedBox(height: 12),
                                    _DirectionDetail(
                                      key: ValueKey(
                                        '${direction.id}|${schedule.day}',
                                      ),
                                      direction: direction,
                                      line: line,
                                      publicLines: widget.store.visibleLines,
                                      section: section,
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
                  const SizedBox(height: 18),
                  ReportIssue(lineCode: line.code),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

final _tripIndexes = Expando<List<int>>();
List<int> _distinct(TransitDirection direction) =>
    _tripIndexes[direction] ??= distinctTripIndexes(direction);

/// The trip shown when the page opens: the next one leaving today, so the
/// stops and times on screen are those of the bus the person can still
/// take. After the last trip, or for another day, the first of the day.
int _firstTripIndex(TransitDirection direction) {
  final distinct = _distinct(direction);
  if (distinct.isEmpty) return 0;
  final ordered = [
    for (final position in timetableOrder([
      for (final index in distinct) direction.trips[index].departureTime,
    ]))
      distinct[position],
  ];
  final now = romeWallTime(currentInstant());
  for (final index in ordered) {
    final time = direction.trips[index].departureTime;
    if (upcomingServiceMinute(direction, time, now) != null) return index;
  }
  return ordered.first;
}

bool _sameStop(TransitStopTime a, TransitStopTime b) =>
    a.stopId == b.stopId ||
    a.name.trim().toLowerCase() == b.name.trim().toLowerCase();

/// Opens the searched trip, or in another timetable the first trip of the
/// day that serves the same stop.
int _initialTripIndex(TransitDirection direction, LineSearchMatch? match) {
  if (match?.kind == LineMatchKind.stop && match?.stop != null) {
    if (match!.direction?.id == direction.id) {
      if (match.trip == null) return -1;
      final index = direction.trips.indexWhere(
        (trip) => trip.id == match.trip!.id,
      );
      if (index >= 0) return index;
    }
    final distinct = _distinct(direction);
    final order = timetableOrder([
      for (final index in distinct) direction.trips[index].departureTime,
    ]);
    for (final position in order) {
      final index = distinct[position];
      if (direction.trips[index].stops.any(
        (stop) => _sameStop(stop, match.stop!),
      )) {
        return index;
      }
    }
  }
  return _firstTripIndex(direction);
}

class _SelectedTripNote extends StatelessWidget {
  const _SelectedTripNote({
    required this.schedules,
    required this.selectedTrips,
    this.stopMatch,
  });

  final List<TransitDirection?> schedules;
  final LineSearchMatch? stopMatch;
  final ValueNotifier<Map<String, int>> selectedTrips;

  @override
  Widget build(BuildContext context) {
    final tabs = DefaultTabController.of(context);
    return AnimatedBuilder(
      animation: Listenable.merge([tabs, selectedTrips]),
      builder: (context, _) {
        if (schedules.isEmpty) return const SizedBox.shrink();
        final direction = schedules[tabs.index];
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

TransitDirection? _forFilter(
  List<TransitDirection> schedules,
  CalendarKind filter,
) {
  TransitDirection? fallback;
  for (final d in schedules) {
    final kind = calendarKindOf(d);
    if (kind != filter &&
        !(kind == CalendarKind.night && filter == CalendarKind.saturday)) {
      continue;
    }
    if (d.trips.isEmpty && d.departures.isEmpty) continue;
    if (d.gtfsCalendar == null) return d;
    fallback ??= d;
  }
  return fallback;
}

typedef _DaySchedule = ({TransitDirection? direction, DateTime? day});

/// The timetable shown for a direction: today's one, or else the next day
/// with service (labelled with its date). Timetables with an unknown
/// calendar are shown as they are, flagged by their own label.
_DaySchedule _scheduleFor(List<TransitDirection> schedules, DateTime instant) {
  final today = romeServiceDay(instant);
  final active = scheduleForDay(schedules, today);
  if (active != null) return (direction: active, day: today);
  final next = nextScheduledDay(schedules, today);
  if (next != null) return (direction: next.direction, day: next.day);
  final night = schedulesForDay(schedules, today).firstOrNull;
  if (night != null) return (direction: night, day: today);
  return (direction: schedules.firstOrNull, day: null);
}

/// Minutes from now (Rome time) to a departure later today, or null.
int? _minutesUntil(String time, DateTime instant) {
  final match = RegExp(r'^(\d{1,2}):([0-5]\d)').firstMatch(time.trim());
  if (match == null) return null;
  final minute =
      (int.parse(match.group(1)!) * 60 + int.parse(match.group(2)!)) %
      (24 * 60);
  final now = romeWallTime(instant);
  final diff = minute - (now.hour * 60 + now.minute);
  return diff < 0 ? null : diff;
}

const _amaTimetablesUrl =
    'https://www.ama.laquila.it/linee-e-orari/elenco-linee-ama/';

const _weekdayNames = [
  'lunedì',
  'martedì',
  'mercoledì',
  'giovedì',
  'venerdì',
  'sabato',
  'domenica',
];

String _dayName(BuildContext context, DateTime day) =>
    '${tr(context, _weekdayNames[day.weekday - 1])} ${day.day}/${day.month}';

class _ScheduleBanner extends StatelessWidget {
  const _ScheduleBanner({required this.schedule});
  final _DaySchedule schedule;

  @override
  Widget build(BuildContext context) {
    final direction = schedule.direction!;
    final day = schedule.day;
    final isToday = day != null && day == romeServiceDay(currentInstant());
    final label = tr(context, scheduleDayLabel(direction));
    final color = calendarColorOf(direction);
    if (isToday) {
      return Row(
        children: [
          Icon(Icons.event_available_outlined, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              trFormat(context, 'Orario di oggi · {calendar}', {
                'calendar': label,
              }),
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w700, color: color),
            ),
          ),
        ],
      );
    }
    return _NoServiceNotice(
      title: 'Nessuna corsa oggi nei dati disponibili',
      subtitle: day == null
          ? 'Calendario da verificare: controlla gli orari ufficiali AMA.'
          : trFormat(
              context,
              'Di seguito l’orario di {day} ({calendar}). Per domeniche e festivi verifica sul sito AMA.',
              {'day': _dayName(context, day), 'calendar': label},
            ),
    );
  }
}

class _DestinationLine extends StatelessWidget {
  const _DestinationLine({required this.destination});
  final String destination;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(Icons.east, size: 20, color: JivaioColors.navy),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          trFormat(context, 'Verso {destination}', {
            'destination': displayStopName(destination),
          }),
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
    ],
  );
}

class _NoServiceNotice extends StatelessWidget {
  const _NoServiceNotice({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: JivaioColors.noticeSurface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: JivaioColors.noticeBorder),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.event_busy_outlined, color: JivaioColors.noticeText),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TText(
                title,
                style: const TextStyle(
                  color: JivaioColors.noticeText,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              TText(
                subtitle,
                style: const TextStyle(
                  color: JivaioColors.noticeText,
                  height: 1.4,
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => launchUrl(
                  Uri.parse(_amaTimetablesUrl),
                  mode: LaunchMode.externalApplication,
                ),
                icon: const Icon(Icons.open_in_new, size: 16),
                label: const TText('Orari ufficiali AMA'),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _DirectionDetail extends StatefulWidget {
  const _DirectionDetail({
    this.section,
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
  final LineSection? section;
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
    final distinctTrips = _distinct(direction);
    final tripOrder = [
      for (final position in timetableOrder([
        for (final index in distinctTrips) trips[index].departureTime,
      ]))
        distinctTrips[position],
    ];
    final departures = {for (final time in direction.departures) time.trim()}
        .toList();
    final departureOrder = timetableOrder(departures);
    final calendarColor = calendarColorOf(direction);
    final selectedTrip = trips.isEmpty || _selectedTripIndex < 0
        ? null
        : trips[_selectedTripIndex.clamp(0, trips.length - 1).toInt()];
    final stops = selectedTrip?.stops ?? direction.stops;
    final destination = selectedTrip != null && selectedTrip.stops.isNotEmpty
        ? selectedTrip.stops.last.name
        : direction.destinationName;
    final match = widget.stopMatch;
    final campus = widget.section;
    final campusIndex = campus != null && campus.isCampus
        ? stops.indexWhere((s) => campus.servesCampusStop(widget.line.code, s))
        : -1;
    final matchedStop = match?.kind == LineMatchKind.stop ? match?.stop : null;
    final sameTrip =
        match?.direction?.id == direction.id &&
        match?.trip?.id == selectedTrip?.id;
    final int? matchedIndex = matchedStop == null
        ? (campusIndex >= 0 ? campusIndex : null)
        : sameTrip
        ? match?.stopIndex
        : selectedTrip == null
        ? null
        : (() {
            final index = stops.indexWhere(
              (stop) => _sameStop(stop, matchedStop),
            );
            return index < 0 ? null : index;
          })();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (campusIndex >= 0) ...[
          Text(
            trFormat(context, 'Fermata per il polo · {stop}', {
              'stop': displayStopName(stops[campusIndex].name),
            }),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (stops[campusIndex].time != '--:--' &&
              stops[campusIndex].time.isNotEmpty)
            Text(
              trFormat(context, 'Orario alla fermata {time}', {
                'time': _stopTimeLabel(
                  widget.line,
                  direction,
                  selectedTrip,
                  stops[campusIndex],
                  context,
                ),
              }),
            ),
          const SizedBox(height: 10),
        ],
        if (!widget.isCircular && destination.trim().isNotEmpty) ...[
          _DestinationLine(destination: destination),
          const SizedBox(height: 10),
        ],
        LineMapCard(
          line: widget.line,
          lines: widget.publicLines,
          stops: stops.isEmpty
              ? trips.expand((trip) => trip.stops).toList()
              : stops,
          route: stops.isEmpty ? trips.firstOrNull?.stops : stops,
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CalendarDot(color: calendarColor, size: 12),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        trFormat(context, 'Orari di partenza · {calendar}', {
                          'calendar': tr(context, scheduleDayLabel(direction)),
                        }),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                CalendarLegend(active: calendarKindOf(direction)),
                if (trips.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  TText(
                    'Tocca un orario per vedere le fermate e i passaggi.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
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
                                    departures[index],
                                  ),
                                  large: true,
                                  color: calendarColor,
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
                                selectedColor: calendarColor,
                                labelStyle: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: i == _selectedTripIndex
                                      ? Colors.white
                                      : JivaioColors.navy,
                                ),
                                checkmarkColor: Colors.white,
                                side: BorderSide(
                                  color: i == _selectedTripIndex
                                      ? calendarColor
                                      : JivaioColors.border,
                                ),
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
                  Scrollable.ensureVisible(
                    target,
                    alignment: .35,
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                  );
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
          TweenAnimationBuilder<double>(
            key: ValueKey(selectedTrip?.id),
            duration:
                MediaQuery.disableAnimationsOf(context) ||
                    MediaQuery.sizeOf(context).width < 650
                ? Duration.zero
                : const Duration(milliseconds: 180),
            tween: Tween(begin: 0, end: 1),
            curve: Curves.easeOutCubic,
            builder: (context, value, child) => Transform.translate(
              offset: Offset(0, 10 * (1 - value)),
              child: Opacity(opacity: .55 + .45 * value, child: child),
            ),
            child: Card(
              child: Column(
                children: [
                  for (var i = 0; i < stops.length; i++)
                    _StopRow(
                      key: i == matchedIndex ? _matchedRow : null,
                      highlighted: i == matchedIndex || i == campusIndex,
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
                Reveal(
                  delayMs: 130,
                  child: const _EmptyState(
                    title: 'Nessun avviso attivo',
                    subtitle:
                        'Al momento non risultano comunicazioni in corso.',
                    icon: Icons.campaign_outlined,
                  ),
                )
              else
                ...store.visibleAlerts.map(
                  (alert) => Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Reveal(child: AlertCard(alert: alert)),
                  ),
                ),
              const SizedBox(height: 18),
              const ReportIssue(),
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
                      _SmallPill(
                        icon: Icons.circle,
                        label: label,
                        tint: alert.severity == 'warning' && !critical
                            ? JivaioColors.warningText
                            : color,
                      ),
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
              fontSize: 13,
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
  const _TimePill({
    required this.time,
    this.large = false,
    this.color = JivaioColors.blue,
  });
  final String time;
  final bool large;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(
      horizontal: large ? 14 : 10,
      vertical: large ? 9 : 6,
    ),
    decoration: BoxDecoration(
      color: color,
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
    final missingTime = stop.time.isEmpty || stop.time == '--:--';
    return Container(
      color: highlighted ? JivaioColors.blueLight : null,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Stack(
        children: [
          // The line joining the stops follows the row height, so names
          // that wrap on narrow screens keep the route continuous.
          PositionedDirectional(
            start: 13,
            width: 2,
            top: 0,
            bottom: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ColoredBox(
                    color: first ? Colors.transparent : JivaioColors.border,
                  ),
                ),
                Expanded(
                  child: ColoredBox(
                    color: last ? Colors.transparent : JivaioColors.border,
                  ),
                ),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 58),
            child: Row(
              children: [
                SizedBox(
                  width: 28,
                  child: Center(
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: first || last ? JivaioColors.blue : Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: JivaioColors.blue, width: 2),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      displayStopName(stop.name),
                      style: const TextStyle(
                        fontSize: 15,
                        height: 1.3,
                        color: JivaioColors.text,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // The time keeps only the width it needs on the right edge.
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: TText(
                    missingTime
                        ? 'Orario non disponibile'
                        : timeLabel ?? stop.time,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: missingTime ? 13 : 15,
                      color: JivaioColors.navy,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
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
  Widget build(BuildContext context) => Reveal(
    child: const Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 8,
      children: [
        TText(
          'JiVaio è un progetto indipendente. Verifica sempre gli orari ufficiali AMA prima di partire.',
          style: TextStyle(color: JivaioColors.muted, fontSize: 13),
        ),
        ReportIssue(),
      ],
    ),
  );
}

class _LineDirectionPair {
  const _LineDirectionPair(
    this.line,
    this.direction, {
    this.match,
    this.filter,
    this.section,
  });
  final LineSection? section;
  final CalendarKind? filter;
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
) {
  if (line.code == 'TAS') {
    final code = direction.trips
        .where((t) => t.departureTime == time)
        .firstOrNull
        ?.headsign;
    if (code != null && code.isNotEmpty) return '$time · $code';
  }
  return _isLineAWeekday(line, direction) &&
          (time.trim() == '06:30' || time.trim() == '6:30')
      ? '$time (6S)'
      : _serviceTimeLabel(direction, time);
}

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
      (line.code.trim().toUpperCase() == 'LN' ||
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

/// Timetables of the same Andata, Ritorno or circuit as [direction].
List<TransitDirection> _slotOf(
  TransitLine line,
  List<TransitDirection> directions,
  TransitDirection direction,
) {
  for (final slot in directionSlots(line, directions)) {
    if (slot.schedules.any((candidate) => candidate.id == direction.id)) {
      return slot.schedules;
    }
  }
  return [direction];
}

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
  if (line.code == 'LN') {
    return [
      for (final slot in directionSlots(line, directions))
        if (slot.schedules.isNotEmpty) slot,
    ];
  }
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
    (isReturnDirection(direction, index) ? inbound : outbound).add(direction);
  }
  return [
    (title: 'Andata', schedules: outbound),
    (title: 'Ritorno', schedules: inbound),
  ];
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
      color: JivaioColors.noticeSurface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: JivaioColors.noticeBorder),
    ),
    child: TText(
      text,
      style: const TextStyle(color: JivaioColors.noticeText, height: 1.4),
    ),
  );
}

/// Title of a line card: the route name without the code the badge already
/// shows. A line named only by its code ("A") is titled "Linea A".
String _lineTitle(BuildContext context, TransitLine line) {
  final name = displayLineName(
    LanguageScope.of(context).routeName(line.name, line.id),
    line.code,
  );
  return name.trim() == line.code.trim()
      ? tr(context, 'Linea ${line.code}')
      : name;
}

/// Whether "Linea <code>" adds something under the title.
bool _showsCodeLabel(BuildContext context, TransitLine line) =>
    !const {'LN', 'TAS', 'CR'}.contains(line.code) &&
    line.code.trim().length <= 6 &&
    _lineTitle(context, line) != tr(context, 'Linea ${line.code}');
