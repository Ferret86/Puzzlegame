"""Liest die Level und bestimmt alle benötigten Tier-Formen in kanonischer Lage (Kopf oben)."""
import re, json, sys, pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent

def load_levels():
    src = (ROOT / "scripts/levels.gd").read_text()
    letters = dict(re.findall(r'"(\w)": "(\w+)"', src.split("const LEVELS")[0]))
    grids = [re.findall(r'"([^"]+)"', g) for g in re.findall(r'"grid": \[([^\]]+)\]', src)]
    return letters, grids

def transforms(cells):
    for f in (0, 1):
        cs = [(-x, y) if f else (x, y) for x, y in cells]
        for k in range(4):
            mx, my = min(c[0] for c in cs), min(c[1] for c in cs)
            yield f, k, [(x - mx, y - my) for x, y in cs]
            cs = [(-y, x) for x, y in cs]

def key_of(cells):
    return "-".join(f"{x}{y}" for x, y in [cells[0]] + sorted(cells[1:], key=lambda c: (c[1], c[0])))

def canonical(cells):
    best = min(transforms(cells), key=lambda t: (t[2][0][1], t[2][0][0], key_of(t[2])))
    c = best[2]
    return [c[0]] + sorted(c[1:], key=lambda c: (c[1], c[0]))

def all_shapes():
    letters, grids = load_levels()
    out = {}
    for g in grids:
        by = {}
        for y, row in enumerate(g):
            for x, ch in enumerate(row):
                if ch == "#": continue
                k = ch.lower(); by.setdefault(k, [])
                if ch != k: by[k].insert(0, (x, y))
                else: by[k].append((x, y))
        for k, cells in by.items():
            c = canonical(cells)
            out[f"{letters[k]}_{key_of(c)}"] = {"sp": letters[k], "cells": c}
    return out

if __name__ == "__main__":
    s = all_shapes()
    json.dump([{"name": n, **v} for n, v in sorted(s.items())], sys.stdout)
