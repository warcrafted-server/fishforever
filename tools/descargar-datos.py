#!/usr/bin/env python3
"""Download the data the community pasted into the GitHub issue form.

Usage: python tools/descargar-datos.py

Reads the public Issues labelled `datos` of the repository (no login, no
token: the public API allows 60 requests an hour), extracts the FF1 text of
each one, checks its checksum, and stores it as a source named after the
anonymous install id in its header. A newer issue from the same install
replaces the older one, since every export already contains everything.
Then it rebuilds Data/PoolsDB.lua and datos/resumen.md. Nothing is committed
or pushed.
"""
import importlib.util
import io
import json
import os
import re
import sys
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
API = "https://api.github.com/repos/warcrafted-server/fishforever/issues?labels=datos&state=all&per_page=100&page=%d"
MAX_CHARS = 200000
ID = re.compile(r"[0-9a-f]{12}")


def load_importer():
    spec = importlib.util.spec_from_file_location("importar", os.path.join(HERE, "importar-cadena.py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def fetch_issues():
    issues, page = [], 1
    while True:
        request = urllib.request.Request(API % page, headers={"User-Agent": "fishforever-data", "Accept": "application/vnd.github+json"})
        with urllib.request.urlopen(request, timeout=30) as response:
            batch = json.load(response)
        issues += [i for i in batch if "pull_request" not in i]
        if len(batch) < 100:
            return issues
        page += 1


def extract(body):
    """The FF1 text inside an issue body, or None."""
    if not body or len(body) > MAX_CHARS:
        return None
    lines = body.replace("\r\n", "\n").split("\n")
    start = next((i for i, l in enumerate(lines) if l.startswith("FF1|")), None)
    if start is None:
        return None
    end = next((i for i in range(start, len(lines)) if re.fullmatch(r"E\|\d+\|\d+", lines[i].strip())), None)
    if end is None:
        return None
    return "\n".join(l.strip() for l in lines[start:end + 1]) + "\n"


def main():
    importer = load_importer()
    try:
        issues = fetch_issues()
    except Exception as error:  # network, rate limit...
        print("No se pudo descargar: %s" % error)
        return 1
    issues.sort(key=lambda i: i["created_at"])  # oldest first: the newest of an install wins
    os.makedirs(importer.OUT_DIR, exist_ok=True)
    stored, rejected = {}, []
    for issue in issues:
        text = extract(issue.get("body"))
        if text is None:
            rejected.append((issue["number"], "sin texto FF1 completo"))
            continue
        try:
            body = importer.parse(text)
        except ValueError as error:
            rejected.append((issue["number"], str(error)))
            continue
        fields = body[0].split("|")
        install = fields[4] if len(fields) > 4 else "0"
        if not ID.fullmatch(install):
            rejected.append((issue["number"], "sin identificador de instalación válido"))
            continue
        stored[install] = issue["number"]
        io.open(os.path.join(importer.OUT_DIR, "web-%s.txt" % install), "w", encoding="utf-8", newline="\n").write(text)

    seen, accepted = importer.rebuild_pools()
    count = importer.build_summary()
    print("Issues con etiqueta datos: %d. Instalaciones válidas: %d. Rechazadas: %d." % (len(issues), len(stored), len(rejected)))
    for number, reason in rejected:
        print("  #%d rechazada: %s" % (number, reason))
    print("Data/PoolsDB.lua: %d bancos aceptados de %d vistos. datos/resumen.md con %d fuente(s)." % (accepted, seen, count))
    return 0


if __name__ == "__main__":
    sys.exit(main())
