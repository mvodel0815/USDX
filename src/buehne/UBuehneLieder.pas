{* UltraStar Deluxe - Karaoke Game
 *
 * Bühnen-Oberfläche: Liedauswahl als drehender Ring auf spiegelndem Boden, mit Ordnern als Coverstapel.
 * TScreenSong liefert Lage und Inhalt der sichtbaren Lieder, hier wird nur gezeichnet.
 *}

unit UBuehneLieder;

interface

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{$I switches.inc}

uses
  UGlas,
  URenderer;

const
  RING_SICHTBAR = 5.5;   // Lieder je Seite
  RING_WINKEL = Pi / 6;  // Abstand auf dem Ring
  RING_BODEN = 128;

type
  TRingPlatz = record
    Knopf: integer;         // Nummer der Schaltfläche in TScreenSong
    Pos: single;            // Abstand zum gewählten Lied
    Deck: single;           // blendet am Rand kurzer Listen aus
    Bild: TTexture;
    Ordner: boolean;
    OrdnerName: UTF8String;
    Anzahl: integer;
    EigenesBild: boolean;   // Ordner mit eigenem Titelbild
    Stapel: array[0..2] of TTexture;
  end;
  TRing = array of TRingPlatz;

  TLiedInfo = record
    Titel, Zeile, Best, BestWer, Schnitt, Zaehler, Kopf: UTF8String;
    Symbole: array of TTexture;
    HatBest, Ordner, Leer: boolean;
  end;

  TBuehneLieder = class
    private
      fKippen: TSchwung;
      fLetzteLage: single;
      fInfo: single;
      fInfoSchluessel: UTF8String;
      fFarbe: TTon;
      fFarbTex: array of record Tex: cardinal; Ton: TTon; end;
      function FarbeVon(T: TTexture): TTon;
      procedure Cover(const Basis: TMat; const P: TRingPlatz; Spiegel: boolean; E: single; VideoTex: cardinal; Seiten, VideoDeck: single);
    public
      constructor Create;
      procedure Draw(var Ring: TRing; Lage: single; const Info: TLiedInfo; Video: TTexture; VideoDeck: single);
      {* Lage eines Platzes im Menüraster, für die Maus *}
      class procedure Flaeche(Pos: single; out X, Y, B, H: single);
  end;

var
  BuehneLieder: TBuehneLieder = nil;

implementation

uses
  dglOpenGL,
  Math,
  SysUtils,
  UBuehne,
  ULanguage;

constructor TBuehneLieder.Create;
begin
  inherited;
  fKippen.Setze(0, 70, 7);
  fFarbe := GOLD;
end;

{* mittlere Farbe eines Covers für den Lichtschein: kleinste Verkleinerungsstufe der Textur *}
function TBuehneLieder.FarbeVon(T: TTexture): TTon;
var
  I, Stufe, B, H: integer;
  P: array[0..3] of byte;
  C: TTon;
  M, N: single;
  Nr: cardinal;
begin
  Result := Buehne.Skin.Akzent;
  Nr := TexHandle(T);
  if Nr = 0 then
    Exit;
  for I := 0 to High(fFarbTex) do
    if fFarbTex[I].Tex = Nr then
    begin
      Result := fFarbTex[I].Ton;
      Exit;
    end;
  glBindTexture(GL_TEXTURE_2D, Nr);
  B := 0; H := 0;
  glGetTexLevelParameteriv(GL_TEXTURE_2D, 0, GL_TEXTURE_WIDTH, @B);
  glGetTexLevelParameteriv(GL_TEXTURE_2D, 0, GL_TEXTURE_HEIGHT, @H);
  if (B > 0) and (H > 0) then
  begin
    Stufe := Floor(Log2(Max(B, H)));
    glGetTexLevelParameteriv(GL_TEXTURE_2D, Stufe, GL_TEXTURE_WIDTH, @B);
    if B = 1 then
    begin
      FillChar(P, SizeOf(P), 128);
      glGetTexImage(GL_TEXTURE_2D, Stufe, GL_RGBA, GL_UNSIGNED_BYTE, @P);
      C := Ton(P[0] / 255, P[1] / 255, P[2] / 255);
      // kräftiger machen, damit auch dunkle Cover sichtbar leuchten
      M := Max(C.R, Max(C.G, C.B)); N := Min(C.R, Min(C.G, C.B));
      if M - N > 0.06 then
        Result := Ton(Power((C.R - N * 0.75) / (M - N * 0.75), 1.1), Power((C.G - N * 0.75) / (M - N * 0.75), 1.1), Power((C.B - N * 0.75) / (M - N * 0.75), 1.1));
    end;
  end;
  glGetError();
  if Length(fFarbTex) > 60 then
    SetLength(fFarbTex, 0);
  SetLength(fFarbTex, Length(fFarbTex) + 1);
  fFarbTex[High(fFarbTex)].Tex := Nr;
  fFarbTex[High(fFarbTex)].Ton := Result;
