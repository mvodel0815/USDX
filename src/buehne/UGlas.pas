{* UltraStar Deluxe - Karaoke Game
 *
 * Grafikkern der Bühnen-Oberfläche: Glas, Schatten, Lichtschein, Spiegelung, Notenröhren, Partikel und Schrift im Raum.
 *
 * Der Kern zeichnet zusätzlich zum vorhandenen Renderer in denselben OpenGL-Kontext. Er benutzt eigene Programme und
 * Puffer; der Renderer stellt seinen Zustand vor jedem Zeichnen selbst her, deshalb genügt es, am Ende Mischmodus und
 * Tiefentest zurückzusetzen (Beginne/Ende).
 *
 * Koordinaten: Bildmitte = 0/0, x nach rechts, y nach unten, z zum Betrachter. Eine Einheit ist ein Bildpunkt bei
 * 1920 x 1080. Das Menüraster des Spiels (800 x 600) wird mit RX und RY umgerechnet.
 *
 * Voraussetzung ist OpenGL 3.0. Fehlt es, bleibt Glas.Aktiv falsch und das Spiel benutzt ein herkömmliches Theme.
 *}

unit UGlas;

interface

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{$I switches.inc}

uses
  Classes,
  dglOpenGL,
  freetype,
  UPath,
  URenderer;

type
  TMat = array[0..15] of single;

  TTon = record
    R, G, B: single;
  end;

  {* Alle Eigenschaften einer Fläche. Man kopiert VOR und ändert nur, was abweicht. *}
  TStil = record
    A:       single;  // Deckkraft
    Fase:    single;  // Breite der Glaskante
    Lod:     single;  // Unschärfe hinter dem Glas (Stufe, je 1 = doppelt so weich)
    Brech:   single;  // Stärke der Lichtbrechung an der Kante
    Hell:    single;  // Helligkeit des Bildes hinter dem Glas
    Deck:    single;  // Anteil der Eigenfarbe
    Glanz:   single;  // Lichtverlauf von oben
    Schein:  single;  // Lage des wandernden Lichtstreifens, -9 = keiner
    Kante:   single;  // Helligkeit der Lichtkante
    Licht:   single;  // Beleuchtung von Bildern
    Von, Bis, Gold, Welle: single;  // Notenröhre
    Zoom, VersX, VersY: single;     // Hintergrund
    Ton, HellTon: TTon;
    U1, V1, U2, V2: single;         // Ausschnitt der Textur
  end;

  TFunke = record
    X, Y, Z, VX, VY, VZ, G, R, L, A, Alt, Rot, Dreh, Blink, Rei, Stern: single;
    Ton: TTon;
    Schirm: integer;  // 0 = auf allen Bildschirmen
  end;

  {* schwingt weich auf einen Zielwert ein *}
  TSchwung = object
    X, V, Ziel, K, D: single;
    procedure Setze(Wert: single; Kraft: single = 120; Daempfung: single = 17);
    procedure Weiter(Dt: single);
  end;

  TUni = (uM, uG, uRand, uAufl, uR, uA, uSpiegel, uBoden, uT, uZeit, uHell, uLod, uZoom, uLicht, uVers, uFase, uBrech,
          uDeck, uGlanz, uSchein, uKante, uTon, uWeich, uPlus, uVon, uBis, uGold, uWelle, uHellTon, uUV, uVorm, uFern);
  TProg = (pGrund, pGlas, pSchatten, pBild, pRoehre, pSchrift, pFunken);

  TGlyphe = record
    Code: cardinal;
    Satz: integer;       // Schriftschnitt * 1000 + Größe
    Belegt: boolean;
    U1, V1, U2, V2: single;
    L, O, B, H, Vor: single;  // Abstand links, Oberkante über der Grundlinie, Breite, Höhe, Vorschub in Bildpunkten
    Gesicht: integer;
    Index: cardinal;
  end;

  TGlas = class
    private
      fBereit: boolean;
      fVAO, fVBO, fTextVAO, fTextVBO, fFunkenVAO, fFunkenVBO: GLuint;
      fProg: array[TProg] of GLuint;
      fOrt: array[TProg, TUni] of GLint;
      fAktiv: integer;
      fAbzug, fWeiss: GLuint;
      fVideoTex, fVideoFBO: GLuint;
      fAbW, fAbH: integer;
      fMisch, fTiefe: boolean;
      fInnen: integer;
      fLetzte: Int64;
      // Schrift
      // eigene Bibliothek: die der übrigen Schriften wird bei jedem Theme-Wechsel geschlossen
      fBibliothek: FT_Library;
      fGesicht: array[0..1] of array of FT_Face;
      fPixel: array[0..1] of array of integer;
      fAtlas: GLuint;
      fAtlasG, fAX, fAY, fAZ: integer;
      fTafel: array of TGlyphe;
      fPuffer: array of single;
      fFunkenPuffer: array of single;
      procedure Baue(P: TProg; const Ecken, Flaeche: string);
      procedure Nimm(P: TProg);
      procedure Zeichne(P: TProg; const M: TMat; W, H: single);
      procedure SetzeStil(P: TProg; const S: TStil; Tex: GLuint);
      function Eins(P: TProg; U: TUni): GLint;
      procedure LeereAtlas;
      function HoleGlyphe(Schnitt, Groesse: integer; Code: cardinal): integer;
      procedure LadeSchriften;
    public
      Zeit, Dt: single;            // Sekunden seit Start, Dauer des letzten Bildes
      S: single;                   // echte Bildpunkte je Einheit
      Deckung: single;             // gilt für alles
      Spiegel, Boden: single;      // Spiegelung (0 = aus) und Höhe des Bodens
      Funken: array of TFunke;
      FunkenZahl: integer;
      Schirm: integer;             // Bildschirm, der gerade gezeichnet wird; 0 = einer

      constructor Create;
      destructor Destroy; override;

      procedure NeuesBild;         // einmal je Bild vor dem Zeichnen
      procedure Beginne;           // um jedes Zeichnen herum, darf verschachtelt sein
      procedure Ende;
      procedure Greif;             // bisheriges Bild für das Glas übernehmen

      procedure Grund(Tex: GLuint; const St: TStil; Seiten: single = 1.7777);
      procedure Platte(const M: TMat; W, H, R: single; const St: TStil);
      procedure Schatten(const M: TMat; W, H, R, Weich, A: single);
      procedure Leucht(const M: TMat; W, H, R, Weich, A: single; const T: TTon);
      procedure Flaeche(const M: TMat; W, H, R: single; const T: TTon; A: single = 1);
      procedure Bild(Tex: GLuint; const M: TMat; W, H, R: single; const St: TStil; Vormultiplizieren: boolean = true);
      procedure Roehre(const M: TMat; W, H: single; const St: TStil);
      {* Videobild als gewöhnliche Textur; Videos liegen in YUV vor und brauchen den Shader des Renderers.
         Das Bild steht darin auf dem Kopf (V von 1 nach 0). *}
      function VideoBild(T: TTexture): GLuint;

      {* Text auf der Grundlinie Y; Aus: 0 links, 0.5 mittig, 1 rechts. Ergebnis: Breite *}
      function Text(const T: UTF8String; const M: TMat; X, Y, G: single; Fett: boolean; Aus: single; const Ton: TTon; A: single = 1): single;
      {* wie Text, wird aber verkleinert und notfalls gekürzt, bis es in MaxB passt *}
      function TextIn(const T: UTF8String; const M: TMat; X, Y, G, MaxB: single; Fett: boolean; Aus: single; const Ton: TTon; A: single = 1): single;
      function Breite(const T: UTF8String; G: single; Fett: boolean): single;
      {* Zahl mit gleich breiten Ziffern *}
      function Zahl(const T: UTF8String; const M: TMat; X, Y, G, Aus: single; const Ton: TTon; A: single = 1): single;

      procedure Funke(const F: TFunke);
      procedure FunkenWeiter;
      procedure FunkenMalen;
      procedure FunkenWeg;
      property Bereit: boolean read fBereit;
      property Abzug: GLuint read fAbzug;
  end;

