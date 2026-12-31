{* UltraStar Deluxe - Karaoke Game
 *
 * Bühnen-Oberfläche: Singbildschirm mit Leuchtnoten, Punktetafeln und Liedtext.
 * Die Wertung liegt unverändert in UNote und TScreenSingController, hier wird nur gelesen und gezeichnet.
 *}

unit UBuehneSingen;

interface

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{$I switches.inc}

uses
  UGlas,
  UIni,
  ULyrics;

type
  TStueck = record
    Von, Bis: single;        // Einheiten vom Notenanfang
    Laeuft: boolean;
  end;

  TNotenbild = record
    X0, X1, Y, H: single;
    Gold, Rap, Voll: boolean;
    Start, Ende: integer;    // Taktschläge
    Stuecke: array of TStueck;
  end;
  TNotenbilder = array of TNotenbild;

  TFehlton = record
    X0, X1, Y: single;
  end;

  TSpurlage = record
    Da: boolean;             // auf diesem Bildschirm sichtbar
    X0, X1, Y, H: single;    // Notenfeld
    TX, TM: single;          // Punktetafel: Mitte und Größe
    Reihen: integer;
  end;

  TSpurstand = record
    Lied: Pointer;
    Zeile: integer;
    Beginn, AltT: single;    // Zeitpunkte: neue Zeile, alte Zeile verlassen
    Noten, Alt: TNotenbilder;
    Fehl: array of TFehlton;
    Geplatzt: array of boolean;
    Perfekt, Puls, GoldT, WertT: single;  // Zeitpunkte der letzten Ereignisse
    GoldX, GoldY: single;
    Wert, Bonus, PunkteVor: integer;
    Schritt, Mitte, Rohr: single;
  end;

  TTextstand = record
    Schluessel: integer;
    Beginn: single;
  end;

  TBuehneSingen = class
    private
      fStand: array[0..IMaxPlayerCount - 1] of TSpurstand;
      fText: array[0..1] of TTextstand;
      fBeginn: single;
      function Lage(P: integer): TSpurlage;
      procedure Lies(P: integer; const L: TSpurlage);
      procedure Spur(P: integer; const L: TSpurlage);
      procedure Funkeln(P: integer; const L: TSpurlage);
      procedure Tafel(P: integer; const L: TSpurlage);
      procedure Ruf(P: integer; const L: TSpurlage);
      procedure Liedtext(Nr: integer; Quelle: TLyricEngine; MitteY, Hoehe: single);
      procedure Textzeile(Zeile: TLyricLine; const M: TMat; PosX, Y, G, A: single; Aktiv: boolean; Spieler: integer);
      procedure Zeitleiste;
    public
      Countdown: integer;      // > 0: große Zahl
      CountdownRest: single;
      ZeitText, Titel: UTF8String;  // Text der Zeitanzeige; Titel des Medley-Liedes
      TitelA: single;
      Best: array[0..IMaxPlayerCount - 1] of integer;  // Highscore des Liedes in der Stufe des Spielers
      constructor Create;
      procedure NeuesLied;
      procedure Pause;
      {* am Ende jeder Zeile, aus TScreenSingController.OnSentenceEnd *}
      procedure ZeileFertig(P, Spurnummer, Zeile, Wert: integer; Vollstaendig: boolean);
      procedure Draw;
  end;

var
  BuehneSingen: TBuehneSingen;

implementation

uses
  Math,
  SysUtils,
  UAvatars,
  UBeatTimer,
  UBuehne,
  UDataBase,
  UDraw,
  UGraphic,
  ULanguage,
  UMusic,
  UNote,
  UParty,
  UScreenSingController,
  UScreenSong,
  USong,
  USongs,
  UText,
  UThemes;

const
  GRAU: TTon = (R: 0.557; G: 0.592; B: 0.722);
  WARM: TTon = (R: 1; G: 0.851; B: 0.627);
  FERN = -100;  // Zeitpunkt „noch nie“

function IstDuett: boolean;
begin
  Result := CurrentSong.isDuet and (PlayersPlay <> 1);
end;

constructor TBuehneSingen.Create;
begin
  inherited;
  NeuesLied;
end;

procedure TBuehneSingen.NeuesLied;
var
  P: integer;
begin
  for P := 0 to High(fStand) do
  begin
    Finalize(fStand[P]);
    FillChar(fStand[P], SizeOf(fStand[P]), 0);
    with fStand[P] do
    begin
      Zeile := -1;
      Perfekt := FERN; Puls := FERN; GoldT := FERN; WertT := FERN; AltT := FERN;
    end;
    Best[P] := 0;
  end;
  fText[0].Schluessel := Low(integer);
  fText[1].Schluessel := Low(integer);
  Countdown := 0;
  if Assigned(Glas) then
  begin
    fBeginn := Glas.Zeit;
    Glas.FunkenWeg;
  end;
  if Assigned(CurrentSong) and Assigned(DataBase) and (Ini.ShowScores > 0) and (ScreenSong.Mode = smNormal) then
    for P := 0 to Min(PlayersPlay - 1, High(Player)) do
      if (P > 0) and (Player[P].Level = Player[0].Level) then
        Best[P] := Best[0]
      else
        Best[P] := DataBase.ReadMax_ScoreLocal(CurrentSong, Player[P].Level);
end;

{* bis drei Spieler untereinander; vier und sechs in zwei Spalten oder auf zwei Bildschirmen *}
function TBuehneSingen.Lage(P: integer): TSpurlage;
var
  Reihe, Spalte: integer;
  O, U, L: single;
begin
  Result.Da := true;
  Spalte := 0;
  if PlayersPlay <= 3 then
  begin
    Result.Reihen := Max(1, PlayersPlay);
    Reihe := P;
  end
  else
  begin
    Result.Reihen := (PlayersPlay + 1) div 2;
    Reihe := P mod Result.Reihen;
    Spalte := P div Result.Reihen;
  end;
  O := -508; U := 180;
  if IstDuett then
  begin
    O := -356; U := 262;
  end;
  if not ScreenSing.Settings.LyricsVisible then
  begin
    O := -500; U := 440;
  end;
  Result.H := (U - O) / Result.Reihen;
  Result.Y := O + (Reihe + 0.5) * Result.H;
  Result.H := Min(Result.H, 420);
  if (PlayersPlay <= 3) or (Screens = 2) then
  begin
    if PlayersPlay > 3 then
      Result.Da := (Spalte = ScreenAct - 1);
    Result.TX := -676; Result.TM := 1;
    Result.X0 := -440; Result.X1 := 864;
  end
  else
  begin
    L := -896 + Spalte * 916;
    Result.TM := 0.66;
    Result.TX := L + 121;
    Result.X0 := L + 278;
    Result.X1 := L + 876;
  end;
