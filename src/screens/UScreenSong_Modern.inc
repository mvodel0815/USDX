{ Songauswahl: Bestenliste und Durchschnitt unter dem gewaehlten Song.
  Gelesen wird die Statistik, veraendert wird nichts. }

const
  MEDALS: array[0..2] of TInk = (
    (R: 1.00; G: 0.74; B: 0.22),
    (R: 0.78; G: 0.85; B: 0.92),
    (R: 0.88; G: 0.52; B: 0.28));

{ Statistik des gewaehlten Songs holen, die Texte des Themes bleiben aus }
procedure TScreenSong.LoadStats;
var
  Texts: array[0..8] of integer;
  I: integer;
begin
  Texts[0] := TextScore;
  Texts[1] := TextMaxScore;
  Texts[2] := TextMediaScore;
  Texts[3] := TextMaxScore2;
  Texts[4] := TextMediaScore2;
  Texts[5] := TextScoreUser;
  Texts[6] := TextMaxScoreLocal;
  Texts[7] := TextMediaScoreLocal;
  Texts[8] := TextScoreUserLocal;
  for I := 0 to High(Texts) do
    Text[Texts[I]].Visible := false;

  StatsShown := (Ini.ShowScores > 0) and (Interaction >= 0) and (Interaction <= High(CatSongs.Song)) and
                (not CatSongs.Song[Interaction].Main) and (Mode <> smJukebox);
  if StatsShown then
    Stats := DataBase.ReadSongStats(CatSongs.Song[Interaction], Player[0].Level, 5);
  if StatsSong <> Interaction then
    StatsTick := SDL_GetTicks;
  StatsSong := Interaction;
end;

{ Kachel mit Durchschnitt, Anzahl der Saenger und Auftritte.
  Flache Kacheln (Listenansicht) zeigen beides nebeneinander. }
procedure TScreenSong.DrawAverage(X, Y, W, H, A: single);
var
  Number, Singers, Runs: UTF8String;
  T, Bar, BarY: single;
begin
  T := Ease((SDL_GetTicks - StatsTick) / 700);
  Number := IntToStr(Round(Stats.Average * T));
  if Stats.Singers = 1 then
    Singers := Format(Language.Translate('SONG_STAT_SINGER'), [1])
  else
    Singers := Format(Language.Translate('SONG_STAT_SINGERS'), [Stats.Singers]);
  if Stats.Runs = 1 then
    Runs := Format(Language.Translate('SONG_STAT_RUN'), [1])
  else
    Runs := Format(Language.Translate('SONG_STAT_RUNS'), [Stats.Runs]);

  Glass(X, Y, W, H, Blend(INK_GLASS, INK_ACCENT, 0.10), 0, 14, 0.75 * A);
  if H < 100 then
  begin
    Write(X + W * 0.28, Y + 8, 15, 1, Language.Translate('SONG_STAT_AVERAGE'), INK_SAND, A, false, W * 0.5);
    Write(X + W * 0.28, Y + 25, 36, 1, Number, INK_WHITE, A, true, W * 0.48);
    Write(X + W * 0.75, Y + 14, 20, 1, Singers, INK_WHITE, A, true, W * 0.44);
    Write(X + W * 0.75, Y + 38, 16, 1, Runs, INK_SOFT, A, false, W * 0.44);
    BarY := Y + H - 17;
  end
  else
  begin
    Write(X + W / 2, Y + 9, 16, 1, Language.Translate('SONG_STAT_AVERAGE'), INK_SAND, A, false, W - 16);
    Write(X + W / 2, Y + H * 0.21, H * 0.31, 1, Number, INK_WHITE, A, true, W - 16);
    Write(X + W / 2, Y + H * 0.65, 20, 1, Singers, INK_WHITE, A, true, W - 16);
    Write(X + W / 2, Y + H * 0.82, 15, 1, Runs, INK_SOFT, A, false, W - 16);
    BarY := Y + H * 0.565;
  end;
  // Balken von 0 bis 10000 Punkten
  Bar := W - 28;
  Glass(X + 14, BarY, Bar, 7, INK_GLASS, 0, -1, 0.9 * A);
  if Stats.Average > 0 then
    Glass(X + 14, BarY, Max(7, Bar * Min(1, Stats.Average / 10000) * T), 7, INK_ACCENT, 1, -1, A);
end;

{ Gesicht des Saengers, sonst der Anfangsbuchstabe }
procedure TScreenSong.DrawSinger(Place: integer; CX, CY, D, A: single);
var
  Tex: TTexture;
  C: TInk;
  B: single;
