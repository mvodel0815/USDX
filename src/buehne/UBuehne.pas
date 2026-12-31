{* UltraStar Deluxe - Karaoke Game
 *
 * Bühnen-Oberfläche, gemeinsame Ebene: Skin-Farben, Hintergrund, wiederkehrende Bausteine und die Übersetzung aller
 * vorhandenen Menüelemente (Schaltflächen, Auswahlzeilen, Flächen, Tastenhinweise) in Glas.
 *
 * Die Menüs behalten Aufbau und Logik. Nur das Zeichnen wird umgelenkt: Jedes Element fragt über MalTextur, ob seine
 * Textur in dieser Oberfläche eine andere Gestalt hat. Welche das ist, steht in RolleVon.
 *
 * Aktiv ist die Oberfläche, wenn das Theme "Buehne" gewählt ist und OpenGL 3 vorliegt. Ohne OpenGL 3 zeichnet dasselbe
 * Theme mit den Texturen des Themes Modern weiter.
 *}

unit UBuehne;

interface

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{$I switches.inc}

uses
  UGlas,
  URenderer;

const
  BODEN = 188;    // Höhe des spiegelnden Bodens
  GOLD: TTon = (R: 1; G: 0.79; B: 0.20);
  HELLGRAU: TTon = (R: 0.79; G: 0.83; B: 0.90);
  DUNKEL: TTon = (R: 0.063; G: 0.075; B: 0.12);

type
  TRolle = (roUnbekannt, roBild, roLeer, roTaste, roTafel, roDialog, roLeiste, roHinweis, roZeile, roRahmen, roMarke, roLinie);

  TSkinTon = record
    Akzent, Glas: TTon;
    Licht, Hell: single;
  end;

  TBuehne = class
    private
      fAn: boolean;
      fHinter: TTexture;           // Hintergrund des Skins
      fHinterSeiten: single;
      fStaubRest: single;
      fSchirm: Pointer;
      fSeit: single;
      fThemeName, fSkinName: string;
    public
      Skin: TSkinTon;
      Unschaerfe: single;          // Hintergrund der allgemeinen Menüs
      OhneSchrift: integer;        // > 0: Text zeichnet die normale Schrift (Liedtexte mit Verlauf)
      Aussen: integer;             // > 0: ein eigener Bildschirm zeichnet, allgemeine Ersetzung aus

      procedure ThemeGeladen(const ThemeName, SkinName: string);
      procedure GlasBereit;        // nach dem Anlegen des Grafikkerns: das Theme wird schon vorher geladen
      procedure Takt;              // einmal je Bild
      destructor Destroy; override;

      function MalTextur(T: TTexture; Gewaehlt: boolean; var Fokus: single): boolean;
      function MalStatisch(T: TTexture): boolean;
      procedure Zeile(X, Y, B, H, WX, WB: single; Gewaehlt: boolean; var Fokus: single);
      procedure Hintergrund(Lod: single; Hell: single = 1);
      procedure Staub;
      {* füllt den Bildschirm mit dem weichgezeichneten Bild, damit schmale Bilder keine schwarzen Ränder haben *}
      procedure Fuellung(T: TTexture);

      procedure Taste(const M: TMat; W, H, G: single; const Text: UTF8String; An: boolean; A: single = 1);
      procedure TasteTon(const M: TMat; W, H, G: single; const Text: UTF8String; An: boolean; const Farbe: TTon; A: single = 1; Lauf: single = -9);
      {* rundes Bild mit farbigem Rand; ohne eigenes Bild steht dort der erste Buchstabe des Namens *}
      procedure Kopf(Tex: TTexture; const M: TMat; X, Y, D: single; const Farbe: TTon; A: single = 1; const Name: UTF8String = '');
      procedure BodenSchatten(X, Z, B, A: single);
      function Lauf(Dauer: single): single;     // wandernder Lichtstreifen
      {* Sekunden seit dem Öffnen des Bildschirms; Schirm ist dessen Zeiger *}
      function Seit(Schirm: Pointer): single;
      function E(Start, Dauer: single): single;  // Auftritt, läuft weich aus
      function EF(Start, Dauer: single): single; // Auftritt, federt

      property An: boolean read fAn;
  end;

var
  Buehne: TBuehne;

