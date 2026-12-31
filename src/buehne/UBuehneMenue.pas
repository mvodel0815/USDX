{* UltraStar Deluxe - Karaoke Game
 *
 * Bühnen-Oberfläche: Hauptmenü und Dialoge.
 * Das Hauptmenü zeigt alle Einträge auf einer Ebene, die bisher unter „Werkzeuge“ lagen, dazu die Handy-Anzeige.
 * Die Aktionen selbst bleiben in TScreenMain, hier wird nur gezeichnet und die Auswahl geführt.
 *}

unit UBuehneMenue;

interface

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{$I switches.inc}

uses
  UGlas,
  UMenu,
  UMenuButton,
  URenderer;

const
  KACHELN = 5;
  EINTRAEGE = 9;

type
  TBuehneMenue = class
    private
      fWahl, fAlt: integer;
      fW: array[0..KACHELN - 1] of TSchwung;
      fBild: array[0..KACHELN - 1] of TTexture;
      fPillen: array[0..3] of record X, B: single; end;
      procedure Orte(var X, B: array of single);
      procedure Waehle(Nr: integer);
    public
      constructor Create;
      destructor Destroy; override;
      {* true, wenn die Taste hier verarbeitet wurde *}
      function Taste(PressedKey: cardinal): boolean;
      {* Rückgabe wie Taste; Ausloesen meldet einen Klick auf den gewählten Eintrag *}
      function Maus(MouseButton: integer; BtnDown: boolean; X, Y: integer; out Ausloesen: boolean): boolean;
      procedure Draw;
  end;

var
  BuehneMenue: TBuehneMenue = nil;

{* zeichnet einen Dialog über das bisherige Bild; Menue liefert die Auswahl, Knoepfe dessen Schaltflächen *}
procedure DialogMalen(Menue: TMenu; const Knoepfe: array of TButton; const Titel, Nachricht: UTF8String);
{* Umbruch nach Wörtern *}
type
  TZeilen = array of UTF8String;
function Umbruch(const T: UTF8String; G, MaxB: single; Fett: boolean): TZeilen;

implementation

uses
  Math,
  SysUtils,
  sdl2,
  UBuehne,
  UGraphic,
  UHandyAnzeige,
  ULanguage,
  UMusic,
  UPath,
  UPathUtils,
  UThemes;

const
  // Reihenfolge auf dem Bildschirm -> Nummer der Aktion in TScreenMain, -1 = Handys
  AKTION: array[0..EINTRAEGE - 1] of integer = (0, 1, 2, -1, 5, 3, 4, 6, 7);
  BILDER: array[0..KACHELN - 1] of string = ('singen', 'party', 'jukebox', 'handys', 'optionen');

constructor TBuehneMenue.Create;
var
  I, K: integer;
  D: IPath;
begin
  inherited;
  for I := 0 to KACHELN - 1 do
  begin
    fW[I].Setze(Ord(I = 0), 130, 15);
    for K := 0 to ThemePaths.Count - 1 do
    begin
      D := IPath(ThemePaths[K]).Append('Buehne').Append('[symbol]' + BILDER[I] + '.png');
      if D.IsFile then
      begin
        fBild[I] := Renderer.LoadTexture(D, TEXTURE_TYPE_TRANSPARENT, 0);
        Break;
      end;
    end;
  end;
end;

destructor TBuehneMenue.Destroy;
var
  I: integer;
begin
  for I := 0 to KACHELN - 1 do
    FreeAndNil(fBild[I]);
  inherited;
end;

function Name(Nr: integer): UTF8String;
begin
  if AKTION[Nr] < 0 then
    Result := Language.Translate('BUEHNE_HANDYS')
  else if AKTION[Nr] = 5 then
    Result := Language.Translate('BUEHNE_OPTIONEN')
  else
    Result := Theme.Main.Description[AKTION[Nr]];
end;

function Beschreibung(Nr: integer): UTF8String;
begin
  case AKTION[Nr] of
    -1: Result := Language.Translate('BUEHNE_HANDYS_DESC');
    0: Result := Language.Translate('BUEHNE_SINGEN_DESC');
    1: Result := Language.Translate('BUEHNE_PARTY_DESC');
    2: Result := Language.Translate('BUEHNE_JUKEBOX_DESC');
    5: Result := Language.Translate('BUEHNE_OPTIONEN_DESC');
    else Result := Theme.Main.DescriptionLong[AKTION[Nr]];
  end;
end;

