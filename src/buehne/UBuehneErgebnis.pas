{* UltraStar Deluxe - Karaoke Game
 *
 * Bühnen-Oberfläche: Ergebnis als Glassäulen und Highscore-Liste.
 * Punkte, Speichern und Bedienung bleiben in TScreenScore und TScreenHighScores.
 *}

unit UBuehneErgebnis;

interface

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{$I switches.inc}

uses
  UGlas,
  URenderer;

type
  TBuehneErgebnis = class
    private
      fFertig: boolean;
      fFertigT: single;
      procedure Saeule(const Basis: TMat; P: integer; X, Drehung, Mass: single; Sieger, Spiegel: boolean; F: single);
    public
      {* Fortschritt 0..1 läuft mit den Balken von TScreenScore *}
      procedure Draw(Fortschritt: single; const Titel, Zeile, Hinweis: UTF8String);
  end;

  TBuehneHighscore = class
    private
      fStufe: integer;
      fAb: single;
      procedure Reihe(I, Anzahl: integer; const Name, Datum: UTF8String; Punkte: integer);
    public
      procedure Draw(Stufe, Anzahl: integer; const Titel: UTF8String; Cover: TTexture);
      {* Knopf unter der Maus im Menüraster, -1 = keiner *}
      function StufeUnter(X, Y: single): integer;
  end;

var
  BuehneErgebnis: TBuehneErgebnis = nil;
  BuehneHighscore: TBuehneHighscore = nil;

function Guete(Punkte: integer): UTF8String;
{* hat Spieler P (ab 0) den bisherigen Highscore des Liedes übertroffen? *}
function NeuerHighscore(P: integer): boolean;

implementation

uses
  Math,
  SysUtils,
  UAvatars,
  UBuehne,
  UBuehneSingen,
  UGraphic,
  UIni,
  ULanguage,
  UNote,
  UScreenSingController,
  UScreenSong,
  USong,
  USongs;

function Guete(Punkte: integer): UTF8String;
begin
  case Punkte of
    0..2009:    Result := Language.Translate('SING_SCORE_TONE_DEAF');
    2010..4009: Result := Language.Translate('SING_SCORE_AMATEUR');
    4010..5009: Result := Language.Translate('SING_SCORE_WANNABE');
    5010..6009: Result := Language.Translate('SING_SCORE_HOPEFUL');
    6010..7509: Result := Language.Translate('SING_SCORE_RISING_STAR');
    7510..8509: Result := Language.Translate('SING_SCORE_LEAD_SINGER');
    8510..9009: Result := Language.Translate('SING_SCORE_SUPERSTAR');
    else        Result := Language.Translate('SING_SCORE_ULTRASTAR');
  end;
end;

function NeuerHighscore(P: integer): boolean;
var
  I: integer;
begin
  Result := Assigned(BuehneSingen) and ScreenSing.SungToEnd and (ScreenSong.Mode = smNormal) and (Ini.ShowScores > 0) and
    (not CurrentSong.isDuet or (Ini.DuetScores = 1)) and (Player[P].ScoreTotalInt > BuehneSingen.Best[P]);
  if Result then
    for I := 0 to PlayersPlay - 1 do
      if (Player[I].Level = Player[P].Level) and (Player[I].ScoreTotalInt > Player[P].ScoreTotalInt) then
        Result := false;
end;

{ --- Ergebnis --- }

procedure TBuehneErgebnis.Saeule(const Basis: TMat; P: integer; X, Drehung, Mass: single; Sieger, Spiegel: boolean; F: single);
var
  Farbe, T: TTon;
  M: TMat;
  St: TStil;
  B, H, E, A, O, K, N, U, Lauf: single;
  I: integer;
  Teile: array[0..2] of integer;
  Namen: array[0..2] of UTF8String;