function BuehneAn: boolean;
function RolleVon(T: TTexture): TRolle;
{* kräftige Spielerfarben, abgestimmt auf die Leuchtnoten; Index wie in den Optionen (1 = Blau) *}
function SpielerTon(Farbe: integer): TTon;
function SpielerHell(Farbe: integer): TTon;
function MX(X: single): single;  // Menüraster -> Einheiten
function MY(Y: single): single;
function TexHandle(T: TTexture): cardinal;

implementation

uses
  Classes,
  IniFiles,
  Math,
  StrUtils,
  SysUtils,
  UCommon,
  UGraphic,
  ULog,
  UPath,
  USkins,
  UThemes,
  UUnicodeUtils;

function BuehneAn: boolean;
begin
  Result := Assigned(Buehne) and Buehne.fAn;
end;

function MX(X: single): single;
begin
  Result := X * RX - 960;
end;

function MY(Y: single): single;
begin
  Result := Y * RY - 540;
end;

function TexHandle(T: TTexture): cardinal;
begin
  if Assigned(T) then Result := T.Handle else Result := 0;
end;

function SpielerTon(Farbe: integer): TTon;
var
  C: TRGB;
  H: single;
begin
  case Farbe of
    1: Result := Ton($1684FF);
    2: Result := Ton($FF2546);
    3: Result := Ton($0DDC7C);
    4: Result := Ton($FFD21F);
    5: Result := Ton($FF8A1F);
    6: Result := Ton($FF5FB0);
    7: Result := Ton($A54BFF);
    else
    begin
      C := GetPlayerColor(Farbe);
      H := Max(0.02, Max(C.R, Max(C.G, C.B)));
      Result := Ton(C.R / H, C.G / H, C.B / H);
    end;
  end;
end;

function SpielerHell(Farbe: integer): TTon;
begin
  Result := TonMisch(SpielerTon(Farbe), WEISS, 0.62);
end;

{* ordnet einer Textur anhand ihres Dateinamens die Gestalt in dieser Oberfläche zu *}
function RolleVon(T: TTexture): TRolle;
var
  N: string;
  P: integer;
begin
  Result := roBild;
  if not Assigned(T) then
    Exit;
  if T.Rolle <> 0 then
  begin
    Result := TRolle(T.Rolle);
    Exit;
  end;
  if Assigned(T.Name) and T.Name.IsSet then
  begin
    N := LowerCase(ChangeFileExt(T.Name.GetName.ToNative, ''));
    P := Pos(']', N);
    if (P > 0) and (Copy(N, 1, 1) = '[') then
    begin
      case IndexStr(Copy(N, 2, P - 2), ['main', 'special', 'button', 'interface', 'menu', 'stat', 'jukebox', 'party', 'score', 'name', 'icon', 'sing', 'song', 'helper']) of
        0: case IndexStr(Copy(N, P + 1, 99), ['button', 'buttonf', 'mainbar', 'selectbg', 'playernumberbox', 'songselection1', 'songselection2', 'songselection3', 'songselection4', 'songselection5']) of
             0, 1: Result := roTaste;
             2, 3: Result := roZeile;
             4: Result := roMarke;
             5..9: Result := roTafel;
           end;
        1: case IndexStr(Copy(N, P + 1, 99), ['bar1', 'bar2']) of
             0: Result := roLeer;
             1: Result := roLeiste;
           end;
        2: Result := roHinweis;
        3: if StartsStr('dialog', Copy(N, P + 1, 99)) then Result := roDialog;
        4: Result := roDialog;
        5: if StartsStr('mainbg2', Copy(N, P + 1, 99)) then Result := roTafel else Result := roLeer; // Kopf- und Fußstreifen gehören zur Tafel
        6: case IndexStr(Copy(N, P + 1, 99), ['songlist', 'title', 'timebarbg', 'timebarsongmenubg', 'currentsong', 'songoptions']) of
             0..5: Result := roTafel;
           end;
        7: case IndexStr(Copy(N, P + 1, 99), ['playerbutton', 'playerteambutton', 'roundteambutton', 'winteambutton1', 'winteambutton2', 'winteambutton3', 'roundbg1', 'roundbg2', 'roundbg3', 'roundbg4', 'scorebg1', 'scorebg2', 'playerselectbg', 'teampoints']) of
             0..5, 12: Result := roTaste;
             6..11: Result := roTafel;
             13: Result := roMarke;
           end;
        8: if Copy(N, P + 1, 99) = 'buttonsendscore' then Result := roTaste;
        9: if Copy(N, P + 1, 99) = 'frame' then Result := roRahmen else if Copy(N, P + 1, 99) = 'select' then Result := roLeer;
        10: if StartsStr('song_', Copy(N, P + 1, 99)) then Result := roBild else Result := roLeer; // Kopfsymbole entfallen, Titel steht frei
        12: if (Copy(N, P + 1, 99) = 'message') or StartsStr('duetsinger', Copy(N, P + 1, 99)) then Result := roTafel;
        13: if Copy(N, P + 1, 99) = 'rectangle' then Result := roTaste;
      end;
    end;
  end;
  T.Rolle := Ord(Result);
