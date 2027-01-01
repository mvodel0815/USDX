# Versionen

## Rampenlicht 1.1.0 – 01.01.2027

Drei Vorschläge aus dem offiziellen Projekt übernommen und an Rampenlicht angepasst.

**Mikrofone** (#1475, Autor Thallion)
- Ein Mikrofon, das beim Singen kurz ausfällt, wird ohne Neustart wieder verbunden
- Hinweis beim Singen, welcher Spieler gerade ohne Mikrofon ist und wann es wieder da ist
- Ein nach dem Programmstart eingestecktes Mikrofon wird beim nächsten Song gefunden
- Anpassung: Aufnahmepuffer bleibt bei 20 ms, kein falscher Hinweis beim nächsten Song, keine Punkte durch den letzten Ton eines getrennten Mikrofons

**Songordner** (#1556 mit Nachtrag 04fc1649, Autor Gacek56)
- Auswahl eines Ordners vor Singen, Party und Jukebox, abschaltbar unter Optionen → Spiel → Ordnerauswahl
- Anpassung: erscheint nur, wenn die Ordner Songs wirklich gruppieren, nicht bei einem Ordner je Song

**Zufälliger Startsong** (#1572, Autor Oskar Lundvall)
- Songauswahl beginnt mit einem zufälligen Song, einschaltbar unter Optionen → Erweitert
- Anpassung: gilt auch nach der Wahl eines Songordners

## Rampenlicht 1.0.0 – 01.01.2027

Erste eigenständige Ausgabe, Grundlage UltraStar Deluxe 2026.12.1. Autor: Matthias Vodel.

**Oberfläche**
- Design „Rampenlicht“ mit den Skins Buehnenlicht, Nordlicht und Abendrot, vollständig im Programm gezeichnet
- Lichtshow, die auf die Musik reagiert und die Farben des Covers übernimmt
- Schrift Montserrat, Pfeiltasten folgen der Anordnung auf dem Bildschirm

**Spielerauswahl**
- Karten je Spieler, Schwierigkeit direkt darunter
- Spielerliste mit beliebig vielen Spielern, F1 bis F12 als Schnellwahl
- Spielerfotos per Webcam, Dateiauswahl oder Ziehen auf das Fenster

**Songauswahl**
- Beste fünf Sänger, Durchschnitt, Anzahl der Sänger und Auftritte
- Schwierigkeit mit Taste L umschalten

**Singen**
- Neue Notenbahnen mit klarem Unterschied zwischen offen, getroffen und verfehlt
- Textfläche nur rund um den Gesang, Lichtschweif vor dem Einsatz, Smiley
- Video randlos mit Erkennung schwarzer Balken, Taste A wechselt das Format

**Auswertung**
- Siegerehrung, Bestenliste als Siegertreppe, neue Statistikseiten

**Korrektur**
- Hänger bei Esc in „Balken halten“ und „Blind Balken halten“ (Lösung des Originals, #1574, Autor basisbit)
