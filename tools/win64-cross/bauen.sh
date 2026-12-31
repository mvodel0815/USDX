#!/usr/bin/env bash
# Baut unter Ubuntu 24.04 eine ultrastardx.exe fuer Windows (64 Bit).
#   sudo apt install fpc fpc-source-3.2.2 binutils-mingw-w64-x86-64 python3
#   tools/win64-cross/bauen.sh ORDNER_DER_WINDOWS_PORTABLE [BAUORDNER]
# Aus der entpackten offiziellen Portable werden nur DLLs zum Binden gelesen.
set -euo pipefail
export LC_ALL=C
S=$(cd "$(dirname "$0")/../.." && pwd)
DLL=$(cd "${1:?Ordner der entpackten offiziellen Windows-Portable angeben}" && pwd)
B=${2:-$S/build/win64-cross}
F=${FPCSRC:-/usr/share/fpcsrc/3.2.2}
FPC=${PPC:-/usr/bin/ppcx64}
rm -rf "$B/obj"   # sonst nimmt der Compiler veraltete Units
mkdir -p "$B/rtl" "$B/obj"
B=$(cd "$B" && pwd); U=$B/rtl; R=$F/rtl

# 1. Laufzeitbibliothek fuer Windows (nur beim ersten Mal)
if [ ! -f "$U/fertig" ]; then
  P=("$FPC" -n -Twin64 -Px86_64 -O2 -Ur -Xs- -dx86_64 -dFPC_USE_WIN64_SEH "-FU$U" "-FE$U" -v0e)
  for d in inc x86_64 win win/wininc win64 objpas/sysutils objpas/classes objpas charmaps; do P+=("-Fi$R/$d"); done
  P+=("-Fu$U"); for d in win inc x86_64 objpas objpas/sysutils charmaps; do P+=("-Fu$R/$d"); done
  cd "$R/win64"
  "${P[@]}" -Us -Sg system.pp
  for f in ../inc/uuchar.pp ../objpas/objpas.pp ../inc/iso7185.pp ../inc/macpas.pp ../inc/strings.pp ../win/sysinit.pp sysinit.pp \
           ../inc/fpintres.pp ../inc/exeinfo.pp ../inc/lineinfo.pp ../inc/lnfodwrf.pp ../inc/heaptrc.pp; do
    if [ -f "$f" ]; then "${P[@]}" "$f"; fi
  done
  "${P[@]}" buildrtl.pp
  touch "$U/fertig"
fi

# 2. Spiel
python3 "$S/tools/win64-cross/config-win.py"
Q=()
for p in rtl-objpas rtl-generics rtl-console rtl-extra fcl-base fcl-xml fcl-json fcl-image fcl-process fcl-registry fcl-db fcl-net \
         fcl-async fcl-res hash paszlib pasjpeg regexpr winunits-base winunits-jedi opengl sqlite zlib chm; do
  for d in "" /win /winall /inc; do
    if [ -d "$F/packages/$p/src$d" ]; then Q+=("-Fu$F/packages/$p/src$d" "-Fi$F/packages/$p/src$d"); fi
  done
done
cd "$S/src"
"$FPC" -n -Twin64 -Px86_64 -Si -Sg- -Sc- -v0e -Ciro -gl -Xs- -O2 -OoNOSTACKFRAME -WG "-Fu$U" "${Q[@]}" "-Fi$R/objpas" "-Fi$R/inc" \
  -Fu. "-FU$B/obj" "-Fl$DLL" "-FE$B" "-o$B/ultrastardx.exe" ${ZUSATZ:-} ultrastardx.dpr
ls -l "$B/ultrastardx.exe"