end;

{ ---------- Skin ---------- }

procedure TBuehne.ThemeGeladen(const ThemeName, SkinName: string);
var
  Datei: IPath;
  I, Nr: integer;
  Q: TMemIniFile;

  function Farbe(const N: string; Vorgabe: cardinal): TTon;
  begin
    Result := Ton(cardinal(StrToIntDef('$' + Q.ReadString('Buehne', N, ''), integer(Vorgabe))));
  end;

  function Wert(const N: string; Vorgabe: single): single;
  var
    F: TFormatSettings;
  begin
    F := DefaultFormatSettings;
    F.DecimalSeparator := '.';
    Result := StrToFloatDef(Q.ReadString('Buehne', N, ''), Vorgabe, F);
  end;

begin
  fThemeName := ThemeName;
  fSkinName := SkinName;
  fAn := Assigned(Glas) and Glas.Bereit and (SameText(ThemeName, 'Bühne'));
  FreeAndNil(fHinter);
  Unschaerfe := 0;  // Ladeschirm zeichnet je Lied ein Bild, deshalb ohne Unschärfe
  if not fAn then
    Exit;

  Nr := USkins.Skin.GetSkinNumber(SkinName, ThemeName);
  Q := TMemIniFile.Create(USkins.Skin.Skin[Nr].Path.Append(USkins.Skin.Skin[Nr].FileName).ToNative);
  try
    Skin.Akzent := Farbe('Akzent', $FF8A5C);
    Skin.Glas := Farbe('Glas', $FFE9DF);
    Skin.Licht := Wert('Licht', 0);
    Skin.Hell := Wert('Hell', 1);
  finally
    Q.Free;
  end;

  Datei := USkins.Skin.GetTextureFileName('MainBG');
  fHinter := Renderer.LoadTexture(Datei, TEXTURE_TYPE_PLAIN, 0);
  if not Assigned(fHinter) then
  begin
    Log.LogError('Hintergrund des Skins fehlt: ' + Datei.ToNative, 'UBuehne');
    fAn := false;
    Exit;
  end;
  fHinterSeiten := fHinter.W / Max(1, fHinter.H);
end;

procedure TBuehne.GlasBereit;
begin
  ThemeGeladen(fThemeName, fSkinName);
end;

destructor TBuehne.Destroy;
begin
  FreeAndNil(fHinter);
  inherited;
end;

procedure TBuehne.Takt;
begin
  Glas.FunkenWeiter;
  fSeit := fSeit + Glas.Dt;
end;

function TBuehne.Seit(Schirm: Pointer): single;
begin
  if fSchirm <> Schirm then
  begin
    fSchirm := Schirm;
    fSeit := 0;
    Glas.FunkenWeg;
  end;
  Unschaerfe := 1.8;
  Result := fSeit;
end;

function TBuehne.E(Start, Dauer: single): single;
begin
  Result := Aus3((fSeit - Start) / Dauer);
end;

function TBuehne.EF(Start, Dauer: single): single;
begin
  Result := Feder((fSeit - Start) / Dauer);
end;

function TBuehne.Lauf(Dauer: single): single;
begin
  Result := Frac(Glas.Zeit / Dauer) * 4.2 - 1.6;
end;

{ ---------- Bausteine ---------- }

procedure TBuehne.Hintergrund(Lod: single; Hell: single);
var
  St: TStil;
  D: single;
begin
  Glas.Beginne;
  D := Glas.Deckung;
  Glas.Deckung := 1;
  St := VOR;
  St.Lod := Lod;
  St.Hell := Skin.Hell * Hell;
  St.Licht := Skin.Licht;
  St.Zoom := 1.06 + 0.012 * Sin(Glas.Zeit * 0.11);
  St.VersX := 0.010 * Sin(Glas.Zeit * 0.07);
  St.VersY := 0.006 * Cos(Glas.Zeit * 0.09);
  Glas.Grund(fHinter.Handle, St, fHinterSeiten);
  Glas.Schatten(Ver(Ein, 0, 560), 2300, 300, 0, 260, 0.72);
  Glas.Deckung := D;
  Glas.Greif;
  Glas.Ende;
