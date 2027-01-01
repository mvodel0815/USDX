#!/usr/bin/env bash
# Baut Programm-ZIP und Quellcode-ZIP nach dist/rampenlicht.
#   tools/paket.sh ORDNER_MIT_DEN_DLLS [fertige ultrastardx.exe]
# Das Modul HandyMikro liegt in handymikro/ und muss vorher gebaut sein: handymikro/bauen.sh alles
# Der Ordner ist ein entpacktes Programmpaket oder die offizielle Windows-Portable 2026.12.1.
# Uebernommen werden daraus nur die DLLs, alles andere stammt aus diesem Quellcode.
set -euo pipefail
VERSION=1.3.0
S=$(cd "$(dirname "$0")/.." && pwd)
DLL=$(cd "${1:?Ordner mit den DLLs angeben}" && pwd)
EXE=${2:+$(realpath "$2")}
HM=$S/handymikro
HV=$(sed -n 's/^const version = "\(.*\)"/\1/p' "$HM/helfer/main.go")
for f in "$HM/dist/handymikro.exe" "$HM/dist/handymikro-$HV.apk"; do [ -f "$f" ] || { echo "Fehlt: $f. Erst handymikro/bauen.sh alles ausführen."; exit 1; }; done
cd "$S"
python3 tools/funktionen.py
grep -q "Rampenlicht $VERSION'" src/base/UConfig.pas || { echo "Version in UConfig.pas passt nicht zu $VERSION"; exit 1; }
if [ -z "$EXE" ]; then tools/win64-cross/bauen.sh "$DLL"; EXE=$S/build/win64-cross/ultrastardx.exe; fi
Z=$S/dist/rampenlicht; N="UltraStar Rampenlicht $VERSION"
rm -rf "$Z"; mkdir -p "$Z/$N"
dateien() {
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then git -c core.quotePath=false ls-files -co --exclude-standard -- "$@"
  else find "$@" -type f | grep -vE '^(\./)?(build|dist/rampenlicht|handymikro/dist|handymikro/android/\.build)/|config-win\.inc$|__pycache__'; fi
}
dateien game | grep -vE '\.(sh|py|new)$' | while IFS= read -r f; do install -Dm644 "$f" "$Z/$N/${f#game/}"; done
install -m644 "$DLL"/*.dll "$Z/$N/"
install -m755 "$EXE" "$Z/$N/ultrastardx.exe"
install -m644 LICENSE COPYRIGHT.txt Version.md "$Z/$N/"
install -Dm644 docs/projekt/oberflaeche.md "$Z/$N/Bedienung.md"
# Modul HandyMikro: nur die drei fertigen Dateien, nie Einstellungen oder Signaturschluessel
H="$Z/$N/plugins/handymikro"
install -Dm755 "$HM/dist/handymikro.exe" "$H/handymikro.exe"
install -m644 "$HM/dist/handymikro-$HV.apk" "$H/handymikro.apk"
install -m644 "$HM/plugin/abgleich.wav" "$H/"
sed 's/\r$//; s/$/\r/' "$HM/HandyMikro-Firewall.cmd" > "$Z/$N/HandyMikro-Firewall.cmd"
mkdir -p "$Z/$N/songs"; printf 'Hier je Song einen Ordner ablegen.\r\n' > "$Z/$N/songs/Hinweis.txt"
(cd "$Z" && zip -q -9 -r "UltraStar-Rampenlicht-$VERSION.zip" "$N")
rm -rf "${Z:?}/$N"
ln -s "$S" "$Z/UltraStar-Rampenlicht-$VERSION-Quellcode"
# Der App-Schluessel gehoert wie in allen Projekten zum Quellcode-Paket (nicht oeffentlich weitergeben)
{ dateien .; [ ! -f handymikro/android/release.keystore ] || echo handymikro/android/release.keystore; } | sort -u | sed "s|^\./||; s|^|UltraStar-Rampenlicht-$VERSION-Quellcode/|" | (cd "$Z" && zip -q -9 "UltraStar-Rampenlicht-$VERSION-Quellcode.zip" -@)
rm "$Z/UltraStar-Rampenlicht-$VERSION-Quellcode"
ls -l "$Z"