end;

procedure RingLage(Pos: single; out X, Z, N, G, Dunkel: single);
begin
  G := Pos * RING_WINKEL;
  N := Exp(-Pos * Pos * 2.2);
  X := Sin(G) * 1010 * (1 + 0.06 * N) + Sign(Pos) * (1 - N) * 50 * Min(1, Abs(Pos));
  Z := (Cos(G) - 1) * 868 + 150 * N;
  Dunkel := 0.34 + 0.66 * Power((1 + Cos(G)) / 2, 1.6);
end;

class procedure TBuehneLieder.Flaeche(Pos: single; out X, Y, B, H: single);
var
  LX, LZ, N, G, D, F, W: single;
begin
  RingLage(Pos, LX, LZ, N, G, D);
  F := 2400 / (2400 - LZ);
  W := (400 + 60 * N) * F;
  B := W / RX; H := W / RY;
  X := (LX * F + 960) / RX - B / 2;
  Y := (RING_BODEN * F + 540) / RY - H;
end;

procedure TBuehneLieder.Cover(const Basis: TMat; const P: TRingPlatz; Spiegel: boolean; E: single; VideoTex: cardinal; Seiten, VideoDeck: single);
var
  X, Z, N, G, D, W, Dreh, A, F: single;
  M, Q: TMat;
  St: TStil;
  I: integer;
  Kante, Weiss2: TTon;
begin
  RingLage(P.Pos, X, Z, N, G, D);
  A := E * P.Deck;
  W := 400 + 60 * N;
  Dreh := -Sin(G) * 0.62 * (1 - N) + Klem(fKippen.X * 0.07, -0.5, 0.5) * (1 - 0.4 * N) + Sin(Glas.Zeit * 0.9) * 0.06 * N;
  M := DrY(Ver(Ver(Basis, X, 0, Z - 900 * (1 - E)), 0, RING_BODEN - W / 2 - 14 * N * (1 + 0.5 * Sin(Glas.Zeit * 1.3)), 0), Dreh);
  Kante := TonMal(FarbeVon(P.Bild), 0.24 * D);
  St := VOR;
  St.Licht := D; St.Kante := 0.35 + 0.9 * N; St.A := A;
  if N > 0.3 then St.Schein := 0.1 + Dreh * 3.2;

  if not Spiegel then
    Glas.Schatten(Ver(M, 0, 14, -16), W, W, 30, 54, 0.75 * A * D);

  if P.Ordner then
  begin
    // Ordner: bis zu drei Cover als Fächer, davor eine Glasscheibe mit Name und Anzahl
    for I := 2 downto 0 do
      if TexHandle(P.Stapel[I]) <> 0 then
      begin
        F := I + 1;
        Q := DrZ(Ver(M, (F - 2) * 26 * N + (F - 1.5) * 10, -16 - F * 13, -14 - F * 16), (F - 2) * 0.05 * (1 + N));
        St.Licht := D * (0.92 - 0.13 * I);
        Glas.Schatten(Ver(Q, 0, 8, -4), W * 0.94, W * 0.94, 26, 26, 0.5 * A);
        Glas.Bild(P.Stapel[I].Handle, Q, W * 0.94, W * 0.94, 24, St);
      end;
    if P.EigenesBild and (TexHandle(P.Bild) <> 0) then
    begin
      St.Licht := D;
      Glas.Bild(P.Bild.Handle, M, W, W, 26, St);
    end;
    F := W * 0.44;
    Q := Ver(M, 0, W / 2 - F / 2 + 4, 16);
    if not Spiegel then
      Glas.Schatten(Ver(Q, 0, 6, -4), W, F, 30, 30, 0.5 * A);
    St := VOR;
    St.Fase := 24; St.Brech := 80; St.Lod := 4.2; St.Hell := 0.55 * D + 0.2; St.Deck := 0.42; St.Ton := TonMisch(DUNKEL, Buehne.Skin.Akzent, 0.10 + 0.16 * N); St.Glanz := 0.12; St.A := A;
    Glas.Platte(Q, W + 14, F, 30, St);
    Weiss2 := TonMal(WEISS, 0.45 + 0.55 * D);
    Glas.TextIn(P.OrdnerName, Ver(Q, 0, 0, 14), 0, 4, 46 + 8 * N, W - 40, true, 0.5, Weiss2, A);
    if P.Anzahl = 1 then
      Glas.TextIn('1 ' + Language.Translate('SING_SONG_IN_CAT'), Ver(Q, 0, 0, 10), 0, 52, 30, W - 40, false, 0.5, TonMal(HELLGRAU, 0.45 + 0.55 * D), A)
    else
      Glas.TextIn(Punkt(P.Anzahl) + ' ' + Language.Translate('SING_SONGS_IN_CAT'), Ver(Q, 0, 0, 10), 0, 52, 30, W - 40, false, 0.5, TonMal(HELLGRAU, 0.45 + 0.55 * D), A);
    Exit;
  end;

  for I := 2 downto 0 do
    Glas.Flaeche(Ver(M, 0, 0, -6 - I * 6), W, W, 26, TonMal(Kante, 1 - 0.18 * I), A);
  if TexHandle(P.Bild) <> 0 then
    Glas.Bild(P.Bild.Handle, M, W, W, 26, St)
  else
    Glas.Flaeche(M, W, W, 26, TonMal(Buehne.Skin.Akzent, 0.3 * D), A);

  if (VideoTex <> 0) and (VideoDeck > 0.01) and (Abs(P.Pos) < 0.5) then
  begin
    // Videovorschau quadratisch aus der Bildmitte, blendet über das Cover
    St.U1 := 0; St.U2 := 1; St.V1 := 1; St.V2 := 0;
    if Seiten > 1 then
    begin
      F := (1 - 1 / Seiten) / 2;
      St.U1 := F; St.U2 := 1 - F;
    end
    else
    begin
      F := (1 - Seiten) / 2;
      St.V1 := 1 - F; St.V2 := F;
    end;
    St.A := A * Klem(VideoDeck);
    Glas.Bild(VideoTex, Ver(M, 0, 0, 0.5), W, W, 26, St, false);
  end;
