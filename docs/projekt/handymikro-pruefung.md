# HandyMikro: Prüfung

Pfade relativ zu `handymikro/`.

| Prüfung | Inhalt | Letzter Lauf |
| --- | --- | --- |
| `go test` in `helfer/` | Uhrabgleich, Tonstrom, Pegelautomatik, Zugriffsschutz, QR-Code | 01.01.2027 bestanden |
| `tests/pruefstand/oberflaeche.py` | Oberfläche in Chromium gegen das echte Hilfsprogramm: WebSocket, Ersatzweg, App-Ansicht, fünf Größen, hell und dunkel, Justage je Handy in beide Richtungen und nach erneutem Verbinden | 01.01.2027 bestanden |
| `tests/pruefstand/app_ton.py` | echte Klassen der App mit nachgestelltem Mikrofon: Aufnahmezeit 0,2 ms genau (mit Gerätezeitstempel), Suche, Ablehnung fremder Adressen | 01.01.2027 bestanden |
| `tests/pruefstand/telefon.py` | nachgestelltes Telefon mit Verzögerung, Schwankung und falsch gehender Uhr im laufenden Spiel | 31.12.2026: Funk 9.646, Telefon 9.492 Punkte |
| Windows-Fassung unter Wine | Spiel, Hilfsprogramm und zwei nachgestellte Telefone über ein ganzes Lied, Laufzeitmessung und Justage getrennt je Handy | 01.01.2027 bestanden |

Unter Wine fehlt ein Netzwerkbefehl, den Go beim Öffnen von UDP aufruft. Für den Wine-Lauf wurde das Hilfsprogramm deshalb mit einer Ausnahme an dieser Stelle gebaut, die ausgelieferte Datei enthält sie nicht.

## Noch nicht geprüft
- Version 1.2.0 auf echten Geräten (1.1.0 lief am 01.01.2027 auf einem Android-Telefon im Browser und als App gegen Windows)
- Safari auf dem iPhone: Der Ersatzweg ist nur in Chromium mit gesperrtem WebSocket nachgestellt.