end;

{* übersetzt die Zeile und die gesungenen Töne in Bildkoordinaten *}
procedure TBuehneSingen.Lies(P: integer; const L: TSpurlage);
var
  Satz: PLine;
  T, I, J, N: integer;
  Laenge, Tief, Hoch, Schmal, Bis: real;
  B: single;

  function X(Schlag: real): single;
  begin
    Result := L.X0 + (Schlag - Satz.Notes[0].StartBeat) / Laenge * (L.X1 - L.X0);
  end;

begin
  with fStand[P] do
  begin
    T := GetPlayerTrackIndex(P);
    if T > High(CurrentSong.Tracks) then
      Exit;
    if (CurrentSong.Tracks[T].CurrentLine > High(CurrentSong.Tracks[T].Lines)) or (CurrentSong.Tracks[T].CurrentLine < 0) then
      Exit;
    Satz := @CurrentSong.Tracks[T].Lines[CurrentSong.Tracks[T].CurrentLine];

    if (CurrentSong.Tracks[T].CurrentLine <> fStand[P].Zeile) or (Lied <> Pointer(CurrentSong)) then
    begin
      Alt := Noten;
      AltT := Glas.Zeit;
      fStand[P].Zeile := CurrentSong.Tracks[T].CurrentLine;
      Lied := Pointer(CurrentSong);
      Beginn := Glas.Zeit;
      Noten := nil;
      SetLength(Geplatzt, 0);
      SetLength(Geplatzt, Length(Satz.Notes));
    end;
    SetLength(Noten, 0);
    SetLength(Fehl, 0);
    if not Satz.HasLength(Laenge) then
      Exit;

    // Tonumfang und kürzeste Note bestimmen Abstand und Dicke
    Tief := 1000; Hoch := -1000; Schmal := 1000;
    for I := 0 to High(Satz.Notes) do
      if Satz.Notes[I].NoteType <> ntFreestyle then
      begin
        Tief := Min(Tief, Satz.Notes[I].Tone);
        Hoch := Max(Hoch, Satz.Notes[I].Tone);
        Schmal := Min(Schmal, Satz.Notes[I].Duration / Laenge * (L.X1 - L.X0));
      end;
    if Hoch < Tief then
      Exit;
    case L.Reihen of
      1: Rohr := 66;
      2: Rohr := 60;
      else Rohr := 54;
    end;
    if (ScreenSong.Mode = smNormal) or ((ScreenSong.Mode = smMedley) and not Party.bPartyGame) then
      I := Player[P].Level
    else
      I := Ini.Difficulty;
    // die Dicke zeigt wie bisher die Schwierigkeit
    Rohr := Rohr * (1 - 0.16 * EnsureRange(I, 0, 2)) * IfThen(L.TM < 1, 0.8, 1);
    Rohr := Min(Rohr, Max(26, Schmal * 1.7));
    Schritt := EnsureRange((L.H - Rohr - 34) / Max(6, Hoch - Tief), 6, IfThen(L.Reihen = 1, 34, 27));
    Mitte := (Hoch + Tief) / 2;

    for I := 0 to High(Satz.Notes) do
      with Satz.Notes[I] do
        if NoteType <> ntFreestyle then
        begin
          N := Length(Noten);
          SetLength(Noten, N + 1);
          Noten[N].X0 := X(StartBeat);
          B := X(StartBeat + Duration) - Noten[N].X0;
          Noten[N].X1 := Noten[N].X0 + B - Min(6, B * 0.14);
          Noten[N].Y := L.Y + (Mitte - Tone) * Schritt;
          Noten[N].Gold := NoteType in [ntGolden, ntRapGolden];
          Noten[N].Rap := NoteType in [ntRap, ntRapGolden];
          Noten[N].H := Rohr * IfThen(Noten[N].Rap, 0.6, 1);
          Noten[N].Start := StartBeat;
          Noten[N].Ende := StartBeat + Duration;
          Noten[N].Voll := false;
          SetLength(Noten[N].Stuecke, 0);
        end;

    if not ScreenSing.Settings.InputVisible then
      Exit;
    for I := 0 to Player[P].HighNote do
      with Player[P].Note[I] do
      begin
        Bis := Start + Duration;
        if Start + Duration - 1 = LyricsState.CurrentBeatP[P] then
          Bis := Bis - (1 - Frac(LyricsState.MidBeatP[P]));
        if Hit then
        begin
          for N := 0 to High(Noten) do
            if (Start >= Noten[N].Start) and (Start < Noten[N].Ende) then
            begin
              B := (Noten[N].X1 - Noten[N].X0) / (Noten[N].Ende - Noten[N].Start);
              J := High(Noten[N].Stuecke);
              // lückenlos weitergesungen: ein durchgehendes Stück
              if (J < 0) or (Abs(Noten[N].Stuecke[J].Bis - (Start - Noten[N].Start) * B) > 0.5) then
              begin
                Inc(J);
                SetLength(Noten[N].Stuecke, J + 1);
                Noten[N].Stuecke[J].Von := (Start - Noten[N].Start) * B;
              end;
              Noten[N].Stuecke[J].Bis := Min(Bis - Noten[N].Start, Noten[N].Ende - Noten[N].Start) * B;
              Noten[N].Stuecke[J].Laeuft := Start + Duration - 1 = LyricsState.CurrentBeatP[P];
              if Perfect then
                Noten[N].Voll := true;
              Break;
            end;
        end
        else
        begin
          SetLength(Fehl, Length(Fehl) + 1);
          Fehl[High(Fehl)].X0 := X(Start);
          Fehl[High(Fehl)].X1 := Max(X(Bis) - 3, X(Start) + 4);
          Fehl[High(Fehl)].Y := L.Y + EnsureRange((Mitte - Tone) * Schritt, -L.H / 2 + 12, L.H / 2 - 12);
        end;
      end;
  end;
end;

