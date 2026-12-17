#!/usr/bin/env python3
"""Build a reviewable JiVaio backup from an AMA GTFS ZIP and a live snapshot."""
import argparse
import csv
import hashlib
import io
import json
import re
from collections import Counter, defaultdict
from datetime import datetime
from pathlib import Path, PurePosixPath
from zipfile import ZipFile


def unique_index(rows, field):
    result = {}
    for row in rows:
        key = row[field].strip()
        if not key or key in result:
            raise ValueError(f"ID vuoto o duplicato in {field}: {key!r}")
        result[key] = row
    return result


def read_feed(path):
    required = ("routes", "trips", "stops", "stop_times", "calendar",
                "calendar_dates")
    with ZipFile(path) as archive:
        files = defaultdict(list)
        for name in archive.namelist():
            files[PurePosixPath(name).name].append(name)
        result = {}
        for table in required:
            names = files[f"{table}.txt"]
            if len(names) != 1:
                raise ValueError(f"Atteso un solo file {table}.txt")
            raw = archive.read(names[0]).decode("utf-8-sig")
            result[table] = list(csv.DictReader(io.StringIO(raw, newline="")))
    return result


def date(value):
    return datetime.strptime(value, "%Y%m%d").date().isoformat()


def parse_time(value):
    if not value:
        return None, None
    if not re.fullmatch(r"[0-9]{1,2}:[0-5][0-9]:[0-5][0-9]", value):
        raise ValueError(f"Orario GTFS non valido: {value!r}")
    hour, minute, second = map(int, value.split(":"))
    return f"{hour:02}:{minute:02}:{second:02}", hour * 3600 + minute * 60 + second


def ui_time(value):
    if value is None:
        return "--:--"
    return value[:-3] if value.endswith(":00") else value


def calendar_data(feed):
    calendars = {}
    for service, row in unique_index(feed["calendar"], "service_id").items():
        days = [row[day] for day in ("monday", "tuesday", "wednesday",
                                    "thursday", "friday", "saturday", "sunday")]
        start, end = date(row["start_date"]), date(row["end_date"])
        if start > end or set(days) - {"0", "1"}:
            raise ValueError(f"Calendario non valido: {service}")
        calendars[service] = dict(startDate=start, endDate=end,
                                  weekdays=[i for i, flag in enumerate(days, 1)
                                            if flag == "1"], exceptions={})
    for row in feed["calendar_dates"]:
        cal = calendars[row["service_id"]]
        day = date(row["date"])
        kind = row["exception_type"]
        if day in cal["exceptions"] or kind not in {"1", "2"}:
            raise ValueError(f"Eccezione GTFS non valida: {row}")
        cal["exceptions"][day] = kind == "1"
    return calendars


def service_label(calendar):
    days = sorted(day for day, enabled in calendar["exceptions"].items() if enabled)
    if calendar["weekdays"] or not days:
        start, end = calendar["startDate"], calendar["endDate"]
    else:
        start, end = days[0], days[-1]
    return f"GTFS · {start}" if start == end else f"GTFS · {start} / {end}"