const
  RX = 2.4;   // Menüraster 800 -> 1920
  RY = 1.8;   // Menüraster 600 -> 1080
  WEISS: TTon = (R: 1; G: 1; B: 1);
  SCHWARZ: TTon = (R: 0; G: 0; B: 0);
  VOR: TStil = (A: 1; Fase: 22; Lod: 4.2; Brech: 70; Hell: 1.15; Deck: 0.1; Glanz: 0.1; Schein: -9; Kante: 1; Licht: 1;
                Von: 0; Bis: 0; Gold: 0; Welle: 0; Zoom: 1; VersX: 0; VersY: 0; Ton: (R: 1; G: 1; B: 1);
                HellTon: (R: 1; G: 1; B: 1); U1: 0; V1: 0; U2: 1; V2: 1);
  MAX_FUNKEN = 1600;

var
  Glas: TGlas = nil;

function Ein: TMat;
function Mal(const A, B: TMat): TMat;
function Ver(const M: TMat; X, Y: single; Z: single = 0): TMat;
function Gro(const M: TMat; X, Y: single): TMat;
function DrX(const M: TMat; W: single): TMat;
function DrY(const M: TMat; W: single): TMat;
function DrZ(const M: TMat; W: single): TMat;
function Spiegelung(BodenY: single): TMat;

function Ton(R, G, B: single): TTon; overload;
function Ton(Hex: cardinal): TTon; overload;
function TonMisch(const A, B: TTon; T: single): TTon;
function TonMal(const A: TTon; F: single; Plus: single = 0): TTon;
function Klem(X: single; Von: single = 0; Bis: single = 1): single;
function Misch(A, B, T: single): single;
function Zuf(A, B: single): single;
function Aus3(T: single): single;     // läuft weich aus
function Feder(T: single): single;    // schwingt über und beruhigt sich
function Punkt(N: integer): UTF8String; // Tausenderpunkte
{* kennzeichnet Zeichenketten aus dem Quelltext als UTF-8, sonst wandelt der Compiler sie beim Zuweisen um *}
function U8(const T: RawByteString): UTF8String;

{* legt den Grafikkern an, sobald der Renderer steht; ohne OpenGL 3 geschieht nichts *}
procedure GlasStart;
procedure GlasEnde;

implementation

uses
  Math,
  SysUtils,
  UFont,
  UGlasShader,
  UGraphic,
  ULog,
  UPathUtils,
  sdl2;

const
  UNI_NAMEN: array[TUni] of PAnsiChar = ('uM', 'uG', 'uRand', 'uAufl', 'uR', 'uA', 'uSpiegel', 'uBoden', 'uT', 'uZeit',
    'uHell', 'uLod', 'uZoom', 'uLicht', 'uVers', 'uFase', 'uBrech', 'uDeck', 'uGlanz', 'uSchein', 'uKante', 'uTon',
    'uWeich', 'uPlus', 'uVon', 'uBis', 'uGold', 'uWelle', 'uHellTon', 'uUV', 'uVorm', 'uFern');
  TAFEL = 8192;
  FUNKE_WERTE = 14;
  // Schriftgrößen im Atlas; dazwischen wird leicht verkleinert, damit Bewegungen den Atlas nicht füllen
  STUFEN: array[0..22] of integer = (12, 14, 16, 18, 20, 23, 26, 30, 34, 38, 43, 48, 54, 62, 70, 80, 92, 106, 124, 146, 172, 204, 240);

{ ---------- Rechnen ---------- }

function Mal(const A, B: TMat): TMat;
var
  C, R: integer;
begin
  for C := 0 to 3 do
    for R := 0 to 3 do
      Result[C * 4 + R] := A[R] * B[C * 4] + A[4 + R] * B[C * 4 + 1] + A[8 + R] * B[C * 4 + 2] + A[12 + R] * B[C * 4 + 3];
end;

function Ein: TMat;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result[0] := 1; Result[5] := 1; Result[10] := 1; Result[15] := 1;
end;

function Ver(const M: TMat; X, Y: single; Z: single): TMat;
var
  R: integer;
begin
  Result := M;
  for R := 0 to 3 do
    Result[12 + R] := M[R] * X + M[4 + R] * Y + M[8 + R] * Z + M[12 + R];
end;

function Gro(const M: TMat; X, Y: single): TMat;
var
  R: integer;
begin
  Result := M;
  for R := 0 to 3 do
  begin
    Result[R] := M[R] * X;
    Result[4 + R] := M[4 + R] * Y;
  end;
end;

function DrX(const M: TMat; W: single): TMat;
var
  T: TMat;
begin
  T := Ein;
  T[5] := Cos(W); T[6] := Sin(W); T[9] := -Sin(W); T[10] := Cos(W);
  Result := Mal(M, T);
end;

function DrY(const M: TMat; W: single): TMat;
var
  T: TMat;
begin
  T := Ein;
  T[0] := Cos(W); T[2] := -Sin(W); T[8] := Sin(W); T[10] := Cos(W);
  Result := Mal(M, T);
end;

function DrZ(const M: TMat; W: single): TMat;
var
  T: TMat;
begin
  T := Ein;
  T[0] := Cos(W); T[1] := Sin(W); T[4] := -Sin(W); T[5] := Cos(W);
  Result := Mal(M, T);
end;

function Spiegelung(BodenY: single): TMat;
begin
  Result := Ein;
  Result[5] := -1;
  Result[13] := 2 * BodenY + 8;
end;

function Ton(R, G, B: single): TTon;
begin
  Result.R := R; Result.G := G; Result.B := B;
