# Zweig `spielervorlagen`

Eigene Erweiterung von UltraStar Deluxe, Grundlage ist der Tag `v2026.12.1`.

## Was sich ändert

- F1 bis F12 wirken in der ganzen Spielerauswahl, setzen Name und Gesicht und springen zum nächsten Spieler.
- Die Vorlagen stehen mit Gesicht links und rechts im Bild und lassen sich anklicken.
- Ist der gewählte Spieler schon auf einem anderen Platz, tauschen beide die Plätze.
- Umschalt+F-Taste speichert den aktuellen Spieler als Vorlage. Ein geändertes Gesicht wird beim Weitergehen mit Enter übernommen.
- Die Farbe gehört weiterhin zum Platz, nicht zur Vorlage.

Geändert sind `src/screens/UScreenName.pas` und `src/base/UIni.pas`. Die Gesichter stehen in der `config.ini` im Abschnitt `[NameTemplateAvatar]`.

## Windows-EXE bauen

Unter Ubuntu 24.04, mit der entpackten offiziellen Windows-Portable derselben Version:

    sudo apt install fpc fpc-source-3.2.2 binutils-mingw-w64-x86-64 python3
    tools/win64-cross/bauen.sh PFAD/ZUR/PORTABLE

Ergebnis: `build/win64-cross/ultrastardx.exe`, damit die EXE der Portable ersetzen.

## Neue Version des Originals übernehmen

1. Auf GitHub im Zweig `master` auf „Sync fork“ klicken. `master` bleibt unverändert, eigene Arbeit gehört in eigene Zweige.
2. `git fetch --all --tags`, dann `git switch spielervorlagen` und `git merge origin/master`.
3. Versionen in `tools/win64-cross/config-win.py` mit den DLLs der neuen Portable abgleichen und neu bauen.
