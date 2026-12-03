# Kuschelwiese

Ein Tier-Puzzle in Godot 4 (getestet mit 4.4.1, Renderer „Compatibility“): Tiere auf die Picknickdecke ziehen,
antippen zum Drehen – jedes Feld muss belegt und jedes Tier zufrieden sein.

## Starten

Ordner in Godot als Projekt importieren (`project.godot`) und F5 drücken.

## Aufbau

- `scripts/levels.gd` – Level als Lösungsraster (ein Buchstabe pro Tier, GROSS = Kopf, `#` = Busch) plus Sonderfelder.
- `scripts/animals.gd` – Tierarten, ihre Wünsche und der 3D-Baukasten (Körper-Mesh aus den belegten Feldern, Kopf, Ohren, Pfoten).
- `scripts/piece.gd` – ein Tier: belegte Felder, Drehung, Stimmung, Animationen.
- `scripts/main.gd` – Szene, Kamera, Brett, Ablage, Eingabe, Regeln, UI, Töne.
- `prototype/index.html` – der erste Web-Prototyp (2D).

Die Tiere entstehen komplett im Code. Für handmodellierte Blender-Figuren genügt es,
`Animals.build()` durch das Laden einer `.glb`-Szene pro Tier und Form zu ersetzen.

## Testhilfen

Nach `--` auf der Kommandozeile: `--level=N`, `--solve`, `--selftest`, `--shot=datei.png`.
