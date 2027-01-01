{* UltraStar Deluxe - Karaoke Game
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * HandyMikro: Anzeige zum Verbinden der Telefone (Strg+H) und Laufzeitabgleich.
 *
 * Der Abgleich spielt kurze Toene ueber die Lautsprecher. Telefone und Funkmikrofone hoeren
 * dieselben Toene; der Unterschied ihrer Ankunftszeiten ist genau die Korrektur, die ein
 * Telefon gegenueber den Funkmikrofonen braucht. Lautsprecher und Receiver kuerzen sich heraus.
 *}

unit UHandyAnzeige;

interface

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{$I switches.inc}

uses
  UIni,
  UHandyMikro,
  UMusic;

const
  TOENE = 7;

type
  // Aufnahme eines Funkmikrofons waehrend des Abgleichs
  TFunkAufnahme = record
    Werte:  TWerte;
    Anzahl: integer;
    Rate:   double;
    Basis:  double; // Zeitpunkt des ersten Werts in s
    Block:  double; // Laenge eines Blocks in s
  end;

  THandyAnzeige = class
    private
      fTon:       TAudioPlaybackStream;
      fLaeuft:    boolean;
      fNr:        integer;
      fNaechster: cardinal;
      fGespielt:  array[0..TOENE-1] of int64;
      fAusgewertet: integer;
      fFunk:      array[0..HANDY_PLAETZE-1] of TFunkAufnahme;
      fHandyMs, fFunkMs: array[0..HANDY_PLAETZE-1, 0..TOENE-1] of double; // -1 = nicht gehoert
      fErgebnis:  UTF8String;
      fWahl:      integer;  // phone that the arrow keys adjust
      fNur:       integer;  // measure only this phone (it asked for it), -1 = all
      fZu:        cardinal; // close the panel at this time, 0 = stays open
      fSeit:      cardinal; // geoeffnet seit, fuer das Einblenden

      procedure Mithoeren(Player: integer; Samples: PSmallInt; Count: integer; SampleRate: double);
      procedure Auswerten(Nr: integer);
      procedure Abschliessen;
      procedure VomTelefon(Spieler: integer);
      function  Zustand(I: integer): UTF8String;
      function  Gewaehlt(): integer; // selected phone, -1 = none connected
      procedure Waehlen(Richtung: integer);
      procedure Justieren(Platz, Ms: integer);
      procedure DrawModern;
      function  Pegel(Platz: integer): single;
      procedure Schreibe(X, Y, Groesse: single; const S: UTF8String; Hell: single = 1; MaxBreite: single = 0);
    public
      Visible: boolean;

      procedure Umschalten;
      procedure Schliessen;
      procedure AbgleichStarten;
      procedure Takt;
      procedure Draw;
      function Telefone(): integer; // Zahl der verbundenen Telefone
      procedure ParseInput(PressedKey: cardinal);
      procedure ParseMouse(X, Y: integer);
      property Laeuft: boolean read fLaeuft;
  end;

function HandyAnzeige(): THandyAnzeige;

// Laufzeit in s, nach der der Pruefton in den Werten (16 kHz) beginnt; -1 = nicht gefunden
function FindePruefton(const Werte: TWerte): double;

implementation

uses
  sdl2,
  Math,
  SysUtils,
  UCommon,
  UDisplay,
  ULanguage,
  ULog,
  UGraphic,
  UMaterial,
  UPaint,
  UStage,
  UPath,
  UPathUtils,
  URecord,
  URenderer,
  UText,
  UThemes,
  UNote;

const
  MESSRATE  = 16000;
  TON_WERTE = MESSRATE * 60 div 1000;  // 60 ms
  MESSWERTE = MESSRATE * 600 div 1000; // so lange wird nach jedem Ton gesucht
  ABSTAND   = 700;                     // ms zwischen den Toenen

  // Flaeche der Anzeige im Raster 800 x 600
  FX = 60; FY = 50; FW = 680; FH = 500;
  // Anordnung im Design Rampenlicht
  TX = 40; TY = 96; TW = 276; TH = 390;
  QR_H = 212;
  TASTE_Y = 506; TASTE_H = 46;
  ZU_X = 640; ZU_W = 114;
  // places and the adjustment row in them
  PX = 334; PW = 204; PH = 122; PDX = 216; PDY = 134;
  JX = 62; JY = 84; JW = 132; JH = 28; JT = 32;
  SCHRITT = 5; // ms per key press or click
  KNOPF_X = 90; KNOPF_Y = 498; KNOPF_W = 300; KNOPF_H = 34;

var
  Einzig: THandyAnzeige = nil;
  Muster: array of single;

function HandyAnzeige(): THandyAnzeige;
begin
  if (Einzig = nil) then
    Einzig := THandyAnzeige.Create;
  Result := Einzig;
end;