procedure TBuehneMenue.Waehle(Nr: integer);
begin
  if Nr = fWahl then
    Exit;
  fWahl := Nr;
  if AKTION[Nr] >= 0 then
    ScreenMain.Interaction := AKTION[Nr];
  AudioPlayback.PlaySound(SoundLib.Change);
end;

function TBuehneMenue.Taste(PressedKey: cardinal): boolean;
begin
  Result := true;
  case PressedKey of
    SDLK_RIGHT:
      if fWahl < KACHELN then Waehle((fWahl + 1) mod KACHELN) else Waehle(KACHELN + (fWahl - KACHELN + 1) mod 4);
    SDLK_LEFT:
      if fWahl < KACHELN then Waehle((fWahl + KACHELN - 1) mod KACHELN) else Waehle(KACHELN + (fWahl - KACHELN + 3) mod 4);
    SDLK_DOWN:
      if fWahl < KACHELN then
      begin
        fAlt := fWahl;
        Waehle(KACHELN + Min(3, fWahl));
      end;
    SDLK_UP:
      if fWahl >= KACHELN then
        Waehle(fAlt);
    SDLK_RETURN:
      if AKTION[fWahl] < 0 then
        HandyAnzeige.Umschalten
      else
      begin
        ScreenMain.Interaction := AKTION[fWahl];
        Result := false;
      end;
    else
      Result := false;
  end;
end;

procedure TBuehneMenue.Orte(var X, B: array of single);
var
  I: integer;
  S: single;
begin
  S := 28 * (KACHELN - 1);
  for I := 0 to KACHELN - 1 do
  begin
    B[I] := 264 + 196 * fW[I].X;
    S := S + B[I];
  end;
  S := -S / 2;
  for I := 0 to KACHELN - 1 do
  begin
    X[I] := S + B[I] / 2;
    S := S + B[I] + 28;
  end;
end;

function TBuehneMenue.Maus(MouseButton: integer; BtnDown: boolean; X, Y: integer; out Ausloesen: boolean): boolean;
var
  I, Nr: integer;
  PX, PY: single;
  OX, OB: array[0..KACHELN - 1] of single;
begin
  Result := true;
  Ausloesen := false;
  PX := X / ScreenWPerScreen * 1920 - 960;
  PY := Y / ScreenH * 1080 - 540;
  Nr := -1;
  Orte(OX, OB);
  for I := 0 to KACHELN - 1 do
    if (Abs(PX - OX[I]) < OB[I] / 2) and (PY > BODEN - OB[I]) and (PY < BODEN) then
      Nr := I;
  for I := 0 to 3 do
    if (Abs(PX - fPillen[I].X) < fPillen[I].B / 2) and (Abs(PY - 400) < 41) then
      Nr := KACHELN + I;
  if Nr < 0 then
    Exit;
  Waehle(Nr);
  Ausloesen := BtnDown and (MouseButton = SDL_BUTTON_LEFT);
end;

procedure TBuehneMenue.Draw;
var
  I, K, N, Durchgang: integer;
  X, B: array[0..KACHELN - 1] of single;
  Folge: array[0..KACHELN - 1] of integer;
  A, E, F, Q, S, G, W, PX: single;
  Basis, M: TMat;
  St: TStil;
