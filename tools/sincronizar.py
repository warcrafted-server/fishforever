#!/usr/bin/env python3
"""Read the addon's SavedVariables and bring the project data up to date.

Usage: python tools/sincronizar.py [--fuente NOMBRE] [--archivo RUTA]

It builds the same FF1 export that `/ff export` shows (pools recorded while
fishing, per-zone statistics, catches per zone), stores it as the source
NOMBRE (default "warcrafted"), merges the pools into Data/PoolsDB.lua and
rebuilds datos/resumen.md. Nothing is committed or pushed. When the data has
not changed since the last run it does nothing.

The game only writes SavedVariables on /reload and when you log out.
"""
import glob
import importlib.util
import io
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ACCOUNT_GLOB = r"C:\Wow\World of Warcraft\_forever_\WTF\Account\*\SavedVariables\%s"


def load_importer():
    spec = importlib.util.spec_from_file_location("importar", os.path.join(HERE, "importar-cadena.py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class LuaReader:
    """Just enough Lua to read the tables WoW writes into SavedVariables."""

    def __init__(self, text):
        self.text = text
        self.pos = 0

    def skip(self):
        while self.pos < len(self.text):
            if self.text[self.pos] in " \t\r\n,;":
                self.pos += 1
            elif self.text.startswith("--", self.pos):
                end = self.text.find("\n", self.pos)
                self.pos = len(self.text) if end < 0 else end
            else:
                break

    def string(self):
        quote = self.text[self.pos]
        self.pos += 1
        out = []
        while self.text[self.pos] != quote:
            char = self.text[self.pos]
            if char == "\\":
                self.pos += 1
                char = {"n": "\n", "t": "\t", "r": "\r"}.get(self.text[self.pos], self.text[self.pos])
            out.append(char)
            self.pos += 1
        self.pos += 1
        return "".join(out)

    def value(self):
        self.skip()
        char = self.text[self.pos]
        if char == "{":
            return self.table()
        if char in "\"'":
            return self.string()
        match = re.compile(r"-?\d+\.?\d*(?:[eE][+-]?\d+)?|true|false|nil").match(self.text, self.pos)
        if not match:
            raise ValueError("Lua inesperado en %d" % self.pos)
        self.pos = match.end()
        word = match.group(0)
        if word in ("true", "false"):
            return word == "true"
        if word == "nil":
            return None
        number = float(word)
        return int(number) if number == int(number) else number

    def table(self):
        self.pos += 1
        result, index = {}, 1
        while True:
            self.skip()
            if self.text[self.pos] == "}":
                self.pos += 1
                return result
            if self.text[self.pos] == "[":
                self.pos += 1
                self.skip()
                key = self.string() if self.text[self.pos] in "\"'" else self.value()
                self.skip()
                self.pos += 1  # ]
                self.skip()
                self.pos += 1  # =
                result[key] = self.value()
            else:
                result[index] = self.value()
                index += 1


def read_db(path):
    text = io.open(path, encoding="utf-8", errors="replace").read()
    start = text.index("FishForeverDB")
    reader = LuaReader(text)
    reader.pos = text.index("{", start)
    return reader.table()


def clean(text):
    return re.sub(r"[|\r\n]", " ", str(text))


def build_export(db, importer):
    finds = db.get("finds", {})
    lines = ["FF1|0|sync|esES"]
    lines += sorted(
        "P|%d|%s|%d|%d|%d" % (p["mapID"], clean(p["name"]), p["x"], p["y"], p.get("seen", 1))
        for p in finds.get("pools", {}).values()
        if isinstance(p, dict) and p.get("cast") is True and "name" in p
    )
    zones = []
    for map_id, buckets in finds.get("zones", {}).items():
        for key, bucket in buckets.items():
            match = re.fullmatch(r"(-?\d+):(-?\d+)", str(key))
            if match and isinstance(bucket, dict):
                zones.append("Z|%d|%s|%s|%d|%d|%d" % (map_id, match.group(1), match.group(2),
                             bucket.get("casts", 0), bucket.get("catches", 0), bucket.get("escapes", 0)))
    lines += sorted(zones)
    catches = []
    for map_id, items in finds.get("catches", {}).items():
        for item_id, entry in items.items():
            if isinstance(entry, dict):
                catches.append("C|%d|%d|%d" % (map_id, item_id, entry.get("total", 0)))
    lines += sorted(catches)
    lines.append("E|%d|%d" % (len(lines), importer.checksum(lines)))
    return "\n".join(lines) + "\n"


def main():
    args = sys.argv[1:]
    source, path = "warcrafted", None
    while args:
        flag = args.pop(0)
        if flag == "--fuente" and args:
            source = args.pop(0)
        elif flag == "--archivo" and args:
            path = args.pop(0)
        else:
            print(__doc__)
            return 1
    if not path:
        found = glob.glob(ACCOUNT_GLOB % "FishForeverDev.lua") or glob.glob(ACCOUNT_GLOB % "FishForever.lua")
        if not found:
            print("No se encuentran los datos guardados de FishForever.")
            return 1
        path = found[0]
    importer = load_importer()
    text = build_export(read_db(path), importer)
    importer.parse(text)  # same check an exported string would pass

    target = os.path.join(importer.OUT_DIR, source + ".txt")
    if os.path.exists(target) and io.open(target, encoding="utf-8").read() == text:
        print("Sin cambios desde la última vez (%s)." % os.path.basename(path))
        return 0
    os.makedirs(importer.OUT_DIR, exist_ok=True)
    io.open(target, "w", encoding="utf-8", newline="\n").write(text)
    body = importer.parse(text)
    pools, zones, catches = importer.records(body)
    seen, accepted = importer.rebuild_pools()
    importer.build_summary()
    print("%s: %d bancos, %d cubos de zona, %d capturas. PoolsDB: %d aceptados de %d vistos."
          % (os.path.basename(path), len(pools), len(zones), len(catches), accepted, seen))
    return 0


if __name__ == "__main__":
    sys.exit(main())
