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

      procedure Mithoeren(Player: integer; Samples: PSmallInt; Count: integer; SampleRate: double);
      procedure Auswerten(Nr: integer);
      procedure Abschliessen;
      function  Zustand(I: integer): UTF8String;
      procedure Schreibe(X, Y, Groesse: single; const S: UTF8String; Hell: single = 1; MaxBreite: single = 0);
    public
      Visible: boolean;

      procedure Umschalten;
      procedure Schliessen;
      procedure AbgleichStarten;
      procedure Takt;
      procedure Draw;
      // kleiner Hinweis auf Startseite und Spielerauswahl
      procedure Hinweis(Y: single);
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
  ULanguage,
  ULog,
  UGraphic,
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
  fAusgewertet := 0;
  fNaechster := SDL_GetTicks() + 700;
  fErgebnis := '';
  fLaeuft := true;
end;

procedure THandyAnzeige.Takt;
begin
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
    if not HandyMikro.Aktiv(P) then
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

  if (Fehlt = 0) then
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
    fErgebnis := '';
  end;
end;

procedure THandyAnzeige.Schliessen;
begin
  Visible := false;
  if fLaeuft then
  begin
    fLaeuft := false;
    AudioInput.CaptureStop;
    CaptureListener := nil;
    SoundLib.StartBgMusic;
  end;
end;

procedure THandyAnzeige.ParseInput(PressedKey: cardinal);
begin
  case PressedKey of
    SDLK_ESCAPE, SDLK_BACKSPACE, SDLK_H:
      Schliessen;
    SDLK_RETURN, SDLK_A:
      AbgleichStarten;
  end;
end;

procedure THandyAnzeige.ParseMouse(X, Y: integer);
begin
  X := Round(X / (ScreenW / Screens) * RenderW) mod RenderW;
  Y := Round(Y / ScreenH * RenderH);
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
      Exit;
    end;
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

procedure THandyAnzeige.Hinweis(Y: single);
var
  S: UTF8String;
  I, N: integer;
begin
  if not HandyMikro.Vorhanden() then
    Exit;
  N := 0;
  for I := 0 to High(HandyMikro.Platz) do
    if HandyMikro.Aktiv(I) then
      Inc(N);
  S := Language.Translate('HANDY_HINT');
  if (N > 0) then
    S := S + ' (' + IntToStr(N) + ')';
  SetFont(0, 0);
  SetFontItalic(false);
  SetFontReflection(false, 0);
  SetFontSize(18);
  SetFontPos(400 - TextWidth(S) / 2, Y);
  SetFontColor(1, 1, 1, 0.85);
  PrintText(S);
end;

initialization

finalization
  Einzig.Free;

end.