// Pruefton: von 1500 auf 6000 Hz steigend, weich ein- und ausgeblendet (wie abgleich.wav)
procedure MusterBauen;
var
  I: integer;
  T, E: double;
begin
  SetLength(Muster, TON_WERTE);
  E := 0;
  for I := 0 to TON_WERTE-1 do
  begin
    T := I / MESSRATE;
    Muster[I] := Sin(2*Pi * (1500*T + (6000-1500) / (2*0.06) * T*T)) * (0.5 - 0.5*Cos(2*Pi * I / TON_WERTE));
    E := E + Sqr(Muster[I]);
  end;
  for I := 0 to TON_WERTE-1 do
    Muster[I] := Muster[I] / Sqrt(E);
end;

function FindePruefton(const Werte: TWerte): double;
var
  L, I, Letzte: integer;
  C, Bestes, Energie: double;
  Treffer: array of single;
begin
  Result := -1;
  if (Length(Muster) = 0) then
    MusterBauen;
  Letzte := Length(Werte) - TON_WERTE;
  if (Letzte < 1) then
    Exit;
  SetLength(Treffer, Letzte + 1);

  Energie := 0;
  for I := 0 to TON_WERTE-1 do
    Energie := Energie + Sqr(1.0 * Werte[I]);
  Bestes := 0;
  for L := 0 to Letzte do
  begin
    C := 0;
    for I := 0 to TON_WERTE-1 do
      C := C + Werte[L+I] * Muster[I];
    // Aehnlichkeit 0..1, unabhaengig von der Lautstaerke; sehr leise Stellen zaehlen nicht
    Treffer[L] := Abs(C) / Sqrt(Energie + 1e4);
    Bestes := Max(Bestes, Treffer[L]);
    if (L < Letzte) then
      Energie := Max(0, Energie - Sqr(1.0 * Werte[L]) + Sqr(1.0 * Werte[L+TON_WERTE]));
  end;
  if (Bestes < 0.3) then
    Exit;

  // Der direkte Schall kommt zuerst, Echos des Raums koennen staerker sein
  for L := 0 to Letzte do
    if (Treffer[L] >= 0.7 * Bestes) then
    begin
      I := L;
      while (I < Letzte) and (Treffer[I+1] > Treffer[I]) do
        Inc(I);
      Exit(I / MESSRATE);
    end;
end;

procedure THandyAnzeige.Mithoeren(Player: integer; Samples: PSmallInt; Count: integer; SampleRate: double);
var
  I: integer;
begin
  if (Player > High(fFunk)) then
    Exit;
  with fFunk[Player] do
  begin
    if (Rate = 0) then
    begin
      Rate := SampleRate;
      Basis := MaxDouble;
    end;
    if (Anzahl + Count > Length(Werte)) then
      Exit;
    for I := 0 to Count-1 do
    begin
      Werte[Anzahl + I] := Samples^;
      Inc(Samples);
    end;
    // puenktlichster Block bestimmt die Zeitlage, spaetere wurden nur aufgehalten
    Basis := Min(Basis, HandyJetzt() / HANDY_RATE - (Anzahl + Count) / Rate);
    Block := Count / Rate;
    Inc(Anzahl, Count);
  end;
end;

procedure THandyAnzeige.AbgleichStarten;
var
  I, N, Handys: integer;
  P: IPath;
begin
  if fLaeuft then
    Exit;
  Handys := 0;
  for I := 0 to High(HandyMikro.Platz) do
    if HandyMikro.Aktiv(I) then
      Inc(Handys);
  if (Handys = 0) then
  begin
    fErgebnis := Language.Translate('HANDY_CAL_NO_PHONE');
    Exit;
  end;

  if not assigned(fTon) and (HandyMikro.Ordner() <> nil) then
  begin
    P := IPath(HandyMikro.Ordner()).Append('abgleich.wav');
    if P.IsFile() then
      fTon := AudioPlayback.OpenSound(P);
  end;
  if not assigned(fTon) then
  begin
    fErgebnis := Language.Translate('HANDY_CAL_NO_SOUND');
    Exit;
  end;

  SoundLib.PauseBgMusic;
  for I := 0 to High(fFunk) do
  begin
    SetLength(fFunk[I].Werte, 96000 * 9);
    fFunk[I].Anzahl := 0;
    fFunk[I].Rate := 0;
    for N := 0 to TOENE-1 do
    begin
      fHandyMs[I, N] := -1;
      fFunkMs[I, N] := -1;
    end;
  end;
  CaptureListener := Mithoeren;
  // alle zugewiesenen Mikrofone oeffnen, auch wenn noch keine Spielerzahl gewaehlt ist
  N := PlayersPlay;
  PlayersPlay := HANDY_PLAETZE;
  AudioInput.CaptureStart;
  PlayersPlay := N;
  fNr := 0;
  fNur := -1;
  fZu := 0;
  fAusgewertet := 0;
  fNaechster := SDL_GetTicks() + 700;
  fErgebnis := '';
  fLaeuft := true;
