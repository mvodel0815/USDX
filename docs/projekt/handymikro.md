# HandyMikro: Handys als Mikrofone

Das Modul liegt seit 1.3.0 vollständig in diesem Repository unter `handymikro/`. Bedienung: oberflaeche.md. Prüfungen: handymikro-pruefung.md. Entwicklungsschritte: `handymikro/Version.md`.

## Bauen
- `handymikro/bauen.sh alles` erzeugt Windows-Programm und App in `handymikro/dist`, `handymikro/bauen.sh pruefen` prüft beides. Danach `tools/paket.sh` und `handymikro/tests/pruefstand/paket.py PAKET.zip`.
- Version: `handymikro/helfer/main.go`, Historie zusätzlich in `handymikro/helfer/web/app.js` (`VERSIONEN`).
- **Signatur:** wie in den anderen App-Projekten. `handymikro/android/release.keystore` gehört zum Projekt und liegt im Quellcode-Paket bei, das Kennwort steht in `android/build.sh`, signiert wird automatisch. Im öffentlichen Repository fehlt die Datei (`.gitignore`), nach einem Klon aus dem Quellcode-Paket übernehmen.

## Entscheidungen
- Die Stimme wird nur gewertet, nicht über die Lautsprecher ausgegeben. Kein Bluetooth (Telefonqualität, wenige Verbindungen).
- Freie Platzwahl unter den am PC eingestellten Plätzen, auf P1 und P2 ersetzt das Handy das Funkmikrofon.
- Der Browser verbindet sich direkt mit dem PC (selbst ausgestelltes Zertifikat, einmal bestätigen).
- Aussehen wie Rampenlicht. Latenz und Pegel je Handy einzeln.

## Aufbau
Pfade relativ zu `handymikro/`.


| Teil | Ort | Aufgabe |
| --- | --- | --- |
| Hilfsprogramm (Go) | `helfer/` | nimmt Ton an, gleicht Uhren ab, reicht 48-kHz-Ton ans Spiel; das Spiel startet und beendet es |
| Oberfläche | `helfer/web/` | im Browser und in der App dieselben Dateien |
| Android-App (Java) | `android/` | Aufnahme ohne Klangbearbeitung, Versand per UDP, Suche nach dem PC |
| Andockstelle | `UHandyMikro.pas` im Spiel | liest Ton und Meldungen über Standardein- und -ausgabe |

## Zeitabgleich
1. Jedes Tonpaket trägt den Aufnahmezeitpunkt nach der Uhr des Telefons.
2. Das Hilfsprogramm fragt regelmäßig die Uhrzeit des Telefons ab und nutzt die Messung mit der kürzesten Laufzeit der letzten 30 s (Verfahren wie NTP).
3. Das Spiel wertet ein Telefon um den „Ausgleich“ später aus (Laufzeit plus Reserve, 50 bis 350 ms) und ordnet den Ton dabei seinem Aufnahmezeitpunkt zu. Die WLAN-Laufzeit verändert die Punkte dadurch nicht.
4. Es bleibt die Pufferzeit im Telefon. Die misst der Prüfton („Laufzeit messen“) gegen das Funkmikrofon, der Wert wird je Gerät gemerkt.
5. Dazu kommt die Justage von Hand (`justage`, ±300 ms), ebenfalls je Gerät. Versatz im Spiel = Ausgleich + Messwert (sonst Schätzung) + Justage. Eine neue Messung setzt die Justage auf 0.

Meldungen dazu: Telefon → Helfer `{"a":"justage","ms":n}`, Spiel → Helfer `justage⇥Platz⇥ms`, Helfer → Spiel als letztes Feld von `platz`.

## Pegelautomatik (`pegel.go`)
Ziel ist die Lautstärke der Funkmikrofone beim Singen (`funkpegel` vom Spiel, 80-%-Wert der letzten 30 s, wird gemerkt), sonst 0,45. Das Handy wird in Schritten bis 25 % je Sekunde nachgeführt (bis 70 %, wenn es weniger als halb so laut ist), −12 bis +24 dB. Gelernt wird nur im Lied und nur, wenn sich Gesang 10 dB vom Hintergrund abhebt. Der Hintergrund bleibt unter der Ansprechschwelle.

## Notenlaufband
Das Spiel schickt zu Liedbeginn alle Noten (`noten`, je Gesangsspur: Beginn ms, Länge ms, Ton, Art) und fünfmal je Sekunde die Stelle im Lied (`zeit`). Das Handy nimmt die Meldung mit der kürzesten Laufzeit als Maß. Gesungene Töne (`ton`) tragen die Zeit ihres Takts und erscheinen deshalb um den Ausgleich links der Mitte.

## Plätze
`anzahl` vom Spiel legt fest, welche Plätze es gibt. Fällt ein Platz weg, verliert das Handy ihn und bekommt ihn zurück, sobald es ihn wieder gibt (Partyrunden).

## Anschlüsse
- 8050 TCP: Umleitung, App-Verbindung, App-Datei, Einstellungen (nur vom PC selbst)
- 8050 UDP: Ton der App, Uhrabgleich, Suche
- 8051 TCP: Weboberfläche mit Zertifikat
- Ist 8050 belegt, folgen 8052, 8054 bis 8068.

## Sicherheit
- Nur private Adressen, Aufruf nur über IP-Adresse (gegen DNS-Rebinding), Prüfung der Herkunft bei WebSocket und POST.
- Je Verbindung eine zufällige Kennung, optional PIN mit Sperre nach zehn Fehlversuchen.
- Der Ton wird nicht gespeichert. Gemerkt werden je Telefon Name, Gesicht, Platz, Empfindlichkeit, Abgleich und Justage in `plugins/handymikro/data`.
- Der Ton der App geht unverschlüsselt durchs Heimnetz, der des Browsers verschlüsselt.

## Wartung
Fehler stehen in `plugins/handymikro/data/handymikro.log`. Ordner `data` löschen setzt Geräte, Abgleich und Zertifikat zurück.
