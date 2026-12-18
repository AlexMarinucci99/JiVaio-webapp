"""Pack only anonymous public JiVaio timetables. Run from the repository root."""
import json
import re
import urllib.request
from pathlib import Path


def fetch():
    config = Path('lib/data/supabase_config.dart').read_text()
    url, key = re.findall("defaultValue: '([^']+)'", config)
    request = urllib.request.Request(
        url + '/rest/v1/app_lines?select=id,revision,updated_at,payload&is_visible=eq.true&order=id',
        headers={'apikey': key})
    with urllib.request.urlopen(request, timeout=90) as response:
        return json.load(response)


def pack(rows):
    # Within each line share stop metadata and encode only varying fields.
    for row in rows:
        assert row['payload']['isVisible'] is True
        templates = {}
        for direction in row['payload']['directions']:
            for trip in direction['trips']:
                packed = []
                for i, stop in enumerate(trip['stops'], 1):
                    time = stop['time']
                    meta = stop.get('gtfs', {})
                    if 'sequence' in meta:
                        if (meta['sequence'] != i or
                                meta['arrivalTime'] != time + ':00' or
                                meta['departureTime'] != time + ':00'):
                            packed.append(stop)
                            continue
                        for field in ('sequence', 'arrivalTime', 'departureTime'):
                            del meta[field]
                        meta['sequence'] = 0
                    del stop['time']
                    key = json.dumps(stop, sort_keys=True, ensure_ascii=False)
                    packed.append([templates.setdefault(key, len(templates)), time])
                trip['stops'] = packed
        row['templates'] = [json.loads(k) for k in templates]
    return rows


if __name__ == '__main__':
    Path('assets/search/public_lines.json').write_text(
        json.dumps(pack(fetch()), ensure_ascii=False, separators=(',', ':')))
