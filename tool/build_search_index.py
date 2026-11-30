#!/usr/bin/env python3
"""Build a conservative, reviewable search supplement from the bundled feed.

Only historic stops assigned to the specified route AND on a road in the
published AMA itinerary are included. These are candidates, not validated
current stops. Review route mappings after each operator update.
"""
import json
import re
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / 'assets/gtfs/raw'
AMA = 'https://www.ama.laquila.it/linee-e-orari/elenco-linee-ama/'
NEWS = 'https://www.ama.laquila.it/nuovo-anno-scolastico-aggiornamenti-al-servizio-di-trasporto-pubblico/'
CONFIG = {
    'A': {'gtfs_route': '26', 'line_id': '26', 'updated': '2026-10-08',
          'roads': ['Terminalbus Collemaggio', 'Via Strinella', 'Via Panella', 'Fontana Luminosa', 'Viale Croce Rossa', 'Viale Corrado IV', 'Hotel My Suite', 'S.S. 80', 'Via Vetoio', 'Ospedale', 'Università Coppito', 'S.P. 33', 'S.S. 17', 'Viale XXV Aprile', 'Stazione F.S.', 'Via XX Settembre', 'Viale Crispi', 'Viale Collemaggio'],
          'historic_roads': ['via panella','via xx settembre','viale collemaggio','viale crispi','viale xxv aprile','viale corrado iv','viale croce rossa']},
    'B': {'gtfs_route': '28', 'line_id': '28', 'updated': '2026-10-14',
          'roads': ['Terminalbus Collemaggio', 'Viale Collemaggio', 'Viale Crispi', 'Via XX Settembre', 'Viale XXV Aprile', 'Stazione F.S.', 'Viale Corrado IV', 'Hotel My Suite', 'S.S. 80', 'S.S. 17', 'S.P. 33', 'Via Vetoio', 'Ospedale', 'Università Coppito', 'Viale Croce Rossa', 'Fontana Luminosa', 'Via Strinella'],
          'historic_roads': ['via xx settembre','viale collemaggio','viale crispi','viale xxv aprile','viale corrado iv','viale croce rossa']},
    '1': {'gtfs_route': '10', 'line_id': '10', 'updated': '2026-11-16',
          'roads': ['Terminalbus', 'Via Cencioni', 'Via Panella', 'Fontana Luminosa', 'Via Aldo Moro', 'Via San Sisto', 'Via Pellegrini', 'Via Paolucci', 'Via Amiternum', 'Via Leonardo da Vinci', 'Via Comunità Europea', 'Via Manzoni', 'Università Coppito', 'Finanza', 'Reiss Romoli', 'Optimes', "L'Aquilone"],
          'historic_roads': ['via cencioni','via panella','via san sisto','via paolucci','via amiternum','via da vinci','via comunita europea','via manzoni']},
    '14D': {'line_id': 'manual-1795250636800000', 'updated': '2026-09-16',
            # The AMA list and timetable still mention Sassa Scalo, but the
            # more recent service-change announcement assigns it to M13A.
            'roads': ['Cese di Preturo', 'ATER Preturo', 'Preturo', "Via dell'Aringo", 'Coppito 3 C.A.S.E.', 'Via Borsellino', 'Ospedale', 'Università Coppito', 'S.P. 33', 'Reiss Romoli', 'Optimes', "L'Aquilone"],
            'additional_source': NEWS},
}

def normalise(text):
    text = ''.join(c for c in unicodedata.normalize('NFKD', text.lower()) if not unicodedata.combining(c))
    return re.sub(r'[^a-z0-9]+', ' ', text).strip()

def main():
    feed = {name: json.loads((RAW / f'{name}.json').read_text()) for name in ('stops', 'trips', 'stop_times')}
    stops = {s['stop_id']: s['stop_name'] for s in feed['stops']}
    lines = []
    for code, record in CONFIG.items():
        trip_ids = {t['trip_id'] for t in feed['trips'] if t['route_id'] == record.get('gtfs_route')}
        possible = {stops[t['stop_id']] for t in feed['stop_times'] if t['trip_id'] in trip_ids and t['stop_id'] in stops}
        def on_reviewed_road(name):
            value = normalise(name)
            # A cross street in a stop label does not establish the road on
            # which the stop is located. Compare the beginning only.
            if value.startswith('v '):
                value = 'via ' + value[2:]
            return any(value == road or value.startswith(road + ' ') for road in record.get('historic_roads', []))
        historical = sorted((name for name in possible if on_reviewed_road(name)), key=str.casefold)
        lines.append({'code': code, 'lineId': record['line_id'], 'sourceUrl': AMA, 'sourceDate': record['updated'], 'additionalSource': record.get('additional_source'), 'roads': record['roads'], 'historicalStops': historical})
    target = ROOT / 'assets/search/ama_search_index.json'
    target.write_text(json.dumps({'version': 1, 'reviewedAt': '2026-11-30', 'lines': lines}, ensure_ascii=False, indent=2) + '\n')
    for line in lines:
        print(line['code'], len(line['roads']), 'road names,', len(line['historicalStops']), 'historical stops')

if __name__ == '__main__':
    main()
