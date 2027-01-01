# UltraStar Deluxe Rampenlicht

Eigenständige Fassung von UltraStar Deluxe mit neuer Oberfläche. Autor der Erweiterung: Matthias Vodel. Grundlage: UltraStar Deluxe 2026.12.1 des UltraStar-Deluxe-Teams, Lizenz GPL 2 oder neuer (LICENSE, COPYRIGHT.txt).

## Wegweiser

| Frage | Datei |
| --- | --- |
| Was kann die Oberfläche, wie ist sie aufgebaut? | docs/projekt/oberflaeche.md |
| Wie baue, teste und packe ich? | docs/projekt/bauen.md |
| Handys als Mikrofone: Aufbau, Bau, Schlüssel | docs/projekt/handymikro.md, docs/projekt/handymikro-pruefung.md |
| Wie übernehme ich neue Versionen des Originals? | docs/projekt/original.md |
| Was hat sich wann geändert? | Version.md |
| Woher stammen Bilder, Schriften und Klänge? | ASSETS.md |
| Allgemeine Entwicklerhinweise des Originals | DEVELOPMENT.md, COMPILING.md |

## Ordner

- `src`: Quelltext (Free Pascal). Eigene Teile: `src/shaders`, `*_Modern.inc`, `UMaterial`, `UPaint`, `UPhoto`, `UStage`, `UStatPaint`, `UMenuBackgroundStage`
- `game`: alles, was neben dem Programm liegt (Designs, Sprachen, Schriften, Klänge)
- `handymikro`: Modul für Handys als Mikrofone (Hilfsprogramm in Go, Weboberfläche, Android-App, Prüfstand)
- `tools`: Bauen, Shader, Funktionsprüfung, Paket

## Unterschiede zum Original außerhalb des Designs

- Voreinstellung: Design „Rampenlicht“, Sprache Deutsch, Texteffekt „Ball“
- Handys als Mikrofon über das Modul HandyMikro (Ordner `handymikro`), Takt je Spieler
- Videoformat und Erkennung schwarzer Balken gelten für alle Designs
- F1 bis F12 setzen in der Spielerauswahl Name und Gesicht, auch im Design „Modern“
- Partymodi „Balken halten“ und „Blind Balken halten“ enden auch bei Abbruch mit der Auswertung
