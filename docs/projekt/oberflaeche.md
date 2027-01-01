# Neue Oberfläche

Das Programm zeichnet seine Oberfläche selbst: Glas mit Unschärfe und Lichtbrechung, runde Ecken, räumlich gekippte Cover, Bühne mit Lichtshow, Partikel, Siegerehrung. Bilddateien eines Skins sind dafür nicht nötig.

## Bedienung

- **Einschalten:** ist voreingestellt, sonst Optionen → Design → `Rampenlicht`. Alle anderen Designs sehen aus wie bisher.
- **Lichtfarben:** Skin `Buehnenlicht`, `Nordlicht` oder `Abendrot`. In der Songauswahl, beim Singen und bei der Siegerehrung übernimmt die Bühne die Farben des Covers.
- **Menüs:** Die Pfeiltasten folgen der Anordnung auf dem Bildschirm.
- **Spielerauswahl:** Links und rechts wechselt den Spieler, F1 bis F12 setzt für ihn einen Spieler der Liste ein, Umschalt+F-Taste speichert ihn dort. Steht der Spieler schon auf einer anderen Karte, tauschen beide. Die Schwierigkeit steht unter jeder Karte: Klick darauf, Bild auf/ab für den gewählten Spieler oder Pfeil runter und dann Enter beziehungsweise 1 bis 6 für Spieler 1 bis 6. Weiter nach unten geht es über Spielerzahl, Gesicht, Foto, Bild und Farbe zur Spielerliste und zu „Weiter“.
- **Spielerliste:** beliebig viele Spieler, die ersten zwölf liegen auf F1 bis F12. Das Plus am Anfang oder Einfg nimmt einen neuen auf, E oder der Stift bearbeitet Name, Bild und Taste, Entf löscht nach Rückfrage. Ergebnisse in der Statistik bleiben davon unberührt. Gespeichert wird in der config.ini, ab Platz 13 im Abschnitt `[PlayerList]`.
- **Songauswahl:** beste fünf Sänger (jeder einmal), Durchschnitt, Anzahl der Sänger und Auftritte für die Schwierigkeit des ersten Spielers. Solo- und Duettergebnisse zählen gemeinsam. Abschalten: Optionen → Spiel → Punktzahl anzeigen.
- **Songordner:** Liegen die Songs in mehreren Ordnern unter dem Songverzeichnis, erscheint vor Singen, Party und Jukebox eine Ordnerauswahl. Suche, Zufall und Kategorien beziehen sich dann nur auf diesen Ordner. Esc in der Songauswahl führt zurück zu den Ordnern. Liegt jeder Song in einem eigenen Ordner direkt im Songverzeichnis, entfällt die Auswahl. Abschalten: Optionen → Spiel → Ordnerauswahl.
- **Zufälliger Startsong:** Optionen → Erweitert. Die Songauswahl beginnt dann mit einem zufälligen Song, nach dem Singen bleibt der gesungene gewählt.
- **Mikrofon getrennt:** Fällt beim Singen ein Mikrofon aus, steht der betroffene Spieler oben im Bild. Das Programm verbindet es von selbst wieder, der Song läuft weiter.
- **Handys als Mikrofon:** Einmalig `HandyMikro-Firewall.cmd` im Spielordner ausführen, das WLAN muss in Windows als privates Netzwerk eingestellt sein. Dann im Hauptmenü die Kachel „Handys“ neben der Jukebox, in der Spielerauswahl „Handys“ oder Strg+H öffnen und den QR-Code scannen. Im Browser die Zertifikatswarnung beim ersten Mal bestätigen und das Mikrofon erlauben, auf Android-Geräten bietet die Seite die App mit kürzerer Verzögerung an. Platz und Name wählen, „Mitsingen“. Wählbar sind nur die Plätze, die am PC unter „Wer singt?“ eingestellt sind. Am Handy öffnet Tippen auf Gesicht oder Platz die Auswahl wieder.
- **Laufzeit je Handy:** Alle Mikrofone nebeneinander legen und in der Handy-Anzeige „Laufzeit messen“ drücken, jedes Handy erhält seinen eigenen Wert. Nachstellen von Hand: im Spiel mit Pfeil hoch/runter das Handy wählen und mit links/rechts (oder − und + auf der Karte) um 5 ms ändern, am Handy über das Zahnrad, auch während des Songs. Vom Zahnrad aus lässt sich auch die Messung starten, sie gilt dann nur für dieses Handy. Kommen die Töne zu spät, den Wert erhöhen. Der Wert bleibt je Gerät gespeichert, eine neue Messung setzt die Handeinstellung auf 0.
- **Was welcher Wert ausgleicht:** Die Messung gleicht jedes Handy an die Funkmikrofone an. Der gemeinsame Rest (Lautsprecher, Funkstrecke) steht in Optionen → Spiel → Mikrophon Verz. und gilt für alle.
- **Pegel der Handys:** „Auto“ am Handy gleicht die Lautstärke beim Singen an die Funkmikrofone an. Außerhalb eines Songs stellt ein Tipp darauf nach 5 s Gesang sofort ein. − und + stellen in Schritten von 2 dB von Hand ein und schalten Auto ab.
- **Einstellungen der Handys:** `http://localhost:8050/einstellungen` am PC, mit PIN, Anschluss, Export und Import.
- **Schwierigkeit in der Songauswahl:** Taste L oder ein Klick auf den Knopf wechselt Einfach, Mittel und Schwierig für alle Spieler, die Bestenliste wechselt mit. Gibt es Ergebnisse nur in einer anderen Stufe, stehen sie mit Bestwert da; ein Klick darauf stellt diese Stufe ein. In Party und Medley gibt es den Knopf nicht.
- **Singen:** offene Noten sind dunkel mit farbigem Rand, getroffene leuchten in der Spielerfarbe, danebengesungene sind grau. Goldene Noten bleiben gold.
- **Songtext:** Die Textfläche erscheint 10 Sekunden vor dem Einsatz und verschwindet in Pausen ab 16 Sekunden. 5 Sekunden vor dem Einsatz läuft ein Lichtschweif von links zum Text und färbt ihn dann Silbe für Silbe ein (Texteffekt „Ball“ mit Smiley, „Gleiten“ ohne). Schrift ist wie im ganzen Spiel Montserrat, solange in den Textoptionen die Standardschrift `Noto Sans` eingestellt ist; Barlow bleibt dort wählbar.
- **Video:** Optionen → Grafik → Videoformat. „Automatik“ füllt den Bildschirm, solange mindestens 72 % des Bildes sichtbar bleiben, und schneidet eingebrannte schwarze Balken nach etwa zwei Sekunden weg. Quadratische Cover und Hochkantvideos bleiben ganz und stehen vor ihrem unscharfen Abbild. „Ganzes Bild“ beschneidet nichts. Beim Singen schaltet A bis zum nächsten Neuaufbau durch die drei Formate.
- **Verzögerung:** Optionen → Spiel → Mikrophon Verz. Sie gleicht den Weg des Tons über Verstärker, Lautsprecher und Funkmikrofon aus. Werden kurze Noten zu spät getroffen, den Wert erhöhen, sonst senken. Das alte Spiel (r9.22) rechnete 120 ms fest plus den eingestellten Wert.
- **Bestenliste nach dem Song:** Siegertreppe mit Gesichtern und Medaillen, weitere Plätze als Liste (Pfeil hoch/runter: 5 bis 20 Einträge, links/rechts: Schwierigkeit). „NEU“ markiert die gerade gesungenen Ergebnisse.
- **Statistiken:** Übersicht mit Kennzahlen, bei den besten Sängern auch Lieder (jedes einmal gezählt), Auftritte und Bestwert. Sortiert wird nach dem Durchschnitt aller Auftritte.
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
| `src/screens/UScreenName_Modern.inc`, `UScreenSong_Modern.inc`, `UScreenScore_Modern.inc`, `UScreenHighScores_Modern.inc` | Spielerauswahl, Songauswahl, Siegerehrung, Bestenliste |
| `src/screens/UStatPaint.pas` | Kacheln und Zeilen der Statistiken |
| `src/media/UVideo.pas` (`SearchBars`, `FitVideo`) | Balkensuche und Videoformat |
| `src/base/UHandyMikro.pas`, `src/screens/UHandyAnzeige.pas` | Andockstelle für das Modul HandyMikro, Anzeige mit QR-Code und Laufzeitmessung |
| `TMenu.Steer` in `src/menu/UMenu.pas` | Pfeiltasten nach Lage |
| `game/themes/Rampenlicht.ini`, `game/resources/ui`, `game/fonts/Barlow`, `game/fonts/Montserrat` | Layout, Symbole, Schrift |

Tonerkennung, Punkteberechnung und das Speichern der Ergebnisse sind nicht verändert. Die Zeitsteuerung führt den Takt je Spieler (`CurrentBeatP` in `UBeatTimer.pas`), für lokale Mikrofone mit demselben Wert wie im Original, für Handys um deren Laufzeit versetzt; an der Datenbank sind nur Leseabfragen erweitert (Bestenliste, Statistik). Die Bühne liest nur das Spektrum der laufenden Musik mit. Fällt die Bildrate unter etwa 42 Bilder je Sekunde, rechnet sie sich gröber.

Symbole: Phosphor Icons (MIT). Schriften: Barlow und Montserrat (beide SIL Open Font License).