end;

procedure TBuehne.Staub;
var
  F: TFunke;
begin
  fStaubRest := fStaubRest + Glas.Dt * 5;
  while fStaubRest > 1 do
  begin
    fStaubRest := fStaubRest - 1;
    FillChar(F, SizeOf(F), 0);
    F.X := Zuf(-960, 960); F.Y := Zuf(-300, 420); F.Z := Zuf(-300, 500);
    F.VX := Zuf(-9, 9); F.VY := Zuf(-16, -5); F.R := Zuf(3, 9); F.L := Zuf(4, 8); F.A := 0.34; F.Rei := 1;
    F.Ton := TonMisch(Skin.Akzent, WEISS, 0.4);
    Glas.Funke(F);
  end;
end;

procedure TBuehne.Fuellung(T: TTexture);
var
  St: TStil;
begin
  if TexHandle(T) = 0 then
    Exit;
  St := VOR;
  St.Lod := 5.5; St.Hell := 0.5; St.Zoom := 1.12; St.Licht := 0.15;
  Glas.Grund(T.Handle, St, 1);
end;

procedure TBuehne.BodenSchatten(X, Z, B, A: single);
begin
  Glas.Schatten(DrX(Ver(Ein, X, BODEN + 4, Z), Pi / 2), B, 60, 30, 95, A);
end;

procedure TBuehne.Taste(const M: TMat; W, H, G: single; const Text: UTF8String; An: boolean; A: single);
begin
  TasteTon(M, W, H, G, Text, An, Skin.Akzent, A);
end;

procedure TBuehne.TasteTon(const M: TMat; W, H, G: single; const Text: UTF8String; An: boolean; const Farbe: TTon; A: single; Lauf: single);
var
  St: TStil;
begin
  Glas.Schatten(Ver(M, 0, 14, -2), W * 0.96, H, H / 2, 26, 0.55 * A);
  St := VOR;
  St.A := A;
  if An then
  begin
    Glas.Leucht(Ver(M, 0, 0, -1), W, H, H / 2, 46, 0.5 * A, Farbe);
    St.Deck := 0.9; St.Ton := Ton(0.97, 0.975, 0.99); St.Fase := 16; St.Glanz := 0.06; St.Schein := Lauf;
    Glas.Platte(M, W, H, H / 2, St);
    Glas.TextIn(Text, Ver(M, 0, 0, 10), 0, G * 0.36, G, W - H * 0.6, true, 0.5, DUNKEL, A);
  end
  else
  begin
    St.Fase := 15; St.Brech := 46; St.Hell := 1.25; St.Ton := Skin.Glas;
    Glas.Platte(M, W, H, H / 2, St);
    Glas.TextIn(Text, Ver(M, 0, 0, 10), 0, G * 0.36, G, W - H * 0.6, true, 0.5, WEISS, A);
  end;
end;

procedure TBuehne.Kopf(Tex: TTexture; const M: TMat; X, Y, D: single; const Farbe: TTon; A: single; const Name: UTF8String);
var
  St: TStil;
  V: single;
begin
  Glas.Schatten(Ver(M, X, Y + 6, 1), D, D, D / 2, 16, 0.5 * A);
  Glas.Flaeche(Ver(M, X, Y, 2), D + 10, D + 10, D / 2 + 5, Farbe, A);
  // das Standardbild ist weiß und trägt die Spielerfarbe
  if (TexHandle(Tex) = 0) or ((Name <> '') and ((Tex.ColR < 0.99) or (Tex.ColG < 0.99) or (Tex.ColB < 0.99))) then
  begin
    Glas.Flaeche(Ver(M, X, Y, 3), D, D, D / 2, TonMal(Farbe, 0.35, 0.05), A);
    if Name <> '' then
      Glas.Text(UTF8UpperCase(UTF8Copy(Name, 1, 1)), Ver(M, X, Y, 5), 0, D * 0.18, D * 0.5, true, 0.5, WEISS, A);
    Exit;
  end;
  St := VOR;
  St.A := A; St.Kante := 0.3;
  if (Tex.ColR < 0.99) or (Tex.ColG < 0.99) or (Tex.ColB < 0.99) then
    St.Ton := TonMisch(Farbe, WEISS, 0.12);
  // Bilder mittig quadratisch zuschneiden
  V := 1;
  if (Tex.W > 0) and (Tex.H > 0) and (Tex.TexX2 > 0) then
    V := 1;
  St.U1 := 0.5 - 0.5 * V; St.U2 := 0.5 + 0.5 * V;
  Glas.Bild(Tex.Handle, Ver(M, X, Y, 3), D, D, D / 2, St);
