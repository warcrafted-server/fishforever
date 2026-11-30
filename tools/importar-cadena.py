#!/usr/bin/env python3
"""Add a FishForever export string (/ff export) to the project data.

Usage: python tools/importar-cadena.py <fuente> [archivo]
  <fuente>  name of who sent it (kept only here, never in the addon). A new
            string from the same source REPLACES the previous one, because
            every export already contains everything that player recorded.
  archivo   text file with the string; stdin when omitted.

What it does:
  1. Verifies the checksum line (same algorithm as Modules/Export.lua).
  2. Saves the string in datos/exportaciones/<fuente>.txt.
  3. Merges the pools (P lines) into Data/PoolsDB.lua.
  4. Rebuilds datos/resumen.md from every saved string: catches per zone and
     escape rate by fishing skill.
"""
import glob
import importlib.util
import io
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
OUT_DIR = os.path.join(ROOT, "datos", "exportaciones")
SUMMARY = os.path.join(ROOT, "datos", "resumen.md")
UIMAP_CANDIDATES = [os.path.join(base, "wowdata", "datos", "db2", "UiMap.jsonl")
                    for base in (os.path.dirname(ROOT), os.path.dirname(os.path.dirname(ROOT)))]
HASH_BASE, HASH_MOD = 131, 4294967291
BAND = 10


def checksum(lines):
    value = 0
    for index, line in enumerate(lines):
        if index > 0:
            value = (value * HASH_BASE + 10) % HASH_MOD
        for byte in line.encode("utf-8"):
            value = (value * HASH_BASE + byte) % HASH_MOD
    return value


def parse(text):
    """Return (lines without the E line) or raise ValueError."""
    lines = [l for l in text.replace("\r\n", "\n").replace("\r", "\n").split("\n") if l != ""]
    if len(lines) < 2 or not lines[0].startswith("FF1|"):
        raise ValueError("no es una cadena FF1")
    match = re.fullmatch(r"E\|(\d+)\|(\d+)", lines[-1])
    if not match:
        raise ValueError("falta la línea final E")
    body = lines[:-1]
    if int(match.group(1)) != len(body):
        raise ValueError("el número de líneas no coincide")
    if int(match.group(2)) != checksum(body):
        raise ValueError("el código de verificación no coincide: la cadena está modificada o incompleta")
    return body


def records(body):
    pools, zones, catches = [], [], []
    for line in body[1:]:
        parts = line.split("|")
        try:
            if parts[0] == "P" and len(parts) == 6:
                pools.append({"mapID": int(parts[1]), "name": parts[2], "x": int(float(parts[3])),
                              "y": int(float(parts[4])), "seen": int(float(parts[5]))})
            elif parts[0] == "Z" and len(parts) == 7:
                zones.append(tuple(int(float(p)) for p in parts[1:]))
            elif parts[0] == "C" and len(parts) == 4:
                catches.append(tuple(int(float(p)) for p in parts[1:]))
        except ValueError:
            continue
    return pools, zones, catches


def zone_names():
    names = {}
    uimap = next((p for p in UIMAP_CANDIDATES if os.path.exists(p)), None)
    if uimap:
        for line in io.open(uimap, encoding="utf-8"):
            row = json.loads(line)
            names[row["ID"]] = row.get("Name_lang") or str(row["ID"])
    return names


def merge_pools(pools):
    spec = importlib.util.spec_from_file_location("bancos", os.path.join(HERE, "actualizar-bancos.py"))
    bancos = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(bancos)
    db = bancos.parse_db()
    before = len(db)
    bancos.merge(db, pools)
    bancos.write_db(db)
    return before, len(db)


TRUSTED_SOURCES = {"warcrafted"}
MIN_SOURCES = 2
MERGE_DISTANCE = 20