end;

// A phone wants to measure its own delay: show the panel, measure, close it again
procedure THandyAnzeige.VomTelefon(Spieler: integer);
var
  Offen: boolean;
begin
  if fLaeuft then
    HandyMikro.MessungMelden(Spieler, 'besetzt')
  else if HandyMikro.ImLied or assigned(Display.NextScreen) or
          ((Display.CurrentScreen <> @ScreenMain) and (Display.CurrentScreen <> @ScreenName)) then
    HandyMikro.MessungMelden(Spieler, 'menue')
  else
  begin
    Offen := Visible and (fZu = 0);
    if not Visible then
      fSeit := SDL_GetTicks();
    Visible := true;
    AbgleichStarten;
    fZu := 0;
    if fLaeuft then
    begin
      fNur := Spieler;
      fWahl := Spieler;
      if not Offen then
        fZu := High(cardinal); // set when the measurement is done
      HandyMikro.MessungMelden(Spieler, 'laeuft');
    end
    else
      HandyMikro.MessungMelden(Spieler, 'ton');
  end;
end;

procedure THandyAnzeige.Takt;
var
  P: integer;
begin
  P := HandyMikro.Messwunsch;
  HandyMikro.Messwunsch := -1;
  if (P >= 0) then
    VomTelefon(P);
  if Visible and not fLaeuft and (fZu <> 0) and (SDL_GetTicks() > fZu) then
    Schliessen;
  if not fLaeuft then
    Exit;
  if (fNr < TOENE) and (SDL_GetTicks() >= fNaechster) then
  begin
    fTon.Volume := 1;
    fGespielt[fNr] := HandyJetzt();
    AudioPlayback.PlaySound(fTon);
    Inc(fNr);
    fNaechster := SDL_GetTicks() + ABSTAND;
  end;
  // auswerten, sobald auch verspaetete Pakete da sind
  if (fAusgewertet < fNr) and (HandyJetzt() - fGespielt[fAusgewertet] > HANDY_RATE * 1100 div 1000) then
  begin
    Auswerten(fAusgewertet);
    Inc(fAusgewertet);
    if (fAusgewertet = TOENE) then
      Abschliessen;
  end;
end;

procedure THandyAnzeige.Auswerten(Nr: integer);
var
  P, I, K: integer;
  Roh, W: TWerte;
  Pos, D: double;
begin
  SetLength(W, MESSWERTE);
  for P := 0 to High(fFunk) do
  begin
    if HandyMikro.Aktiv(P) and HandyMikro.TonAb(P, fGespielt[Nr], MESSWERTE * 3, Roh) then
    begin
      for I := 0 to MESSWERTE-1 do
        W[I] := (Roh[3*I] + Roh[3*I+1] + Roh[3*I+2]) div 3;
      D := FindePruefton(W);
      if (D >= 0) then
        fHandyMs[P, Nr] := D * 1000;
    end;

    with fFunk[P] do
      if (Rate > 0) then
      begin
        for I := 0 to MESSWERTE-1 do
        begin
          Pos := (fGespielt[Nr] / HANDY_RATE + I / MESSRATE - Basis) * Rate;
          K := Floor(Pos);
          if (K >= 1) and (K + 1 < Anzahl) then
            W[I] := Round(((1 - (Pos-K)) * Werte[K] + (Pos-K) * Werte[K+1] + 0.5 * (Werte[K-1] + Werte[K])) / 2)
          else
            W[I] := 0;
        end;
        D := FindePruefton(W);
        // Das Spiel sieht den neuesten Block im Mittel erst nach seiner halben Laenge
        if (D >= 0) then
          fFunkMs[P, Nr] := (D + Block / 2) * 1000;
      end;
  end;
end;

// Median; -1000 bei weniger als drei Werten oder zu grosser Streuung
function Mitte(var A: array of double; N: integer; Streuung: double): double;
var
  I, J: integer;
  T: double;
begin
  Result := -1000;
  if (N < 3) then
    Exit;
  for I := 1 to N-1 do
    for J := I downto 1 do
      if (A[J] < A[J-1]) then
      begin
        T := A[J]; A[J] := A[J-1]; A[J-1] := T;
      end;
  if (A[(3*N) div 4] - A[N div 4] > Streuung) then
    Exit;
  if Odd(N) then
    Result := A[N div 2]
  else
    Result := (A[N div 2] + A[N div 2 - 1]) / 2;
end;

procedure THandyAnzeige.Abschliessen;
var
  P, Q, N, Zahl, Fehlt: integer;
  A: array[0..TOENE * HANDY_PLAETZE - 1] of double;
  Korrektur: double;
  MitFunk: boolean;