end;

{ ---------- vorhandene Menüelemente ---------- }

procedure Naeher(var Fokus: single; Ziel: single);
begin
  Fokus := Fokus + (Ziel - Fokus) * (1 - Exp(-Glas.Dt * 14));
end;

function TastenName(const N: string): UTF8String;
begin
  case IndexStr(LowerCase(ChangeFileExt(N, '')), ['[button]enter', '[button]esc', '[button]navi', '[button]az', '[button]alt', '[button]m', '[button]j', '[button]p', '[button]c', '[button]13', '[button]ins', '[button]del']) of
    0: Result := 'Enter';
    1: Result := 'Esc';
    2: Result := '<>';
    3: Result := U8('A–Z');
    4: Result := 'Alt';
    5: Result := 'M';
    6: Result := 'J';
    7: Result := 'P';
    8: Result := 'C';
    9: Result := U8('1–3');
    10: Result := 'Einfg';
    11: Result := 'Entf';
    else Result := '';
  end;
end;

function TBuehne.MalTextur(T: TTexture; Gewaehlt: boolean; var Fokus: single): boolean;
var
  R: TRolle;
  X, Y, B, H, A, Rund: single;
  M: TMat;
  St: TStil;
  Name: UTF8String;
  Farbig: boolean;
  Farbe: TTon;
begin
  Result := false;
  if (not fAn) or (Aussen > 0) or not Assigned(T) then
    Exit;
  R := RolleVon(T);
  if R = roBild then
    Exit;
  Result := true;
  A := Klem(T.Alpha);
  if (R = roLeer) or (A <= 0.01) or (T.W <= 0) or (T.H <= 0) then
    Exit;
  X := MX(T.X + T.W / 2); Y := MY(T.Y + T.H / 2); B := T.W * RX; H := T.H * RY;
  Farbe := Ton(Klem(T.ColR * T.Int), Klem(T.ColG * T.Int), Klem(T.ColB * T.Int));
  // eine kräftige Eigenfarbe (Spieler, Teams) bleibt erhalten
  Farbig := (Max(Farbe.R, Max(Farbe.G, Farbe.B)) - Min(Farbe.R, Min(Farbe.G, Farbe.B)) > 0.45);
  M := Ver(Ein, X, Y);
  St := VOR;
  St.A := A;
  St.Ton := Skin.Glas;
  Glas.Beginne;
  case R of
    roTaste:
      begin
        if Gewaehlt then Naeher(Fokus, 1) else Naeher(Fokus, 0);
        Rund := Min(H / 2, 34);
        M := Ver(M, 0, 0, 46 * Fokus);
        Glas.Schatten(Ver(M, 0, 10, -2), B * 0.97, H, Rund, 22, 0.5 * A);
        if Fokus > 0.03 then
          Glas.Leucht(Ver(M, 0, 0, -1), B, H, Rund, 40, 0.5 * Fokus * A, Skin.Akzent);
        St.Fase := Min(16, H * 0.25); St.Brech := 46; St.Hell := 1.25;
        St.Deck := Misch(0.10, 0.90, Fokus);
        St.Ton := TonMisch(Skin.Glas, Ton(0.97, 0.975, 0.99), Fokus);
        if Farbig then
        begin
          St.Ton := TonMisch(TonMal(Farbe, 0.6, 0.05), St.Ton, Fokus);
          St.Deck := Misch(0.34, 0.90, Fokus);
        end;
        Glas.Platte(M, B, H, Rund, St);
      end;
    roTafel:
      begin
        Rund := Min(H / 2, 40);
        Glas.Schatten(Ver(M, 0, 18, -8), B - 12, H - 10, Rund, 46, 0.55 * A);
        St.Fase := Min(26, H * 0.2); St.Brech := 100; St.Lod := 4.6; St.Deck := 0.14; St.Hell := 0.95;
        if Farbig then
        begin
          St.Ton := TonMal(Farbe, 0.6, 0.05); St.Deck := 0.3; St.Glanz := 0.4;
        end;
        Glas.Platte(M, B, H, Rund, St);
      end;
    roDialog:
      begin
        Rund := Min(H / 2, 56);
        Glas.Greif;
        Glas.Schatten(Ver(M, 0, 40, -10), B - 20, H - 20, Rund, 110, 0.85 * A);
        St.Fase := 34; St.Brech := 170; St.Lod := 5.2; St.Hell := 0.75; St.Deck := 0.24; St.Glanz := 0.16;
        St.Ton := TonMisch(Skin.Glas, DUNKEL, 0.55);
        Glas.Platte(M, B, H, Rund, St);
        Glas.Greif;
      end;
    roLeiste:
      begin
        St.Fase := 12; St.Brech := 40; St.Hell := 0.6; St.Deck := 0.2; St.Glanz := 0; St.Kante := 0.45; St.Lod := 4.6;
        St.Ton := DUNKEL;
        Glas.Platte(Ver(Ein, 0, Y), 1728, 62, 31, St);
      end;
    roHinweis:
      begin
        Name := '';
        if Assigned(T.Name) then
          Name := TastenName(T.Name.GetName.ToNative);
        if Name <> '' then
        begin
          B := Max(44, Glas.Breite(Name, 23, true) + 24);
          X := MX(T.X + T.W) - B / 2;
          Glas.Flaeche(Ver(Ein, X, Y), B, 38, 11, Ton(0.96, 0.965, 0.98), 0.94 * A);
          if Name = '<>' then
          begin
            // vier Richtungen als kleine Pfeile
            Glas.Text(U8('↔'), Ver(Ein, X, Y), 0, 9, 26, true, 0.5, DUNKEL, A);
          end
          else
            Glas.Text(Name, Ver(Ein, X, Y), 0, 8.5, 23, true, 0.5, DUNKEL, A);
        end;
      end;
    roZeile:
      begin
        Rund := Min(H / 2, 26);
        St.Fase := 12; St.Brech := 40; St.Hell := 1.05; St.Deck := 0.12;
        Glas.Platte(M, B, H, Rund, St);
      end;
    roRahmen, roMarke:
      begin
        Rund := Min(H / 2, 22);
        St.Fase := 12; St.Brech := 40; St.Hell := 1.0; St.Deck := 0.2;
        if Farbig then
        begin
          St.Ton := TonMal(Farbe, 0.65, 0.05); St.Deck := 0.45;
        end;
        Glas.Platte(M, B, H, Rund, St);
      end;
  end;
  Glas.Ende;