{* Notenfeld eines Spielers *}
procedure TBuehneSingen.Spur(P: integer; const L: TSpurlage);
var
  Farbe, Hell, F0: TTon;
  St: TStil;
  M, K: TMat;
  I, J: integer;
  E, T, A, B, Seit, Welle, LX, G: single;

  procedure MalZeile(const Bilder: TNotenbilder; Ab: single; Neu: boolean);
  var
    I, J: integer;
    Staffel: single;
  begin
    Staffel := Min(0.045, 0.35 / Max(1, Length(Bilder)));
    for I := 0 to High(Bilder) do
      with Bilder[I] do
      begin
        E := 1; A := 1 - Ab;
        if Neu then
        begin
          T := Glas.Zeit - fStand[P].Beginn - I * Staffel;
          E := Feder(T / 0.75);
          A := Klem(T * 4);
        end;
        if A <= 0 then
          Continue;
        B := X1 - X0;
        M := DrX(Ver(Ein, (X0 + X1) / 2, Y - 40 * Ab, -420 * (1 - E)), (1 - E) * 1.2);
        if Gold then F0 := UBuehne.GOLD else F0 := Farbe;
        Glas.Schatten(Ver(M, 0, 13, -2), B, H, Min(H, B) / 2, 20, 0.55 * A);
        if Gold then
        begin
          G := 0.24 + 0.08 * Sin(Glas.Zeit * 4);
          if Length(Stuecke) > 0 then G := G + 0.3;
          Glas.Leucht(Ver(M, 0, 0, -1), B, H, Min(H, B) / 2, 74, G * A, UBuehne.GOLD);
        end;
        for J := 0 to High(Stuecke) do
          if Stuecke[J].Bis - Stuecke[J].Von > 3 then
          begin
            if Stuecke[J].Laeuft then G := 0.95 else G := 0.62;
            Glas.Leucht(Ver(M, -B / 2 + (Stuecke[J].Von + Stuecke[J].Bis) / 2, 0, -1), Max(Stuecke[J].Bis - Stuecke[J].Von, Min(40, B)), Max(H - 8, 8), Min(H - 8, B) / 2, 62, G * A, F0);
          end;
        // Lichtwelle nach einer vollständig getroffenen Zeile
        LX := ((X0 + X1) / 2 - L.X0) / (L.X1 - L.X0);
        Welle := 0;
        if Seit < 1.5 then
          Welle := Exp(-Sqr((LX - Seit * 1.55 + 0.15) * 6)) + 0.35 * Exp(-Seit * 2.2);
        St := VOR;
        St.A := A; St.Ton := Farbe; St.HellTon := Hell; St.Welle := Welle * 0.62;
        if Gold then St.Gold := 1;
        Glas.Roehre(M, B, H, St);
        St.Deck := -1;
        for J := 0 to High(Stuecke) do
          if Stuecke[J].Bis - Stuecke[J].Von > 2 then
          begin
            St.Von := Stuecke[J].Von; St.Bis := Stuecke[J].Bis;
            Glas.Roehre(M, B, H, St);
            if Stuecke[J].Laeuft and Neu then
            begin
              K := Ver(M, -B / 2 + Stuecke[J].Bis - Min(10, B / 2), 0, 6);
              Glas.Leucht(K, 24, 24, 12, IfThen(Gold, 108, 90) * H / 54, 0.8 * A, F0);
              Glas.Leucht(K, 10, 10, 5, 20, 0.9 * A, WEISS);
            end;
          end;
      end;
  end;

begin
  Farbe := SpielerTon(Ini.SingColor[P]);
  Hell := SpielerHell(Ini.SingColor[P]);
  Seit := Glas.Zeit - fStand[P].Perfekt;

  if Ini.NoteLines = 1 then
    for I := -2 to 2 do
      Glas.Flaeche(Ver(Ein, (L.X0 + L.X1) / 2, L.Y + I * (L.H - 60) / 5), L.X1 - L.X0 + 40, 1.5, 0.7, WEISS, 0.10);

  if not ScreenSing.Settings.NotesVisible[P] then
    Exit;
  T := (Glas.Zeit - fStand[P].AltT) / 0.35;
  if (T >= 0) and (T < 1) then
    MalZeile(fStand[P].Alt, T, false);
  MalZeile(fStand[P].Noten, 0, true);

  // daneben gesungen: schmaler, matter Strich auf der gesungenen Höhe
  for J := 0 to High(fStand[P].Fehl) do
    with fStand[P].Fehl[J] do
    begin
      B := X1 - X0;
      G := Max(10, fStand[P].Rohr * 0.3);
      M := Ver(Ein, (X0 + X1) / 2, Y, 2);
      Glas.Schatten(Ver(M, 0, 5, -1), B, G, Min(B, G) / 2, 9, 0.5);
      Glas.Flaeche(M, B, G, Min(B, G) / 2, TonMisch(TonMal(Farbe, 0.7), HELLGRAU, 0.35), 0.85);
    end;

  T := (Glas.Zeit - fStand[P].GoldT) / 0.7;
  if (T >= 0) and (T < 1) then
    Glas.Leucht(Ver(Ein, fStand[P].GoldX - 30, fStand[P].GoldY, 10), 20, 20, 10, 90 + 330 * T, 0.9 * (1 - T), UBuehne.GOLD);
end;

{* Lichtpunkte und Sterne; nur wenn die Option „Effekte“ an ist *}
procedure TBuehneSingen.Funkeln(P: integer; const L: TSpurlage);
var
  F: TFunke;
  I, J, K: integer;
  W, S, X, Dt: single;
  Farbe, Hell: TTon;
