# Kuschelwiese

Ein Tier-Puzzle in Godot 4 (getestet mit 4.4.1, Renderer „Compatibility“, 2D): Tiere auf die Picknickdecke ziehen,
antippen zum Drehen – jedes Feld muss belegt und jedes Tier zufrieden sein.

## Starten

Ordner in Godot als Projekt importieren (`project.godot`) und F5 drücken.

## Aufbau

- `scripts/levels.gd` – Level als Lösungsraster (ein Buchstabe pro Tier, GROSS = Kopf, `#` = Busch) plus Sonderfelder.
- `scripts/species.gd` – Tierarten, ihre Wünsche und die Zuordnung Form → Bilddatei.
- `scripts/piece.gd` – ein Tier: belegte Felder, Drehung, Stimmung, Animationen.
- `scripts/main.gd` – Brett, Ablage, Eingabe, Regeln, UI, Töne.
- `assets/animals/` – fertige Tierbilder, eines pro Tierart und Form (256 px pro Feld, Kopf oben).
- `assets/tiles/` – Sonne, Pfütze, Kissen, Busch.
- `prototype/index.html` – der erste Web-Prototyp; liefert auch die Formvorlagen.

## Grafik-Pipeline

Die Tierbilder sind mit SpriteCook gemalt. Für jede Form, die in den Leveln vorkommt:

1. `python3 tools/shapes.py > shapes.json` – alle benötigten Formen in kanonischer Lage.
2. `node tools/make_templates.js shapes.json art/templates` – flache Vorlage je Form.
3. `python3 tools/make_jobs.py` – Prompts nach `art/jobs.json`; Vorlage hochladen und als Bearbeitung
   mit weissem Hintergrund generieren, Ergebnis nach `art/raw/<name>.png`.
4. `python3 tools/process.py` – freistellen, auf die Felder einpassen und hart auf die Feldform zuschneiden
   (nichts ragt über die Kästchen hinaus) → `assets/animals/`.

Neue Level mit neuen Formen brauchen also neue Bilder; fehlt eines, zeigt das Spiel farbige Ersatzfelder.
`spritecook-assets.json` listet die Asset-IDs.

## Testhilfen

Nach `--` auf der Kommandozeile: `--level=N`, `--solve`, `--selftest`, `--shot=datei.png`.