begin
  Buehne.Seit(Self);
  for I := 0 to KACHELN - 1 do
  begin
    fW[I].Ziel := Ord(I = fWahl);
    fW[I].Weiter(Glas.Dt);
    Folge[I] := I;
  end;
  // die gewählte Kachel zuletzt zeichnen
  for I := 1 to KACHELN - 1 do
  begin
    N := I;
    while (N > 0) and (fW[Folge[N - 1]].X > fW[Folge[N]].X) do
    begin
      K := Folge[N]; Folge[N] := Folge[N - 1]; Folge[N - 1] := K;
      Dec(N);
    end;
  end;
  Buehne.Staub;

  Glas.Beginne;
  Buehne.Hintergrund(0);
  Orte(X, B);
  Glas.Text('UltraStar Deluxe', Ein, -856, -416, 40, true, 0, WEISS, Buehne.E(0.05, 0.5));
  Glas.TextIn(Beschreibung(fWahl), Ein, -856, -356, 38, 1500, false, 0, HELLGRAU, Buehne.E(0.3, 0.5));

  for I := 0 to KACHELN - 1 do
    Buehne.BodenSchatten(X[I], 0, B[I] * 0.8, 0.75 * Klem(Buehne.EF(0.08 + I * 0.07, 0.9)));

  Glas.Boden := BODEN;
  for Durchgang := 0 to 1 do
  begin
    if Durchgang = 0 then
    begin
      Basis := Spiegelung(BODEN); Glas.Spiegel := 0.34;
    end
    else
    begin
      Basis := Ein; Glas.Spiegel := 0;
    end;
    for N := 0 to KACHELN - 1 do
    begin
      K := Folge[N];
      W := B[K];
      F := Klem(fW[K].X, 0, 1.2);
      E := Buehne.EF(0.08 + K * 0.07, 0.9);
      A := Klem((Buehne.Seit(Self) - 0.08 - K * 0.07) * 5);
      if A <= 0 then
        Continue;
      if fWahl < KACHELN then Q := Sign(K - fWahl) * (1 - F) * 0.20 else Q := 0;
      S := Sin(Glas.Zeit * 0.8 + K) * 0.035 * F;
      M := DrX(DrY(Ver(Basis, X[K], BODEN - W / 2 - 16 * F, 70 * F - 700 * (1 - E)), -Q + S + (1 - E) * 0.9), Cos(Glas.Zeit * 0.7) * 0.018 * F);
      if Durchgang = 1 then
      begin
        Glas.Schatten(Ver(M, 0, 20, -20), W * 0.96, W * 0.96, 50, 60, 0.5 * A);
        if F > 0.05 then
          Glas.Leucht(Ver(M, 0, 0, -10), W, W, 58, 170, 0.34 * F * A, Buehne.Skin.Akzent);
      end;
      St := VOR;
      St.Fase := 24 + 12 * F; St.Brech := 80 + 60 * F; St.Lod := 4.4; St.Hell := 1.18 + 0.55 * F;
      St.Deck := 0.09 + 0.10 * F; St.Ton := TonMisch(Buehne.Skin.Glas, Buehne.Skin.Akzent, 0.55 * F);
      St.Glanz := 0.10 + 0.34 * F; St.A := A;
      if F > 0.5 then St.Schein := Buehne.Lauf(6);
      Glas.Platte(M, W, W, 46 + 16 * F, St);
      if Assigned(fBild[K]) then
      begin
        G := W * 0.80;
        St := VOR;
        if Durchgang = 1 then
        begin
          St.Ton := SCHWARZ; St.A := 0.30 * A;
          Glas.Bild(fBild[K].Handle, Ver(M, 0, -W * 0.075 + 16, 14), G, G, 0, St);
        end;
        St.Ton := WEISS; St.A := A;
        Glas.Bild(fBild[K].Handle, Ver(M, 0, -W * 0.075, 38 + 44 * F), G, G, 0, St);
      end;
      Glas.TextIn(Name(K), Ver(M, 0, 0, 26 + 20 * F), 0, W * 0.39, 35 + 31 * F, W - 44, true, 0.5, WEISS, A);
    end;
  end;
  Glas.Spiegel := 0;

  PX := -856;
  for I := 0 to 3 do
  begin
    E := Buehne.E(0.45 + I * 0.06, 0.5);
    W := Glas.Breite(Name(KACHELN + I), 34, true) + 84;
    fPillen[I].X := PX + W / 2;
    fPillen[I].B := W;
    Buehne.Taste(Ver(Ein, PX + W / 2, 400 + 40 * (1 - E), 40 * Ord(fWahl = KACHELN + I)), W, 82, 34, Name(KACHELN + I), fWahl = KACHELN + I, E);
    PX := PX + W + 22;
  end;
  Glas.FunkenMalen;
  Glas.Ende;
end;

{ ---------- Dialoge ---------- }

function Umbruch(const T: UTF8String; G, MaxB: single; Fett: boolean): TZeilen;
var
  Wort, Zeile: UTF8String;
  I: integer;

  procedure Neu(const Z: UTF8String);
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Trim(Z);
  end;

  procedure Nimm;
  begin
    if (Zeile <> '') and (Glas.Breite(Zeile + ' ' + Wort, G, Fett) > MaxB) then
    begin
      Neu(Zeile);
      Zeile := Wort;
    end
    else if Zeile = '' then Zeile := Wort
    else Zeile := Zeile + ' ' + Wort;
    Wort := '';
  end;