end;

procedure TBuehneLieder.Draw(var Ring: TRing; Lage: single; const Info: TLiedInfo; Video: TTexture; VideoDeck: single);
var
  I, J, Durchgang: integer;
  P: TRingPlatz;
  E, A, X, Z, N, G, D, V, SX, B: single;
  Basis, M, T: TMat;
  St: TStil;
  Farbe: TTon;
  VideoTex: cardinal;
  Seiten: single;
begin
  Buehne.Seit(Self);
  VideoTex := 0; Seiten := 1;
  if Assigned(Video) and (VideoDeck > 0.01) then
  begin
    Seiten := Max(0.2, Video.W / Max(1, Video.H));
    VideoTex := Glas.VideoBild(Video);
  end;
  Glas.Beginne;
  // Geschwindigkeit des Rings lässt die Cover kippen und nachschwingen; Sprung am Listenende übergehen
  V := (Lage - fLetzteLage) / Max(Glas.Dt, 0.001);
  fLetzteLage := Lage;
  if Abs(V) > 60 then V := 0;
  fKippen.Ziel := V;
  fKippen.Weiter(Glas.Dt);
  if Info.Titel + Info.Zeile <> fInfoSchluessel then
  begin
    fInfoSchluessel := Info.Titel + Info.Zeile;
    fInfo := 0;
  end;
  fInfo := Klem(fInfo + Glas.Dt * 2.4);
  Buehne.Staub;
  Buehne.Hintergrund(1.5);
  E := Buehne.E(0, 0.7);

  // von hinten nach vorn
  for I := 1 to High(Ring) do
  begin
    P := Ring[I];
    J := I - 1;
    while (J >= 0) and (Abs(Ring[J].Pos) < Abs(P.Pos)) do
    begin
      Ring[J + 1] := Ring[J];
      Dec(J);
    end;
    Ring[J + 1] := P;
  end;

  if Length(Ring) > 0 then
  begin
    P := Ring[High(Ring)];
    if P.Ordner and (TexHandle(P.Stapel[0]) <> 0) and not P.EigenesBild then
      Farbe := FarbeVon(P.Stapel[0])
    else
      Farbe := FarbeVon(P.Bild);
    fFarbe := TonMisch(fFarbe, Farbe, 1 - Exp(-Glas.Dt * 7));
    Glas.Leucht(Ver(Ein, 0, RING_BODEN - 210, -60), 460, 460, 60, 420, 0.5 * E, fFarbe);
  end;
  for I := 0 to High(Ring) do
  begin
    RingLage(Ring[I].Pos, X, Z, N, G, D);
    Glas.Schatten(DrX(Ver(Ein, X, RING_BODEN + 4, Z), Pi / 2), 330, 60, 30, 95, 0.8 * E * D * Ring[I].Deck);
  end;
  Glas.Boden := RING_BODEN;
  for Durchgang := 0 to 1 do
  begin
    if Durchgang = 0 then begin Basis := Spiegelung(RING_BODEN); Glas.Spiegel := 0.42; end
    else begin Basis := Ein; Glas.Spiegel := 0; end;
    for I := 0 to High(Ring) do
      Cover(Basis, Ring[I], Durchgang = 0, E, VideoTex, Seiten, VideoDeck);
  end;
  Glas.Spiegel := 0;
  Glas.FunkenMalen;
  Glas.Greif;

  // Infoleiste
  A := Buehne.E(0.25, 0.5);
  M := Ver(Ein, 0, 318 + 90 * (1 - Buehne.E(0.25, 0.6)));
  T := DrX(Ver(M, -800, 0, 14), (1 - Aus3(fInfo)) * 1.1);
  Glas.Schatten(Ver(M, 0, 24, -10), 1690, 180, 60, 60, 0.6 * A);
  St := VOR;
  St.Fase := 30; St.Brech := 120; St.Lod := 4.6; St.Deck := 0.12; St.Ton := Buehne.Skin.Glas; St.Glanz := 0.12; St.A := A;
  Glas.Platte(M, 1728, 196, 56, St);
  if not Info.Leer then
  begin
    B := 1020;
    if Info.HatBest then B := 760;
    Glas.TextIn(Info.Titel, T, 0, -10, 64, B, true, 0, WEISS, A * fInfo);
    SX := Glas.TextIn(Info.Zeile, T, 0, 50, 36, B - 50 * Length(Info.Symbole), false, 0, HELLGRAU, A * fInfo) + 40;
    if Info.Zeile = '' then SX := 20;
    St := VOR;
    St.A := A * fInfo;
    for I := 0 to High(Info.Symbole) do
      if TexHandle(Info.Symbole[I]) <> 0 then
      begin
        Glas.Bild(Info.Symbole[I].Handle, Ver(T, SX, 38), 42, 42, 0, St);
        SX := SX + 52;
      end;
    if Info.HatBest then
    begin
      Glas.Text(Language.Translate('BUEHNE_HIGHSCORE'), Ver(M, 0, 0, 14), 440, -38, 28, true, 1, HELLGRAU, A);
      Glas.Zahl(Punkt(Round(StrToIntDef(Info.Best, 0) * Aus3(fInfo))), Ver(M, 0, 0, 20), 440, 26, 62, 1, GOLD, A);
      Glas.TextIn(Info.BestWer, Ver(M, 0, 0, 14), 440, 64, 28, 460, false, 1, HELLGRAU, A * fInfo);
    end;
    if Info.Ordner then
      Buehne.TasteTon(Ver(M, 660, 0, 40), 320, 104, 42, Language.Translate('BUEHNE_OEFFNEN'), true, fFarbe, A, Buehne.Lauf(5))
    else
      Buehne.TasteTon(Ver(M, 660, 0, 40), 320, 104, 42, Language.Translate('SING_SING'), true, fFarbe, A, Buehne.Lauf(5));
  end;

  // Kopfzeile: Ordner oder Sortierung links, Zähler rechts
  A := Buehne.E(0.1, 0.5);
  B := Min(900, Glas.Breite(Info.Kopf, 34, true) + 88);
  Buehne.Taste(Ver(Ein, -856 + B / 2, -428), B, 78, 34, Info.Kopf, false, A);
  Glas.Text(Info.Zaehler, Ein, 856, -416, 34, true, 1, HELLGRAU, A);
  Glas.Ende;
end;

initialization

finalization
  FreeAndNil(BuehneLieder);

end.