begin
  if ScreenSing.Paused then
    Exit;
  Dt := Min(Glas.Dt, 0.1);
  Farbe := SpielerTon(Ini.SingColor[P]);
  Hell := SpielerHell(Ini.SingColor[P]);
  with fStand[P] do
    for I := 0 to High(Noten) do
      with Noten[I] do
      begin
        if Gold and (Random < Dt * 15) and ScreenSing.Settings.NotesVisible[P] and (Ini.EffectSing = 1) then
        begin
          FillChar(F, SizeOf(F), 0);
          F.X := Zuf(X0 + 4, X1 - 4); F.Y := Y + Zuf(-24, 24); F.Z := 12;
          F.R := Zuf(13, 30); F.L := Zuf(0.5, 1.1); F.Stern := 1;
          F.Ton := Ton(1, Zuf(0.72, 0.95), Zuf(0.2, 0.6)); F.Rot := Zuf(0, 0.5); F.Dreh := Zuf(-1, 1);
          Glas.Funke(F);
        end;
        for J := 0 to High(Stuecke) do
          if Stuecke[J].Laeuft and (Ini.EffectSing = 1) then
            for K := 1 to 2 + Ord(Gold) do
              if Random < Dt * 30 then
              begin
                FillChar(F, SizeOf(F), 0);
                F.X := X0 + Stuecke[J].Bis; F.Y := Y + Zuf(-14, 14); F.Z := 16;
                if Gold then
                begin
                  F.VX := Zuf(-250, 130); F.VY := Zuf(-170, 130) * 1.5; F.G := 220; F.R := Zuf(8, 27); F.L := Zuf(0.45, 1.3);
                  F.Ton := Ton(1, 0.8, 0.25);
                end
                else
                begin
                  F.VX := Zuf(-250, 20); F.VY := Zuf(-170, 130) * 0.8; F.G := 60; F.R := Zuf(8, 20); F.L := Zuf(0.45, 0.8);
                  F.Ton := TonMisch(Farbe, Hell, Random * 0.7);
                end;
                F.Rot := Zuf(0, 1.5); F.Dreh := Zuf(-3, 3);
                F.Stern := Ord(Random < 0.7);
                Glas.Funke(F);
              end;
        // Goldnote ganz getroffen
        if Gold and Voll and (I <= High(Geplatzt)) and not Geplatzt[I] then
        begin
          Geplatzt[I] := true;
          GoldT := Glas.Zeit; Puls := Glas.Zeit;
          GoldX := X1; GoldY := Y;
          if Ini.EffectSing = 1 then
            for K := 1 to 46 do
            begin
              FillChar(F, SizeOf(F), 0);
              W := Zuf(0, 6.28); S := Zuf(120, 560); X := X1 - Zuf(0, Min(120, X1 - X0));
              F.X := X; F.Y := Y; F.Z := 20;
              F.VX := Cos(W) * S; F.VY := Sin(W) * S * 0.75; F.VZ := Zuf(-100, 300); F.G := 240;
              F.R := Zuf(14, 46); F.L := Zuf(0.6, 1.5); F.Stern := 1;
              F.Ton := Ton(1, Zuf(0.7, 0.95), Zuf(0.15, 0.7)); F.Rot := Zuf(0, 1.5); F.Dreh := Zuf(-3, 3); F.Blink := Zuf(0, 22);
              Glas.Funke(F);
            end;
        end;
      end;
end;

procedure TBuehneSingen.ZeileFertig(P, Spurnummer, Zeile, Wert: integer; Vollstaendig: boolean);
var
  L: TSpurlage;
  B: ^TNotenbilder;
  F: TFunke;
  I, K: integer;
  V: single;
  Farbe, Hell: TTon;
begin
  if (P < 0) or (P > High(fStand)) or not BuehneAn then
    Exit;
  fStand[P].WertT := Glas.Zeit;
  fStand[P].Wert := Wert;
  fStand[P].Bonus := Player[P].ScoreTotalInt - fStand[P].PunkteVor;
  fStand[P].PunkteVor := Player[P].ScoreTotalInt;
  if not Vollstaendig then
    Exit;
  fStand[P].Perfekt := Glas.Zeit;
  fStand[P].Puls := Glas.Zeit;
  if (Ini.EffectSing <> 1) or not ScreenSing.Settings.NotesVisible[P] then
    Exit;
  L := Lage(P);
  // das Bild der nächsten Zeile kann schon da sein
  if fStand[P].Zeile = Zeile then
    B := @fStand[P].Noten
  else
    B := @fStand[P].Alt;
  Farbe := SpielerTon(Ini.SingColor[P]);
  Hell := SpielerHell(Ini.SingColor[P]);
  if (Screens = 2) and (PlayersPlay > 3) then
    Glas.Schirm := 1 + P div L.Reihen
  else
    Glas.Schirm := 0;
  for I := 0 to High(B^) do
    for K := 1 to Min(40, 7 + Round((B^[I].X1 - B^[I].X0) / 11)) do
    begin
      FillChar(F, SizeOf(F), 0);
      F.X := Zuf(B^[I].X0, B^[I].X1);
      V := (F.X - L.X0) / (L.X1 - L.X0);
      F.Y := B^[I].Y + Zuf(-18, 18); F.Z := Zuf(0, 40);
      F.VX := Zuf(-80, 140); F.VY := Zuf(-240, 90); F.VZ := Zuf(-60, 260); F.G := 110;
      F.R := Zuf(14, 54); F.L := 0.55 + V * 0.7 + Zuf(0, 0.8); F.Stern := 1;
      if B^[I].Gold or (Random < 0.3) then
        F.Ton := Ton(1, 0.83, 0.35)
      else
        F.Ton := TonMisch(Farbe, Hell, Random);
      F.Rot := Zuf(0, 1.5); F.Dreh := Zuf(-2.5, 2.5); F.Blink := Zuf(6, 24);
      Glas.Funke(F);
    end;
  Glas.Schirm := 0;
end;

{* Punktetafel: Bild, Name, Punkte, Weg zum Highscore, Güte der letzten Zeilen *}
procedure TBuehneSingen.Tafel(P: integer; const L: TSpurlage);
const
  B = 364;
  H = 178;
var
  M, K: TMat;
  St: TStil;
  Farbe, Hell, T: TTon;
  E, Q, S, V, X0, LB, G: single;
  MitPunkten: boolean;
  Name: UTF8String;
  Punkte: integer;
  Pos: TThemePosition;