end;

function Ton(Hex: cardinal): TTon;
begin
  Result.R := ((Hex shr 16) and 255) / 255;
  Result.G := ((Hex shr 8) and 255) / 255;
  Result.B := (Hex and 255) / 255;
end;

function TonMisch(const A, B: TTon; T: single): TTon;
begin
  Result.R := A.R + (B.R - A.R) * T;
  Result.G := A.G + (B.G - A.G) * T;
  Result.B := A.B + (B.B - A.B) * T;
end;

function TonMal(const A: TTon; F: single; Plus: single): TTon;
begin
  Result.R := A.R * F + Plus; Result.G := A.G * F + Plus; Result.B := A.B * F + Plus;
end;

function Klem(X: single; Von: single; Bis: single): single;
begin
  if X < Von then Result := Von else if X > Bis then Result := Bis else Result := X;
end;

function Misch(A, B, T: single): single;
begin
  Result := A + (B - A) * T;
end;

function Zuf(A, B: single): single;
begin
  Result := A + Random * (B - A);
end;

function Aus3(T: single): single;
begin
  T := 1 - Klem(T);
  Result := 1 - T * T * T;
end;

function Feder(T: single): single;
begin
  if T <= 0 then Result := 0
  else if T >= 1 then Result := 1
  else Result := 1 - Exp(-6.2 * T) * Cos(9.5 * T);
end;

function Punkt(N: integer): UTF8String;
var
  I: integer;
begin
  Result := IntToStr(Abs(N));
  I := Length(Result) - 2;
  while I > 1 do
  begin
    Insert('.', Result, I);
    Dec(I, 3);
  end;
  if N < 0 then
    Result := '-' + Result;
end;

function U8(const T: RawByteString): UTF8String;
var
  R: RawByteString;
begin
  R := T;
  SetCodePage(R, CP_UTF8, false);
  Result := R;
end;

procedure TSchwung.Setze(Wert: single; Kraft: single; Daempfung: single);
begin
  X := Wert; Ziel := Wert; V := 0; K := Kraft; D := Daempfung;
end;

procedure TSchwung.Weiter(Dt: single);
var
  N, I: integer;
  E: single;
begin
  N := Max(1, Ceil(Dt / 0.008));
  E := Dt / N;
  for I := 1 to N do
  begin
    V := V + ((Ziel - X) * K - V * D) * E;
    X := X + V * E;
  end;
end;

{ ---------- Aufbau ---------- }

procedure GlasStart;
var
  Haupt: GLint;
begin
  if Assigned(Glas) then
    Exit;
  Haupt := 0;
  if Assigned(glGetIntegerv) then
    glGetIntegerv(GL_MAJOR_VERSION, @Haupt);
  glGetError();
  if (Haupt < 3) or not Assigned(glGenVertexArrays) or not Assigned(glGenerateMipmap) then
  begin
    Log.LogWarn('Bühnen-Oberfläche nicht verfügbar: OpenGL 3.0 fehlt', 'UGlas');
    Exit;
  end;
  try
    Glas := TGlas.Create;
  except
    on E: Exception do
    begin
      Log.LogError('Bühnen-Oberfläche nicht verfügbar: ' + E.Message, 'UGlas');
      Glas := nil;
    end;
  end;
end;

procedure GlasEnde;
begin
  FreeAndNil(Glas);
end;

constructor TGlas.Create;
const
  Ecken: array[0..7] of GLfloat = (0, 0, 1, 0, 0, 1, 1, 1);
  Punkte: array[0..3] of byte = (255, 255, 255, 255);

  function NeueTextur(MitStufen: boolean): GLuint;
  begin
    glGenTextures(1, @Result);
    glBindTexture(GL_TEXTURE_2D, Result);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    if MitStufen then
      glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR_MIPMAP_LINEAR)
    else
      glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
  end;

begin
  inherited Create;
  glActiveTexture(GL_TEXTURE0);
  Baue(pGrund, SH_ECKEN, SH_TEILE + LF + SH_GRUND);
  Baue(pGlas, SH_ECKEN, SH_TEILE + LF + SH_GLAS);
  Baue(pSchatten, SH_ECKEN, SH_TEILE + LF + SH_SCHATTEN);
  Baue(pBild, SH_ECKEN, SH_TEILE + LF + SH_BILD);
  Baue(pRoehre, SH_ECKEN, SH_TEILE + LF + SH_ROEHRE);
  Baue(pSchrift, SH_SCHRIFT_ECKEN, SH_SCHRIFT);
  Baue(pFunken, SH_FUNKEN_ECKEN, SH_FUNKEN);

  glGenVertexArrays(1, @fVAO); glGenBuffers(1, @fVBO);
  glBindVertexArray(fVAO); glBindBuffer(GL_ARRAY_BUFFER, fVBO);
  glBufferData(GL_ARRAY_BUFFER, SizeOf(Ecken), @Ecken, GL_STATIC_DRAW);
  glEnableVertexAttribArray(0); glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, 0, nil);

  glGenVertexArrays(1, @fTextVAO); glGenBuffers(1, @fTextVBO);
  glBindVertexArray(fTextVAO); glBindBuffer(GL_ARRAY_BUFFER, fTextVBO);
  glEnableVertexAttribArray(0); glVertexAttribPointer(0, 4, GL_FLOAT, GL_FALSE, 0, nil);

  glGenVertexArrays(1, @fFunkenVAO); glGenBuffers(1, @fFunkenVBO);
  glBindVertexArray(fFunkenVAO); glBindBuffer(GL_ARRAY_BUFFER, fFunkenVBO);
  glEnableVertexAttribArray(0); glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, FUNKE_WERTE * 4, nil);
  glEnableVertexAttribArray(1); glVertexAttribPointer(1, 4, GL_FLOAT, GL_FALSE, FUNKE_WERTE * 4, PGLvoid(8));
  glEnableVertexAttribArray(2); glVertexAttribPointer(2, 4, GL_FLOAT, GL_FALSE, FUNKE_WERTE * 4, PGLvoid(24));
  glEnableVertexAttribArray(3); glVertexAttribPointer(3, 4, GL_FLOAT, GL_FALSE, FUNKE_WERTE * 4, PGLvoid(40));
  glBindVertexArray(0);

  fAbzug := NeueTextur(true);
  fWeiss := NeueTextur(false);
  glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, 1, 1, 0, GL_RGBA, GL_UNSIGNED_BYTE, @Punkte);

  fAtlasG := 2048;
  if (ScreenH > 1300) and (Renderer.MaxTextureSize >= 4096) then
    fAtlasG := 4096;
  fAtlas := NeueTextur(false);
  SetLength(fTafel, TAFEL);
  LeereAtlas;
  LadeSchriften;

  SetLength(Funken, MAX_FUNKEN);
  SetLength(fFunkenPuffer, MAX_FUNKEN * 6 * FUNKE_WERTE);
  Deckung := 1;
  S := 1;
  fLetzte := 0;
  fBereit := glGetError() = GL_NO_ERROR;
  if not fBereit then
    raise Exception.Create('OpenGL meldet einen Fehler beim Aufbau');
  Log.LogInfo('Bühnen-Oberfläche bereit', 'UGlas');
