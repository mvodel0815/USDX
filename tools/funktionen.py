#!/usr/bin/env python3
"""Prueft vor jedem Paket, dass keine Funktion verloren gegangen ist.

Jede Zeile in tools/funktionen.txt: Funktion | Datei | Text, der darin stehen muss.
Entfaellt etwas mit Absicht, die Zeile nach freigegebener Ruecksprache loeschen und
den Wegfall in Version.md nennen.
"""
import sys
from pathlib import Path

WURZEL = Path(__file__).resolve().parent.parent
fehlt = zahl = 0
for zeile in (WURZEL / 'tools/funktionen.txt').read_text(encoding='utf-8').splitlines():
    if not zeile.strip() or zeile.startswith('#'):
        continue
    name, datei, text = (t.strip() for t in zeile.split('|', 2))
    zahl += 1
    pfad = WURZEL / datei
    if not pfad.is_file() or text not in pfad.read_text(encoding='utf-8', errors='replace'):
        print('FEHLT:', name, '(' + datei + ')')
        fehlt += 1
print(f'{zahl - fehlt} von {zahl} Funktionen vorhanden')
sys.exit(fehlt > 0)