begin
  MitPunkten := ScreenSing.Settings.ScoresVisible and ((Ini.SingScores = 1) or Party.bPartyGame);
  if not (MitPunkten or ScreenSing.Settings.AvatarsVisible) then
    Exit;
  Farbe := SpielerTon(Ini.SingColor[P]);
  Hell := SpielerHell(Ini.SingColor[P]);
  E := Aus3((Glas.Zeit - fBeginn - (P mod L.Reihen) * 0.1) / 0.7);
  Q := Klem(1 - (Glas.Zeit - fStand[P].Puls) * 1.6);
  M := Gro(DrY(Ver(Ein, L.TX - 420 * (1 - E), L.Y + 4, 30 * Q), 0.16 * (1 - Q) + (1 - E)), L.TM, L.TM);

  Glas.Schatten(Ver(M, 0, 18, -8), B - 10, H - 10, 50, 46, 0.6 * E);
  if Q > 0 then
    Glas.Leucht(M, B, H, 52, 120, 0.85 * Q * E, Farbe);
  St := VOR;
  St.A := E; St.Fase := 26; St.Brech := 90; St.Lod := 4.6; St.Hell := 0.62 + 0.3 * Q; St.Deck := 0.20 + 0.14 * Q;
  St.Ton := TonMal(Farbe, 0.55, 0.03); St.Glanz := 0.5;
  if Q > 0 then St.Schein := 1.4 - 2.6 * Q;
  Glas.Platte(M, B, H, 52, St);

  if IstDuett then
    Name := ScreenSing.PlayerDuetNames[P + 1]
  else
    Name := ScreenSing.PlayerNames[P + 1];

  if ScreenSing.Settings.AvatarsVisible then
    Buehne.Kopf(AvatarPlayerTextures[P + 1], Ver(M, 0, 0, 18), -B / 2 + 74, -14, 102, Farbe, E, Name);

  // nach jeder Zeile steht kurz ihre Güte an der Stelle des Namens
  S := Glas.Zeit - fStand[P].WertT;
  V := 0;
  if MitPunkten then
    V := Klem(S * 6) * (1 - Klem((S - 1.7) * 5));
  if ScreenSing.Settings.AvatarsVisible then
    Glas.TextIn(Name, Ver(M, 0, 0, 20), -B / 2 + 142, -34, 31, 190, false, 0, WEISS, E * (1 - V));
  if V > 0 then
  begin
    G := fStand[P].Wert / 8;
    if fStand[P].Wert >= 8 then T := UBuehne.GOLD
    else if G >= 0.5 then T := TonMisch(Ton($FFE27A), Ton($8CF5A8), (G - 0.5) * 2)
    else T := TonMisch(Ton($FF8A7A), Ton($FFE27A), G * 2);
    Glas.TextIn(Theme.Sing.LineBonusText[EnsureRange(fStand[P].Wert, 0, 8)], Ver(M, 0, 0, 34), -B / 2 + 142, -34, 33, 190, true, 0, T, E * V);
  end;

  if MitPunkten then
  begin
    Punkte := ScreenSing.Scores.Players[P].ScoreDisplayed;
    Glas.Zahl(Punkt(Punkte), Ver(M, 0, 0, 26), -B / 2 + 142, 28, 58, 0, WEISS, E);

    // Balken bis 10.000, Marke beim Highscore des Liedes
    LB := B - 60; X0 := -B / 2 + 30; V := Klem(Punkte / 10000);
    K := Ver(M, 0, 58, 14);
    Glas.Flaeche(K, LB, 12, 6, SCHWARZ, 0.55 * E);
    if V > 0.01 then
    begin
      Glas.Leucht(Ver(K, X0 + LB * V / 2, 0, 1), LB * V, 10, 5, 22, 0.7 * E, Farbe);
      Glas.Flaeche(Ver(K, X0 + LB * V / 2, 0, 1), Max(12, LB * V), 12, 6, TonMisch(Farbe, Hell, 0.25), E);
    end;
    if Best[P] > 0 then
      Glas.Flaeche(Ver(K, X0 + LB * Klem(Best[P] / 10000), 0, 2), 6, 26, 3, UBuehne.GOLD, E);
    // Güte der letzten Zeilen (bisher eigener Balken)
    if ScreenSing.Scores.RBVisible then
    begin
      V := Klem(ScreenSing.Scores.Players[P].RBPos);
      if V < 0.5 then T := TonMisch(Ton($FF4B3A), Ton($FFD33A), V * 2)
      else T := TonMisch(Ton($FFD33A), Ton($3DDC7C), (V - 0.5) * 2);
      Glas.Flaeche(Ver(K, 0, 15), LB - 8, 5, 2.5, SCHWARZ, 0.45 * E);
      Glas.Flaeche(Ver(K, X0 + 4 + (LB - 8) * V / 2, 15, 1), Max(5, (LB - 8) * V), 5, 2.5, T, 0.95 * E);
    end;
  end;

  if ScreenSing.Settings.OscilloscopeVisible and (Ini.Oscilloscope = 1) then
  begin
    FillChar(Pos, SizeOf(Pos), 0);
    Pos.W := Round(250 * L.TM / 2.4); Pos.H := Round(30 * L.TM / 1.8);
    Pos.X := Round((L.TX + 960) / 2.4 - Pos.W / 2); Pos.Y := Round((L.Y + (H / 2 + 8) * L.TM + 540) / 1.8);
    SingDrawOscilloscope(Pos, P);
  end;
end;

{* „Perfekt“ über einer vollständig getroffenen Zeile *}
procedure TBuehneSingen.Ruf(P: integer; const L: TSpurlage);
var
  T, E, A, G, F: single;
  M: TMat;
  J: integer;
  Farbe: TTon;
  Wort: UTF8String;
begin
  T := Glas.Zeit - fStand[P].Perfekt;
  if (T > 2) or (T < 0) or not ScreenSing.Settings.NotesVisible[P] then
    Exit;
  Farbe := SpielerTon(Ini.SingColor[P]);
  Wort := Theme.Sing.LineBonusText[8];
  E := Feder(T / 0.8);
  A := Klem(T * 8) * (1 - Klem((T - 1.45) / 0.5));
  F := IfThen(L.TM < 1, 0.68, 1);
  G := 104;
  M := Gro(DrX(Ver(Ein, (L.X0 + L.X1) / 2 + 88 * F, L.Y + 26 - 10 * T, 220 * E - 60 + 260 * Klem((T - 1.45) / 0.5)), (1 - E) * -1.3), F, F);
  Glas.Schatten(Ver(M, 0, -28, -8), 520, 110, 50, 90, 0.92 * A);
  Glas.Leucht(Ver(M, 0, -28, -6), 400, 40, 20, 170, 0.42 * A, Farbe);
  for J := 4 downto 0 do
    Glas.Text(Wort, Ver(M, 0, 2 + J * 1.6, -4 - J * 5), 0, 4, G, true, 0.5, TonMal(Farbe, 0.30 + 0.05 * (5 - J)), A);
  Glas.Text(Wort, M, 0, 4, G, true, 0.5, TonMisch(WEISS, SpielerHell(Ini.SingColor[P]), 0.25), A);