begin
  fLaeuft := false;
  AudioInput.CaptureStop;
  CaptureListener := nil;
  SoundLib.StartBgMusic;

  // Rohwerte ins Protokoll, sie helfen bei der Fehlersuche
  for P := 0 to High(fFunk) do
    if (fFunk[P].Rate > 0) then
      Log.LogStatus(Format('Funkmikrofon P%d: %d Werte, %.0f Hz, Beginn %.3f s nach dem ersten Ton', [P+1, fFunk[P].Anzahl, fFunk[P].Rate,
        fFunk[P].Basis - fGespielt[0] / HANDY_RATE]), 'HandyMikro');
  for P := 0 to High(fHandyMs) do
    for Q := 0 to TOENE-1 do
      if (fHandyMs[P, Q] >= 0) or (fFunkMs[P, Q] >= 0) then
        Log.LogStatus(Format('Ton %d, P%d: Handy %.1f ms, Funk %.1f ms', [Q+1, P+1, fHandyMs[P, Q], fFunkMs[P, Q]]), 'HandyMikro');

  Zahl := 0;
  Fehlt := 0;
  for P := 0 to High(fHandyMs) do
  begin
    if not HandyMikro.Aktiv(P) or ((fNur >= 0) and (P <> fNur)) then
      Continue;
    // Unterschied zum Funkmikrofon je Ton, das kuerzt Schwankungen der Wiedergabe heraus
    N := 0;
    for Q := 0 to High(fFunkMs) * TOENE + TOENE - 1 do
      if (fHandyMs[P, Q mod TOENE] >= 0) and (fFunkMs[Q div TOENE, Q mod TOENE] >= 0) then
      begin
        A[N] := fHandyMs[P, Q mod TOENE] - fFunkMs[Q div TOENE, Q mod TOENE];
        Inc(N);
      end;
    MitFunk := (N >= 3);
    if MitFunk then
      Korrektur := Mitte(A, N, 15)
    else
    begin
      // ohne Funkmikrofon: gesamte Laufzeit plus halbe Fensterlaenge der Tonerkennung
      N := 0;
      for Q := 0 to TOENE-1 do
        if (fHandyMs[P, Q] >= 0) then
        begin
          A[N] := fHandyMs[P, Q] + 43 - Ini.MicDelay;
          Inc(N);
        end;
      Korrektur := Mitte(A, N, 50); // hier bleibt das Schwanken der Wiedergabe enthalten
    end;
    if (Abs(Korrektur) > 450) then
    begin
      Inc(Fehlt);
      Continue;
    end;
    if MitFunk then
      HandyMikro.AbgleichMelden(P, Round(Korrektur), 'funk')
    else
      HandyMikro.AbgleichMelden(P, Round(Korrektur), 'lautsprecher');
    Inc(Zahl);
    Log.LogStatus(Format('Abgleich P%d: %.1f ms aus %d Toenen', [P+1, Korrektur, N]), 'HandyMikro');
  end;

  if (fNur >= 0) then
  begin
    if (Zahl > 0) then
      HandyMikro.MessungMelden(fNur, 'fertig')
    else
      HandyMikro.MessungMelden(fNur, 'fehl');
    if (fZu <> 0) then
      fZu := SDL_GetTicks() + 3500;
  end;

  if (Fehlt = 0) and (Zahl > 0) then
    fErgebnis := Language.Translate('HANDY_CAL_DONE')
  else if (Zahl = 0) then
    fErgebnis := Language.Translate('HANDY_CAL_FAILED')
  else
    fErgebnis := Language.Translate('HANDY_CAL_PARTLY');
end;

procedure THandyAnzeige.Umschalten;
begin
  if Visible then
    Schliessen
  else if HandyMikro.Vorhanden() and not HandyMikro.ImLied then
  begin
    Visible := true;
    fSeit := SDL_GetTicks();
    fErgebnis := '';
  end
  else if not HandyMikro.Vorhanden() then
    ScreenPopupInfo.ShowPopup(Language.Translate('HANDY_MISSING'));
end;

procedure THandyAnzeige.Schliessen;
begin
  Visible := false;
  fZu := 0;
  if fLaeuft then
  begin
    if (fNur >= 0) then
      HandyMikro.MessungMelden(fNur, 'abbruch');
    fLaeuft := false;
    AudioInput.CaptureStop;
    CaptureListener := nil;
    SoundLib.StartBgMusic;
  end;
end;

function THandyAnzeige.Gewaehlt(): integer;
begin
  Result := fWahl;
  if not HandyMikro.Aktiv(Result) then
  begin
    Result := High(HandyMikro.Platz);
    while (Result >= 0) and not HandyMikro.Aktiv(Result) do
      Dec(Result);
  end;
end;

procedure THandyAnzeige.Waehlen(Richtung: integer);
var
  I, N: integer;
begin
  N := Length(HandyMikro.Platz);
  fWahl := Gewaehlt();
  if (fWahl < 0) then
    Exit;
  for I := 1 to N do
  begin
    fWahl := (fWahl + Richtung + N) mod N;
    if HandyMikro.Aktiv(fWahl) then
      Exit;
  end;