begin
  Farbe := SpielerTon(Ini.SingColor[P]);
  B := 430;
  if Sieger then B := 460;
  if Sieger then
    H := 240 + F * (250 + Klem(Player[P].ScoreTotalInt / 10000) * 110)
  else
    H := 240 + F * (214 + Klem(Player[P].ScoreTotalInt / 10000) * 46);
  E := Buehne.EF(0.1 + Abs(X) / 520 * 0.12, 0.9);
  A := Klem((Buehne.Seit(Self) - 0.1) * 4);
  M := DrY(Ver(Basis, X, BODEN, IfThen(Sieger, 110, 0) - 500 * (1 - E)), Drehung + Sin(Glas.Zeit * 0.6 + P) * 0.02);
  M := Ver(Gro(M, Mass, Mass), 0, -H / 2);

  if not Spiegel then
    Glas.Schatten(Ver(M, 0, 26, -70), B, H, 50, 80, 0.6 * A);
  // Tiefe des Glasblocks
  St := VOR;
  St.Fase := 16; St.Brech := 40; St.Lod := 4.8; St.Hell := 1; St.Deck := 0.25; St.Ton := TonMal(Farbe, 0.5); St.Kante := 0.55; St.A := A * 0.8;
  for I := 2 downto 0 do
    Glas.Platte(Ver(M, 0, 0, -18 - I * 18), B, H, 50, St);
  Lauf := -9;
  if Sieger then Lauf := Buehne.Lauf(4.5);
  St := VOR;
  St.Fase := 34; St.Brech := 130; St.Lod := 4.8; St.Hell := IfThen(Sieger, 1.25, 1); St.Deck := 0.26; St.Ton := TonMal(Farbe, 0.62, 0.04);
  St.Glanz := 0.55; St.Schein := Lauf; St.A := A;
  Glas.Platte(M, B, H, 52, St);
  // hinter dem Sieger leuchtet es golden: dunkle Einlage, damit Punkte und Text lesbar bleiben
  if Sieger then
    Glas.Flaeche(Ver(M, 0, 0, 6), B - 48, H - 48, 34, DUNKEL, 0.5 * A);

  O := -H / 2;
  K := IfThen(Sieger, 140, 124);
  if Sieger and (PlayersPlay > 1) then T := UBuehne.GOLD else T := Farbe;
  Buehne.Kopf(AvatarPlayerTextures[P + 1], Ver(M, 0, 0, 44), 0, O + 24 + K / 2, K, T, A, Player[P].Name);
  Glas.TextIn(Player[P].Name, Ver(M, 0, 0, 34), 0, O + K + 68, 42, B - 60, false, 0.5, WEISS, A);
  T := WEISS;
  if Sieger and (F >= 1) and (PlayersPlay > 1) then T := TonMisch(WEISS, UBuehne.GOLD, 0.55);
  Glas.Zahl(Punkt(Round(Player[P].ScoreTotalInt * F)), Ver(M, 0, 0, 52), 0, O + K + IfThen(Sieger, 156, 148), IfThen(Sieger, 100, 84), 0.5, T, A);
  // Güte, erscheint mit dem Ende der Zählung
  N := Klem((F - 0.92) * 13) * A;
  if N > 0 then
    Glas.TextIn(Guete(Player[P].ScoreTotalInt), Ver(M, 0, 0, 30 + 60 * (1 - N)), 0, O + K + IfThen(Sieger, 198, 190), 32, B - 70, true, 0.5, SpielerHell(Ini.SingColor[P]), N);
  // Zusammensetzung
  N := Klem((F - 0.75) * 4) * A;
  if N > 0 then
  begin
    U := H / 2;
    Teile[0] := Player[P].ScoreInt; Teile[1] := Player[P].ScoreGoldenInt; Teile[2] := Player[P].ScoreLineInt;
    Namen[0] := Language.Translate('BUEHNE_NOTEN'); Namen[1] := Language.Translate('BUEHNE_GOLDNOTEN'); Namen[2] := Language.Translate('BUEHNE_ZEILENBONUS');
    for I := 0 to 2 do
    begin
      Glas.TextIn(Namen[I], Ver(M, 0, 0, 24), -B / 2 + 46, U - 98 + I * 36, 28, B - 200, false, 0, HELLGRAU, N);
      Glas.Zahl(Punkt(Teile[I]), Ver(M, 0, 0, 24), B / 2 - 46, U - 98 + I * 36, 29, 1, WEISS, N);
    end;
  end;
end;

