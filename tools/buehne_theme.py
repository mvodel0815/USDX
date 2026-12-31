"""Erzeugt game/themes/Buehne.ini: übernimmt Abschnitte aus Modern.ini und ändert nur die unten genannten Werte.
Das Spiel ersetzt beim Ableiten von Themes immer ganze Abschnitte, deshalb stehen sie in der Zieldatei vollständig.
Aufruf im Hauptordner: python3 tools/buehne_theme.py"""
import re, collections
AENDERN = {
    'DefaultBar1': dict(Reflection=0), 'DefaultBar2': dict(Reflection=0),
    'DefaultTextWhereAmI': dict(X=62, Y=551, Align=0, Size=17, Color='GrayLight'),
    'DefaultLegendStatic': dict(Reflection=0), 'DefaultLegendText': dict(Y=550, Size=19, Color='White', Reflection=0),
    'DefaultFadeButton': dict(Reflection=0, SelectH=50),
    'OptionsButtonGame': dict(SelectH=50),
    'OptionsTextDescription': dict(Y=131, Size=26), 'EditTextDescription': dict(Y=201, Size=26),
    # Statistik und Über: eine Tafel mit Rand um den Text
    'StatMainStatic7': dict(X=26, Y=100, W=548, H=350), 'StatDetailStatic7': dict(X=26, Y=96, W=548, H=424), 'AboutMainStatic7': dict(X=26, Y=100, W=548, H=424),
    'StatDetailTextPage': dict(Y=104, Color='White'),
    # Songmenü und Suche: mittige Tafel mit größeren Zeilen
    'SongMenuBackground': dict(Alpha=0.45), 'SongMenuStatic1': dict(X=250, Y=120, W=300, H=290), 'SongMenuStatic2': dict(X=274, Y=140),
    'SongMenuTextMenu': dict(X=306, Y=134, Color='White', Size=34),
    'SongMenuButton1': dict(X=274, Y=190, W=252, H=33), 'SongMenuButton1Text1': dict(X=14, Y=4),
    'SongMenuSelectSlide1': dict(X=274, Y=190, H=33, SBGW=252),
    'SongMenuButton2': dict(Y=232), 'SongMenuSelectSlide2': dict(Y=232), 'SongMenuButton3': dict(Y=274), 'SongMenuSelectSlide3': dict(Y=274),
    'SongMenuButton4': dict(Y=316), 'SongMenuButton5': dict(Y=358),
    'SongJumptoBackground': dict(Alpha=0.4), 'SongJumptoStatic1': dict(X=225, Y=30, W=350, H=176), 'SongJumptoStatic2': dict(X=246, Y=48),
    'SongJumptoText1': dict(X=278, Y=42, Color='White', Size=32), 'SongJumptoSelectSlideType': dict(X=246, Y=84, H=32, SBGW=308),
    'SongJumptoButtonSearchText': dict(X=246, Y=122, W=308, H=40, Size=34, Color='White'), 'SongJumptoTextFound': dict(X=252, Y=168),
    # Spielerauswahl: Karten, Bilderring und Vorlagen zeichnet UScreenName selbst
    'NameSelectPlayerCount': dict(X=470, Y=34, W=175, H=38, SBGW=130, SkipX=10, TextSize=24),
    'NamePlayerButtonName': dict(X=265, Y=464, W=270, H=34),
    'NameSelectPlayerColor': dict(X=265, Y=504, W=0, H=28, SBGW=132, SkipX=0),
    'NameSelectPlayerLevel': dict(X=403, Y=504),
    # Liedauswahl: Titel und Infofläche zeichnet der Ring, übrige Elemente rücken daneben
    'SongRouletteTextNonParty1': dict(Text=''),
    'SongRouletteEqualizer': dict(X=715, Y=122, PieceW=8, PieceH=4, Length=10, Reflection=0),
    'SongRouletteStatic2PlayersDuetSingerP1': dict(X=43, Y=100), 'SongRouletteText2PlayersDuetSingerP1': dict(X=120, Y=105),
    'SongRouletteStatic2PlayersDuetSingerP2': dict(Y=134), 'SongRouletteText2PlayersDuetSingerP2': dict(Y=139),
    'SongRouletteStatic3PlayersDuetSingerP1': dict(Y=100), 'SongRouletteText3PlayersDuetSingerP1': dict(Y=105),
    'SongRouletteStatic3PlayersDuetSingerP2': dict(Y=134), 'SongRouletteText3PlayersDuetSingerP2': dict(Y=139),
    'SongRouletteStatic3PlayersDuetSingerP3': dict(Y=168), 'SongRouletteText3PlayersDuetSingerP3': dict(Y=173),
    'SongRouletteStatic4PlayersDuetSingerP3': dict(X=203), 'SongRouletteStatic4PlayersDuetSingerP4': dict(X=203),
    'SongRouletteStatic6PlayersDuetSingerP4': dict(X=203), 'SongRouletteStatic6PlayersDuetSingerP5': dict(X=203), 'SongRouletteStatic6PlayersDuetSingerP6': dict(X=203),
    'SongRouletteStaticTeam1Joker1': dict(X=560, Y=88, W=30, H=30), 'SongRouletteStaticTeam2Joker1': dict(Y=122), 'SongRouletteStaticTeam3Joker1': dict(Y=156),
    'SongRouletteInfoMessageBG': dict(X=230, Y=40, W=340, H=32), 'SongRouletteInfoMessageText': dict(Y=46),
    'SongRouletteTextMedleyNumber1': dict(X=60, Y=106), 'SongRouletteTextMedleyArtist1': dict(X=82, Y=97), 'SongRouletteTextMedleyTitle1': dict(X=82, Y=114), 'SongRouletteStaticMedley1': dict(X=45, Y=100),
    'SongRouletteTextMedleyNumber2': dict(Y=148), 'SongRouletteTextMedleyArtist2': dict(Y=139), 'SongRouletteTextMedleyTitle2': dict(Y=156), 'SongRouletteStaticMedley2': dict(Y=142),
    'SongRouletteTextMedleyNumber3': dict(Y=190), 'SongRouletteTextMedleyArtist3': dict(Y=181), 'SongRouletteTextMedleyTitle3': dict(Y=198), 'SongRouletteStaticMedley3': dict(Y=184),
    'SongRouletteTextMedleyNumber4': dict(Y=232), 'SongRouletteTextMedleyArtist4': dict(Y=223), 'SongRouletteTextMedleyTitle4': dict(Y=240), 'SongRouletteStaticMedley4': dict(Y=226),
}
KOPF = '''; Bühnen-Oberfläche: Glas, Schatten und Licht auf dunkler Bühne.
; Aufbau und Funktionen stammen aus dem Theme Modern, hier stehen nur abweichende Abschnitte.
; Erzeugt mit tools/buehne_theme.py, Änderungen bitte dort eintragen.
[Theme]
Name = Bühne
Creator = Matthias Vodel
US_Version = USD 110
DefaultSkin = Bühne
BaseTheme = Modern
'''
def lies(p):
    d = collections.OrderedDict(); a = None
    for z in open(p, encoding='utf-8', errors='replace'):
        z = z.strip()
        if z.startswith('['): a = d.setdefault(z[1:z.index(']')], collections.OrderedDict())
        elif '=' in z and a is not None and z[0] not in ';#/*': k, v = z.split('=', 1); a[k.strip()] = v.strip()
    return d
def main():
    m = lies('game/themes/Modern.ini'); aus = [KOPF]
    for n, w in AENDERN.items():
        a = collections.OrderedDict(m.get(n, {})); a.update({k: str(v) for k, v in w.items()})
        a = {k: v for k, v in a.items() if v != 'None'}
        aus.append(f'[{n}]\n' + '\n'.join(f'{k} = {v}' for k, v in a.items()) + '\n')
    open('game/themes/Buehne.ini', 'w', encoding='utf-8').write('\n'.join(aus))
if __name__ == '__main__': main()