begin
  SetLength(Result, 0);
  Wort := ''; Zeile := '';
  I := 1;
  while I <= Length(T) do
  begin
    if (T[I] = ' ') then Nimm
    else if (T[I] = #10) or ((T[I] = '\') and (I < Length(T)) and (T[I + 1] = 'n')) then
    begin
      if T[I] = '\' then Inc(I);
      Nimm; Neu(Zeile); Zeile := '';
    end
    else if T[I] <> #13 then Wort := Wort + T[I];
    Inc(I);
  end;
  Nimm;
  if (Zeile <> '') or (Length(Result) = 0) then
    Neu(Zeile);
end;

var
  DialogMenue: TMenu = nil;
  DialogZuletzt: single = 0;
  DialogLage: TSchwung;

procedure DialogMalen(Menue: TMenu; const Knoepfe: array of TButton; const Titel, Nachricht: UTF8String);
var
  St: TStil;
  M: TMat;
  Z: TZeilen;
  I, N, Sichtbar: integer;
  T, A, H, GT, X, BB, Y: single;
  Gross: boolean;
begin
  // erscheint neu, wenn es im letzten Bild nicht zu sehen war
  if (Menue <> DialogMenue) or (Glas.Zeit - DialogZuletzt > 0.25) then
  begin
    DialogLage.Setze(0, 95, 15);
    DialogLage.Ziel := 1;
  end;
  DialogMenue := Menue;
  DialogZuletzt := Glas.Zeit;
  DialogLage.Weiter(Glas.Dt);
  T := DialogLage.X;
  A := Klem(T * 2.2);

  Sichtbar := 0;
  for I := 0 to High(Knoepfe) do
    if Knoepfe[I].Visible then Inc(Sichtbar);

  // kurze Fragen groß, lange Meldungen als Titel mit Text
  Gross := Glas.Breite(Nachricht, 64, true) < 1000 * 2;
  if Gross then GT := 64 else GT := 38;
  Z := Umbruch(Nachricht, GT, 1000, Gross);
  N := Length(Z);
  if N > 9 then
  begin
    GT := 30;
    Z := Umbruch(Nachricht, GT, 1080, Gross);
    N := Length(Z);
  end;
  H := 250 + N * GT * 1.22 + 80 * Ord(Titel <> '');

  Glas.Beginne;
  Glas.Greif;
  St := VOR;
  St.Fase := 1; St.Brech := 0; St.Lod := 5.2 * Klem(T); St.Hell := 1 - 0.5 * Klem(T); St.Deck := 0; St.Glanz := 0; St.Kante := 0; St.A := Klem(T * 3);
  Glas.Platte(Ein, 1960, 1120, 0, St);
  Glas.Greif;
  M := DrX(Ver(Ein, 0, 60 * (1 - T), -900 * (1 - T) + 40), (1 - T) * 0.9);
  Glas.Schatten(Ver(M, 0, 46, -30), 1120, H - 40, 70, 120, 0.8 * A);
  St := VOR;
  St.Fase := 44; St.Brech := 190; St.Lod := 4.6; St.Hell := 1.6; St.Deck := 0.16; St.Ton := TonMisch(Buehne.Skin.Glas, DUNKEL, 0.25); St.Glanz := 0.20; St.Schein := -1.4 + 2.6 * T; St.A := A;
  Glas.Platte(M, 1180, H, 70, St);

  Y := -H / 2 + 74;
  if Titel <> '' then
  begin
    Glas.Text(Titel, Ver(M, 0, 0, 26), 0, Y + 12, 36, true, 0.5, HELLGRAU, A);
    Y := Y + 74;
  end;
  for I := 0 to N - 1 do
    Glas.Text(Z[I], Ver(M, 0, 0, 30), 0, Y + GT * (0.75 + I * 1.22), GT, Gross, 0.5, WEISS, A);

  BB := 456;
  X := -(Sichtbar - 1) * (BB + 36) / 2;
  for I := 0 to High(Knoepfe) do
    if Knoepfe[I].Visible then
    begin
      Buehne.Taste(Ver(M, X, H / 2 - 96, 26 + 36 * Ord(Menue.Interaction = I)), BB, 104, 42, Knoepfe[I].Text[0].Text, Menue.Interaction = I, A);
      // Fläche für die Maus nachführen
      Knoepfe[I].Texture.X := (X - BB / 2 + 960) / RX; Knoepfe[I].Texture.Y := (H / 2 - 148 + 540) / RY;
      Knoepfe[I].Texture.W := BB / RX; Knoepfe[I].Texture.H := 104 / RY;
      X := X + BB + 36;
    end;
  Glas.Ende;
end;

initialization

finalization
  FreeAndNil(BuehneMenue);

end.