end;

destructor TGlas.Destroy;
var
  P: TProg;
  I, J: integer;
begin
  for P := Low(TProg) to High(TProg) do
    if fProg[P] <> 0 then
      glDeleteProgram(fProg[P]);
  glDeleteVertexArrays(1, @fVAO); glDeleteVertexArrays(1, @fTextVAO); glDeleteVertexArrays(1, @fFunkenVAO);
  glDeleteBuffers(1, @fVBO); glDeleteBuffers(1, @fTextVBO); glDeleteBuffers(1, @fFunkenVBO);
  glDeleteTextures(1, @fAbzug); glDeleteTextures(1, @fWeiss); glDeleteTextures(1, @fAtlas);
  if fVideoTex <> 0 then
  begin
    glDeleteTextures(1, @fVideoTex);
    glDeleteFramebuffers(1, @fVideoFBO);
  end;
  for I := 0 to 1 do
    for J := 0 to High(fGesicht[I]) do
      FT_Done_Face(fGesicht[I][J]);
  if fBibliothek <> nil then
    FT_Done_FreeType(fBibliothek);
  inherited;
end;

procedure TGlas.Baue(P: TProg; const Ecken, Flaeche: string);
var
  Kopf, Quelle, Meldung: AnsiString;
  Zeiger: PAnsiChar;
  E, F: GLuint;
  Ok, Laenge, Haupt, Neben: GLint;
  U: TUni;

  function Uebersetze(Art: GLenum; const T: AnsiString): GLuint;
  begin
    Quelle := Kopf + T;
    Zeiger := PAnsiChar(Quelle);
    Result := glCreateShader(Art);
    glShaderSource(Result, 1, @Zeiger, nil);
    glCompileShader(Result);
    glGetShaderiv(Result, GL_COMPILE_STATUS, @Ok);
    if Ok = 0 then
    begin
      SetLength(Meldung, 2000);
      Laenge := 0;
      glGetShaderInfoLog(Result, 2000, @Laenge, PAnsiChar(Meldung));
      SetLength(Meldung, Laenge);
      raise Exception.Create('Shader ' + IntToStr(Ord(P)) + ': ' + Meldung);
    end;
  end;

begin
  glGetIntegerv(GL_MAJOR_VERSION, @Haupt); glGetIntegerv(GL_MINOR_VERSION, @Neben);
  if (Haupt > 3) or ((Haupt = 3) and (Neben >= 2)) then
    Kopf := '#version 150' + LF
  else
    Kopf := '#version 130' + LF;
  E := Uebersetze(GL_VERTEX_SHADER, Ecken);
  F := Uebersetze(GL_FRAGMENT_SHADER, Flaeche);
  fProg[P] := glCreateProgram();
  glAttachShader(fProg[P], E); glAttachShader(fProg[P], F);
  glBindAttribLocation(fProg[P], 0, 'a'); glBindAttribLocation(fProg[P], 1, 'i');
  glBindAttribLocation(fProg[P], 2, 'c'); glBindAttribLocation(fProg[P], 3, 't');
  glLinkProgram(fProg[P]);
  glGetProgramiv(fProg[P], GL_LINK_STATUS, @Ok);
  glDeleteShader(E); glDeleteShader(F);
  if Ok = 0 then
    raise Exception.Create('Shader-Programm ' + IntToStr(Ord(P)) + ' lässt sich nicht verbinden');
  for U := Low(TUni) to High(TUni) do
    fOrt[P, U] := glGetUniformLocation(fProg[P], UNI_NAMEN[U]);
end;

{ ---------- Bild für Bild ---------- }

procedure TGlas.NeuesBild;
var
  Jetzt: Int64;
begin
  Jetzt := SDL_GetPerformanceCounter();
  if fLetzte = 0 then
    Dt := 0.016
  else
    Dt := Klem((Jetzt - fLetzte) / SDL_GetPerformanceFrequency(), 0.0005, 0.05);
  fLetzte := Jetzt;
  Zeit := Zeit + Dt;
  S := ScreenH / 1080;
  Deckung := 1;
  Spiegel := 0;
  fInnen := 0;
end;

procedure TGlas.Beginne;
begin
  Inc(fInnen);
  if fInnen > 1 then
    Exit;
  fMisch := Renderer.Blend;
  fTiefe := Renderer.DepthTest;
  glEnable(GL_BLEND);
  glDisable(GL_DEPTH_TEST);
  glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);
  glActiveTexture(GL_TEXTURE0);
  fAktiv := -1;
end;

procedure TGlas.Ende;
begin
  if fInnen = 0 then
    Exit;
  Dec(fInnen);
  if fInnen > 0 then
    Exit;
  glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
  Renderer.Blend := fMisch;
  Renderer.DepthTest := fTiefe;
  glBindVertexArray(0);
end;

procedure TGlas.Greif;
var
  X: integer;
begin
  Beginne;
  X := (ScreenAct - 1) * ScreenWPerScreen;
  if X < 0 then X := 0;
  glBindTexture(GL_TEXTURE_2D, fAbzug);
  if (fAbW <> ScreenWPerScreen) or (fAbH <> ScreenH) then
  begin
    fAbW := ScreenWPerScreen; fAbH := ScreenH;
    glCopyTexImage2D(GL_TEXTURE_2D, 0, GL_RGB, X, 0, fAbW, fAbH, 0);
  end
  else
    glCopyTexSubImage2D(GL_TEXTURE_2D, 0, 0, 0, X, 0, fAbW, fAbH);
  glGenerateMipmap(GL_TEXTURE_2D);
  Ende;
end;

procedure TGlas.Nimm(P: TProg);
begin
  if fAktiv = Ord(P) then
    Exit;
  glUseProgram(fProg[P]);
  fAktiv := Ord(P);
  glUniform1i(fOrt[P, uT], 0);
  glUniform2f(fOrt[P, uAufl], ScreenWPerScreen, ScreenH);
  glUniform2f(fOrt[P, uVers], Max(0, ScreenAct - 1) * ScreenWPerScreen, 0);
end;

function TGlas.Eins(P: TProg; U: TUni): GLint;
begin
  Result := fOrt[P, U];
end;