begin
  C := Blend(INK_GLASS, INK_SOFT, 0.45);
  if Place <= High(MEDALS) then
    C := MEDALS[Place];
  Tex := ScreenName.FaceOf(Stats.Top[Place].Name);
  if Place = 0 then
    Shine(CX - Square(D) / 2, CY - D / 2, Square(D), D, C, (0.45 + 0.2 * Stage.Beat) * A, D * 0.28);
  if (Tex <> nil) and not Tex.IsEmpty then
    Face(Tex, CX, CY, D, C, 0.6, A)
  else
  begin
    Glass(CX - Square(D * 1.13) / 2, CY - D * 1.13 / 2, Square(D * 1.13), D * 1.13, C, 0.35, -1, A);
    Glass(CX - Square(D) / 2, CY - D / 2, Square(D), D, INK_GLASS, 0.1, -1, A);
    Write(CX, CY - D * 0.31, D * 0.56, 1, UTF8Copy(Stats.Top[Place].Name, 1, 1), INK_WHITE, A, true);
  end;
  // Platz
  B := D * 0.36;
  Glass(CX + D * 0.28, CY + D * 0.22, Square(B), B, C, 0.8, -1, A);
  Write(CX + D * 0.28 + Square(B) / 2, CY + D * 0.22 + B * 0.09, B * 0.78, 1, IntToStr(Place + 1), Ink(0.05, 0.07, 0.09), A, true);
end;

{ Durchschnitt und die besten Saenger nebeneinander }
procedure TScreenSong.DrawStatsWide(X, Y, W, H: single; Places: integer);
var
  I: integer;
  Step, CX, A, Pop: single;
begin
  Places := Min(Places, 5);
  A := Ease((SDL_GetTicks - StatsTick) / 260);
  if Stats.Runs = 0 then
  begin
    Write(X + W / 2, Y + H / 2 - 16, 26, 1, Language.Translate('SONG_STAT_NONE'), INK_SOFT, A, false, W - 40);
    Exit;
  end;
  DrawAverage(X, Y, 158, H, A);
  Step := (W - 166) / Places;
  for I := 0 to Min(Places, Length(Stats.Top)) - 1 do
  begin
    CX := X + 166 + (I + 0.5) * Step;
    Pop := Overshoot((SDL_GetTicks - StatsTick) / 420 - I * 0.16);
    if Pop <= 0.02 then
      Continue;
    DrawSinger(I, CX, Y + H * 0.33, H * 0.54 * Pop, A);
    Write(CX, Y + H * 0.665, 18, 1, Stats.Top[I].Name, INK_WHITE, A, false, Step - 8);
    if I = 0 then
      Write(CX, Y + H * 0.80, 25, 1, IntToStr(Stats.Top[I].Score), INK_GOLD, A, true, Step - 8)
    else
      Write(CX, Y + H * 0.80, 25, 1, IntToStr(Stats.Top[I].Score), INK_WHITE, A, true, Step - 8);
  end;
end;

{ dasselbe untereinander, fuer die Listenansicht }
procedure TScreenSong.DrawStatsTall(X, Y, W, H: single);
var
  I: integer;
  A, RY, RH: single;
begin
  A := Ease((SDL_GetTicks - StatsTick) / 260);
  Glass(X, Y, W, H, INK_GLASS, 0, 18, 0.95);
  if Stats.Runs = 0 then
  begin
    Write(X + W / 2, Y + H / 2 - 14, 22, 1, Language.Translate('SONG_STAT_NONE'), INK_SOFT, A, false, W - 24);
    Exit;
  end;
  DrawAverage(X + 8, Y + 8, W - 16, 88, A);
  RH := (H - 106) / 5;
  for I := 0 to High(Stats.Top) do
  begin
    RY := Y + 101 + I * RH;
    DrawSinger(I, X + 26, RY + RH / 2, RH * 0.84, A);
    Write(X + 48, RY + RH / 2 - 10, 18, 0, Stats.Top[I].Name, INK_WHITE, A, false, W - 118);
    if I = 0 then
      Write(X + W - 14, RY + RH / 2 - 11, 20, 2, IntToStr(Stats.Top[I].Score), INK_GOLD, A, true)
    else
      Write(X + W - 14, RY + RH / 2 - 11, 20, 2, IntToStr(Stats.Top[I].Score), INK_WHITE, A, true);
  end;
end;

procedure TScreenSong.DrawStats;
var
  Places: integer;
begin
  if not StatsShown or MakeMedley or (CatSongs.VisibleSongs = 0) then
    Exit;
  // in der Party stehen rechts die Joker
  Places := 5;
  if Mode in [smPartyClassic, smPartyFree, smPartyTournament] then
    Places := 3;
  PaintBegin;
  case TSongMenuMode(Ini.SongMenu) of
    smRoulette:
      if Places = 5 then
        DrawStatsWide(36, 410, 728, 134, 5)
      else
        DrawStatsWide(36, 410, 450, 134, 3);
    smChessboard:
      if Places = 5 then
      begin
        Glass(240, 400, 536, 150, INK_GLASS, 0, 20, 0.95);
        DrawStatsWide(250, 408, 516, 134, 5);
      end;
    smList:
      if Places = 5 then
        DrawStatsTall(524, 106, 252, 226);
  end;
  PaintEnd;
end;