end;

function TBuehne.MalStatisch(T: TTexture): boolean;
var
  F: single;
begin
  F := 0;
  Result := MalTextur(T, false, F);
end;

{* Auswahlzeile der Optionen: eine durchgehende Glaszeile, der Wert liegt in einer dunkleren Mulde *}
procedure TBuehne.Zeile(X, Y, B, H, WX, WB: single; Gewaehlt: boolean; var Fokus: single);
var
  St: TStil;
  M: TMat;
  L, R, Rund: single;
begin
  if Gewaehlt then Naeher(Fokus, 1) else Naeher(Fokus, 0);
  L := MX(X); R := MX(Max(X + B, WX + WB)); H := H * RY;
  M := Ver(Ein, (L + R) / 2, MY(Y) + H / 2, 34 * Fokus);
  Rund := Min(H / 2, 26);
  St := VOR;
  St.Fase := 13; St.Brech := 46; St.Ton := TonMisch(Skin.Glas, Skin.Akzent, 0.7 * Fokus);
  St.Hell := 1.0 + 0.45 * Fokus; St.Deck := 0.10 + 0.26 * Fokus; St.Glanz := 0.08 + 0.3 * Fokus;
  Glas.Beginne;
  Glas.Schatten(Ver(M, 0, 8, -2), R - L - 8, H, Rund, 18, 0.45);
  if Fokus > 0.03 then
    Glas.Leucht(Ver(M, 0, 0, -1), R - L, H, Rund, 40, 0.42 * Fokus, Skin.Akzent);
  Glas.Platte(M, R - L, H, Rund, St);
  if WB > 0 then
    Glas.Flaeche(Ver(M, MX(WX + WB / 2) - (L + R) / 2, 0, 2), WB * RX - 12, H - 12, Rund - 6, DUNKEL, 0.34);
  Glas.Ende;
end;

end.
