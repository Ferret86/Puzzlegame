# Snuggle Meadow – Godot-Projekt

Godot 4.4 (Standard-Version, kein .NET), 2D, Renderer „Kompatibilität“ – läuft so auf PC/Steam Deck und auf Handys.

## Öffnen
1. Godot 4.4 von https://godotengine.org herunterladen.
2. Im Projektmanager **Importieren** wählen und `godot/project.godot` aus diesem Repository öffnen.
3. Mit **F5** starten.

## Aufbau
| Ort | Inhalt |
|---|---|
| `data/worlds.json` | Welten und Level (Lösungsraster: Buchstabe = Tier, Großbuchstabe = Kopf, `#` = Busch; `tiles`: `s` Sonne, `w` Pfütze, `k` Kissen) |
| `data/species.json` | Tiere: Farben und Wünsche |
| `data/strings.json` | Texte (en, de) |
| `data/scenes.json` | Was in welcher Welt wo steht (x/y in Prozent, w in Pixel) |
| `art/` | Grafiken (Tierteile, Kacheln, Umgebung) |
| `scripts/game.gd` | Spielbildschirm: Regeln, Eingabe, Oberfläche |
| `scripts/piece.gd` | Ein Tier |
| `scripts/scenery.gd` | Die Umgebung |
| `scripts/data.gd` | Lädt die Daten, baut Tierkörper |
| `scripts/platform.gd` | Alles, was sich zwischen Steam und Handy unterscheidet (Freischaltungen, Spielstand) |

## Prüfen
`godot --headless --path godot -- --selftest` lädt und löst alle Level.
