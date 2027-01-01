# Arbeitsregeln

- Zuerst PROJEKT.md lesen, dann das passende Kapitel in docs/projekt/.
- Oberfläche in Deutsch und Englisch, alle Texte über `game/languages`. Kommentare im Quelltext englisch, damit Änderungen ans offizielle Projekt zurückgehen können.
- Tonerkennung, Zeitsteuerung, Punkte und Datenbankstruktur nicht nebenbei ändern.
- Neue Ansichten stehen in den `*_Modern.inc`. Andere Designs dürfen sich durch Änderungen nicht verändern.
- Nach Änderungen an `src/shaders` immer `tools/shader2pas.py` ausführen.
- Keine Funktion entfällt ohne Freigabe. `tools/funktionen.py` prüft das vor jedem Paket.
- Modul `handymikro/`: nur die Go-Standardbibliothek, App ohne Gradle und Fremdbibliotheken, Weboberfläche ohne Bauschritt. Nur private Adressen zulassen, keine Klangverbesserer des Telefons einschalten. Nach Änderungen `handymikro/bauen.sh pruefen`.
- Dieses Repository ist öffentlich: `handymikro/android/release.keystore` nur mit ausdrücklicher Freigabe einchecken, nie ersetzen (docs/projekt/handymikro.md).
- Version anheben in `src/base/UConfig.pas`, `tools/paket.sh` und Version.md.