procedure TBuehneErgebnis.Draw(Fortschritt: single; const Titel, Zeile, Hinweis: UTF8String);
var
  I, J, N, Von, Bis, Sieger, Durchgang, Hoechst: integer;
  Abstand, Mass, F, A, K, T, SX, Seit, S: single;
  Gleich, Rekord: boolean;
  M, Basis: TMat;
  St: TStil;
  Kopfzeile: UTF8String;
  Fu: TFunke;
  Folge: array of integer;
  Platz: array of single;
  Verschub: single;
begin
  if Buehne.Seit(Self) < 0.05 then
  begin
    fFertig := false;
    Glas.FunkenWeg;
  end;
  Glas.Beginne;
  Von := 0; Bis := PlayersPlay - 1;
  if (Screens = 2) and (PlayersPlay > 3) then
  begin
    N := PlayersPlay div 2;
    if ScreenAct = 1 then Bis := N - 1 else Von := N;
  end;
  N := Bis - Von + 1;
  case N of
    1, 2, 3: begin Abstand := 520; Mass := 1; end;
    4:       begin Abstand := 430; Mass := 0.84; end;
    5:       begin Abstand := 360; Mass := 0.72; end;
    else     begin Abstand := 292; Mass := 0.61; end;
  end;

  Hoechst := -1; Sieger := 0; Gleich := false;
  for I := 0 to PlayersPlay - 1 do
    if Player[I].ScoreTotalInt > Hoechst then
    begin
      Hoechst := Player[I].ScoreTotalInt; Sieger := I; Gleich := false;
    end
    else if Player[I].ScoreTotalInt = Hoechst then
      Gleich := true;
  // Plätze von links nach rechts; zu dritt steht der Sieger in der Mitte
  SetLength(Platz, PlayersPlay);
  Verschub := 0;
  for I := 0 to PlayersPlay - 1 do
    Platz[I] := (I - (Von + Bis) / 2) * Abstand;
  if N = 2 then
    Verschub := 300;
  if (N = 3) and (Sieger >= Von) and (Sieger <= Bis) then
  begin
    J := 0;
    for I := Von to Bis do
      if I = Sieger then
        Platz[I] := 0
      else
      begin
        if J = 0 then Platz[I] := -Abstand else Platz[I] := Abstand;
        Inc(J);
      end;
  end;
  for I := 0 to PlayersPlay - 1 do
    Platz[I] := Platz[I] + Verschub;
  Rekord := NeuerHighscore(Sieger);
  F := Aus3(Klem(Fortschritt));
  if Fortschritt >= 1 then F := 1;
  if (F >= 1) and not fFertig then
  begin
    fFertig := true;
    fFertigT := Glas.Zeit;
    SX := Platz[Sieger];
    if (Ini.EffectSing = 1) and (Hoechst > 0) and (Sieger >= Von) and (Sieger <= Bis) then
      for I := 1 to 150 do
      begin
        FillChar(Fu, SizeOf(Fu), 0);
        if Random < 0.5 then S := -1 else S := 1;
        Fu.X := SX + S * Zuf(230, 300) * Mass; Fu.Y := 150; Fu.Z := Zuf(0, 200);
        Fu.VX := S * Zuf(40, 460); Fu.VY := Zuf(-1150, -520); Fu.VZ := Zuf(-120, 200); Fu.G := 620;
        Fu.R := Zuf(12, 40); Fu.L := Zuf(1.6, 3.2); Fu.Rei := 0.97; Fu.Stern := 1;
        if Random < 0.65 then Fu.Ton := Ton(1, Zuf(0.7, 0.95), Zuf(0.2, 0.6))
        else Fu.Ton := SpielerHell(Ini.SingColor[Sieger]);
        Fu.Rot := Zuf(0, 1.5); Fu.Dreh := Zuf(-4, 4); Fu.Blink := Zuf(6, 22);
        Glas.Funke(Fu);
      end;
  end;
  Seit := -1;
  if fFertig then Seit := Glas.Zeit - fFertigT;

  Buehne.Staub;
  Buehne.Hintergrund(1.2);
  A := Buehne.E(0, 0.5);
  if PlayersPlay = 1 then
    Kopfzeile := Player[0].Name
  else if Gleich then
    Kopfzeile := Language.Translate('BUEHNE_GLEICHSTAND')
  else
    Kopfzeile := StringReplace(Language.Translate('BUEHNE_GEWINNT'), '%s', Player[Sieger].Name, []);
  Glas.TextIn(Kopfzeile, Ein, -856, -408, 84, IfThen(N = 3, 570, 590), true, 0, WEISS, IfThen(PlayersPlay = 1, A, Klem(Seit * 2)));
  if Zeile <> '' then
    Glas.TextIn(Titel + ', ' + Zeile, Ein, -856, -356, 34, IfThen(N = 3, 570, 590), false, 0, HELLGRAU, A)
  else
    Glas.TextIn(Titel, Ein, -856, -356, 34, IfThen(N = 3, 570, 590), false, 0, HELLGRAU, A);

  // Sieger zuletzt, er steht vorn
  SetLength(Folge, 0);
  for I := Von to Bis do
    if I <> Sieger then
    begin
      SetLength(Folge, Length(Folge) + 1); Folge[High(Folge)] := I;
    end;
  if (Sieger >= Von) and (Sieger <= Bis) then
  begin
    SetLength(Folge, Length(Folge) + 1); Folge[High(Folge)] := Sieger;
    if Seit >= 0 then
      Glas.Leucht(Ver(Ein, Platz[Sieger], -60, -60), 430 * Mass, 500 * Mass, 60, 420 * Mass, 0.5 * Klem(Seit * 1.6), UBuehne.GOLD);
  end;
  for I := 0 to High(Folge) do
    Buehne.BodenSchatten(Platz[Folge[I]], 0, 420 * Mass, 0.8 * A);
  Glas.Greif;
  Glas.Boden := BODEN;
  for Durchgang := 0 to 1 do
  begin
    if Durchgang = 0 then begin Basis := Spiegelung(BODEN); Glas.Spiegel := 0.34; end
    else begin Basis := Ein; Glas.Spiegel := 0; end;
    for J := 0 to High(Folge) do
    begin
      I := Folge[J];
      SX := (Platz[I] - Verschub) / Abstand;
      Saeule(Basis, I, Platz[I], -SX * 0.17 * Mass, Mass, I = Sieger, Durchgang = 0, F);
    end;
  end;
  Glas.Spiegel := 0;

  if Rekord and (Seit > 0.25) then
  begin
    T := Feder((Seit - 0.25) / 0.9);
    K := Klem((Seit - 0.25) * 5);
    M := DrY(Ver(Ein, 640, -404, 60), (1 - T) * 2.4);
    Glas.Leucht(M, 420, 86, 43, 110, 0.6 * K, UBuehne.GOLD);
    St := VOR;
    St.Deck := 0.88; St.Ton := UBuehne.GOLD; St.Fase := 18; St.Glanz := 0.3; St.Schein := Buehne.Lauf(3); St.A := K;
    Glas.Platte(M, 430, 88, 44, St);
    Glas.TextIn(Language.Translate('BUEHNE_NEUER_HIGHSCORE'), Ver(M, 0, 0, 14), 0, 13, 40, 380, true, 0.5, DUNKEL, K);
    if (Ini.EffectSing = 1) and (Random < Glas.Dt * 20) then
    begin
      FillChar(Fu, SizeOf(Fu), 0);
      SX := Platz[Sieger];
      Fu.X := SX + Zuf(-210, 210) * Mass; Fu.Y := Zuf(-330, 160); Fu.Z := 130; Fu.VY := Zuf(-40, -10);
      Fu.R := Zuf(10, 30); Fu.L := Zuf(0.6, 1.3); Fu.Stern := 1; Fu.Ton := Ton(1, 0.85, 0.4); Fu.Rot := Zuf(0, 0.6); Fu.Blink := 9;
      Glas.Funke(Fu);
    end;
  end;
  Glas.FunkenMalen;
  if Hinweis <> '' then
    Glas.TextIn(Hinweis, Ein, 0, 470, 32, 1600, false, 0.5, HELLGRAU, A);
  Glas.Ende;
