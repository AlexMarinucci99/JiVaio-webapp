import json, copy, sys, time
src, backup_path = sys.argv[1], sys.argv[2]
rows = json.load(open(src))
line = copy.deepcopy([r for r in rows if r['id'] == '10'][0]['payload'])
dirs = {d['id']: d for d in line['directions']}

def shift(t, minutes):
    if not t or ':' not in t or t.startswith('--'):
        return t
    h, m = map(int, t.split(':')[:2])
    total = h * 60 + m + minutes
    out = f'{total // 60:02d}:{total % 60:02d}'
    return out + t[5:] if len(t) > 5 else out

def shift_stop(s, minutes):
    s['time'] = shift(s['time'], minutes)
    g = s.get('gtfs')
    if g:
        for k in ('arrivalTime', 'departureTime'):
            if g.get(k):
                g[k] = shift(g[k], minutes)

def insert_departure(d, value):
    deps = d['departures']
    i = 0
    while i < len(deps) and deps[i] <= value:
        i += 1
    deps.insert(i, value)

stamp = int(time.time() * 1e6)
log = []
def add_copy(dir_id, dep, first, last, minutes):
    global stamp
    d = dirs[dir_id]
    i, base = next((i, t) for i, t in enumerate(d['trips'])
                   if t['departureTime'] == dep and t['stops'] and t['stops'][0]['name'].startswith(first))
    assert not any(t['departureTime'] == shift(dep, minutes) and t['stops'] for t in d['trips'])
    new = copy.deepcopy(base)
    stamp += 1000
    new['id'] = f'manual-trip-{stamp}'
    new['departureTime'] = shift(dep, minutes)
    for s in new['stops']:
        shift_stop(s, minutes)
    assert new['stops'][-1]['time'] == last, new['stops'][-1]['time']
    d['trips'].insert(i + 1, new)
    insert_departure(d, new['departureTime'])
    log.append(f'{dir_id}: aggiunta {new["departureTime"]} (copia di {dep}), arrivo {last}')

add_copy('0', '16:25', 'TERMINALBUS', '18:05', 50)
add_copy('1', '12:15', "L'AQUILONE", '13:55', 50)

for dir_id in ('0-gtfs-ama-20261103-1', '0-gtfs-ama-20261103-2'):
    d = dirs[dir_id]
    for t in d['trips']:
        if t['departureTime'] == '18:15' and t['stops'] and t['stops'][-1]['name'].startswith('PIAZZALE STAZIONE'):
            t['departureTime'] = '18:10'
            for s in t['stops']:
                shift_stop(s, -5)
            d['departures'] = ['18:10' if x == '18:15' else x for x in d['departures']]
            log.append(f'{dir_id}: 1T 18:15 -> 18:10, arrivo {t["stops"][-1]["time"]}')

backup = json.load(open(backup_path))
backup['lines'] = [l for l in backup['lines'] if l['id'] != '10'] + [line]
json.dump(backup, open(backup_path, 'w'), ensure_ascii=False)
print('\n'.join(log))