end;

procedure THandyAnzeige.Justieren(Platz, Ms: integer);
begin
  if fLaeuft or not HandyMikro.Aktiv(Platz) then
    Exit;
  fWahl := Platz;
  HandyMikro.Justieren(Platz, HandyMikro.Platz[Platz].Justage + Ms);
end;

procedure THandyAnzeige.ParseInput(PressedKey: cardinal);
begin
  case PressedKey of
    SDLK_ESCAPE, SDLK_BACKSPACE, SDLK_H:
      Schliessen;
    SDLK_RETURN, SDLK_A:
      AbgleichStarten;
    SDLK_UP:
      Waehlen(-1);
    SDLK_DOWN:
      Waehlen(1);
    SDLK_LEFT, SDLK_MINUS, SDLK_KP_MINUS:
      Justieren(Gewaehlt(), -SCHRITT);
    SDLK_RIGHT, SDLK_PLUS, SDLK_KP_PLUS:
      Justieren(Gewaehlt(), SCHRITT);
  end;
end;

procedure THandyAnzeige.ParseMouse(X, Y: integer);
var
  I, KX, KY: integer;
begin
  X := Round(X / (ScreenW / Screens) * RenderW) mod RenderW;
  Y := Round(Y / ScreenH * RenderH);
  if MaterialsActive then
  begin
    if (Y >= TASTE_Y) and (Y <= TASTE_Y + TASTE_H) then
      if (X >= TX) and (X <= TX + TW) then
        AbgleichStarten
      else if (X >= ZU_X) and (X <= ZU_X + ZU_W) then
        Schliessen;
    for I := 0 to High(HandyMikro.Platz) do
    begin
      KX := X - PX - (I mod 2) * PDX;
      KY := Y - TY - (I div 2) * PDY;
      if HandyMikro.Aktiv(I) and (KX >= 0) and (KX <= PW) and (KY >= 0) and (KY <= PH) then
      begin
        fWahl := I;
        if (KY >= JY - 4) and (KX >= JX - 4) and (KX <= JX + JT + 4) then
          Justieren(I, -SCHRITT)
        else if (KY >= JY - 4) and (KX >= JX + JW - JT - 4) then
          Justieren(I, SCHRITT);
      end;
    end;
    Exit;
  end;
  if (X >= KNOPF_X) and (X <= KNOPF_X + KNOPF_W) and (Y >= KNOPF_Y) and (Y <= KNOPF_Y + KNOPF_H) then
    AbgleichStarten
  else if (X < FX) or (X > FX + FW) or (Y < FY) or (Y > FY + FH) then
    Schliessen;
end;

procedure THandyAnzeige.Schreibe(X, Y, Groesse: single; const S: UTF8String; Hell, MaxBreite: single);
var
  B: single;
begin
  SetFontSize(Groesse);
  if (MaxBreite > 0) then
  begin
    B := TextWidth(S);
    if (B > MaxBreite) then
      SetFontSize(Groesse * MaxBreite / B);
  end;
  SetFontPos(X, Y);
  SetFontColor(Hell, Hell, Hell, 1);
  PrintText(S);
end;

function MitZeichen(Ms: integer): UTF8String;
begin
  Result := IntToStr(Ms) + ' ms';
  if (Ms > 0) then
    Result := '+' + Result;
end;

function THandyAnzeige.Zustand(I: integer): UTF8String;
var
  D, K: integer;
begin
  with HandyMikro.Platz[I] do
    if Aktiv then
    begin
      if Gemessen then
        Result := Language.Translate('HANDY_STATE_MEASURED')
      else
        Result := Language.Translate('HANDY_STATE_ESTIMATED');
      Result := Format(Result, [Verzug]);
      if not MaterialsActive then
        Result := Result + Format(', %s', [MitZeichen(Justage)]);
      Exit;
    end;
  if (I >= HandyMikro.Anzahl) then
    Exit(Language.Translate('HANDY_STATE_OFF'));
  Result := Language.Translate('HANDY_STATE_FREE');
  for D := 0 to High(AudioInputProcessor.DeviceList) do
    with Ini.InputDeviceConfig[AudioInputProcessor.DeviceList[D].CfgIndex] do
      for K := 0 to High(ChannelToPlayerMap) do
        if (ChannelToPlayerMap[K] = I + 1) then
          Result := Language.Translate('HANDY_STATE_MIC');
end;

procedure THandyAnzeige.Draw;
var
  I, J, N: integer;
  G, B, X, Y: single;
  Liste: TQuadList;
  Zahl: integer;
  C: TRGB;
  S: UTF8String;

  procedure Kasten(KX, KY, KW, KH, R, Gr, B, A: single);
  begin
    if (Zahl > High(Liste)) then
      SetLength(Liste, Length(Liste) * 2 + 16);
    with Liste[Zahl] do
    begin
      X := KX; Y := KY; W := KW; H := KH; Z := 0;
      Gradient := gdNone;
      ColR := R; ColG := Gr; ColB := B; Alpha := A;
    end;
    Inc(Zahl);
  end;

