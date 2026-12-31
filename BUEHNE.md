# Design „Bühne“ und Handys als Mikrofon

Eigene Erweiterung von UltraStar Deluxe im Zweig `handymikro`. Enthalten sind auch die Zweige `spielervorlagen` und `buehne-glas-master` (Design „Rampenlicht“, siehe `OBERFLAECHE.md`).

## Bedienung

- **Design:** Wer bisher „Modern“ oder „Deluxe“ nutzt, sieht nach dem Update einmalig „Bühne“. Wechsel jederzeit unter Optionen → Design, dort stehen auch die Hintergründe `Bühne`, `Welle` und `Fächer`.
- **Handys:** Kachel „Handys“ im Hauptmenü oder Strg+H in Hauptmenü, Spieler- und Songauswahl. Die Anzeige zeigt QR-Code, Adresse und die sechs Plätze.
- **Laufzeit messen:** Alle Mikrofone und Telefone nebeneinander legen, Ton an, Eingabetaste in der Handy-Anzeige. Das Ergebnis wird je Telefon gemerkt.
- **Effekte abschalten:** Optionen → Erweitert → Singeffekte.

## Aufbau

| Datei | Aufgabe |
| --- | --- |
| `src/buehne/UGlas.pas`, `UGlasShader.pas` | Grafikkern: Glas, Schatten, Notenröhren, Schrift, Partikel (OpenGL 3) |
| `src/buehne/UBuehne.pas` | Farben, Hintergrund, wiederkehrende Bausteine, Übersetzung der alten Menüelemente |
| `src/buehne/UBuehneMenue.pas`, `UBuehneLieder.pas` | Hauptmenü, Liedring mit Ordnerstapeln |
| `src/buehne/UBuehneSingen.pas`, `UBuehneErgebnis.pas` | Singbildschirm, Ergebnis, Highscore |
| `src/base/UHandyMikro.pas` | Andockstelle für das Hilfsprogramm in `plugins/handymikro` |
| `src/screens/UHandyAnzeige.pas` | Handy-Anzeige und Laufzeitmessung |
| `tools/buehne_theme.py` | erzeugt `game/themes/Buehne.ini` aus `Modern.ini`; Änderungen nur dort eintragen |

Tonerkennung und Punkte sind nicht verändert. `UBeatTimer` rechnet zusätzlich den Versatz des Telefons ein, sonst bleibt die Zeitsteuerung gleich.

Die Quellen des Hilfsprogramms, der Weboberfläche und der Android-App liegen in einem eigenen, privaten Repository `handymikro`, weil der Signaturschlüssel der App dort dazugehört. Ohne den Ordner `plugins/handymikro` läuft das Spiel wie gewohnt, die Kachel „Handys“ meldet dann den fehlenden Ordner.

## Windows-EXE bauen

Wie in `SPIELERVORLAGEN.md` beschrieben: `tools/win64-cross/bauen.sh PFAD/ZUR/PORTABLE`.