end;

{ --- Highscore --- }

function TBuehneHighscore.StufeUnter(X, Y: single): integer;
var
  I: integer;
begin
  Result := -1;
  for I := 0 to 2 do
    if (Abs(MX(X) - (60 + I * 262)) < 124) and (Abs(MY(Y) + 412) < 46) then
      Result := I;
end;

procedure TBuehneHighscore.Reihe(I, Anzahl: integer; const Name, Datum: UTF8String; Punkte: integer);
const
  B = 1070;
  H = 122;
var
  T, E, A, Y, Mass: single;
  M: TMat;
  St: TStil;
  P: integer;
  Neu: boolean;
  Farbe, F1: TTon;
  Bild: TTexture;
  Tag: UTF8String;
  Fu: TFunke;
begin
  T := Buehne.Seit(Self) - fAb - I * Min(0.09, 0.5 / Max(1, Anzahl));
  E := Feder(T / 0.85);
  A := Klem(T * 5);
  if A <= 0 then
    Exit;
  // bis fünf Reihen in voller Größe, mehr werden kleiner
  Mass := Min(1, 5 / Max(5, Anzahl));
  Y := -262 + 6 + (I + 0.5) * 140 * Mass - 70;

  // eben gesungen? dann mit dem Bild des Spielers und hervorgehoben
  Neu := false; Bild := nil; Farbe := Buehne.Skin.Akzent;
  for P := 0 to Min(PlayersPlay, Length(Player)) - 1 do
    if Pos(Player[P].Name, Name) = 1 then
    begin
      Farbe := SpielerTon(Ini.SingColor[P]);
      Bild := AvatarPlayerTextures[P + 1];
      if ScreenSing.SungToEnd and (Player[P].Level = fStufe) and (Player[P].ScoreTotalInt = Punkte) then
        Neu := true;
    end;

  M := Gro(DrX(DrY(Ver(Ein, 326, Y, IfThen(Neu, 34, 0) - 260 * (1 - E)), -0.10), (1 - E) * 1.5), Misch(1, Mass, 0.12), Mass);
  Glas.Schatten(Ver(M, 0, 16, -8), B - 10, H - 8, 44, 40, 0.55 * A);
  if Neu then
    Glas.Leucht(M, B, H, 46, 90, 0.55 * A, UBuehne.GOLD);
  St := VOR;
  St.Fase := 26; St.Brech := 100; St.Lod := 4.6; St.A := A;
  if Neu then
  begin
    St.Hell := 1.35; St.Deck := 0.30; St.Ton := Ton($E08A1C); St.Glanz := 0.5; St.Schein := Buehne.Lauf(4);
  end
  else
  begin
    St.Hell := 1.1; St.Deck := 0.13; St.Ton := Buehne.Skin.Glas; St.Glanz := 0.14;
  end;
  Glas.Platte(M, B, H, 46, St);
  if I = 0 then F1 := UBuehne.GOLD else F1 := WEISS;
  // Inhalt unverzerrt
  M := Gro(M, Mass / Misch(1, Mass, 0.12), 1);
  E := B * Misch(1, Mass, 0.12) / Mass / 2;
  Glas.Zahl(IntToStr(I + 1), Ver(M, 0, 0, 30), -E + 62, 24, IfThen(I >= 9, 54, 68), 0.5, F1, A);
  Buehne.Kopf(Bild, Ver(M, 0, 0, 24), -E + 166, 0, 90, Farbe, A, Name);
  Tag := Datum;
  if Neu then Tag := Language.Translate('BUEHNE_HEUTE');
  Glas.TextIn(Name, Ver(M, 0, 0, 20), -E + 240, IfThen(Tag = '', 16, 4), 46, 480, true, 0, WEISS, A);
  if Neu then
    Glas.TextIn(Tag, Ver(M, 0, 0, 16), -E + 240, 40, 28, 480, false, 0, Ton($FFE9B8), A)
  else
    Glas.TextIn(Tag, Ver(M, 0, 0, 16), -E + 240, 40, 28, 480, false, 0, HELLGRAU, A);
  Glas.Zahl(Punkt(Round(Punkte * Aus3(T / 1.1))), Ver(M, 0, 0, 34), E - 50, 26, 74, 1, F1, A);

  if Neu and (T > 1) and (Ini.EffectSing = 1) and (Random < Glas.Dt * 24) then
  begin
    FillChar(Fu, SizeOf(Fu), 0);
    Fu.X := Zuf(-190, 840); Fu.Y := Y + Zuf(-58, 58) * Mass; Fu.Z := 60; Fu.VY := Zuf(-30, -5);
    Fu.R := Zuf(9, 28); Fu.L := Zuf(0.6, 1.3); Fu.Stern := 1; Fu.Ton := Ton(1, 0.84, 0.38); Fu.Rot := Zuf(0, 0.6); Fu.Blink := 8;
    Glas.Funke(Fu);
  end;
