#!/usr/bin/env python3
"""Exporta todo lo que FishForever sabe de pesca a datos/export/fishforever.json (entrada de wowdata).

Uso: python tools/exportar_wowdata.py [--savedvariables ARCHIVO ...]

Sin interacción. Lee Data/ del addon, los SavedVariables de la cuenta de WoW y las
exportaciones guardadas en datos/exportaciones/*.txt. Solo escribe en datos/export/.
Salida: una línea JSON con el resumen; código 0 si va bien, 1 si falla (motivo en stderr).
Esquema documentado en docs/EXPORT.md.
"""
import datetime
import glob
import io
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
OUT_DIR = os.path.join(ROOT, "datos", "export")
OUT_FILE = os.path.join(OUT_DIR, "fishforever.json")
ACCOUNT_GLOB = r"C:\Wow\World of Warcraft\_forever_\WTF\Account\*\SavedVariables\FishForever.lua"
VERSION_ESQUEMA = 2
MERGE_DISTANCE = 20
HASH_BASE, HASH_MOD = 131, 4294967291
AUTHOR_SOURCE = "warcrafted"  # su exportación es una copia de los SavedVariables del autor

avisos = []


def read(path):
    return io.open(path, encoding="utf-8", errors="replace").read()


def iso(epoch):
    if not epoch:
        return None
    return datetime.datetime.fromtimestamp(int(epoch), datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


# ---------------------------------------------------------------- lectura de SavedVariables (tablas Lua)

class LuaParser:
    """Lee la tabla de una asignación `Nombre = { ... }` de un archivo SavedVariables."""

    def __init__(self, text):
        self.t = text
        self.i = 0

    def skip(self):
        t = self.t
        while self.i < len(t):
            c = t[self.i]
            if c in " \t\r\n":
                self.i += 1
            elif t.startswith("--", self.i):
                end = t.find("\n", self.i)
                self.i = len(t) if end < 0 else end
            else:
                break

    def value(self):
        self.skip()
        t = self.t
        c = t[self.i]
        if c == "{":
            return self.table()
        if c == '"':
            return self.string()
        m = re.compile(r"-?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?|true|false|nil").match(t, self.i)
        if not m:
            raise ValueError("valor Lua no reconocido en %d" % self.i)
        self.i = m.end()
        s = m.group(0)
        if s == "true":
            return True
        if s == "false":
            return False
        if s == "nil":
            return None
        f = float(s)
        return int(f) if f == int(f) else f

    def string(self):
        t = self.t
        self.i += 1
        out = []
        while t[self.i] != '"':
            if t[self.i] == "\\":
                self.i += 1
                c = t[self.i]
                if c.isdigit():
                    m = re.compile(r"\d{1,3}").match(t, self.i)
                    out.append(chr(int(m.group(0))))
                    self.i = m.end()
                    continue
                out.append({"n": "\n", "t": "\t", "r": "\r"}.get(c, c))
            else:
                out.append(t[self.i])
            self.i += 1
        self.i += 1
        return "".join(out)

    def table(self):
        t = self.t
        self.i += 1
        result, index = {}, 1
        while True:
            self.skip()
            if t[self.i] == "}":
                self.i += 1
                return result
            if t[self.i] == "[":
                self.i += 1
                key = self.value()
                self.skip()
                self.i += 1  # ]
                self.skip()
                self.i += 1  # =
                result[key] = self.value()
            else:
                m = re.compile(r"(\w+)\s*=").match(t, self.i)
                if m:
                    self.i = m.end()
                    result[m.group(1)] = self.value()
                else:
                    result[index] = self.value()
                    index += 1
            self.skip()
            if t[self.i] in ",;":
                self.i += 1


def load_saved(path):
    text = read(path)
    m = re.search(r"^FishForeverDB\s*=\s*", text, re.M)
    if not m:
        raise ValueError("no contiene FishForeverDB")
    parser = LuaParser(text)
    parser.i = m.end()
    return parser.value()


# ---------------------------------------------------------------- datos del addon (Data/)

def addon_version():
    path = os.path.join(ROOT, "VERSION")
    if not os.path.exists(path):
        raise RuntimeError("falta VERSION")
    return read(path).strip()


def classic_zones():
    path = os.path.join(ROOT, "Data", "Zones.lua")
    if not os.path.exists(path):
        raise RuntimeError("falta Data/Zones.lua")
    text = read(path)
    margin = re.search(r"NO_ESCAPE_MARGIN\s*=\s*(\d+)", text)
    sections = {}
    for name in ("minSkill", "harder"):
        m = re.search(r"\b%s\s*=\s*\{(.*?)\n    \}," % name, text, re.S)
        sections[name] = m.group(1) if m else ""
    entry = re.compile(r"\[(\d+)\]\s*=\s*(\d+)\s*,?\s*(?:--\s*(.*))?")
    min_skill = {int(a): int(b) for a, b, _ in entry.findall(sections["minSkill"])}
    harder = [(int(a), int(b), c.strip()) for a, b, c in entry.findall(sections["harder"])]
    if not min_skill:
        raise RuntimeError("Data/Zones.lua sin minSkill legible")
    return (int(margin.group(1)) if margin else None), min_skill, harder


def shipped_pools():
    path = os.path.join(ROOT, "Data", "PoolsDB.lua")
    if not os.path.exists(path):
        raise RuntimeError("falta Data/PoolsDB.lua")
    pools = []
    text = read(path)
    for block in re.finditer(r"\[(\d+)\] = \{(.*?)\n    \},", text, re.S):
        for e in re.finditer(r'\{ name = "((?:[^"\\]|\\.)*)", x = (\d+), y = (\d+), seen = (\d+) \}', block.group(2)):
            pools.append({"mapID": int(block.group(1)), "name": e.group(1).replace('\\"', '"').replace("\\\\", "\\"),
                          "x": int(e.group(2)), "y": int(e.group(3)), "seen": int(e.group(4)), "last": None})
    return pools


def lures():
    path = os.path.join(ROOT, "Modules", "Lure.lua")
    if not os.path.exists(path):
        return []
    text = read(path)
    duration = re.search(r"LURE_DURATION\s*=\s*(\d+)", text)
    block = re.search(r"local LURES\s*=\s*\{(.*?)\n\}", text, re.S)
    verified = re.search(r"Only (\d+) .*? is verified", text)
    rows = []
    for item, bonus in re.findall(r"\[(\d+)\]\s*=\s*(\d+)", block.group(1) if block else ""):
        ok = verified and int(item) == int(verified.group(1))
        rows.append({
            "item_id": int(item), "nombre_esES": None, "nombre_enUS": None,
            "bonificacion_pesca": int(bonus),
            "duracion_segundos": int(duration.group(1)) if duration else None,
            "id_verificado_forever": bool(ok),
            "origen": "classic", "fecha": None, "muestras": None,
            "nota": "bonificación y duración de WoW Classic sin verificar en Forever",
        })
    return rows


# ---------------------------------------------------------------- exportaciones (.txt) y SavedVariables

def checksum(lines):
    value = 0
    for index, line in enumerate(lines):
        if index > 0:
            value = (value * HASH_BASE + 10) % HASH_MOD
        for byte in line.encode("utf-8"):
            value = (value * HASH_BASE + byte) % HASH_MOD
    return value


def parse_export(path):
    lines = [l for l in read(path).replace("\r\n", "\n").split("\n") if l]
    m = re.fullmatch(r"E\|(\d+)\|(\d+)", lines[-1]) if lines else None
    body = lines[:-1]
    if not m or not body[0].startswith("FF1|") or int(m.group(1)) != len(body) or int(m.group(2)) != checksum(body):
        raise ValueError("cadena FF1 inválida o modificada")
    zones, catches = [], []
    for line in body[1:]:
        p = line.split("|")
        try:
            if p[0] == "Z" and len(p) == 7:
                zones.append(tuple(int(float(x)) for x in p[1:]))
            elif p[0] == "C" and len(p) == 4:
                catches.append(tuple(int(float(x)) for x in p[1:]))
        except ValueError:
            continue
    return zones, catches


def total_catches(src):
    return sum(c[2] for c in src["catches"])


def saved_source(path):
    db = load_saved(path)
    finds = db.get("finds") or {}
    zones, catches, spots_last = [], [], {}
    for map_id, buckets in (finds.get("zones") or {}).items():
        for key, b in buckets.items():
            m = re.fullmatch(r"(-?\d+):(-?\d+)", str(key))
            if m:
                zones.append((map_id, int(m.group(1)), int(m.group(2)), b.get("casts", 0), b.get("catches", 0), b.get("escapes", 0)))
    for map_id, items in (finds.get("catches") or {}).items():
        for item, e in items.items():
            catches.append((map_id, item, e.get("total", 0)))
    for s in (finds.get("spots") or {}).values():
        if s.get("mapID") is not None and s.get("lastSeen"):
            spots_last[s["mapID"]] = max(spots_last.get(s["mapID"], 0), s["lastSeen"])
    pools = [{"mapID": p["mapID"], "name": p["name"], "x": int(p["x"]), "y": int(p["y"]),
              "seen": int(p.get("seen", 1)), "last": p.get("lastSeen")}
             for p in (finds.get("pools") or {}).values()
             if isinstance(p, dict) and p.get("cast") is True and "mapID" in p and "name" in p and "x" in p and "y" in p]
    return {"name": os.path.basename(path), "installId": db.get("installId") or "", "zones": zones,
            "catches": catches, "pools": pools, "spots_last": spots_last}


def collect_sources(saved_paths):
    sources = []
    by_install = {}
    for path in saved_paths:
        try:
            src = saved_source(path)
        except (OSError, ValueError, IndexError, KeyError) as error:
            avisos.append("SavedVariables ilegible %s: %s" % (os.path.basename(path), error))
            continue
        key = src["installId"] or src["name"]
        if key in by_install:
            # mismo registro duplicado (p. ej. copia en otra cuenta): no se suma dos veces
            if total_catches(src) > total_catches(by_install[key]):
                by_install[key] = src
            avisos.append("SavedVariables duplicado con la misma instalación: se usa el más completo")
        else:
            by_install[key] = src
    sources.extend(by_install.values())

    for path in sorted(glob.glob(os.path.join(ROOT, "datos", "exportaciones", "*.txt"))):
        stem = os.path.splitext(os.path.basename(path))[0]
        if stem == AUTHOR_SOURCE and sources:
            continue  # ya está contenido en los SavedVariables del autor
        try:
            zones, catches = parse_export(path)
        except (OSError, ValueError, IndexError) as error:
            avisos.append("exportación %s descartada: %s" % (os.path.basename(path), error))
            continue
        sources.append({"name": stem + ".txt", "installId": "", "zones": zones, "catches": catches,
                        "pools": [], "spots_last": {}})
    return sources


def merge_pools(shipped, saved):
    pools = [dict(p) for p in shipped]
    for new in saved:
        for old in pools:
            if old["mapID"] == new["mapID"] and old["name"] == new["name"]:
                dx, dy = old["x"] - new["x"], old["y"] - new["y"]
                if dx * dx + dy * dy <= MERGE_DISTANCE ** 2:
                    if new["seen"] > old["seen"]:
                        old.update(x=new["x"], y=new["y"], seen=new["seen"])
                    old["last"] = max(old["last"] or 0, new["last"] or 0) or None
                    break
        else:
            pools.append(dict(new))
    return pools


# ---------------------------------------------------------------- nombres (opcional, desde wowdata)

def wowdata_dir():
    candidates = [os.environ.get("WOWDATA_DIR", ""), os.path.join(ROOT, "..", "..", "wowdata"),
                  os.path.join(ROOT, "..", "wowdata")]
    for c in candidates:
        if c and os.path.exists(os.path.join(c, "datos", "db2", "UiMap.jsonl")):
            return os.path.normpath(c)
    return None


def area_names(wanted):
    """{nombre enUS: nombre esES} de AreaTable; None si hay varias áreas con ese nombre y difieren."""
    home = wowdata_dir()
    result = {}
    if not home or not wanted:
        return result
    path = os.path.join(home, "datos", "db2", "AreaTable.jsonl")
    if not os.path.exists(path):
        return result
    seen = {}
    with io.open(path, encoding="utf-8") as handle:
        for line in handle:
            if not any(('"AreaName_lang":"%s"' % w) in line for w in wanted):
                continue
            row = json.loads(line)
            seen.setdefault(row.get("AreaName_lang"), set()).add(row.get("AreaName_lang_esES"))
    for en, es in seen.items():
        result[en] = next(iter(es)) if len(es) == 1 else None
    return result


def scan(path, wanted, key_of, fields):
    """Devuelve {id: {campo: valor}} leyendo un jsonl línea a línea sin cargar todo."""
    found = {}
    if not os.path.exists(path):
        return found
    with io.open(path, encoding="utf-8") as handle:
        for line in handle:
            if not wanted(line):
                continue
            row = json.loads(line)
            key = key_of(row)
            if key is not None:
                found[key] = {f: row.get(f) for f in fields}
    return found


def names(map_ids, item_ids):
    home = wowdata_dir()
    if not home:
        avisos.append("wowdata no encontrado: nombres de zonas y objetos vacíos")
        return {}, {}
    db2 = os.path.join(home, "datos", "db2")
    maps = {str(i): 1 for i in map_ids}
    zone = scan(os.path.join(db2, "UiMap.jsonl"), lambda l: l.startswith('{"__id":') and l[8:l.find(",")] in maps,
                lambda r: r.get("ID"), ("Name_lang", "Name_lang_esES"))
    items_wanted = {str(i) for i in item_ids}
    item = scan(os.path.join(db2, "ItemSparse.jsonl"), lambda l: l[8:l.find(",")] in items_wanted,
                lambda r: r.get("ID"), ("Display_lang", "Display_lang_esES"))
    return zone, item


# ---------------------------------------------------------------- construcción

def build(saved_paths):
    version = addon_version()
    margin, min_skill, harder = classic_zones()
    sources = collect_sources(saved_paths)
    if not any(s["name"].endswith(".lua") for s in sources):
        avisos.append("sin SavedVariables: sin fechas de bancos ni de capturas")

    skill_rows, catch_totals, last_zone = {}, {}, {}
    for src in sources:
        for map_id, skill, enchant, casts, got, escapes in src["zones"]:
            cell = skill_rows.setdefault((map_id, skill, enchant), [0, 0, 0])
            cell[0] += casts
            cell[1] += got
            cell[2] += escapes
        for map_id, item, total in src["catches"]:
            catch_totals[(map_id, item)] = catch_totals.get((map_id, item), 0) + total
        for map_id, last in src["spots_last"].items():
            last_zone[map_id] = max(last_zone.get(map_id, 0), last)

    saved_pools = [p for s in sources for p in s["pools"]]
    pools = merge_pools(shipped_pools(), saved_pools)
    last_catch = max(last_zone.values()) if last_zone else None
    if last_catch is None:
        avisos.append("no hay fecha de ninguna captura")

    zone_casts = {}
    for (map_id, _, _), (casts, _, _) in skill_rows.items():
        zone_casts[map_id] = zone_casts.get(map_id, 0) + casts

    map_ids = set(min_skill) | {k[0] for k in skill_rows} | {k[0] for k in catch_totals} | {p["mapID"] for p in pools}
    item_ids = {k[1] for k in catch_totals} | {r["item_id"] for r in lures()}
    zone_names, item_names = names(map_ids, item_ids)

    def zname(map_id, lang):
        row = zone_names.get(map_id) or {}
        return row.get("Name_lang_esES" if lang == "esES" else "Name_lang")

    def iname(item_id, lang):
        row = item_names.get(item_id) or {}
        return row.get("Display_lang_esES" if lang == "esES" else "Display_lang")

    areas = area_names({n for _, _, n in harder if n})

    def subzone(name):
        if not name:
            return None, None
        es = areas.get(name)
        if es is None:
            avisos.append("subzona «%s» sin nombre oficial en AreaTable: esES vacío" % name)
        return es, name

    zonas = []
    for map_id in sorted(min_skill):
        zonas.append({
            "ui_map_id": map_id, "nombre_esES": zname(map_id, "esES"), "nombre_enUS": zname(map_id, "enUS"),
            "subzona_esES": None, "subzona_enUS": None, "tipo_agua": None,
            "habilidad_minima": min_skill[map_id],
            "habilidad_sin_perdidas": min_skill[map_id] + margin if margin is not None else None,
            "origen": "classic", "fecha": None, "muestras": None,
        })
    for map_id, skill, name in harder:
        sub_es, sub_en = subzone(name)
        zonas.append({
            "ui_map_id": map_id, "nombre_esES": zname(map_id, "esES"), "nombre_enUS": zname(map_id, "enUS"),
            "subzona_esES": sub_es, "subzona_enUS": sub_en, "tipo_agua": None,
            "habilidad_minima": skill,
            "habilidad_sin_perdidas": skill + margin if margin is not None else None,
            "origen": "classic", "fecha": None, "muestras": None,
        })

    lanzamientos = [{
        "ui_map_id": map_id, "habilidad": skill, "cebo": enchant != 0,
        "cebo_encantamiento_id": enchant or None,
        "lanzamientos": casts, "capturas": got, "escapes": esc,
        "origen": "observado", "fecha": None, "muestras": casts,
    } for (map_id, skill, enchant), (casts, got, esc) in sorted(skill_rows.items())]

    capturas = [{
        "ui_map_id": map_id, "item_id": item,
        "nombre_esES": iname(item, "esES"), "nombre_enUS": iname(item, "enUS"),
        "veces_capturado": total, "lanzamientos_zona": zone_casts.get(map_id),
        "habilidad_min": None, "habilidad_max": None, "con_cebo": None,
        "origen": "observado", "fecha": iso(last_zone.get(map_id)), "muestras": total,
    } for (map_id, item), total in sorted(catch_totals.items())]

    bancos = [{
        "objeto_id": None, "nombre_esES": p["name"], "nombre_enUS": None,
        "ui_map_id": p["mapID"], "x": round(p["x"] / 10.0, 1), "y": round(p["y"] / 10.0, 1),
        "veces_visto": p["seen"], "ultima_fecha": iso(p["last"]),
        "origen": "observado", "fecha": iso(p["last"]), "muestras": p["seen"],
    } for p in sorted(pools, key=lambda p: (p["mapID"], p["name"], p["x"], p["y"]))]

    cebos = lures()
    for row in cebos:
        row["nombre_esES"], row["nombre_enUS"] = iname(row["item_id"], "esES"), iname(row["item_id"], "enUS")

    doc = {
        "version_esquema": VERSION_ESQUEMA,
        "generado": iso(datetime.datetime.now(datetime.timezone.utc).timestamp()),
        "version_addon": version,
        "ultima_captura": iso(last_catch),
        "fuentes": sorted(s["name"] for s in sources),
        "zonas": zonas,
        "bancos": bancos,
        "lanzamientos_habilidad": lanzamientos,
        "capturas_zona": capturas,
        "capturas_banco": [],
        "cebos": cebos,
        "peces_por_hora": [],
        "misiones_eventos": [],
        "instructores": [],
        "vendedores": [],
        "recetas_pescado": [],
        "avisos": avisos,
    }
    summary = {"ok": True, "zonas": len(zonas), "zonas_distintas": len({z["ui_map_id"] for z in zonas}), "bancos": len(bancos),
               "capturas": sum(catch_totals.values()), "avisos": avisos, "ultima_captura": iso(last_catch)}
    return doc, summary


def main():
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8")
    args = sys.argv[1:]
    paths = []
    if args and args[0] == "--savedvariables":
        paths = args[1:]
    else:
        paths = glob.glob(os.environ.get("FISHFOREVER_SAVEDVARIABLES", ACCOUNT_GLOB))
    try:
        doc, summary = build(paths)
        os.makedirs(OUT_DIR, exist_ok=True)
        tmp = OUT_FILE + ".tmp"
        with io.open(tmp, "w", encoding="utf-8", newline="\n") as handle:
            json.dump(doc, handle, ensure_ascii=False, indent=1)
            handle.write("\n")
        os.replace(tmp, OUT_FILE)
    except Exception as error:  # noqa: BLE001: cualquier fallo debe acabar en código distinto de 0
        sys.stderr.write("exportar_wowdata: %s\n" % error)
        return 1
    print(json.dumps(summary, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
