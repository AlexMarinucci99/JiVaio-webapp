import 'dart:async';

import 'package:flutter/material.dart';

import '../i18n/app_language.dart';
import '../services/upcoming_departures.dart';
import '../theme/jivaio_theme.dart';

class HolidayNotice extends StatefulWidget {
  const HolidayNotice({
    super.key,
    this.clock = DateTime.now,
    this.compact = false,
  });

  final DateTime Function() clock;
  final bool compact;

  @override
  State<HolidayNotice> createState() => _HolidayNoticeState();
}

class _HolidayNoticeState extends State<HolidayNotice>
    with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnight();
  }

  @override
  void didUpdateWidget(HolidayNotice oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.clock != oldWidget.clock) _scheduleMidnight();
  }

  void _scheduleMidnight() {
    _timer?.cancel();
    final now = widget.clock().toUtc();
    final rome = romeWallTime(now);
    final midnight = DateTime.utc(rome.year, rome.month, rome.day + 1);
    // Rome's daylight-saving changes occur after midnight.
    _timer = Timer(midnight.difference(rome), _refresh);
  }

  void _refresh() {
    setState(() {});
    _scheduleMidnight();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final holiday = holidayToday(widget.clock());
    if (holiday == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: EdgeInsets.symmetric(
        horizontal: 14,
        vertical: widget.compact ? 6 : 11,
      ),
      decoration: BoxDecoration(
        color: JivaioColors.blueLight,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.event_outlined, size: 19, color: JivaioColors.blue),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  trFormat(
                    context,
                    'Oggi è {festa}: sono attivi gli orari festivi, con possibili riduzioni. Controlla gli avvisi AMA prima di partire.',
                    {'festa': tr(context, holiday.name)},
                  ),
                  style: TextStyle(fontSize: widget.compact ? 12 : 13),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pushNamed('/alerts'),
                  child: const TText('Vedi avvisi'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
