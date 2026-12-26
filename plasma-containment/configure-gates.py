#!/usr/bin/env python3
"""Configure gates for the com.github.DoYouKnowMyNamePlz.gates Plasma containment.

Edits the `gatesJson` key in plasma-org.kde.plasma.desktop-appletsrc.
Use --starter to install a pair of example gates, or pass a JSON file with
--json-file. Restart plasmashell (or wait for KConfig change notification) to apply.
"""
from __future__ import annotations

import argparse
import json
import pathlib
import subprocess

CONFIG = pathlib.Path.home() / ".config" / "plasma-org.kde.plasma.desktop-appletsrc"
DESKTOP = pathlib.Path.home() / "Desktop"


def gate_containments() -> list[str]:
    lines = CONFIG.read_text(encoding="utf-8").splitlines()
    sections = []
    for line in lines:
        s = line.strip()
        if s.startswith("[") and s.endswith("]"):
            sections.append([s, []])
        elif sections:
            sections[-1][1].append(line)
    return [header[len("[Containments]["):-1]
            for header, body in sections
            if header.startswith("[Containments][") and header.count("[") == 2
            and any(l.strip() == "plugin=com.github.DoYouKnowMyNamePlz.gates" for l in body)]


def desktop_icon_entries() -> list[dict]:
    if not DESKTOP.is_dir():
        return []
    entries = []
    for p in sorted(DESKTOP.iterdir(), key=lambda x: x.name.lower()):
        if p.name.startswith("."):
            continue
        label = p.stem if p.suffix == ".desktop" else p.name
        entries.append({"label": label, "url": p.as_uri()})
    return entries


def set_gates_json(gates: list[dict], cids: list[str]) -> None:
    lines = CONFIG.read_text(encoding="utf-8").splitlines()
    sections = []
    for line in lines:
        s = line.strip()
        if s.startswith("[") and s.endswith("]"):
            sections.append([s, []])
        elif sections:
            sections[-1][1].append(line)
    payload = json.dumps(gates, separators=(",", ":"))
    icon_payload = json.dumps(desktop_icon_entries(), separators=(",", ":"), ensure_ascii=False)
    for cid in cids:
        # For a Plasma Containment, Plasmoid.configuration maps to
        # [Containments][id][General] (applets use [Configuration][General]).
        header = f"[Containments][{cid}][General]"
        match = next((sec for sec in sections if sec[0] == header), None)
        if match is None:
            match = [header, []]
            sections.append(match)
        body = match[1]
        for key, value in (("gatesJson", payload), ("gatesIconList", icon_payload)):
            for i, line in enumerate(body):
                if line.strip().startswith(key + "="):
                    body[i] = key + "=" + value
                    break
            else:
                body.append(key + "=" + value)
    CONFIG.write_text("\n".join(out for header, body in sections for out in [header, *body]) + "\n",
                      encoding="utf-8")


def starter_gates() -> list[dict]:
    urls = [(DESKTOP / p.name).as_uri()
            for p in sorted(DESKTOP.iterdir(), key=lambda x: x.name.lower())
            if not p.name.startswith(".")] if DESKTOP.is_dir() else []
    # Aligned to Plasma's live icon grid (cell 112x123 on 1920x1080):
    # x/w and h are multiples of the cell; y is the top of the icon area,
    # starting at the 28px title-band inset (title bar is drawn at y-28).
    return [
        {"id": "work", "title": "Work", "x": 1008, "y": 151, "w": 448, "h": 492,
         "color": "#3daee9", "opacity": 0.22, "locked": False, "icons": urls[:8]},
        {"id": "shortcuts", "title": "Shortcuts", "x": 112, "y": 151, "w": 336, "h": 369,
         "color": "#27ae60", "opacity": 0.22, "locked": False, "icons": urls[8:12]},
    ]


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--starter", action="store_true", help="install two example gates")
    ap.add_argument("--json-file", help="read gate array from a JSON file")
    ap.add_argument("--apply", action="store_true", help="restart plasmashell after writing")
    args = ap.parse_args()
    cids = gate_containments()
    if not cids:
        raise SystemExit("No com.github.DoYouKnowMyNamePlz.gates containments found. Run install.sh --activate first.")
    if args.json_file:
        gates = json.loads(pathlib.Path(args.json_file).read_text(encoding="utf-8"))
    elif args.starter:
        gates = starter_gates()
    else:
        raise SystemExit("Specify --starter or --json-file")
    set_gates_json(gates, cids)
    print(f"Configured {len(gates)} gate(s) on containment(s): {', '.join(cids)}")
    if args.apply:
        subprocess.run(["systemctl", "--user", "reset-failed", "plasma-plasmashell.service"], check=False,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        subprocess.run(["systemctl", "--user", "restart", "plasma-plasmashell.service"], check=False)


if __name__ == "__main__":
    main()