end;

{* eine Liedtextzeile; Aktiv: mit Verlauf nach der Option „Effekt“ *}
procedure TBuehneSingen.Textzeile(Zeile: TLyricLine; const M: TMat; PosX, Y, G, A: single; Aktiv: boolean; Spieler: integer);
var
  I, J, N, Laenge: integer;
  B, K, Hub, XB, Gr, V: single;
  Q: TMat;
  Fett, Laeuft, Gold: boolean;
  Schlag: real;
  Effekt: TLyricsEffect;
  Farbe, T, Gesungen: TTon;
  Z: UTF8String;

  function IstGold(Start: integer): boolean;
  var
    T, I, N: integer;
  begin
    Result := false;
    for T := 0 to High(CurrentSong.Tracks) do
      with CurrentSong.Tracks[T] do
        for I := Max(0, CurrentLine - 1) to Min(System.High(Lines), CurrentLine + 1) do
          for N := 0 to System.High(Lines[I].Notes) do
            if (Lines[I].Notes[N].StartBeat = Start) and (Lines[I].Notes[N].NoteType in [ntGolden, ntRapGolden]) and
               (not IstDuett or (T = Spieler)) then
              Exit(true);
  end;

begin
  Fett := Ini.LyricsStyle <> 0;
  Schlag := LyricsState.MidBeat;
  Effekt := TLyricsEffect(Ini.LyricsEffect);
  if IstDuett then
    Farbe := SpielerHell(Ini.SingColor[Spieler])
  else if (Ini.JukeboxSingLineColor >= 0) and (Ini.JukeboxSingLineColor < High(IHexSingColor)) then
    with GetLyricColor(Ini.JukeboxSingLineColor) do Farbe := Ton(R, G, B)
  else
    Farbe := WARM;

  for I := 0 to High(Zeile.Words) do
    with Zeile.Words[I] do
    begin
      B := Glas.Breite(Text, G, Fett);
      K := 0;
      if Length > 0 then
        K := Klem((Schlag - Start) / Length);
      Laeuft := Aktiv and (K > 0) and (K < 1);
      Gold := Aktiv and (K > 0) and IstGold(Start);
      Hub := 0;
      if Laeuft then
        Hub := Sin(K * Pi);
      Gr := 1;
      Q := Ver(M, PosX + B / 2, Y - 6 * Hub * Ord(Effekt <> lfxShift), 14 + 60 * Hub);
      if Laeuft and (Effekt = lfxShift) then
        Q := Ver(M, PosX + B / 2, Y - 18 * (1 - K), 14 + 60 * Hub);
      if Laeuft and (Effekt = lfxZoom) then
        Gr := 1 + (1 - K) * 0.28 * Klem(K * 8);
      if Gr <> 1 then
        Q := Ver(Gro(Ver(Q, 0, -G * 0.3), Gr, Gr), 0, G * 0.3);
      // freie Silben kursiv
      if Freestyle then
      begin
        Q[4] := Q[4] - 0.2 * Q[0];
        Q[5] := Q[5] - 0.2 * Q[1];
      end;
      if Gold then Gesungen := UBuehne.GOLD
      else if (Effekt in [lfxSlide, lfxZoom]) and not Laeuft then Gesungen := WEISS
      else Gesungen := Farbe;

      if Laeuft then
      begin
        if Gold then T := UBuehne.GOLD else T := Buehne.Skin.Akzent;
        Glas.Leucht(Ver(Q, 0, -G * 0.41, -2), B * 0.8, G * 0.49, G * 0.24, 90, 0.5 * A * Sqrt(Hub), T);
      end;
      if Laeuft and (Effekt = lfxSlide) then
      begin
        // Buchstaben färben sich nacheinander
        Laenge := System.Length(Text);
        XB := -B / 2; J := 1; N := 0;
        while J <= Laenge do
        begin
          N := 1;
          while (J + N <= Laenge) and ((Ord(Text[J + N]) and $C0) = $80) do
            Inc(N);
          Z := Copy(Text, J, N);
          V := Glas.Breite(Z, G, Fett);
          T := TonMisch(GRAU, Gesungen, Klem((K * (B + V) - (XB + B / 2)) / Max(1, V)));
          Glas.Text(Z, Q, XB, 0, G, Fett, 0, T, A);
          XB := XB + V;
          Inc(J, N);
        end;
      end
      else
      begin
        if not Aktiv then T := Ton($A9B1CC)
        else if Laeuft then T := TonMisch(GRAU, Gesungen, Klem(K * 5))
        else if K >= 1 then
        begin
          if Effekt in [lfxSlide, lfxZoom] then T := Gesungen else T := HELLGRAU;
        end
        else if Effekt in [lfxSlide, lfxZoom] then T := GRAU
        else T := HELLGRAU;
        Glas.Text(Text, Q, 0, 0, G, Fett, 0.5, T, A);
      end;
      if Laeuft and (Effekt = lfxBall) then
      begin
        Q := Ver(M, PosX + B * K, Y - G * 0.95 - 26 * Hub, 40);
        Glas.Schatten(Ver(Q, 0, 6, -2), 20, 20, 10, 12, 0.6 * A);
        Glas.Leucht(Q, 18, 18, 9, 26, 0.7 * A, Farbe);
        Glas.Flaeche(Q, 20, 20, 10, Farbe, A);
        Glas.Flaeche(Ver(Q, -3, -4, 1), 8, 7, 3.5, WEISS, 0.8 * A);
      end;
      PosX := PosX + B;
    end;
end;

function Zeilenbreite(Zeile: TLyricLine; G: single; Fett: boolean): single;
var
  I: integer;
begin
  Result := 0;
  for I := 0 to High(Zeile.Words) do
    Result := Result + Glas.Breite(Zeile.Words[I].Text, G, Fett);
end;

procedure TBuehneSingen.Liedtext(Nr: integer; Quelle: TLyricEngine; MitteY, Hoehe: single);
const
  B = 1728;
var
  M: TMat;
  St: TStil;
  E, T, W, W2, G, G2, GK, Y1, Y2, A, Start, Weg: single;
  Oben, Unten: TLyricLine;
  Fett: boolean;
  Letztes: PLyricWord;
  Zeile: PLine;
  Vorlauf, Rest: real;