def rebuild_pools():
    """Rebuild Data/PoolsDB.lua from every saved string.

    A pool enters when a trusted source saw it or when at least MIN_SOURCES
    different sources saw it, so one wrong or malicious string cannot add pools.
    """
    spec = importlib.util.spec_from_file_location("bancos", os.path.join(HERE, "actualizar-bancos.py"))
    bancos = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(bancos)
    clusters = []
    for path in sorted(glob.glob(os.path.join(OUT_DIR, "*.txt"))):
        source = os.path.splitext(os.path.basename(path))[0]
        pools, _, _ = records(parse(io.open(path, encoding="utf-8").read()))
        for pool in pools:
            for cluster in clusters:
                if cluster["mapID"] == pool["mapID"] and cluster["name"] == pool["name"]:
                    dx, dy = cluster["x"] - pool["x"], cluster["y"] - pool["y"]
                    if dx * dx + dy * dy <= MERGE_DISTANCE * MERGE_DISTANCE:
                        weight = cluster["seen"] + pool["seen"]
                        cluster["x"] = (cluster["x"] * cluster["seen"] + pool["x"] * pool["seen"]) / float(weight)
                        cluster["y"] = (cluster["y"] * cluster["seen"] + pool["y"] * pool["seen"]) / float(weight)
                        cluster["seen"] = weight
                        cluster["sources"].add(source)
                        break
            else:
                clusters.append({"mapID": pool["mapID"], "name": pool["name"], "x": pool["x"], "y": pool["y"],
                                 "seen": pool["seen"], "sources": {source}})
    accepted = [
        {"mapID": c["mapID"], "name": c["name"], "x": int(round(c["x"])), "y": int(round(c["y"])), "seen": c["seen"]}
        for c in clusters
        if c["sources"] & TRUSTED_SOURCES or len(c["sources"]) >= MIN_SOURCES
    ]
    bancos.write_db(accepted)
    return len(clusters), len(accepted)


def build_summary():
    names = zone_names()
    zones, catches, sources = {}, {}, []
    for path in sorted(glob.glob(os.path.join(OUT_DIR, "*.txt"))):
        sources.append(os.path.splitext(os.path.basename(path))[0])
        body = parse(io.open(path, encoding="utf-8").read())
        _, z, c = records(body)
        for map_id, skill, enchant, casts, got, escapes in z:
            band = skill - skill % BAND
            cell = zones.setdefault(map_id, {}).setdefault((band, enchant != 0), [0, 0, 0])
            cell[0] += casts
            cell[1] += got
            cell[2] += escapes
        for map_id, item, total in c:
            catches.setdefault(map_id, {})
            catches[map_id][item] = catches[map_id].get(item, 0) + total

    out = ["# Resumen de datos de pesca", "",
           "Generado por `tools/importar-cadena.py`. Fuentes: %d (%s)." % (len(sources), ", ".join(sources) or "ninguna"), ""]
    out += ["## Capturas por zona", ""]
    for map_id in sorted(catches, key=lambda m: -sum(catches[m].values())):
        out.append("- %s (%d): %d capturas, %d objetos distintos"
                   % (names.get(map_id, "?"), map_id, sum(catches[map_id].values()), len(catches[map_id])))
    out += ["", "## Escapes por nivel de pesca", "",
            "Bandas de %d puntos de habilidad; `cebo` indica si había cebo en la caña." % BAND, ""]
    if not zones:
        out.append("Aún no hay datos de lanzamientos.")
    for map_id in sorted(zones):
        out += ["### %s (%d)" % (names.get(map_id, "?"), map_id), "",
                "| Habilidad | Cebo | Lanzamientos | Capturas | Escapados | % escapes |", "|---|---|---|---|---|---|"]
        for (band, lure), (casts, got, esc) in sorted(zones[map_id].items()):
            rate = "%.0f%%" % (esc * 100.0 / casts) if casts else "-"
            out.append("| %d-%d | %s | %d | %d | %d | %s |" % (band, band + BAND - 1, "sí" if lure else "no", casts, got, esc, rate))
        out.append("")
    io.open(SUMMARY, "w", encoding="utf-8", newline="\n").write("\n".join(out) + "\n")
    return len(sources)


def main():
    if len(sys.argv) < 2 or not re.fullmatch(r"[\w.-]+", sys.argv[1]):
        print(__doc__)
        return 1
    source = sys.argv[1]
    text = io.open(sys.argv[2], encoding="utf-8").read() if len(sys.argv) > 2 else sys.stdin.read()
    try:
        body = parse(text)
    except ValueError as error:
        print("Rechazada: %s" % error)
        return 2
    pools, zones, catches = records(body)
    os.makedirs(OUT_DIR, exist_ok=True)
    io.open(os.path.join(OUT_DIR, source + ".txt"), "w", encoding="utf-8", newline="\n").write("\n".join(body) + "\n"
            + "E|%d|%d\n" % (len(body), checksum(body)))
    seen, accepted = rebuild_pools()
    count = build_summary()
    print("Cadena válida de «%s»: %d bancos, %d cubos de zona, %d capturas." % (source, len(pools), len(zones), len(catches)))
    print("Data/PoolsDB.lua: %d bancos aceptados de %d vistos. datos/resumen.md con %d fuente(s)." % (accepted, seen, count))
    return 0


if __name__ == "__main__":
    sys.exit(main())
