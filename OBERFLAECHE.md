# Neue Oberfläche

Das Programm zeichnet seine Oberfläche selbst: Glas mit Unschärfe und Lichtbrechung, runde Ecken, räumlich gekippte Cover, Bühne mit Lichtshow, Partikel, Siegerehrung. Bilddateien eines Skins sind dafür nicht nötig.

## Bedienung

- **Einschalten:** Optionen → Design → `Rampenlicht`. Alle anderen Designs sehen aus wie bisher.
- **Lichtfarben:** Skin `Buehnenlicht`, `Nordlicht` oder `Abendrot`. In der Songauswahl, beim Singen und bei der Siegerehrung übernimmt die Bühne die Farben des Covers.
- **Spielerauswahl:** Namen tippen, F1 bis F12 setzt einen Favoriten, Umschalt+F1 bis F12 speichert ihn. Pfeil runter führt zu Spielerzahl, Gesicht, Foto, Bild laden, Schwierigkeit und Farbe, noch einmal zu den Favoriten. Enter auf den Karten geht weiter.
- **Fotos:** per Webcam, Dateiauswahl oder durch Ziehen einer Bilddatei auf das Fenster. Sie liegen quadratisch zugeschnitten im Ordner `avatars`. Es gilt die Kamera aus Optionen → Webcam, sonst die erste gefundene.
- **Effekte abschalten:** Optionen → Erweitert → Singeffekte.

## Eigene Skins

Eine INI-Datei in `themes/Rampenlicht` genügt. Unter `[Textures]` ersetzt jeder Eintrag ein gezeichnetes Element durch ein Bild, unter `[Light]` setzen `Color1` bis `Color4` die Lichtfarben (`R G B`). Alles ohne Eintrag zeichnet das Programm.

## Aufbau

| Datei | Aufgabe |
| --- | --- |
| `src/shaders`, `tools/shader2pas.py` | Shader und ihre Übernahme in `shaders.inc` |
| `src/base/URenderer_Material.inc` | Anschluss an OpenGL 3 |
| `src/base/UMaterial.pas` | welches Element welche Oberfläche bekommt |
| `src/base/UStage.pas` | Bühne, Musikreaktion, Partikel |
| `src/base/UPaint.pas` | Zeichenbefehle für neue Ansichten |
| `src/base/UPhoto.pas` | Spielerfotos |
| `src/base/UDraw_Modern.inc` | Notenbahnen und Noten |
| `src/screens/UScreenName_Modern.inc`, `UScreenScore_Modern.inc` | Spielerauswahl, Siegerehrung |
| `game/themes/Rampenlicht.ini`, `game/resources/ui`, `game/fonts/Barlow` | Layout, Symbole, Schrift |

Tonerkennung, Zeitsteuerung, Punkte und Datenbank sind nicht verändert. Die Bühne liest nur das Spektrum der laufenden Musik mit. Fällt die Bildrate unter etwa 42 Bilder je Sekunde, rechnet sie sich gröber.

Testfassung mit simuliertem Gesang, nicht zum Spielen: `ZUSATZ=-dVORFUEHRUNG tools/win64-cross/bauen.sh …`

Symbole: Phosphor Icons (MIT). Schrift: Barlow (SIL Open Font License).
