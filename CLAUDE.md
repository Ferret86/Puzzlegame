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

---

# Ausführlicher Verlauf (damit nichts verloren geht)

## Was bisher entschieden wurde
- **Name:** „Snuggle Meadow", deutsch „Kuschelwiese". Englisch ist Standardsprache, Deutsch ist vorhanden; weitere Sprachen sollen später leicht dazukommen (`godot/data/strings.json`, fehlende Schlüssel fallen auf Englisch zurück).
- **Engine:** Erst HTML/JS-Prototyp, dann bewusst Wechsel zu Godot 4, weil Steam **und** Handy aus einem Projekt entstehen sollen. Es bleibt 2D in Draufsicht.
- **Grafikweg:** Umgebungsobjekte werden in Blender gerendert (weiche, runde „Knete"-Optik). Das kam gut an („sieht eigentlich ganz süß aus"). Tiere bleiben gezeichnete Vektorformen, die sich jeder Form anpassen.
- **Welten passen zu den Tieren:** Haustiere = Wohnung, Wald = Wald, Seebewohner = See, Zootiere = Zoo. Neue Welten sollen dem gleichen Prinzip folgen.
- **Levelgröße:** Start klein (3×3, 4×4), später größer. Je Welt 10 Level, die letzten zwei groß. Rückmeldung: die großen sind „sehr schwer", passt aber fürs späte Spiel.

## Was ausdrücklich abgelehnt oder korrigiert wurde (nicht wiederholen)
- **SpriteCook-Grafiken** und ein **3D-Look** in Godot wurden früh verworfen.
- **Pfoten:** Vier Pfoten sahen aus, als lägen sie auf dem Rücken. Jetzt nur zwei eingezogene Vorderpfoten unter dem Kinn; Igel und Fisch haben keine. Keine Hinterpfoten am Schwanzende.
- **Pinguin:** keine weißen Kreise als Muster. **Ente:** kein weißes Schwanzdreieck, Haarbüschel darf nicht ins Nachbarfeld ragen.
- **Möbel** müssen mit dem Rücken zur Wand stehen und in den Raum schauen (Sofa links an der Wand, Sessel in der Ecke oben rechts). Bücherregale stehen absichtlich direkt an der oberen Wand.
- **Holzboden** im Zimmer soll hochwertig aussehen (gerenderte Dielen mit Maserung, nicht flach gezeichnet); der Bildschirm soll wie ein schön eingerichtetes Zimmer wirken.
- **Wasser** soll „super schön" und animiert sein: zwei gegeneinander treibende Lichtreflex-Texturen, tiefere Blautöne, Glitzerpunkte, gerenderte Seerosen/Enten/Kois.
- Umgebung soll zur Welt passen, „liebevoll, cute, detailreich, animiert".

## Tiere und ihre Wünsche
| Welt | Tiere (Wunsch) |
|---|---|
| Haustiere | Katze (Kopf in Sonne), Hamster (Kopf auf Kissen), Hase (nicht neben Dackel), Küken (neben Hase), Dackel, Schwein |
| Wald | Fuchs (Kopf auf Kissen), Frosch (Kopf in Pfütze), Eule (keine Sonne), Eichhörnchen (nicht neben Fuchs), Igel, Bär |
| See | Ente (Kopf auf Kissen), Schildkröte (Kopf in Sonne), Fisch (keine Sonne), Otter (neben Biber), Biber, Frosch |
| Zoo | Pinguin (keine Sonne), Löwe (Kopf in Sonne), Elefant (Kopf in Pfütze), Affe (neben Panda), Panda |

Stimmungen: wach (in der Ablage), glücklich/schlafend (liegt richtig), grummelig (Wunsch verletzt). Antippen dreht ein Tier um 90°, das Gesicht bleibt aufrecht.