procedure TGlas.SetzeStil(P: TProg; const S: TStil; Tex: GLuint);
begin
  Nimm(P);
  glBindTexture(GL_TEXTURE_2D, Tex);
  glUniform1f(Eins(P, uA), S.A * Deckung);
  glUniform1f(Eins(P, uFase), S.Fase);
  glUniform1f(Eins(P, uLod), Max(0, S.Lod + Log2(Self.S)));
  glUniform1f(Eins(P, uBrech), S.Brech);
  glUniform1f(Eins(P, uHell), S.Hell);
  glUniform1f(Eins(P, uDeck), S.Deck);
  glUniform1f(Eins(P, uGlanz), S.Glanz);
  glUniform1f(Eins(P, uSchein), S.Schein);
  glUniform1f(Eins(P, uKante), S.Kante);
  glUniform1f(Eins(P, uLicht), S.Licht);
  glUniform3f(Eins(P, uTon), S.Ton.R, S.Ton.G, S.Ton.B);
  glUniform4f(Eins(P, uUV), S.U1, S.V1, S.U2, S.V2);
end;

procedure TGlas.Zeichne(P: TProg; const M: TMat; W, H: single);
begin
  glBindVertexArray(fVAO);
  glUniformMatrix4fv(fOrt[P, uM], 1, GL_FALSE, @M);
  glUniform2f(fOrt[P, uG], W, H);
  glUniform1f(fOrt[P, uSpiegel], Spiegel);
  glUniform1f(fOrt[P, uBoden], Boden);
  glDrawArrays(GL_TRIANGLE_STRIP, 0, 4);
end;

procedure TGlas.Grund(Tex: GLuint; const St: TStil; Seiten: single);
var
  T: TStil;
  F: single;
begin
  Beginne;
  T := St;
  // Bild füllend zuschneiden, falls es ein anderes Seitenverhältnis als der Bildschirm hat
  F := Seiten / (ScreenWPerScreen / ScreenH);
  if F > 1.01 then
  begin
    T.U1 := 0.5 - 0.5 / F; T.U2 := 0.5 + 0.5 / F;
  end
  else if F < 0.99 then
  begin
    T.V1 := 0.5 - 0.5 * F; T.V2 := 0.5 + 0.5 * F;
  end;
  SetzeStil(pGrund, T, Tex);
  if St.Lod <= 0 then
    glUniform1f(fOrt[pGrund, uLod], 0);
  glUniform1f(fOrt[pGrund, uZeit], Zeit);
  glUniform1f(fOrt[pGrund, uZoom], St.Zoom);
  glUniform2f(fOrt[pGrund, uVers], St.VersX, St.VersY);
  glUniform1f(fOrt[pGrund, uRand], 0);
  Zeichne(pGrund, Ein, 1920, 1080);
  Ende;
end;

procedure TGlas.Platte(const M: TMat; W, H, R: single; const St: TStil);
begin
  if (St.A * Deckung <= 0.003) or (W <= 0) or (H <= 0) then
    Exit;
  Beginne;
  SetzeStil(pGlas, St, fAbzug);
  glUniform1f(fOrt[pGlas, uR], Min(R, Min(W, H) / 2));
  glUniform1f(fOrt[pGlas, uRand], 2);
  Zeichne(pGlas, M, W, H);
  Ende;
end;

procedure TGlas.Schatten(const M: TMat; W, H, R, Weich, A: single);
begin
  if (A * Deckung <= 0.003) or (W <= 0) or (H <= 0) then
    Exit;
  Beginne;
  Nimm(pSchatten);
  glUniform1f(fOrt[pSchatten, uR], Min(R, Min(W, H) / 2));
  glUniform1f(fOrt[pSchatten, uWeich], Weich);
  glUniform1f(fOrt[pSchatten, uRand], Weich * 1.05);
  glUniform1f(fOrt[pSchatten, uA], A * Deckung);
  glUniform1f(fOrt[pSchatten, uPlus], 0);
  glUniform3f(fOrt[pSchatten, uTon], 0, 0, 0);
  Zeichne(pSchatten, M, W, H);
  Ende;
end;

procedure TGlas.Leucht(const M: TMat; W, H, R, Weich, A: single; const T: TTon);
begin
  if (A * Deckung <= 0.003) or (W <= 0) or (H <= 0) then
    Exit;
  Beginne;
  Nimm(pSchatten);
  glUniform1f(fOrt[pSchatten, uR], Min(R, Min(W, H) / 2));
  glUniform1f(fOrt[pSchatten, uWeich], Weich);
  glUniform1f(fOrt[pSchatten, uRand], Weich * 1.05);
  glUniform1f(fOrt[pSchatten, uA], A * Deckung);
  glUniform1f(fOrt[pSchatten, uPlus], 1);
  glUniform3f(fOrt[pSchatten, uTon], T.R, T.G, T.B);
  Zeichne(pSchatten, M, W, H);
  Ende;
end;

procedure TGlas.Flaeche(const M: TMat; W, H, R: single; const T: TTon; A: single);
begin
  if (A * Deckung <= 0.003) or (W <= 0) or (H <= 0) then
    Exit;
  Beginne;
  Nimm(pSchatten);
  glUniform1f(fOrt[pSchatten, uR], Min(R, Min(W, H) / 2));
  glUniform1f(fOrt[pSchatten, uWeich], 0.8 / Max(S, 0.4));
  glUniform1f(fOrt[pSchatten, uRand], 3);
  glUniform1f(fOrt[pSchatten, uA], A * Deckung);
  glUniform1f(fOrt[pSchatten, uPlus], 0);
  glUniform3f(fOrt[pSchatten, uTon], T.R, T.G, T.B);
  Zeichne(pSchatten, M, W, H);
  Ende;
end;

procedure TGlas.Bild(Tex: GLuint; const M: TMat; W, H, R: single; const St: TStil; Vormultiplizieren: boolean);
begin
  if (Tex = 0) or (St.A * Deckung <= 0.003) or (W <= 0) or (H <= 0) then
    Exit;
  Beginne;
  SetzeStil(pBild, St, Tex);
  glUniform1f(fOrt[pBild, uR], Min(R, Min(W, H) / 2));
  glUniform1f(fOrt[pBild, uRand], 0);
  glUniform1f(fOrt[pBild, uVorm], Ord(Vormultiplizieren));
  Zeichne(pBild, M, W, H);
  Ende;
end;

function TGlas.VideoBild(T: TTexture): GLuint;
const
  B = 640;
  H = 640;
var
  Feld: array[0..3] of GLint;
  Vorher: GLint;
  Schere: boolean;