begin
  if MaterialsActive then
  begin
    DrawModern;
    Exit;
  end;
  Renderer.ClearFrameBuffer(CLEAR_DEPTH);
  Zahl := 0;
  Kasten(0, 0, 800, 600, 0, 0, 0, 0.55);
  Kasten(FX, FY, FW, FH, 0.08, 0.10, 0.12, 0.97);

  // QR-Code mit weissem Rand; dunkle Module zeilenweise zusammengefasst
  N := Length(HandyMikro.QR);
  if (N > 0) then
  begin
    // Module muessen auf dem Schirm quadratisch sein, das Raster 800 x 600 ist es nicht
    G := 200 / (N + 8);
    B := G * (ScreenH / RenderH) / (ScreenW / Screens / RenderW);
    Kasten(90, 118, B * (N + 8), G * (N + 8), 1, 1, 1, 1);
    for I := 0 to N-1 do
    begin
      J := 1;
      while (J <= N) do
      begin
        if (HandyMikro.QR[I][J] = '1') then
        begin
          X := J - 1;
          while (J < N) and (HandyMikro.QR[I][J+1] = '1') do
            Inc(J);
          Kasten(90 + (X + 4) * B, 118 + (I + 4) * G, (J - X) * B, G, 0, 0, 0, 1);
        end;
        Inc(J);
      end;
    end;
  end;

  // Plaetze
  for I := 0 to High(HandyMikro.Platz) do
  begin
    C := GetPlayerColor(Ini.PlayerColor[I]);
    if (I = Gewaehlt()) then
      Kasten(86 + (I div 3) * 320, 352 + (I mod 3) * 42, 42, 40, 1, 1, 1, 1);
    Kasten(90 + (I div 3) * 320, 356 + (I mod 3) * 42, 34, 32, C.R, C.G, C.B, 1);
  end;

  if fLaeuft then
  begin
    Kasten(KNOPF_X, KNOPF_Y, KNOPF_W, KNOPF_H, 0.20, 0.24, 0.28, 1);
    Kasten(KNOPF_X, KNOPF_Y, KNOPF_W * fAusgewertet / TOENE, KNOPF_H, 0.89, 0.34, 0.18, 1);
  end
  else
    Kasten(KNOPF_X, KNOPF_Y, KNOPF_W, KNOPF_H, 0.89, 0.34, 0.18, 1);

  SetLength(Liste, Zahl);
  Renderer.DrawQuads(Liste);

  SetFont(0, 0);
  SetFontItalic(false);
  SetFontReflection(false, 0);
  Schreibe(90, 66, 30, Language.Translate('HANDY_TITLE'));

  X := 310 - IfThen(ScreenW / Screens / ScreenH > 1.5, 30, 0);
  if (HandyMikro.Fehler <> '') then
  begin
    Schreibe(X, 122, 21, Language.Translate('HANDY_ERROR'), 1, 400);
    Schreibe(X, 152, 18, HandyMikro.Fehler, 0.8, 400);
  end
  else if (N = 0) then
    Schreibe(X, 122, 21, Language.Translate('HANDY_NO_NETWORK'), 1, 400)
  else
  begin
    Schreibe(X, 122, 21, Language.Translate('HANDY_STEP1'), 1, 400);
    Schreibe(X, 152, 21, Language.Translate('HANDY_STEP2'), 1, 400);
    Schreibe(X, 194, 18, Language.Translate('HANDY_ADDRESS'), 0.7, 400);
    Schreibe(X, 214, 34, HandyMikro.Adresse, 1, 400);
    if (HandyMikro.Pin <> '') then
      Schreibe(X, 256, 24, 'PIN ' + HandyMikro.Pin);
    Schreibe(X, 288, 18, Language.Translate('HANDY_WARNING'), 0.7, 400);
  end;

  for I := 0 to High(HandyMikro.Platz) do
  begin
    X := 90 + (I div 3) * 320;
    Y := 356 + (I mod 3) * 42;
    SetFontSize(22);
    SetFontPos(X + 17 - TextWidth(IntToStr(I+1)) / 2, Y + 4);
    SetFontColor(0, 0, 0, 1);
    PrintText(IntToStr(I+1));
    if HandyMikro.Aktiv(I) then
      S := HandyMikro.Platz[I].Name
    else
      S := Ini.Name[I];
    Schreibe(X + 44, Y - 2, 21, S, IfThen(HandyMikro.Aktiv(I), 1, 0.6), 250);
    Schreibe(X + 44, Y + 17, 15, Zustand(I), IfThen(HandyMikro.Aktiv(I), 0.85, 0.6), 250);
  end;

  if fLaeuft then
    S := Language.Translate('HANDY_CAL_RUNNING')
  else
    S := Language.Translate('HANDY_CAL_BUTTON');
  Schreibe(KNOPF_X + 14, KNOPF_Y + 6, 20, S, 1, KNOPF_W - 28);
  if (fErgebnis <> '') then
    S := fErgebnis
  else
    S := Language.Translate('HANDY_CAL_HINT');
  Schreibe(KNOPF_X + KNOPF_W + 16, KNOPF_Y + 8, 17, S, 0.85, 316);
