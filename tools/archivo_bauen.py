"""Baut die Schnitte der Schrift Archivo (SIL Open Font License) für die Bühnen-Oberfläche.
Aufruf: python archivo_bauen.py <Ordner mit den woff2-Dateien von @fontsource-variable/archivo> <Zielordner>
Es entstehen feste Schnitte (Breite 112), Latein und erweitertes Latein in einer Datei. Die Paarabstände werden
zusätzlich als klassische kern-Tabelle abgelegt, weil FreeType nur diese auswertet."""
import sys, os, tempfile
from fontTools.ttLib import TTFont, newTable
from fontTools.ttLib.tables._k_e_r_n import KernTable_format_0
from fontTools.varLib import instancer
from fontTools.merge import Merger
quelle, ziel = sys.argv[1:3]
def paare(f, zeichen):
    """liest die waagerechten Paarabstände aus GPOS"""
    aus = {}; gp = f['GPOS'].table if 'GPOS' in f else None
    if not gp: return aus
    idx = {i for r in gp.FeatureList.FeatureRecord if r.FeatureTag == 'kern' for i in r.Feature.LookupListIndex}
    for i in sorted(idx):
        for st in gp.LookupList.Lookup[i].SubTable:
            if st.LookupType == 9: st = st.ExtSubTable
            if st.LookupType != 2: continue
            abdeckung = [g for g in st.Coverage.glyphs if g in zeichen]
            for g in abdeckung:
                if st.Format == 1:
                    for r in st.PairSet[st.Coverage.glyphs.index(g)].PairValueRecord:
                        if r.SecondGlyph in zeichen and r.Value1 and getattr(r.Value1, 'XAdvance', 0): aus.setdefault((g, r.SecondGlyph), r.Value1.XAdvance)
                else:
                    k1 = st.ClassDef1.classDefs.get(g, 0)
                    for h in zeichen:
                        r = st.Class1Record[k1].Class2Record[st.ClassDef2.classDefs.get(h, 0)]
                        v = getattr(r.Value1, 'XAdvance', 0) if r.Value1 else 0
                        if v: aus.setdefault((g, h), v)
    return aus
for name, gewicht in (('Archivo-Fett', 720), ('Archivo-Mittel', 560)):
    teile = []; kern = {}
    for satz in ('latin', 'latin-ext'):
        f = instancer.instantiateVariableFont(TTFont(os.path.join(quelle, f'archivo-{satz}-standard-normal.woff2')), {'wght': gewicht, 'wdth': 112}); f.flavor = None
        cm = f.getBestCmap(); buchst = {cm[c] for c in cm if c < 0x180 and (chr(c).isalnum() or chr(c) in '.,-!?\'’"“”„()&')}
        if satz == 'latin': kern = {(a, b): v for (a, b), v in paare(f, buchst).items() if abs(v) >= 8}; cml = {v: k for k, v in cm.items()}
        for t in ('GPOS', 'GSUB', 'GDEF'):
            if t in f: del f[t]
        p = os.path.join(tempfile.mkdtemp(), satz + '.ttf'); f.save(p); teile.append(p)
    m = Merger().merge(teile); cm = m.getBestCmap(); k = KernTable_format_0(); k.version = 0; k.coverage = 1; k.apple = False
    alle = sorted(kern.items(), key=lambda e: -abs(e[1]))[:9000]
    k.kernTable = {(cm[cml[a]], cm[cml[b]]): v for (a, b), v in alle if a in cml and b in cml}
    m['kern'] = newTable('kern'); m['kern'].version = 0; m['kern'].kernTables = [k]
    for r in m['name'].names:
        if r.nameID in (1, 16): r.string = 'Archivo'
        if r.nameID in (2, 17): r.string = name.split('-')[1]
        if r.nameID in (4, 6): r.string = name
    m.save(os.path.join(ziel, name + '.ttf')); print(name, len(cm), 'Zeichen,', len(k.kernTable), 'Paare')