begin
  Result := 0;
  if not Assigned(T) then
    Exit;
  if fVideoTex = 0 then
  begin
    glGenTextures(1, @fVideoTex);
    glBindTexture(GL_TEXTURE_2D, fVideoTex);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, B, H, 0, GL_RGBA, GL_UNSIGNED_BYTE, nil);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    glGenFramebuffers(1, @fVideoFBO);
  end;
  glGetIntegerv(GL_VIEWPORT, @Feld[0]);
  glGetIntegerv(GL_FRAMEBUFFER_BINDING, @Vorher);
  Schere := Renderer.ScissorTest;
  Renderer.ScissorTest := false;
  glBindFramebuffer(GL_FRAMEBUFFER, fVideoFBO);
  glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, fVideoTex, 0);
  if glCheckFramebufferStatus(GL_FRAMEBUFFER) = GL_FRAMEBUFFER_COMPLETE then
  begin
    glViewport(0, 0, B, H);
    glDisable(GL_DEPTH_TEST);
    T.X := 0; T.Y := 0; T.Z := 0; T.W := 800; T.H := 600; T.Alpha := 1;
    Renderer.DrawTexture(T);
    if Renderer.DepthTest then
      glEnable(GL_DEPTH_TEST);
    Result := fVideoTex;
  end;
  glBindFramebuffer(GL_FRAMEBUFFER, Vorher);
  glViewport(Feld[0], Feld[1], Feld[2], Feld[3]);
  Renderer.ScissorTest := Schere;
end;

procedure TGlas.Roehre(const M: TMat; W, H: single; const St: TStil);
begin
  if (St.A * Deckung <= 0.003) or (W <= 0) or (H <= 0) then
    Exit;
  Beginne;
  SetzeStil(pRoehre, St, fAbzug);
  glUniform1f(fOrt[pRoehre, uRand], 2);
  glUniform1f(fOrt[pRoehre, uVon], St.Von);
  glUniform1f(fOrt[pRoehre, uBis], St.Bis);
  glUniform1f(fOrt[pRoehre, uGold], St.Gold);
  glUniform1f(fOrt[pRoehre, uWelle], St.Welle);
  glUniform1f(fOrt[pRoehre, uZeit], Zeit);
  glUniform3f(fOrt[pRoehre, uHellTon], St.HellTon.R, St.HellTon.G, St.HellTon.B);
  Zeichne(pRoehre, M, W, H);
  Ende;
end;

{ ---------- Schrift ---------- }

procedure TGlas.LadeSchriften;
const
  DATEIEN: array[0..1, 0..2] of string = (
    ('Archivo/Archivo-Mittel.ttf', 'NotoSans/GoNotoKurrent-Regular.ttf', 'NotoSans/GoNotoCurrent-Regular.ttf'),
    ('Archivo/Archivo-Fett.ttf', 'NotoSans/GoNotoKurrent-Bold.ttf', 'NotoSans/GoNotoCurrent-Bold.ttf'));
var
  I, J, K: integer;
  Datei: IPath;
  G: FT_Face;
begin
  if (fBibliothek = nil) and (FT_Init_FreeType(fBibliothek) <> 0) then
    raise Exception.Create('FreeType lässt sich nicht starten');
  for I := 0 to 1 do
  begin
    SetLength(fGesicht[I], 0);
    for J := 0 to 2 do
      for K := 0 to FontPaths.Count - 1 do
      begin
        Datei := IPath(FontPaths[K]).Append(DATEIEN[I, J]);
        if Datei.IsFile and (FT_New_Face(fBibliothek, PChar(Datei.ToNative), 0, G) = 0) then
        begin
          SetLength(fGesicht[I], Length(fGesicht[I]) + 1);
          fGesicht[I][High(fGesicht[I])] := G;
          Break;
        end;
      end;
    SetLength(fPixel[I], Length(fGesicht[I]));
    if Length(fGesicht[I]) = 0 then
      raise Exception.Create('Schriftdateien der Bühnen-Oberfläche fehlen');
  end;
end;

procedure TGlas.LeereAtlas;
var
  I: integer;
  Leer: array of byte;
begin
  for I := 0 to High(fTafel) do
    fTafel[I].Belegt := false;
  fAX := 1; fAY := 1; fAZ := 0;
  glBindTexture(GL_TEXTURE_2D, fAtlas);
  SetLength(Leer, fAtlasG * fAtlasG);  // mit Nullen gefüllt, sonst wäre der Inhalt zufällig
  glTexImage2D(GL_TEXTURE_2D, 0, GL_RED, fAtlasG, fAtlasG, 0, GL_RED, GL_UNSIGNED_BYTE, @Leer[0]);
end;

function TGlas.HoleGlyphe(Schnitt, Groesse: integer; Code: cardinal): integer;
var
  Satz, J, B, H, Y, Zahl: integer;
  Index: cardinal;
  G: FT_Face;
  Puffer: array of byte;
begin
  Satz := Schnitt * 1000 + Groesse;
  Result := integer((Code * 2654435761 + cardinal(Satz) * 40503) and (TAFEL - 1));
  Zahl := 0;
  while fTafel[Result].Belegt do
  begin
    if (fTafel[Result].Code = Code) and (fTafel[Result].Satz = Satz) then
      Exit;
    Result := (Result + 1) and (TAFEL - 1);
    Inc(Zahl);
    if Zahl > TAFEL - 64 then
    begin
      LeereAtlas;
      Break;
    end;
  end;

  // passende Schrift suchen; fehlt das Zeichen überall, bleibt das Ersatzzeichen der ersten Schrift
  Index := 0;
  J := 0;
  while J <= High(fGesicht[Schnitt]) do
  begin
    Index := FT_Get_Char_Index(fGesicht[Schnitt][J], Code);
    if Index <> 0 then
      Break;
    Inc(J);
  end;
  if J > High(fGesicht[Schnitt]) then
    J := 0;
  G := fGesicht[Schnitt][J];
  if fPixel[Schnitt][J] <> Groesse then
  begin
    FT_Set_Pixel_Sizes(G, 0, Groesse);
    fPixel[Schnitt][J] := Groesse;
  end;

  with fTafel[Result] do
  begin
    Belegt := true;
    FillChar(U1, SizeOf(single) * 9, 0);
  end;
  fTafel[Result].Code := Code;
  fTafel[Result].Satz := Satz;
  fTafel[Result].Gesicht := J;
  fTafel[Result].Index := Index;
  if FT_Load_Glyph(G, Index, FT_LOAD_RENDER or FT_LOAD_NO_HINTING) <> 0 then
    Exit;
  B := G.glyph.bitmap.width;
  H := G.glyph.bitmap.rows;
  fTafel[Result].Vor := G.glyph.advance.x / 64;
  if (B <= 0) or (H <= 0) or (G.glyph.bitmap.pitch < B) then
    Exit;

  if fAX + B + 2 > fAtlasG then
  begin
    fAX := 1; fAY := fAY + fAZ + 2; fAZ := 0;
  end;
  if fAY + H + 2 > fAtlasG then
  begin
    // Atlas voll: neu beginnen, das Zeichen danach erneut anlegen
    LeereAtlas;
    Result := HoleGlyphe(Schnitt, Groesse, Code);
    Exit;
  end;

  SetLength(Puffer, B * H);
  for Y := 0 to H - 1 do
    Move((PByte(G.glyph.bitmap.buffer) + Y * G.glyph.bitmap.pitch)^, Puffer[Y * B], B);
  glBindTexture(GL_TEXTURE_2D, fAtlas);
  glPixelStorei(GL_UNPACK_ALIGNMENT, 1);
  glTexSubImage2D(GL_TEXTURE_2D, 0, fAX, fAY, B, H, GL_RED, GL_UNSIGNED_BYTE, @Puffer[0]);
  glPixelStorei(GL_UNPACK_ALIGNMENT, 4);
  fTafel[Result].U1 := fAX / fAtlasG; fTafel[Result].V1 := fAY / fAtlasG;
  fTafel[Result].U2 := (fAX + B) / fAtlasG; fTafel[Result].V2 := (fAY + H) / fAtlasG;
  fTafel[Result].L := G.glyph.bitmap_left; fTafel[Result].O := G.glyph.bitmap_top;
  fTafel[Result].B := B; fTafel[Result].H := H;
  fAX := fAX + B + 2;
  fAZ := Max(fAZ, H);