begin
  Glas.Greif;
  E := Aus3((Glas.Zeit - fBeginn - 0.1) / 0.7);
  // nach der letzten Zeile verschwindet die Tafel mit dem Text
  Oben := Quelle.GetUpperLine;
  if Assigned(Oben) and (Length(Oben.Words) > 0) and Oben.LastLine then
  begin
    Letztes := @Oben.Words[High(Oben.Words)];
    E := E * Klem(1 - (LyricsState.MidBeat - Letztes.Start - Letztes.Length - 4) / 15);
  end;
  if E <= 0.01 then
    Exit;
  M := Ver(Ein, 0, MitteY + Sign(MitteY) * 120 * (1 - E));
  Glas.Schatten(Ver(M, 0, 22, -8), B - 38, Hoehe - 16, Min(60, Hoehe / 2), 60, 0.6 * E);
  St := VOR;
  St.A := E; St.Fase := 32; St.Brech := 130; St.Lod := 4.8; St.Hell := 0.5; St.Deck := 0.30;
  St.Ton := Ton($0B0A20); St.Glanz := 0; St.Kante := 0.9;
  Glas.Platte(M, B, Hoehe, Min(58, Hoehe / 2 - 4), St);

  // andere Schriftarten aus den Optionen zeichnet die bisherige Textausgabe
  if Ini.LyricsFont <> 0 then
  begin
    Inc(Buehne.OhneSchrift);
    try
      Quelle.FontFamily := Ini.LyricsFont;
      Quelle.FontStyle := Ini.LyricsStyle;
      Quelle.UpperLineY := (MitteY - Hoehe * 0.42 + 540) / RY;
      Quelle.UpperLineH := Hoehe * 0.46 / RY;
      Quelle.LowerLineY := (MitteY + Hoehe * 0.04 + 540) / RY;
      Quelle.LowerLineH := Hoehe * 0.40 / RY;
      Quelle.UpdateLineMetrics();
      Quelle.Draw(LyricsState.MidBeat);
    finally
      Dec(Buehne.OhneSchrift);
    end;
    Exit;
  end;

  Unten := Quelle.GetLowerLine;
  if Oben = nil then
    Exit;
  if Oben.StartNote <> fText[Nr].Schluessel then
  begin
    fText[Nr].Schluessel := Oben.StartNote;
    fText[Nr].Beginn := Glas.Zeit;
  end;
  T := Aus3((Glas.Zeit - fText[Nr].Beginn) / 0.4);
  Fett := Ini.LyricsStyle <> 0;
  G := Hoehe * 0.40; G2 := Hoehe * 0.205;
  Y1 := Hoehe * 0.0; Y2 := Hoehe * 0.33;

  if Length(Oben.Words) > 0 then
  begin
    W := Zeilenbreite(Oben, G, Fett);
    if W > B - 150 then
    begin
      G := G * (B - 150) / W;
      W := B - 150;
    end;
    // die nächste Zeile wächst an die Stelle der gesungenen
    GK := Misch(Min(G2, G), G, T);
    W2 := W * GK / G;
    A := E;
    Letztes := @Oben.Words[High(Oben.Words)];
    if Oben.LastLine and (LyricsState.MidBeat > Letztes.Start + Letztes.Length) then
      A := E * Klem(1 - (LyricsState.MidBeat - Letztes.Start - Letztes.Length) / 15);
    Textzeile(Oben, M, -W2 / 2, Misch(Y2, Y1, T), GK, A * Misch(0.85, 1, T), true, Nr);

    // Vorlauf vor dem ersten Ton nach einer Pause
    Zeile := @CurrentSong.Tracks[Nr].Lines[Max(0, CurrentSong.Tracks[Nr].CurrentLine)];
    if Length(Zeile.Notes) > 0 then
    begin
      Vorlauf := Zeile.Notes[0].StartBeat - Zeile.StartBeat;
      Rest := Zeile.Notes[0].StartBeat - LyricsState.MidBeat;
      if (Vorlauf > 8) and (Rest > 0) and (Zeile.Notes[0].StartBeat = Oben.StartNote) then
      begin
        Start := Min(-B / 2 + 70, -W2 / 2 - 60);
        Weg := 1 - Min(Rest, 40) / Min(Vorlauf, 40);
        Weg := Misch(Start, -W2 / 2 - 44, Klem(Weg));
        A := A * (0.75 + 0.25 * Cos(Rest / 2));
        Glas.Leucht(Ver(M, Weg, Y1 - G * 0.34, 12), 46, 16, 8, 34, 0.8 * A, Buehne.Skin.Akzent);
        Glas.Flaeche(Ver(M, Weg, Y1 - G * 0.34, 14), 46, 16, 8, WEISS, 0.95 * A);
      end;
    end;
  end;
  if Assigned(Unten) and (Length(Unten.Words) > 0) then
  begin
    W := Zeilenbreite(Unten, G2, false);
    if W > B - 150 then
      G2 := G2 * (B - 150) / W;
    W := Zeilenbreite(Unten, G2, Fett);
    Textzeile(Unten, M, -W / 2, Y2, G2, E * T * 0.85, false, Nr);
  end;
end;

{* Verlauf des Liedes mit den gesungenen Abschnitten *}
procedure TBuehneSingen.Zeitleiste;
const
  X0 = -864;
  L = 1560;
  Y = 498;
var
  Beginn, Dauer, Vor, V: real;
  T, I: integer;
  A, B, H, E: single;
  Farbe: TTon;