end;

// Design Rampenlicht: links der QR-Code, rechts die sechs Plaetze
procedure THandyAnzeige.DrawModern;
var
  I, J, K, N, Zahl: integer;
  A, G, B, X, Y, H, L, QX, QY: single;
  Farbe: TInk;
  C: TRGB;
  An: boolean;
  S: UTF8String;
  Liste: TQuadList;
begin
  A := Ease((SDL_GetTicks() - fSeit) / 260);
  Renderer.CaptureBackdrop;
  Renderer.DrawQuad(0, 0, 0, RenderW, RenderH, 0, 0.01, 0.02, 0.30 * A);
  PaintBegin;

  Symbol('SymbolHandy', 62, 56, 46, INK_ACCENT, A);
  Write(88, 32, 44, 0, Language.Translate('HANDY_PANEL_TITLE'), INK_WHITE, A, true, 660);

  // Tafel mit QR-Code
  Glass(TX, TY, TW, TH, INK_GLASS, 0, 24, A);
  N := Length(HandyMikro.QR);
  if (HandyMikro.Fehler <> '') then
  begin
    Write(TX + TW / 2, 260, 24, 1, Language.Translate('HANDY_ERROR'), INK_WHITE, A, true, TW - 30);
    Write(TX + TW / 2, 296, 17, 1, HandyMikro.Fehler, INK_SOFT, A, false, TW - 30);
  end
  else if (N = 0) then
    Write(TX + TW / 2, 270, 22, 1, Language.Translate('HANDY_NO_NETWORK'), INK_WHITE, A, true, TW - 30)
  else
  begin
    G := QR_H / (N + 8);
    B := Square(G);
    QX := TX + TW / 2 - B * (N + 8) / 2;
    QY := TY + 20;
    // dunkle Module zeilenweise zusammengefasst, heller Rand von vier Modulen
    SetLength(Liste, N * N + 1);
    FillChar(Liste[0], Length(Liste) * SizeOf(Liste[0]), 0);
    with Liste[0] do
    begin
      X := QX; Y := QY; W := B * (N + 8); H := QR_H; Gradient := gdNone;
      ColR := 1; ColG := 1; ColB := 1; Alpha := A;
    end;
    Zahl := 1;
    for I := 0 to N - 1 do
    begin
      J := 1;
      while (J <= N) do
      begin
        if (HandyMikro.QR[I][J] = '1') then
        begin
          K := J - 1;
          while (J < N) and (HandyMikro.QR[I][J + 1] = '1') do
            Inc(J);
          with Liste[Zahl] do
          begin
            X := QX + (K + 4) * B; Y := QY + (I + 4) * G; W := (J - K) * B; H := G * 1.02; Gradient := gdNone;
            ColR := 0; ColG := 0; ColB := 0; Alpha := A;
          end;
          Inc(Zahl);
        end;
        Inc(J);
      end;
    end;
    SetLength(Liste, Zahl);
    Renderer.DrawQuads(Liste);

    Write(TX + TW / 2, 342, 22, 1, Language.Translate('HANDY_PANEL_SCAN'), INK_WHITE, A, true, TW - 30);
    Write(TX + TW / 2, 374, 17, 1, Language.Translate('HANDY_PANEL_BROWSER'), INK_SOFT, A, false, TW - 30);
    Write(TX + TW / 2, 396, 27, 1, HandyMikro.Adresse, INK_SAND, A, true, TW - 30);
    if (HandyMikro.Pin <> '') then
      Write(TX + TW / 2, 432, 21, 1, 'PIN ' + HandyMikro.Pin, INK_GOLD, A, true, TW - 30);
    Write(TX + TW / 2, 464, 15, 1, Language.Translate('HANDY_WARNING'), INK_SOFT, A, false, TW - 30);
  end;

  // Plaetze
  for I := 0 to High(HandyMikro.Platz) do
  begin
    An := HandyMikro.Aktiv(I);
    C := GetPlayerColor(Ini.PlayerColor[I]);
    Farbe := Ink(C.R, C.G, C.B);
    X := PX + (I mod 2) * PDX;
    Y := TY + (I div 2) * PDY;
    L := 0.45 + 0.55 * Ord(An);
    if (I >= HandyMikro.Anzahl) then
      L := 0.2;
    if An then
      Shine(X, Y, PW, PH, Farbe, (0.25 + 0.45 * Ord(I = Gewaehlt())) * A, 20, 20);
    Glass(X, Y, PW, PH, Blend(INK_GLASS, Farbe, 0.10 + 0.16 * Ord(An) + 0.16 * Ord(I = Gewaehlt())), 0.08 * Ord(An), 20, A * IfThen(I < HandyMikro.Anzahl, 1, 0.45));
    if An then
      S := HandyMikro.Platz[I].Name
    else
      S := Ini.Name[I];
    SingerFace(S, -1, X + 36, Y + 52, 62, A * L);
    Write(X + 12, Y + 97, 15, 0, 'P' + IntToStr(I + 1), Blend(Farbe, INK_WHITE, 0.45), A * L, true);
    Write(X + 66, Y + 26 - 16 * Ord(An), 23, 0, S, INK_WHITE, A * L, true, 130 - 20 * Ord(An));
    Write(X + 66, Y + 54 - 18 * Ord(An), 15, 0, Zustand(I), INK_SOFT, A * L, false, 130);
    if An then
    begin
      Symbol('SymbolHandy', X + 188, Y + 18, 20, INK_WHITE, A);
      for J := 0 to 11 do
      begin
        H := 3 + 15 * Abs(Sin(Stage.Time * (3.1 + I * 0.4) + J * 0.9) * Sin(Stage.Time * 1.7 + J * 0.37 + I)) * Pegel(I);
        Glass(X + 66 + J * 10.5, Y + 68 - H / 2, 6, H, Farbe, 1, -1, A);
      end;
      // fine adjustment of this phone
      Glass(X + JX, Y + JY, JT, JH, INK_GLASS, 0, -1, A);
      Write(X + JX + JT / 2, Y + JY + 1, 21, 1, '-', INK_WHITE, A, true);
      Glass(X + JX + JW - JT, Y + JY, JT, JH, INK_GLASS, 0, -1, A);
      Write(X + JX + JW - JT / 2, Y + JY + 1, 21, 1, '+', INK_WHITE, A, true);
      Write(X + JX + JW / 2, Y + JY + 4, 17, 1, MitZeichen(HandyMikro.Platz[I].Justage), INK_WHITE, A, true, JW - 2 * JT - 6);
    end;
  end;

  // Laufzeit messen
  L := Ord(not fLaeuft);
  if not fLaeuft then
    Shine(TX, TASTE_Y, TW, TASTE_H, INK_ACCENT, 0.5 * A, 16);
  Glass(TX, TASTE_Y, TW, TASTE_H, Blend(INK_GLASS, INK_ACCENT, L), L, -1, A);
  if fLaeuft then
  begin
    Glass(TX + 20, TASTE_Y + TASTE_H - 11, Max(5, (TW - 40) * fAusgewertet / TOENE), 5, INK_ACCENT, 1, -1, A);
    S := Language.Translate('HANDY_CAL_RUNNING');
  end
  else
    S := Language.Translate('HANDY_CAL_BUTTON');
  Write(TX + TW / 2, TASTE_Y + 11, 20, 1, S, INK_WHITE, A, true, TW - 30);
  if (fErgebnis <> '') then
    S := fErgebnis
  else if (Gewaehlt() >= 0) and (SDL_GetTicks() div 5000 mod 2 = 0) then
    S := Language.Translate('HANDY_ADJUST_HINT')
  else
    S := Language.Translate('HANDY_CAL_HINT');
  Write(334, TASTE_Y + 13, 17, 0, S, INK_SOFT, A, false, 290);
  Glass(ZU_X, TASTE_Y, ZU_W, TASTE_H, INK_GLASS, 0, -1, A);
  Write(ZU_X + ZU_W / 2, TASTE_Y + 12, 19, 1, Language.Translate('HANDY_PANEL_CLOSE'), INK_WHITE, A, false, ZU_W - 20);
  PaintEnd;
end;

// Lautstaerke 0..1 der letzten 40 ms eines Telefons
function THandyAnzeige.Pegel(Platz: integer): single;
var
  W: array[0..1919] of smallint;
  I: integer;
  Spitze: integer;
begin
  Result := 0.12;
  if not HandyMikro.Platz[Platz].Ring.Lies(HandyMikro.Platz[Platz].Ring.Hoch, @W[0], Length(W)) then
    Exit;
  Spitze := 0;
  for I := 0 to High(W) do
    Spitze := Max(Spitze, Abs(integer(W[I])));
  Result := EnsureRange(0.12 + Sqrt(Spitze / 32768) * 1.1, 0.12, 1);
end;

function THandyAnzeige.Telefone(): integer;
var
  I: integer;
begin
  Result := 0;
  for I := 0 to High(HandyMikro.Platz) do
    if HandyMikro.Aktiv(I) then
      Inc(Result);
end;

initialization

finalization
  Einzig.Free;

end.