end;

{* liest ein UTF-8-Zeichen; ungültige Bytes werden einzeln übergangen *}
function Naechstes(const T: UTF8String; var I: integer): cardinal;
var
  C: byte;
  N, K: integer;
begin
  C := Ord(T[I]);
  Inc(I);
  if C < $80 then begin Result := C; Exit; end;
  if (C and $E0) = $C0 then begin N := 1; Result := C and $1F; end
  else if (C and $F0) = $E0 then begin N := 2; Result := C and $0F; end
  else if (C and $F8) = $F0 then begin N := 3; Result := C and $07; end
  else begin Result := Ord('?'); Exit; end;
  for K := 1 to N do
  begin
    if (I > Length(T)) or ((Ord(T[I]) and $C0) <> $80) then begin Result := Ord('?'); Exit; end;
    Result := (Result shl 6) or (Ord(T[I]) and $3F);
    Inc(I);
  end;
end;

function Stufe(P: single): integer;
var
  I: integer;
begin
  for I := 0 to High(STUFEN) do
    if STUFEN[I] >= P - 0.4 then
    begin
      Result := STUFEN[I];
      Exit;
    end;
  Result := STUFEN[High(STUFEN)];
end;

function Laufweite(G: single): single;
begin
  if G > 50 then Result := -0.012 else Result := 0;
end;

function TGlas.Text(const T: UTF8String; const M: TMat; X, Y, G: single; Fett: boolean; Aus: single; const Ton: TTon; A: single): single;
var
  I, K, N, V, Schnitt, Gr: integer;
  F, P, X1, Y1, X2, Y2: single;
  Code: cardinal;
  Alt: TGlyphe;
  Neu: TGlyphe;
  Abstand: FT_Vector;
  HatAlt: boolean;

  procedure Ecke(EX, EY, EU, EV: single);
  begin
    fPuffer[N] := EX; fPuffer[N + 1] := EY; fPuffer[N + 2] := EU; fPuffer[N + 3] := EV;
    Inc(N, 4);
  end;

begin
  Result := 0;
  if (T = '') or (G <= 0) then
    Exit;
  Schnitt := Ord(Fett);
  Gr := Stufe(G * S);
  F := G / Gr;
  if Aus <> 0 then
    X := X - Breite(T, G, Fett) * Aus;
  if Length(fPuffer) < Length(T) * 24 then
    SetLength(fPuffer, Length(T) * 24 + 480);
  Beginne;
  // zuerst alle Zeichen sicherstellen, damit ein voller Atlas nicht mitten in der Zeile geleert wird
  for K := 1 to 2 do
  begin
    I := 1;
    while I <= Length(T) do
      HoleGlyphe(Schnitt, Gr, Naechstes(T, I));
  end;
  P := 0; N := 0; I := 1; HatAlt := false;
  FillChar(Alt, SizeOf(Alt), 0);
  while I <= Length(T) do
  begin
    Code := Naechstes(T, I);
    if Code < 32 then
      Continue;
    Neu := fTafel[HoleGlyphe(Schnitt, Gr, Code)];
    if HatAlt and (Alt.Gesicht = 0) and (Neu.Gesicht = 0) then
    begin
      Abstand.x := 0;
      FT_Get_Kerning(fGesicht[Schnitt][0], Alt.Index, Neu.Index, FT_KERNING_UNSCALED, Abstand);
      P := P + Abstand.x / fGesicht[Schnitt][0].units_per_EM * Gr;
    end;
    if Neu.B > 0 then
    begin
      X1 := X + (P + Neu.L) * F; X2 := X1 + Neu.B * F;
      Y1 := Y - Neu.O * F; Y2 := Y1 + Neu.H * F;
      Ecke(X1, Y1, Neu.U1, Neu.V1); Ecke(X2, Y1, Neu.U2, Neu.V1); Ecke(X1, Y2, Neu.U1, Neu.V2);
      Ecke(X2, Y1, Neu.U2, Neu.V1); Ecke(X2, Y2, Neu.U2, Neu.V2); Ecke(X1, Y2, Neu.U1, Neu.V2);
    end;
    P := P + Neu.Vor + Laufweite(G) * Gr;
    Alt := Neu; HatAlt := true;
  end;
  Result := P * F;
  V := N div 4;
  if (V > 0) and (A * Deckung > 0.003) then
  begin
    Nimm(pSchrift);
    glBindTexture(GL_TEXTURE_2D, fAtlas);
    glUniform1f(fOrt[pSchrift, uA], A * Deckung);
    glUniform3f(fOrt[pSchrift, uTon], Ton.R, Ton.G, Ton.B);
    glUniform1f(fOrt[pSchrift, uSpiegel], Spiegel);
    glUniform1f(fOrt[pSchrift, uBoden], Boden);
    glUniformMatrix4fv(fOrt[pSchrift, uM], 1, GL_FALSE, @M);
    glBindVertexArray(fTextVAO);
    glBindBuffer(GL_ARRAY_BUFFER, fTextVBO);
    glBufferData(GL_ARRAY_BUFFER, N * 4, @fPuffer[0], GL_STREAM_DRAW);
    glDrawArrays(GL_TRIANGLES, 0, V);
  end;
  Ende;
end;

function TGlas.Breite(const T: UTF8String; G: single; Fett: boolean): single;
var
  I, Schnitt, Gr, Nr: integer;
  Code: cardinal;
  Alt, Ges: integer;
  Index: cardinal;
  Abstand: FT_Vector;
