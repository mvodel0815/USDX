"""Erzeugt src/config-win.inc aus src/config.inc.in.

Die Versionen gehoeren zu den DLLs der offiziellen Windows-Portable 2026.12.1.
Bei einer neuen Spielversion mit den DLL-Versionen dort abgleichen.
"""
import re
from pathlib import Path

SRC = Path(__file__).resolve().parents[2] / 'src'
VERSION = (SRC.parent / 'VERSION').read_text().strip()
V = dict(
    PACKAGE_STRING='UltraStar Deluxe ' + VERSION, configure_input='tools/win64-cross/config-win.py',
    lua_LIB_NAME='lua55', lua_VERSION_INT='5005001', lua_VERSION_RELEASE='1', lua_VERSION_MINOR='5',
    lua_VERSION_MAJOR='5', lua_VERSION='5.5.1', LUA_INTEGER_BITS='64',
    sdl2_VERSION_MAJOR='2', sdl2_VERSION_MINOR='32', sdl2_VERSION_RELEASE='10', sdl2_VERSION_INT='2032010',
    DEFINE_HAVE_FFMPEG='DEFINE', FFMPEG_VERSION_MAJOR='9', FFMPEG_VERSION_MINOR='0', FFMPEG_VERSION_INT='9000002',
    DEFINE_HAVE_PROJECTM='DEFINE', libprojectM_VERSION_MAJOR='4', libprojectM_VERSION_MINOR='1',
    libprojectM_VERSION_RELEASE='6', libprojectM_VERSION_INT='4001006',
    DEFINE_USE_OPENCV_CWRAPPER='DEFINE')
for name, major in dict(avcodec=63, avformat=63, avutil=61, swscale=10, swresample=7).items():
    V[f'lib{name}_VERSION_MAJOR'] = str(major)
    V[f'lib{name}_VERSION_MINOR'] = '1'
    V[f'lib{name}_VERSION_RELEASE'] = '102'


def wert(m):
    k = m[1]
    if k in V:
        return V[k]
    if k.startswith('DEFINE_'):
        return 'UNDEF'          # nicht verwendete Bibliothek
    if k.startswith(('portaudio', 'porttime')):
        return '0'
    raise SystemExit('Unbekannter Platzhalter in config.inc.in: ' + k)


text = (SRC / 'config.inc.in').read_text(encoding='utf-8')
(SRC / 'config-win.inc').write_text(re.sub(r'@(\w+)@', wert, text), encoding='utf-8')
