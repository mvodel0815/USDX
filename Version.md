# Versionen

## Rampenlicht 1.3.0 – 01.01.2027

Handys nach dem ersten Praxistest überarbeitet (Modul HandyMikro 1.2.0).

**Spiel**
- Kachel „Handys“ steht im Hauptmenü neben der Jukebox, mit Zahl der verbundenen Handys
- Die Spielerzahl bestimmt allein der PC. Ein Handy legt keine Spieler mehr an, freigegeben sind nur die eingestellten Plätze.
- Laufzeitmessung lässt sich am Handy starten und gilt dann nur für dieses Handy

**Handy**
- Empfangsbalken oben, Zahnrad mit Latenz und Verbindung, App-Download neben dem Hell/Dunkel-Schalter
- Noten laufen von rechts auf die Mitte zu, der Strich zeigt den Abtastzeitpunkt, goldene Noten sind gold
- Auto-Knopf am Pegel: gleicht die Lautstärke beim Singen an die Funkmikrofone an
- Tippen auf Gesicht oder Platz öffnet die Auswahl, die Zurück-Taste führt wieder zum Singen
- Quellcode des Moduls liegt jetzt im Ordner `handymikro` dieses Repositorys
- Entfallen: Knopf „Platz ändern“ (ersetzt durch Tippen auf Gesicht oder Platz), Textzeile „Laufzeit justieren“ (jetzt hinter dem Zahnrad)

## Rampenlicht 1.2.0 – 01.01.2027

Modul HandyMikro eingebaut: Handys singen als Mikrofon mit, auch gemischt mit Funkmikrofonen.

**Handys**
- Bis zu sechs Handys auf den Plätzen P1 bis P6, im Browser oder mit der Android-App
- Anzeige mit QR-Code und allen Plätzen über die Kachel „Mit dem Handy mitsingen“ im Hauptmenü, „Handys“ in der Spielerauswahl oder Strg+H
- Name und Gesicht aus der Spielerliste, Punkte und Notenanzeige am Handy
- Spiel, Browserseite und App im Aussehen von Rampenlicht

**Laufzeit je Handy**
- Jedes Handy hat seinen eigenen Ausgleich, der für dieses Gerät gespeichert bleibt
- Automatisch gemessen mit „Laufzeit messen“, von Hand in Schritten von 5 ms am Handy oder in der Anzeige des Spiels

**Wertung**
- Jeder Spieler hat seinen eigenen Takt, damit ein Handy später ausgewertet werden kann als ein Funkmikrofon. Ohne Handy rechnet das Spiel wie zuvor.
- Wer mit dem Handy singt, bekommt keinen Hinweis auf ein fehlendes Funkmikrofon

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
