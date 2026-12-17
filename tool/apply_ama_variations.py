#!/usr/bin/env python3
"""Applica le variazioni AMA verificate alle linee ricavate dal GTFS.

Uso: python3 tool/apply_ama_variations.py GTFS.zip tool/ama_variations_202612.json OUT_DIR

Rigenera le linee interessate con tool/prepare_gtfs_import.py (stesso batch,
stessi identificativi), applica le modifiche e scrive OUT_DIR/backup.json, da
importare nel gestionale con "Importa backup" → "Importa e unisci", e
OUT_DIR/report.json con ogni corsa toccata.
"""
import copy
import importlib.util
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("prepare", HERE / "prepare_gtfs_import.py")
prepare = importlib.util.module_from_spec(spec)
spec.loader.exec_module(prepare)


def seconds(value):
    hour, minute, *rest = map(int, value.split(":"))
    return hour * 3600 + minute * 60 + (rest[0] if rest else 0)


def hms(total):
    total = int(round(total / 60.0)) * 60
    return f"{total // 3600:02}:{total % 3600 // 60:02}:00"


def retime(trip, new_first, new_last, note):
    stops = trip["stops"]
    old = [seconds(s["gtfs"]["departureTime"] or s["gtfs"]["arrivalTime"]) for s in stops]
    old_first, old_last = old[0], old[-1]
    first = seconds(new_first)
    last = seconds(new_last) if new_last else old_last + first - old_first
    scale = (last - first) / (old_last - old_first)
    shifted_only = abs(scale - 1) < 1e-9
    for index, stop in enumerate(stops):
        g = stop["gtfs"]
        for key in ("arrivalTime", "departureTime"):
            if g[key]:
                g[key] = hms(first + (seconds(g[key]) - old_first) * scale)
        stop["time"] = prepare.ui_time(g["departureTime"] or g["arrivalTime"])
        if not shifted_only and 0 < index < len(stops) - 1:
            stop["isEstimated"] = True
    trip["departureTime"] = stops[0]["time"]
    if note:
        trip["note"] = note
    return dict(oldArrival=prepare.ui_time(hms(old_last)),
                newArrival=stops[-1]["time"], estimatedIntermediate=not shifted_only)


def apply(payload, line_spec, batch):
    log = []
    for change in line_spec["changes"]:
        for service in change["services"]:
            direction_id = f"{change['direction']}-gtfs-ama-{batch}-{batch}-{service}"
            direction = next((d for d in payload["directions"]
                              if d["id"] in (direction_id,
                                             f"{change['direction']}-gtfs-ama-{batch}-{service}")), None)
            if direction is None:
                raise ValueError(f"{line_spec['code']}: direzione {direction_id} assente")
            matches = [t for t in direction["trips"] if t["departureTime"] == change["departure"]]
            if not matches:
                log.append(dict(code=line_spec["code"], service=service, direction=change["direction"],
                                departure=change["departure"], result="corsa assente, nessuna modifica"))
                continue
            trip = matches[0]
            if change.get("addCopy"):
                trip = copy.deepcopy(trip)
                trip["id"] = f"{trip['id']}-ama-{change['newDeparture'].replace(':', '')}"
                direction["trips"].append(trip)
            new_first = change.get("newDeparture")
            if new_first is None and "shiftMinutes" in change:
                start = seconds(trip["stops"][0]["gtfs"]["departureTime"])
                new_first = hms(start + change["shiftMinutes"] * 60)[:5]
            if new_first is None:
                trip["note"] = change["note"]
                result = dict(noteOnly=True)
            else:
                result = retime(trip, new_first, change.get("newArrival"), change.get("note"))
            log.append(dict(code=line_spec["code"], service=service, direction=change["direction"],
                            departure=change["departure"], newDeparture=trip["departureTime"],
                            added=bool(change.get("addCopy")), **result))
            direction["trips"].sort(key=lambda t: (seconds(t["departureTime"]), t["id"]))
            direction["departures"] = [t["departureTime"] for t in direction["trips"]]
    return log


def main():
    archive, spec_path, out = map(Path, sys.argv[1:4])
    variations = json.loads(spec_path.read_text(encoding="utf-8"))
    batch = variations["batchId"]
    feed = prepare.read_feed(archive)
    one = {"id": "10", "revision": 0, "payload": {"id": "10", "code": "1", "name": "Linea 1",
                                                   "isManual": True, "isVisible": True,
                                                   "isCircular": False, "dataWarning": None,
                                                   "directions": []}}
    lines, _ = prepare.export(feed, [one], batch)
    by_code = {line["payload"]["code"].upper(): line["payload"] for line in lines}
    payloads, log = [], []
    for line_spec in variations["lines"]:
        payload = copy.deepcopy(by_code[line_spec["code"].upper()])
        payload.update(id=line_spec["lineId"], name=line_spec["name"], isVisible=True,
                       isManual=False, isCircular=False, dataWarning=None)
        log += apply(payload, line_spec, batch)
        payloads.append(payload)
    out.mkdir(parents=True, exist_ok=True)
    (out / "backup.json").write_text(json.dumps({"lines": payloads, "alerts": []},
                                                ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    (out / "report.json").write_text(json.dumps({"rule": variations["rule"], "changes": log},
                                                ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    for entry in log:
        print(entry)


if __name__ == "__main__":
    main()