begin
  if not ScreenSing.Settings.TimeBarVisible then
    Exit;
  E := Aus3((Glas.Zeit - fBeginn - 0.2) / 0.7);
  if ScreenSong.Mode = smMedley then
  begin
    Beginn := ScreenSing.MedleyStart * CurrentSong.BPM / 60;
    Dauer := ScreenSing.MedleyEnd * CurrentSong.BPM / 60 - Beginn;
  end
  else
  begin
    Beginn := CurrentSong.BPM * CurrentSong.Start / 60;
    Dauer := CurrentSong.BPM * LyricsState.TotalTime / 60 - Beginn;
  end;
  Vor := CurrentSong.BPM * CurrentSong.GAP / 1000 / 60;
  if Dauer <= 0 then
    Exit;
  Glas.Flaeche(Ver(Ein, X0 + L / 2, Y), L, 14, 7, SCHWARZ, 0.5 * E);
  H := 14 / Max(1, Length(CurrentSong.Tracks));
  for T := 0 to High(CurrentSong.Tracks) do
  begin
    if IstDuett or (High(CurrentSong.Tracks) > 0) then
      Farbe := SpielerTon(Ini.SingColor[T])
    else
      Farbe := HELLGRAU;
    for I := 0 to High(CurrentSong.Tracks[T].Lines) do
      with CurrentSong.Tracks[T].Lines[I] do
        if System.Length(Notes) > 0 then
        begin
          if (ScreenSong.Mode = smMedley) and (Notes[0].StartBeat < CurrentSong.Medley.StartBeat) then
            Continue;
          A := Klem((Vor + Notes[0].StartBeat - Beginn) / Dauer);
          B := Klem((Vor + Notes[System.High(Notes)].StartBeat + Notes[System.High(Notes)].Duration - Beginn) / Dauer);
          if B > A then
            Glas.Flaeche(Ver(Ein, X0 + (A + B) / 2 * L, Y + (T + 0.5) * H - 7), (B - A) * L, Max(3, H - 8 / System.Length(CurrentSong.Tracks)), 2, Farbe, 0.4 * E);
        end;
  end;
  V := Klem((Vor + LyricsState.MidBeat - Beginn) / Dauer);
  if V > 0.002 then
  begin
    Glas.Leucht(Ver(Ein, X0 + V * L / 2, Y), V * L, 4, 2, 14, 0.5 * E, Buehne.Skin.Akzent);
    Glas.Flaeche(Ver(Ein, X0 + V * L / 2, Y), Max(4, V * L), 4, 2, WEISS, 0.95 * E);
    Glas.Schatten(Ver(Ein, X0 + V * L, Y + 3), 18, 18, 9, 8, 0.6 * E);
    Glas.Flaeche(Ver(Ein, X0 + V * L, Y, 1), 18, 18, 9, WEISS, E);
  end;
  Glas.Zahl(ZeitText, Ein, 864, Y + 11, 32, 1, WEISS, 0.95 * E);
end;

procedure TBuehneSingen.Pause;
var
  M: TMat;
  St: TStil;
begin
  Glas.Beginne;
  Glas.Flaeche(Ein, 1920, 1080, 0, SCHWARZ, 0.45);
  Glas.Greif;
  M := Ver(Ein, 0, -40, 30);
  Glas.Schatten(Ver(M, 0, 26, -10), 600, 240, 70, 70, 0.7);
  St := VOR;
  St.Fase := 34; St.Brech := 130; St.Lod := 4.8; St.Deck := 0.14; St.Ton := Buehne.Skin.Glas; St.Glanz := 0.25; St.Schein := Buehne.Lauf(6);
  Glas.Platte(M, 640, 250, 70, St);
  Glas.Flaeche(Ver(M, -232, 0, 16), 28, 104, 12, WEISS);
  Glas.Flaeche(Ver(M, -184, 0, 16), 28, 104, 12, WEISS);
  Glas.Text(Language.Translate('BUEHNE_PAUSE'), Ver(M, 0, 0, 20), -128, 38, 108, true, 0, WEISS);
  Glas.Ende;
end;

procedure TBuehneSingen.Draw;
var
  P: integer;
  L: array[0..IMaxPlayerCount - 1] of TSpurlage;
  St: TStil;
  T, K, B: single;
  M: TMat;
begin
  if (CurrentSong = nil) or (Length(CurrentSong.Tracks) = 0) then
    Exit;
  Glas.Beginne;
  try
    if (Screens = 2) and (PlayersPlay > 3) then
      Glas.Schirm := ScreenAct
    else
      Glas.Schirm := 0;
    // das Video wird hinter den Noten etwas ruhiger
    Glas.Schatten(Ver(Ein, 0, -120), 2300, 560, 0, 330, 0.34);
    Glas.Greif;

    for P := 0 to PlayersPlay - 1 do
    begin
      L[P] := Lage(P);
      if not L[P].Da then
        Continue;
      Lies(P, L[P]);
      if (ScreenAct = 1) or (PlayersPlay > 3) then
        Funkeln(P, L[P]);
      Spur(P, L[P]);
    end;
    for P := 0 to PlayersPlay - 1 do
      if L[P].Da then
        Tafel(P, L[P]);
    Glas.FunkenMalen;

    if ScreenSing.Settings.LyricsVisible then
      if IstDuett then
      begin
        Liedtext(0, ScreenSing.LyricsDuetP1, -438, 142);
        Liedtext(1, ScreenSing.LyricsDuetP2, 372, 172);
      end
      else
        Liedtext(0, ScreenSing.Lyrics, 354, 206);
    Zeitleiste;
    for P := 0 to PlayersPlay - 1 do
      if L[P].Da then
        Ruf(P, L[P]);

    // Medley: Titel des nächsten Liedes
    if TitelA > 0.01 then
    begin
      B := Min(1500, Glas.Breite(Titel, 40, true) + 90);
      Glas.Greif;
      St := VOR;
      St.A := TitelA; St.Hell := 0.6; St.Deck := 0.3; St.Ton := DUNKEL;
      Glas.Schatten(Ver(Ein, 0, 210), B, 70, 35, 40, 0.6 * TitelA);
      Glas.Platte(Ver(Ein, 0, 196, 20), B, 76, 38, St);
      Glas.TextIn(Titel, Ver(Ein, 0, 196, 30), 0, 14, 40, B - 60, true, 0.5, WEISS, TitelA);
    end;

    if Countdown > 0 then
    begin
      T := CountdownRest;   // läuft je Sekunde von 1 nach 0
      K := Klem((1 - T) * 6) * Klem(T * 3);
      M := Ver(Ein, 0, -40, 260 - 240 * (1 - T));
      Glas.Leucht(Ver(M, 0, -90, -4), 60, 60, 30, 320, 0.45 * K, Buehne.Skin.Akzent);
      for P := 5 downto 1 do
        Glas.Zahl(IntToStr(Countdown), Ver(M, 0, P * 2.4, -P * 7), 0, 0, 300, 0.5, TonMal(Buehne.Skin.Akzent, 0.5 - 0.05 * P), K);
      Glas.Zahl(IntToStr(Countdown), M, 0, 0, 300, 0.5, WEISS, K);
    end;
    Countdown := 0;
  finally
    Glas.Schirm := 0;
    Glas.Ende;
  end;
end;

end.
