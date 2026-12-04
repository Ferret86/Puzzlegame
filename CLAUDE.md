# Snuggle Meadow / Kuschelwiese – Übergabe

Niedliches Polyomino-Puzzle: Tiere (Formen aus Kästchen) müssen alle auf die Decke passen, und jeder Wunsch muss erfüllt sein. Eigenes Spiel, **keine** Nachbildung eines bestehenden Spiels.

## Arbeitsweise (Wünsche der Nutzerin / des Nutzers)
- Mit der Person **Deutsch** sprechen. Code, Kommentare und Dateinamen auf Englisch.
- **Kein SpriteCook** (und keine anderen kostenpflichtigen Bildgeneratoren) ohne ausdrückliche Erlaubnis.
- Gearbeitet wird lokal in diesem Ordner (`K:\Claude Animal Puzzle`), nicht mehr über GitHub. Lokale Git-Commits als Sicherung sind sinnvoll; nicht pushen, außer es wird verlangt.
- Stil: Draufsicht (top-down), maximal niedlich, detailreich, animiert. Ein früherer 3D-Godot-Look wurde abgelehnt – es bleibt 2D.
- Ziel: **eine** Codebasis für Steam (Festpreis, alles enthalten) und Handy (gratis, später In-App-Käufe, nur Inhalte freischalten).

## Projekt
- `godot/` – das Spiel (Godot 4.4, GDScript, Renderer „Kompatibilität“). **Maßgebliche Version.** Aufbau siehe `godot/README.md`.
- `index.html` + `assets/` – alter HTML-Prototyp, nur noch als Vergleich. Nicht weiterentwickeln.
- `tools/render_props.py` – rendert Umgebungsobjekte mit Blender (`pip install bpy pillow`) als Sprites: `python tools/render_props.py godot/art room/sofa ...`. Namen mit Ordner (`room/`, `forest/`, `water/`). Licht von oben links; ein Tupel `(builder, grad)` rendert gedreht, damit der Schatten stimmt.
- `tools/gen_levels.js` – erzeugt große Level als Lösungsraster.
- `tools/export_godot.js` – einmaliger Export aus dem HTML-Prototyp (erledigt, nicht mehr nötig).

## Regeln des Spiels
- Level = Lösungsraster in `godot/data/worlds.json`: Buchstabe = Tier, Großbuchstabe = Kopf, `#` = Busch (gesperrt). `tiles`: `s` Sonne, `w` Pfütze, `k` Kissen. `map` ordnet Buchstaben Tierarten zu.
- Wünsche (`godot/data/species.json`): `headOn` (Kopf auf Kachel), `avoid` (kein Teil auf Kachel), `near` / `notNear` (neben / nicht neben Tierart). Ein Wunsch gilt nur, wenn Kachel bzw. Tierart im Level vorkommt.
- 4 Welten (Haustiere, Wald, See, Zoo) mit je 10 Leveln; die letzten zwei pro Welt sind groß (6×7, 7×7).

## Prüfen
- `godot --headless --path godot -- --selftest` lädt und löst alle Level (muss `40/40` melden).
- Startparameter nach `--`: `--level=N`, `--solve`, `--levels`, `--playtest`, `--shot=datei.png` (Screenshot, braucht ein Fenster).
- Nach neuen Grafiken einmal `godot --headless --path godot --import` ausführen.

## Bekannte Stolpersteine
- Texturen immer über `Data.tex(pfad)` laden, wenn sie nur in `_draw` benutzt werden – sonst werden sie freigegeben und weiß gezeichnet.
- GDScript-Lambdas kopieren lokale Variablen (kein Schreiben nach außen).
- Layout rechnet in virtuellen Pixeln; `_narrow()` erkennt das Handyformat.

## Offen
- Töne fehlen komplett.
- Wald/Zoo: Bäche und Sandwege, fliegende Blätter/Schmetterlinge/Libellen, Wolkenschatten fehlen noch.
- Kleine Animationen: Blinzeln, Atmen, kreisende Enten/Fische, Wellenringe.
- Aquarium im Zimmer ist noch die alte gezeichnete Grafik – durch ein Blender-Objekt ersetzen. Blender-Look auch für Zoo und See-Inseln ausrollen.
- Oberfläche ist per Code gebaut (`godot/scripts/game.gd`); auf Wunsch in Editor-Szenen umbauen.
- Große Level sind sehr schwer: sanftere Schwierigkeitskurve und eine kostenlose Hilfe-Funktion angedacht.
- Handy: Tiere in der Ablage werden bei großen Leveln klein (evtl. seitlich scrollbare Ablage).
- Plattform-Schicht (`godot/scripts/platform.gd`): Steam-Anbindung (GodotSteam) und Käufe fürs Handy sind noch nicht eingebaut; derzeit ist alles freigeschaltet.