def export(feed, snapshot, batch_id):
    routes = unique_index(feed["routes"], "route_id")
    trips = unique_index(feed["trips"], "trip_id")
    stops = unique_index(feed["stops"], "stop_id")
    calendars = calendar_data(feed)
    by_trip = defaultdict(list)
    for row in feed["stop_times"]:
        if row["trip_id"] not in trips or row["stop_id"] not in stops:
            raise ValueError(f"Riferimento fermata/corsa non valido: {row}")
        by_trip[row["trip_id"]].append(row)

    existing = {}
    for entry in snapshot:
        code = entry["payload"]["code"].strip().upper()
        for alias in code.split("-") if code == "6S-6D" else [code]:
            if alias in existing:
                raise ValueError(f"Codice già ambiguo nel gestionale: {alias}")
            existing[alias] = entry
    line_one = existing["1"]
    existing_ids = {row["id"] for row in snapshot}
    converted = defaultdict(lambda: defaultdict(list))
    seen_trips = {}
    duplicates = []
    for trip_id, trip in trips.items():
        route_id, service_id = trip["route_id"], trip["service_id"]
        direction = trip["direction_id"]
        if route_id not in routes or service_id not in calendars or direction not in {"0", "1"}:
            raise ValueError(f"Linea, calendario o direzione mancante: {trip_id}")
        rows = sorted(by_trip[trip_id], key=lambda row: int(row["stop_sequence"]))
        if len(rows) < 2:
            raise ValueError(f"Corsa senza percorso: {trip_id}")
        stop_times = []
        previous_sequence = -1
        previous_time = -1
        for row in rows:
            src = stops[row["stop_id"]]
            source_id = f"ama:{src['stop_id']}"
            sequence = int(row["stop_sequence"])
            if sequence <= previous_sequence or not src["stop_name"].strip():
                raise ValueError(f"Sequenza o nome fermata non valido: {trip_id}, {sequence}")
            arrival, arrival_seconds = parse_time(row["arrival_time"])
            departure, departure_seconds = parse_time(row["departure_time"])
            for seconds in (arrival_seconds, departure_seconds):
                if seconds is not None:
                    if seconds < previous_time:
                        raise ValueError(f"Orari non cronologici: {trip_id}, {sequence}")
                    previous_time = seconds
            previous_sequence = sequence
            stop_times.append(dict(
                stopId=source_id, name=src["stop_name"].strip(),
                time=ui_time(departure or arrival), isEstimated=row.get("timepoint") == "0",
                gtfs=dict(stopId=source_id, sequence=sequence,
                          arrivalTime=arrival, departureTime=departure,
                          pickupType=int(row.get("pickup_type") or 0),
                          dropOffType=int(row.get("drop_off_type") or 0),
                          latitude=float(src["stop_lat"]), longitude=float(src["stop_lon"])),
            ))
        # The feed repeats some trips with a new trip_id (same line, direction,
        # calendar, stops and times): passengers see one departure, keep one.
        signature = (route_id, direction, service_id, tuple(
            (s["stopId"], s["gtfs"]["arrivalTime"], s["gtfs"]["departureTime"])
            for s in stop_times))
        if signature in seen_trips:
            duplicates.append(dict(tripId=trip_id, keptTripId=seen_trips[signature],
                                   route=routes[route_id]["route_short_name"].strip()))
            continue
        seen_trips[signature] = trip_id
        first = stop_times[0]
        if first["gtfs"]["departureTime"] is None or stop_times[-1]["gtfs"]["arrivalTime"] is None:
            raise ValueError(f"Orario di capolinea mancante: {trip_id}")
        converted[route_id][(direction, service_id)].append(dict(
            id=f"gtfs-ama-{batch_id}-{trip_id}", departureTime=first["time"],
            headsign=trip["trip_headsign"], note="", stops=stop_times,
        ))

    output = []
    skipped = {}
    seen_codes = set()
    for route_id, row in sorted(routes.items()):
        code = row["route_short_name"].strip()
        key = code.upper()
        if not key or key in seen_codes or not converted[route_id]:
            raise ValueError(f"Linea GTFS senza corse o codice univoco: {route_id}")
        seen_codes.add(key)
        if key in existing and key != "1":
            skipped[code] = {"existingId": existing[key]["id"],
                             "trips": sum(map(len, converted[route_id].values()))}
            continue
        entry = line_one if key == "1" else None
        payload = dict(entry["payload"]) if entry else dict(
            id=f"gtfs-ama-{route_id}", code=code, name=row["route_long_name"].strip(),
            isManual=False, isVisible=False, isCircular=False, dataWarning=None,
        )
        if not entry and payload["id"] in existing_ids:
            raise ValueError(f"ID di destinazione già usato: {payload['id']}")
        prefix = f"gtfs-ama-{batch_id}-"
        existing_directions = [d for d in payload.get("directions", [])
                               if prefix not in d["id"]]
        imported = []
        for (direction, sid), items in sorted(converted[route_id].items()):
            items.sort(key=lambda t: (t["departureTime"], t["id"]))
            endpoints = Counter((t["stops"][0]["name"], t["stops"][-1]["name"])
                                for t in items)
            start, end = endpoints.most_common(1)[0][0]
            dates = calendars[sid]
            imported.append(dict(
                id=f"{direction}-{prefix}{sid}", serviceId=f"{prefix}{sid}",
                serviceLabel=service_label(dates), gtfsCalendar=dates,
                originName=start, destinationName=end,
                departures=[t["departureTime"] for t in items], stops=[],
                trips=items, dataWarning=None,
            ))
        payload["directions"] = existing_directions + imported
        payload["stopCount"] = len({
            s["stopId"] for d in payload["directions"]
            for s in d["stops"] + [s for t in d["trips"] for s in t["stops"]]
        })
        output.append(dict(payload=payload, expectedRevision=entry["revision"] if entry else None))
    if "1" not in seen_codes:
        raise ValueError("Il feed non contiene la Linea 1")
    skipped["duplicateTrips"] = duplicates
    return output, skipped


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("snapshot", type=Path, help="Output JSON di una SELECT su app_lines")
    parser.add_argument("destination", type=Path)
    parser.add_argument("--batch-id", required=True, help="Identità stabile del feed, ad es. 20261103")
    args = parser.parse_args()
    if not re.fullmatch(r"[a-z0-9]+", args.batch_id):
        parser.error("--batch-id accetta lettere minuscole e numeri")
    feed = read_feed(args.archive)
    snapshot = json.loads(args.snapshot.read_text(encoding="utf-8"))
    rows = snapshot["rows"]
    lines, skipped = export(feed, rows, args.batch_id)
    duplicates = skipped.pop("duplicateTrips")
    args.destination.mkdir(parents=True, exist_ok=True)
    summary = {}
    for line in lines:
        payload = line["payload"]
        groups = [d for d in payload["directions"] if d.get("gtfsCalendar")]
        summary[payload["code"]] = {
            "id": payload["id"], "trips": sum(len(d["trips"]) for d in groups),
            "stopTimes": sum(len(t["stops"]) for d in groups for t in d["trips"]),
            "serviceGroups": {d["id"]: len(d["trips"]) for d in groups},
        }
    files = {
        "backup.json": {"lines": [line["payload"] for line in lines], "alerts": []},
        "request.json": lines,
        "report.json": {
            "inputSha256": hashlib.sha256(args.archive.read_bytes()).hexdigest(),
            "imported": summary, "protected": skipped, "calendars": calendar_data(feed),
            "duplicateTrips": duplicates,
        },
    }
    for name, value in files.items():
        (args.destination / name).write_text(
            json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
    print(f"{len(lines)} linee da importare, {len(skipped)} escluse, "
          f"{len(duplicates)} corse duplicate scartate")
    print(f"{sum(v['trips'] for v in summary.values())} corse GTFS e "
          f"{sum(v['stopTimes'] for v in summary.values())} passaggi")


if __name__ == "__main__":
    main()