end;

procedure TBuehneHighscore.Draw(Stufe, Anzahl: integer; const Titel: UTF8String; Cover: TTexture);
const
  CX = -590;
  G = 500;
var
  E: single;
  I, J, N, Durchgang: integer;
  Basis, M: TMat;
  St: TStil;
  Zusatz: UTF8String;
begin
  if Buehne.Seit(Self) < 0.05 then
  begin
    fAb := 0.25;
    fStufe := Stufe;
    Glas.FunkenWeg;
  end;
  if Stufe <> fStufe then
  begin
    fStufe := Stufe;
    fAb := Buehne.Seit(Self);
  end;
  Glas.Beginne;
  Buehne.Staub;
  Buehne.Hintergrund(1.5);
  E := Buehne.E(0, 0.8);
  Glas.Leucht(Ver(Ein, CX, BODEN - 260, -60), G, G, 40, 380, 0.45 * E, Buehne.Skin.Akzent);
  Buehne.BodenSchatten(CX, 0, 440, 0.85 * E);
  Glas.Boden := BODEN;
  for Durchgang := 0 to 1 do
  begin
    if Durchgang = 0 then begin Basis := Spiegelung(BODEN); Glas.Spiegel := 0.42; end
    else begin Basis := Ein; Glas.Spiegel := 0; end;
    M := DrY(Ver(Basis, CX - 400 * (1 - E), BODEN - G / 2), 0.42 + (1 - E) * 1.2 + Sin(Glas.Zeit * 0.6) * 0.05);
    if Durchgang = 1 then
      Glas.Schatten(Ver(M, 20, 16, -26), G, G, 30, 60, 0.7 * E);
    for J := 3 downto 0 do
      Glas.Flaeche(Ver(M, 0, 0, -6 - J * 7), G, G, 28, TonMal(Buehne.Skin.Akzent, 0.18 + 0.05 * J), E);
    if TexHandle(Cover) <> 0 then
    begin
      St := VOR;
      St.Schein := 0.2 + Sin(Glas.Zeit * 0.6) * 0.5; St.Kante := 0.8; St.A := E;
      Glas.Bild(Cover.Handle, M, G, G, 28, St);
    end;
  end;
  Glas.Spiegel := 0;
  Glas.FunkenMalen;
  Glas.Greif;
  Glas.TextIn(Language.Translate('BUEHNE_HIGHSCORE'), Ein, -856, -390, 84, 760, true, 0, WEISS, E);
  Glas.TextIn(Titel, Ein, -856, 408, 36, 640, false, 0, HELLGRAU, E);
  for I := 0 to 2 do
    Buehne.Taste(Ver(Ein, 60 + I * 262, -412, IfThen(I = Stufe, 40, 0)), 240, 80, 34, IDifficultyTranslated[I], I = Stufe, Buehne.E(0.1 + I * 0.06, 0.5));

  N := Min(Anzahl, Length(CurrentSong.Score[Stufe]));
  if N = 0 then
    Glas.TextIn(Language.Translate('BUEHNE_KEINE_PUNKTE'), Ein, 326, 20, 40, 900, false, 0.5, HELLGRAU, E);
  for I := 0 to N - 1 do
    with CurrentSong.Score[Stufe, I] do
    begin
      Zusatz := '';
      if CurrentSong.isDuet and (TrackMask > 0) and ((TrackMask and (TrackMask - 1)) = 0) then
        Zusatz := ' (P' + IntToStr(1 + Round(Log2(TrackMask))) + ')';
      Reihe(I, N, Name + Zusatz, Date, Score);
    end;
  Glas.Ende;
end;

end.
