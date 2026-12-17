"""Crea assets/gtfs/shapes.json dai tracciati (shapes.txt) di un feed GTFS AMA.

Ogni tracciato viene semplificato (Douglas-Peucker) e codificato come
polilinea Google (precisione 5). L'app sceglie da sola il tracciato che
passa per le fermate della corsa mostrata.

Uso: python3 -I tool/build_route_shapes.py GTFS.zip assets/gtfs/shapes.json
"""

import csv
import io
import json
import math
import sys
import zipfile

TOLERANCE_METERS = 4.0


def read_shapes(path):
    with zipfile.ZipFile(path) as archive:
        name = next(n for n in archive.namelist() if n.endswith('shapes.txt'))
        with archive.open(name) as raw:
            rows = csv.DictReader(io.TextIOWrapper(raw, encoding='utf-8-sig'))
            shapes = {}
            for row in rows:
                shapes.setdefault(row['shape_id'], []).append((
                    int(row['shape_pt_sequence']),
                    float(row['shape_pt_lat']),
                    float(row['shape_pt_lon']),
                ))
    return {
        shape_id: [(lat, lon) for _, lat, lon in sorted(points)]
        for shape_id, points in shapes.items()
    }


def to_xy(point, origin_lat):
    lat, lon = point
    k = math.cos(math.radians(origin_lat))
    return lon * 111320.0 * k, lat * 110540.0


def segment_distance(p, a, b):
    ax, ay = a
    bx, by = b
    px, py = p
    dx, dy = bx - ax, by - ay
    length = dx * dx + dy * dy
    t = 0.0 if length == 0 else max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / length))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy))


def simplify(points):
    if len(points) < 3:
        return points
    origin = points[0][0]
    xy = [to_xy(p, origin) for p in points]
    keep = [False] * len(points)
    keep[0] = keep[-1] = True
    stack = [(0, len(points) - 1)]
    while stack:
        start, end = stack.pop()
        best, index = 0.0, None
        for i in range(start + 1, end):
            distance = segment_distance(xy[i], xy[start], xy[end])
            if distance > best:
                best, index = distance, i
        if index is not None and best > TOLERANCE_METERS:
            keep[index] = True
            stack.append((start, index))
            stack.append((index, end))
    return [p for p, k in zip(points, keep) if k]


def encode(points):
    out = []
    last_lat = last_lon = 0
    for lat, lon in points:
        ilat, ilon = round(lat * 1e5), round(lon * 1e5)
        for delta in (ilat - last_lat, ilon - last_lon):
            value = ~(delta << 1) if delta < 0 else delta << 1
            while value >= 0x20:
                out.append(chr((0x20 | (value & 0x1F)) + 63))
                value >>= 5
            out.append(chr(value + 63))
        last_lat, last_lon = ilat, ilon
    return ''.join(out)


def main(source, target):
    shapes = read_shapes(source)
    encoded = {}
    seen = set()
    for shape_id in sorted(shapes, key=lambda s: (len(s), s)):
        line = encode(simplify(shapes[shape_id]))
        if line in seen:
            continue
        seen.add(line)
        encoded[shape_id] = line
    with open(target, 'w', encoding='utf-8') as out:
        json.dump(encoded, out, separators=(',', ':'))
    print(f'{len(encoded)} tracciati ({len(shapes) - len(encoded)} doppioni)')


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