begin
  Result := 0;
  if (T = '') or (G <= 0) then
    Exit;
  Schnitt := Ord(Fett);
  Gr := Stufe(G * S);
  Alt := -1; Ges := 1; I := 1; Index := 0;
  while I <= Length(T) do
  begin
    Code := Naechstes(T, I);
    if Code < 32 then
      Continue;
    Nr := HoleGlyphe(Schnitt, Gr, Code);
    if (Alt >= 0) and (Ges = 0) and (fTafel[Nr].Gesicht = 0) then
    begin
      Abstand.x := 0;
      FT_Get_Kerning(fGesicht[Schnitt][0], Index, fTafel[Nr].Index, FT_KERNING_UNSCALED, Abstand);
      Result := Result + Abstand.x / fGesicht[Schnitt][0].units_per_EM * Gr;
    end;
    Result := Result + fTafel[Nr].Vor + Laufweite(G) * Gr;
    Alt := Nr; Ges := fTafel[Nr].Gesicht; Index := fTafel[Nr].Index;
  end;
  Result := Result * G / Gr;
end;

function TGlas.TextIn(const T: UTF8String; const M: TMat; X, Y, G, MaxB: single; Fett: boolean; Aus: single; const Ton: TTon; A: single): single;
var
  B: single;
  Kurz: UTF8String;
begin
  B := Breite(T, G, Fett);
  if B <= MaxB then
  begin
    Result := Text(T, M, X, Y, G, Fett, Aus, Ton, A);
    Exit;
  end;
  // erst bis auf 72 Prozent verkleinern, danach kürzen
  G := Max(G * MaxB / B, G * 0.72);
  Kurz := T;
  if Breite(T, G, Fett) > MaxB + 1 then
    while (Kurz <> '') and (Breite(Kurz + U8('…'), G, Fett) > MaxB) do
      repeat
        SetLength(Kurz, Length(Kurz) - 1);
      until (Kurz = '') or ((Ord(Kurz[Length(Kurz)]) and $80) = 0) or ((Ord(Kurz[Length(Kurz)]) and $C0) = $C0) or
            (Breite(Kurz, G, Fett) > 0) and ((Length(Kurz) = Length(T)) or ((Ord(T[Length(Kurz) + 1]) and $C0) <> $80));
  if Kurz <> T then
    Kurz := TrimRight(Kurz) + U8('…');
  Result := Text(Kurz, M, X, Y, G, Fett, Aus, Ton, A);
end;

function TGlas.Zahl(const T: UTF8String; const M: TMat; X, Y, G, Aus: single; const Ton: TTon; A: single): single;
var
  I: integer;
  Z, B: single;

  function Weite(C: AnsiChar): single;
  begin
    if C in ['0'..'9'] then Result := Z else Result := Breite(C, G, true);
  end;

begin
  Z := G * 0.635;
  B := 0;
  for I := 1 to Length(T) do
    B := B + Weite(T[I]);
  X := X - B * Aus;
  for I := 1 to Length(T) do
  begin
    Text(T[I], M, X + Weite(T[I]) / 2, Y, G, true, 0.5, Ton, A);
    X := X + Weite(T[I]);
  end;
  Result := B;
end;

{ ---------- Partikel ---------- }

procedure TGlas.Funke(const F: TFunke);
begin
  if FunkenZahl >= MAX_FUNKEN then
    Exit;
  Funken[FunkenZahl] := F;
  Funken[FunkenZahl].Alt := 0;
  Funken[FunkenZahl].Schirm := Schirm;
  if F.A = 0 then Funken[FunkenZahl].A := 1;
  if F.Rei = 0 then Funken[FunkenZahl].Rei := 0.9;
  Inc(FunkenZahl);
end;

procedure TGlas.FunkenWeg;
begin
  FunkenZahl := 0;
end;

procedure TGlas.FunkenWeiter;
var
  I: integer;
  K: single;
begin
  I := FunkenZahl - 1;
  while I >= 0 do
  begin
    with Funken[I] do
    begin
      Alt := Alt + Dt;
      K := Power(Rei, Dt * 6);
      VX := VX * K; VY := VY * K + G * Dt; VZ := VZ * K;
      X := X + VX * Dt; Y := Y + VY * Dt; Z := Z + VZ * Dt;
      Rot := Rot + Dreh * Dt;
    end;
    if Funken[I].Alt > Funken[I].L then
    begin
      Dec(FunkenZahl);
      Funken[I] := Funken[FunkenZahl];
    end;
    Dec(I);
  end;
end;

procedure TGlas.FunkenMalen;
const
  EX: array[0..5] of single = (0, 1, 0, 1, 1, 0);
  EY: array[0..5] of single = (0, 0, 1, 0, 1, 1);
var
  I, J, N: integer;
  Anteil, Staerke, Radius: single;
  F: TFunke;
begin
  if FunkenZahl = 0 then
    Exit;
  N := 0;
  for I := 0 to FunkenZahl - 1 do
  begin
    // kein "with": Die Felder heißen teils wie Rechengrößen. Früher wuchs dadurch die gespeicherte
    // Größe R mit jedem Bild, bis die Lichtpunkte den ganzen Schirm überdeckten.
    F := Funken[I];
    Anteil := Klem(F.Alt / F.L);
    Staerke := Min(1, Anteil * 9) * Power(1 - Anteil, 1.3) * F.A;
    if F.Blink <> 0 then
      Staerke := Staerke * (0.45 + 0.55 * Sin(F.Alt * F.Blink + F.X));
    Radius := F.R * (1.15 - 0.45 * Anteil);
    Staerke := Max(0, Staerke) * Deckung;
    if (F.Schirm <> 0) and (Schirm <> 0) and (F.Schirm <> Schirm) then
      Staerke := 0;
    for J := 0 to 5 do
    begin
      fFunkenPuffer[N] := EX[J]; fFunkenPuffer[N + 1] := EY[J];
      fFunkenPuffer[N + 2] := F.X; fFunkenPuffer[N + 3] := F.Y; fFunkenPuffer[N + 4] := F.Z; fFunkenPuffer[N + 5] := Radius;
      fFunkenPuffer[N + 6] := F.Ton.R; fFunkenPuffer[N + 7] := F.Ton.G; fFunkenPuffer[N + 8] := F.Ton.B; fFunkenPuffer[N + 9] := Staerke;
      fFunkenPuffer[N + 10] := F.Stern; fFunkenPuffer[N + 11] := F.Rot; fFunkenPuffer[N + 12] := 0; fFunkenPuffer[N + 13] := 0;
      Inc(N, FUNKE_WERTE);
    end;
  end;
  Beginne;
  Nimm(pFunken);
  glBindVertexArray(fFunkenVAO);
  glBindBuffer(GL_ARRAY_BUFFER, fFunkenVBO);
  glBufferData(GL_ARRAY_BUFFER, N * 4, @fFunkenPuffer[0], GL_STREAM_DRAW);
  glDrawArrays(GL_TRIANGLES, 0, FunkenZahl * 6);
  Ende;
end;

end.