## So sind die Tiere in Godot gebaut
- Körper: zur Laufzeit als SVG erzeugt (`Data.body_texture`), abgerundete Zellen mit Farbverlauf, 2 px pro Einheit (eine Zelle = 100 Einheiten).
- Teile als PNG in `godot/art/animals/`: `<art>_face_<stimmung>.png`, `<art>_deco.png` (Muster pro Körperzelle), `<art>_tail.png`. Je 450 px für 150 Einheiten, mittig auf der Zelle.
- Kopf = `cells[0]`, Schwanz = am weitesten vom Kopf entfernte Zelle. Panda: Zellen abwechselnd hell/dunkel.

## Blender-Rezept (tools/render_props.py)
- Cycles (CPU), 96 Samples, Denoising, transparenter Hintergrund, Ansicht „Standard".
- Orthografische Kamera senkrecht von oben; Sonne von oben links: Rotation (24°, 0, −142°), Stärke 3.
- Zwei Durchgänge: Objekt allein, dann nur der Schatten (Shadow Catcher). Schatten-Alpha wird beschnitten `(v−34)·1.5`, max. 150, und eingefärbt – sonst entsteht ein sichtbarer Kasten um das Sprite.
- Schattenfarbe je Umgebung: Wiese grünlich (24,62,40), Wasser bläulich (16,70,120), Zimmer warm-braun (86,52,28). `None` = kein Schatten (für Dinge, die im Spiel gedreht werden, z. B. Enten, Seerosen).
- Zimmer-Objekte: 512 px, Belichtung −1.0 (große flache Flächen überstrahlen sonst). Wald/Wasser: 384 px.
- Objekte entstehen aus Grundformen (`sphere`, `cyl`, `torus`, `blob`, `box` mit Bevel), Farben als Hex über `mat()`.
- Boden: `floor_tile()` erzeugt eine nahtlose Dielen-Kachel (768×384).

## Umgebung in Godot
- `godot/data/scenes.json`: pro Welt `base` (`floor`, `water`, `grass`) und `deco`-Liste mit `tex`, `x`/`y` in Prozent, `w` in Pixel (wird mit der Bildschirmgröße skaliert), `cls` (`sway`, `bob`), `r` (Drehung – bei Sprites mit eingebackenem Schatten 0 lassen), `pad`.
- Zimmer: Wände und zwei Sonnenlicht-Flächen werden in `scenery.gd` gezeichnet.
- Wald und Zoo nutzen teils noch aus dem Prototyp exportierte gezeichnete PNGs (`godot/art/scenery/`); Wald-Bäume, Wasserobjekte und Zimmer sind Blender-Renderings.

## Steam und Handy
- Steam: einmaliger Kaufpreis, alles enthalten. Steam-Spieler reagieren empfindlich auf In-App-Käufe.
- Handy: gratis, Käufe schalten nur **Inhalte** frei (Welten, Level-Pakete, Kosmetisches). Kein Bezahlen fürs Weiterkommen, keine Hinweise gegen Geld – passt nicht zum kuscheligen Ton.
- Alles Plattformabhängige läuft über `godot/scripts/platform.gd` (`is_world_unlocked`, Spielstand in `user://save.json`).
- Geplante Reihenfolge: Spiel inhaltlich fertig → Steam-Version → Handy-Version.
- Nötige Konten: Steam (100 $ pro Spiel), Google Play (25 $ einmalig), Apple (99 $/Jahr, iOS-Builds brauchen einen Mac).

## Zuletzt erledigt
- Godot-Port mit allen 4 Welten und 40 Leveln, Ziehen/Drehen, Wünsche, Gewinn-Anzeige, Levelauswahl, Spielstand.
- Eingerichtetes Zimmer (Boden, Möbel, Wände, Licht) und Hauptmenü mit Spielen/Weiterspielen, Level, Sprache, Beenden.
- Die Menü-Knöpfe wurden nur per Screenshot geprüft, nicht einzeln durchgeklickt.
