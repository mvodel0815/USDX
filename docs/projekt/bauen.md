# Bauen, prüfen, packen

## Windows-Programm unter Linux bauen

Ubuntu 24.04 oder WSL unter Windows, dazu das entpackte Programmpaket dieser Version (liefert die DLLs):

    sudo apt install fpc fpc-source-3.2.2 binutils-mingw-w64-x86-64 python3 zip
    tools/win64-cross/bauen.sh PFAD/ZUM/PROGRAMMORDNER

Ergebnis: `build/win64-cross/ultrastardx.exe`. Sie ersetzt die EXE im Programmordner. Nach Änderungen in `game` die geänderten Dateien ebenfalls kopieren.

Direkt unter Windows, Linux oder macOS geht es auch auf dem Weg des Originals, siehe COMPILING.md.

## Paket

    tools/paket.sh PFAD/ZUM/PROGRAMMORDNER [fertige ultrastardx.exe]

Prüft die Funktionsliste, baut das Programm (ohne zweite Angabe) und legt Programm-ZIP und Quellcode-ZIP nach `dist/rampenlicht`. Persönliche Dateien (config.ini, Ultrastar.db, eigene Bilder, Songs, Protokolle) kommen nie hinein, weil das Paket nur aus `game`, den DLLs und der EXE entsteht.

Das Modul HandyMikro muss vorher gebaut sein: `handymikro/bauen.sh alles`, Voraussetzungen und Signaturschlüssel siehe handymikro.md. Ohne den Ordner `plugins/handymikro` läuft das Spiel wie gewohnt, Kachel und Knopf entfallen dann.

## Prüfen

- `python3 tools/funktionen.py`: sind alle Funktionen noch vorhanden?
- Ohne Mikrofon ansehen: `ZUSATZ=-dVORFUEHRUNG tools/win64-cross/bauen.sh …` baut eine Testfassung mit simuliertem Gesang. Nicht zum Spielen.
- Nach jeder Änderung an Ansichten: Hauptmenü, Songauswahl, Spielerauswahl, Singen mit und ohne Video, Siegerehrung, Bestenliste, Statistik ansehen, einmal auch im Design „Modern“.
- Handys: `handymikro/tests/pruefstand/telefon.py` stellt ein Handy nach (`--platz`, `--ms` für die Laufzeit).
