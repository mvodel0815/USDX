{ Neue Spielerauswahl: oben die Karten der Mitspieler, darunter alles, was sich
  je Spieler aendern laesst, unten die Favoriten auf F1 bis F12.
  Daten und Speichern uebernimmt weiterhin der Rest von UScreenName. }

const
  ACT_COUNT = 0;
  ACT_FACE  = 1;
  ACT_PHOTO = 2;
  ACT_FILE  = 3;
  ACT_LEVEL = 4;
  ACT_COLOR = 5;
  ACTIONS   = 6;
  GRID_W    = 9;
  GRID_H    = 4;

function TScreenName.FaceTexture(Avatar: integer): TTexture;
begin
  if (Avatar <= 0) or (Avatar > High(PlayerAvatarButton)) or (Avatar > High(AvatarsList)) then
    Result := NoAvatarTexture[1]
  else
    Result := Button[PlayerAvatarButton[Avatar]].Texture;
end;

procedure TScreenName.Hit(Kind, Index: integer; X, Y, W, H: single);
begin
  SetLength(Hits, Length(Hits) + 1);
  with Hits[High(Hits)] do
  begin
    K := Kind;
    I := Index;
    X1 := X;
    Y1 := Y;
    X2 := X + W;
    Y2 := Y + H;
  end;
end;

procedure TScreenName.ModernShow;
var
  I: integer;
begin
  Row := 0;
  Col := 0;
  Mode := nmCards;
  FreshName := true;
  ShowTick := SDL_GetTicks;
  for I := 0 to High(Lift) do
    Lift[I] := 0;
  SetTextInput(true);
end;

procedure TScreenName.SetRow(NewRow: integer);
begin
  if NewRow < 0 then
    NewRow := 0;
  if NewRow > 2 then
    NewRow := 2;
  if NewRow <> Row then
  begin
    if NewRow = 1 then
      Col := EnsureRange(PlayerIndex, 0, ACTIONS - 1)
    else if NewRow = 2 then
      Col := EnsureRange(Col * 2, 0, TemplateCount - 1);
    Row := NewRow;
    FreshName := true;
    AudioPlayback.PlaySound(SoundLib.Change);
  end;
  SetTextInput(Row = 0);
end;

procedure TScreenName.SetFace(Avatar: integer);
begin
  PlayerAvatars[PlayerIndex] := Avatar;
  SetPlayerAvatar(PlayerIndex);
  AvatarTarget := Avatar;
  Celebrate(PlayerIndex);
end;

{ Funken auf der Karte des Spielers }
procedure TScreenName.Celebrate(Index: integer);
var
  C: TRGB;
begin
  if Index > High(Lift) then
    Exit;
  C := GetPlayerColor(Num[Index]);
  Stage.Ring(CardX[Index], 195, C.R, C.G, C.B, 90);
  Stage.Spark(CardX[Index], 195, C.R, C.G, C.B, 40, 2.6);
  Lift[Index] := 1.6;
end;

{ Neues Bild in die Liste der Gesichter aufnehmen und dem Spieler geben }
procedure TScreenName.AddFace(const FileName: IPath);
var
  N: integer;
  Avatar: TAvatar;
begin
  if (FileName = nil) or FileName.IsUnset or (not FileName.IsFile) then
  begin
    ScreenPopupError.ShowPopup(Language.Translate('NAME_PHOTO_FAILED'));
    Exit;
  end;
  N := Length(AvatarsList);
  SetLength(AvatarsList, N + 1);
  SetLength(AvatarsMD5, N + 1);
  SetLength(PlayerAvatarButton, N + 1);
  AvatarsList[N] := FileName;
  AvatarsMD5[N] := UpperCase(MD5Print(MD5File(FileName.ToNative)));
  PlayerAvatarButton[N] := AddButton(Theme.Name.PlayerAvatar);
  Avatar := Avatars.AddAvatar(FileName);
  Button[PlayerAvatarButton[N]].Texture.Free;
  Button[PlayerAvatarButton[N]].Texture := Avatar.GetTexture();
  Button[PlayerAvatarButton[N]].Selectable := false;
  Button[PlayerAvatarButton[N]].Visible := false;
  Avatar.Free;
  Interaction := 0;
  SetFace(N);
  AudioPlayback.PlaySound(SoundLib.Start);
end;

{ Bilddatei, auch per Ziehen und Ablegen auf das Fenster }
procedure TScreenName.TakeFile(const FileName: IPath);
begin
  if (FileName = nil) or FileName.IsUnset then
    Exit;
  AddFace(StorePhoto(FileName, PlayerNames[PlayerIndex]));
end;

procedure TScreenName.OpenCamera;
begin
  if not Webcam.StartPhoto then
  begin
    ScreenPopupError.ShowPopup(Language.Translate('NAME_NO_CAMERA'));
    Exit;
  end;
  Mode := nmCamera;
  ShotTick := 0;
  ShotDone := false;
  CameraTick := SDL_GetTicks;
  SetTextInput(false);
end;

procedure TScreenName.CloseCamera;
begin
  Webcam.KeepPixels := false;
  Webcam.Release;
  Mode := nmCards;
  SetTextInput(Row = 0);
end;

procedure TScreenName.DoAction(Action: integer);
var
  C: integer;
begin
  case Action of
    ACT_COUNT:
      begin
        CountIndex := (CountIndex + 1) mod Length(IPlayers);
        RefreshPlayers;
        PlayerIndex := UIni.IPlayersVals[CountIndex] - 1;
        if CountIndex = 0 then
          PlayerIndex := 0;
        RefreshProfile;
        AudioPlayback.PlaySound(SoundLib.Option);
      end;
    ACT_FACE:
      begin
        Mode := nmFaces;
        FaceSel := PlayerAvatars[PlayerIndex];
        SetTextInput(false);
        AudioPlayback.PlaySound(SoundLib.Option);
      end;
    ACT_PHOTO: OpenCamera;
    ACT_FILE:
      if CanChoosePhoto then
        TakeFile(ChoosePhoto)
      else
        ScreenPopupInfo.ShowPopup(Language.Translate('NAME_DROP_FILE'));
    ACT_LEVEL:
      begin
        PlayerLevel[PlayerIndex] := (PlayerLevel[PlayerIndex] + 1) mod Length(IDifficultyTranslated);
        RefreshProfile;
        AudioPlayback.PlaySound(SoundLib.Option);
      end;
    ACT_COLOR:
      begin
        C := NoRepeatColors(Num[PlayerIndex] + 1, PlayerIndex, 1);
        PlayerColorButton(C);
        RefreshProfile;
        AudioPlayback.PlaySound(SoundLib.Option);
      end;
  end;
end;

procedure TScreenName.UseTemplate(Index: integer);
var
  Who: integer;
begin
  Who := PlayerIndex;
  if Ini.NameTemplate[Index] = '' then
    StoreTemplate(Index)
  else
    ApplyTemplate(Index);
  Celebrate(Who);
  FreshName := true;
end;

{ Liefert false, wenn die Taste wie bisher behandelt werden soll (Weiter, Zurueck, Hilfe) }
function TScreenName.ModernKey(PressedKey: cardinal; CharCode: UCS4Char): boolean;
var
  N, Count: integer;
  Shift: boolean;
begin
  Result := true;
  Count := UIni.IPlayersVals[CountIndex];
  Shift := (SDL_GetModState and (KMOD_SHIFT or KMOD_ALT)) <> 0;

  if Mode = nmFaces then
  begin
    N := FaceSel;
    case PressedKey of
      SDLK_LEFT:  Dec(N);
      SDLK_RIGHT: Inc(N);
      SDLK_UP:    Dec(N, GRID_W);
      SDLK_DOWN:  Inc(N, GRID_W);
      SDLK_PAGEUP: Dec(N, GRID_W * GRID_H);
      SDLK_PAGEDOWN: Inc(N, GRID_W * GRID_H);
      SDLK_RETURN, SDLK_KP_ENTER:
        begin
          Mode := nmCards;
          SetFace(FaceSel);
          SetTextInput(Row = 0);
          AudioPlayback.PlaySound(SoundLib.Start);
          Exit;
        end;
      SDLK_ESCAPE, SDLK_BACKSPACE:
        begin
          Mode := nmCards;
          SetTextInput(Row = 0);
          AudioPlayback.PlaySound(SoundLib.Back);
          Exit;
        end;
    end;
    N := EnsureRange(N, 0, High(AvatarsList));
    if N <> FaceSel then
      AudioPlayback.PlaySound(SoundLib.Change);
    FaceSel := N;
    Exit;
  end;

  if Mode = nmCamera then
  begin
    case PressedKey of
      SDLK_RETURN, SDLK_KP_ENTER, SDLK_SPACE:
        if ShotDone then
        begin
          CloseCamera;
          AddFace(StorePixels(@ShotData[0], ShotW, ShotH, ShotStride, PlayerNames[PlayerIndex]));
        end
        else if ShotTick = 0 then
          ShotTick := SDL_GetTicks;
      SDLK_BACKSPACE:
        if ShotDone then
        begin
          ShotDone := false;
          ShotTick := 0;
        end
        else
          CloseCamera;
      SDLK_ESCAPE:
        begin
          CloseCamera;
          AudioPlayback.PlaySound(SoundLib.Back);
        end;
    end;
    Exit;
  end;

  case PressedKey of
    SDLK_F1..SDLK_F12:
      begin
        N := PressedKey - SDLK_F1;
        if Shift then
          StoreTemplate(N)
        else
          UseTemplate(N);
        Exit;
      end;
    SDLK_ESCAPE, SDLK_TAB:
      Exit(false);
    SDLK_RETURN, SDLK_KP_ENTER:
      case Row of
        1: DoAction(Col);
        2: UseTemplate(Col);
      else
        Exit(false);
      end;
    SDLK_DOWN: SetRow(Row + 1);
    SDLK_UP: SetRow(Row - 1);
    SDLK_LEFT, SDLK_RIGHT:
      begin
        if PressedKey = SDLK_LEFT then
          N := -1
        else
          N := 1;
        case Row of
          0:
            begin
              PlayerIndex := (PlayerIndex + N + Count) mod Count;
              FreshName := true;
              RefreshProfile;
            end;
          1: Col := (Col + N + ACTIONS) mod ACTIONS;
          2: Col := (Col + N + TemplateCount) mod TemplateCount;
        end;
        AudioPlayback.PlaySound(SoundLib.Change);
      end;
    SDLK_BACKSPACE:
      if Row = 0 then
      begin
        FreshName := false;
        Button[PlayerName].Text[0].Text := PlayerNames[PlayerIndex];
        Button[PlayerName].Text[0].DeleteLastLetter();
        PlayerNames[PlayerIndex] := Button[PlayerName].Text[0].Text;
      end
      else
        SetRow(Row - 1);
  else
    if (Row = 0) and IsPrintableChar(CharCode) then
    begin
      if FreshName then // wie markierter Text: der erste Buchstabe ersetzt den alten Namen
        PlayerNames[PlayerIndex] := '';
      FreshName := false;
      if LengthUTF8(PlayerNames[PlayerIndex]) < 16 then
        PlayerNames[PlayerIndex] := PlayerNames[PlayerIndex] + UCS4ToUTF8String(CharCode);
      Button[PlayerName].Text[0].Text := PlayerNames[PlayerIndex];
    end;
  end;
end;

function TScreenName.ModernMouse(MouseButton: integer; BtnDown: boolean; X, Y: integer): boolean;
var
  N: integer;
begin
  Result := true;
  if BtnDown and (Mode = nmFaces) then
  begin
    if MouseButton = SDL_BUTTON_WHEELDOWN then
      ModernKey(SDLK_DOWN, 0)
    else if MouseButton = SDL_BUTTON_WHEELUP then
      ModernKey(SDLK_UP, 0);
  end;
  if BtnDown and (MouseButton = SDL_BUTTON_RIGHT) and RightMbESC then
    Exit(ParseInput(SDLK_ESCAPE, 0, true));

  for N := High(Hits) downto 0 do
    if (X >= Hits[N].X1) and (X < Hits[N].X2) and (Y >= Hits[N].Y1) and (Y < Hits[N].Y2) then
    begin
      if BtnDown and (MouseButton = SDL_BUTTON_LEFT) then
        case Hits[N].K of
          0:
            begin
              PlayerIndex := Hits[N].I;
              Row := 0;
              FreshName := true;
              RefreshProfile;
              SetTextInput(true);
              AudioPlayback.PlaySound(SoundLib.Change);
            end;
          1:
            begin
              Row := 1;
              Col := Hits[N].I;
              DoAction(Col);
            end;
          2:
            begin
              Row := 2;
              Col := Hits[N].I;
              UseTemplate(Col);
            end;
          3:
            begin
              Row := 0;
              Exit(ParseInput(SDLK_RETURN, 0, true));
            end;
          4:
            begin
              FaceSel := Hits[N].I;
              ModernKey(SDLK_RETURN, 0);
            end;
          5: ModernKey(SDLK_RETURN, 0);
          6: ModernKey(SDLK_ESCAPE, 0);
          7: ModernKey(SDLK_BACKSPACE, 0);
        end
      else if not BtnDown then
        case Hits[N].K of
          1, 2: if Row > 0 then begin Row := Hits[N].K; Col := Hits[N].I; end;
          4: FaceSel := Hits[N].I;
        end;
      Exit;
    end;
end;

procedure TScreenName.DrawCards(Age: single);
const
  WIDTHS: array[1..6] of integer = (250, 230, 205, 172, 140, 118);
var
  I, Count, W: integer;
  X, Y, H, D, L, In_, Step, CW: single;
  C: TRGB;
  Tint: TInk;
  S: UTF8String;
begin
  Count := UIni.IPlayersVals[CountIndex];
  W := WIDTHS[EnsureRange(Count, 1, 6)];
  H := 250;
  Step := W + 14;
  for I := 0 to Count - 1 do
  begin
    if (I = PlayerIndex) then
      Lift[I] := Lift[I] + (1 - Lift[I]) * Min(1, TimeSkip * 9)
    else
      Lift[I] := Lift[I] * (1 - Min(1, TimeSkip * 9));
    L := Lift[I];
    In_ := Overshoot(Age * 2.4 - I * 0.22);
    X := 400 + (I - (Count - 1) / 2) * Step - W / 2;
    Y := 96 - 7 * L + (1 - In_) * 240;
    CardX[I] := X + W / 2;
    C := GetPlayerColor(Num[I]);
    Tint := Ink(C.R, C.G, C.B);

    if L > 0.02 then
      Shine(X, Y, W, H, Tint, 0.42 * L, 34, 22);
    Glass(X, Y, W, H, Blend(INK_GLASS, Tint, 0.16 + 0.22 * L), 0.10 * L, 22);
    // Lichtkante in der Spielerfarbe
    Glass(X + W * 0.30, Y + H - 13, W * 0.40, 5, Tint, 1, -1);

    D := Min(132, W * 0.62 / Square(1));
    Face(FaceTexture(PlayerAvatars[I]), X + W / 2, Y + 24 + D / 2 + 4 * L, D, Tint, 0.35 + 0.5 * Min(1, L));

    S := PlayerNames[I];
    if (I = PlayerIndex) and (Row = 0) and (Mode = nmCards) and not FreshName and ((SDL_GetTicks div 450) mod 2 = 0) then
      S := S + '|';
    Write(X + W / 2, Y + 168, 34, 1, S, INK_WHITE, 1, true, W - 20);
    CW := Min(W - 24, 104);
    Glass(X + (W - CW) / 2, Y + 209, CW, 23, INK_GLASS, 0, -1, 0.9);
    Write(X + W / 2, Y + 212, 16, 1, IDifficultyTranslated[EnsureRange(PlayerLevel[I], 0, High(IDifficultyTranslated))], INK_SOFT, 1, false, CW - 10);
    Write(X + 12, Y + 8, 17, 0, 'P' + IntToStr(I + 1), Blend(Tint, INK_WHITE, 0.45), 1, true);
    Hit(0, I, X, Y, W, H);
  end;
end;

procedure TScreenName.DrawActions(Age: single);
const
  ICONS: array[0..ACTIONS - 1] of string = ('KTParty', 'SymbolGast', 'SymbolKamera', 'SymbolBild', 'KTWerkzeuge', 'SymbolFarbe');
var
  I: integer;
  X, Y, A, L: single;
  S: UTF8String;
  C: TRGB;
  T: TInk;
begin
  A := Ease(Age * 2 - 0.6);
  Y := 362 + (1 - A) * 40;
  for I := 0 to ACTIONS - 1 do
  begin
    X := 27 + I * 125;
    if (Row = 1) and (Col = I) then
      ActLit[I] := ActLit[I] + (1 - ActLit[I]) * Min(1, TimeSkip * 14)
    else
      ActLit[I] := ActLit[I] * (1 - Min(1, TimeSkip * 9));
    L := ActLit[I];
    case I of
      ACT_COUNT: S := Format(Language.Translate('NAME_ACT_COUNT'), [UIni.IPlayersVals[CountIndex]]);
      ACT_FACE:  S := Language.Translate('NAME_ACT_FACE');
      ACT_PHOTO: S := Language.Translate('NAME_ACT_PHOTO');
      ACT_FILE:  S := Language.Translate('NAME_ACT_FILE');
      ACT_LEVEL: S := Language.Translate('NAME_ACT_LEVEL');
    else
      S := Language.Translate('NAME_ACT_COLOR');
    end;
    Glass(X, Y - 2 * L, 121, 40, Blend(INK_GLASS, INK_ACCENT, L), L, -1, A);
    T := INK_WHITE;
    if I = ACT_COLOR then
    begin
      C := GetPlayerColor(Num[PlayerIndex]);
      T := Blend(Ink(C.R, C.G, C.B), INK_WHITE, 0.25);
      Glass(X + 13, Y + 11 - 2 * L, Square(18), 18, T, 1, -1, A);
    end
    else
      Symbol(ICONS[I], X + 20, Y + 20 - 2 * L, 25, INK_WHITE, A);
    Write(X + 34, Y + 10 - 2 * L, 18, 0, S, INK_WHITE, A, false, 80);
    Hit(1, I, X, Y, 121, 40);
  end;
end;

procedure TScreenName.DrawFavorites(Age: single);
var
  I, J, Avatar, Owner: integer;
  X, Y, A, L, D: single;
  C: TRGB;
  T: TInk;
begin
  A := Ease(Age * 2 - 0.9);
  Glass(20, 416 + (1 - A) * 40, 760, 118, INK_GLASS, 0, 24, 0.9 * A);
  for I := 0 to TemplateCount - 1 do
  begin
    X := 20 + (I + 0.5) * 760 / TemplateCount;
    Y := 463 + (1 - A) * 40;
    if (Row = 2) and (Col = I) then
      FavLit[I] := FavLit[I] + (1 - FavLit[I]) * Min(1, TimeSkip * 14)
    else
      FavLit[I] := FavLit[I] * (1 - Min(1, TimeSkip * 9));
    L := FavLit[I];
    D := 50 + 11 * L;
    Owner := -1;
    Avatar := GetArrayIndex(AvatarsMD5, Ini.NameTemplateAvatar[I]);
    if Ini.NameTemplate[I] <> '' then
      for J := 0 to UIni.IPlayersVals[CountIndex] - 1 do
        if PlayerNames[J] = Ini.NameTemplate[I] then
        begin
          Owner := J;
          Avatar := PlayerAvatars[J];
        end;
    T := Blend(INK_GLASS, INK_SOFT, 0.35);
    if Owner >= 0 then
    begin
      C := GetPlayerColor(Num[Owner]);
      T := Ink(C.R, C.G, C.B);
    end;
    if L > 0.02 then
      T := Blend(T, INK_ACCENT, L);
    if Ini.NameTemplate[I] = '' then
    begin
      Glass(X - Square(D) / 2, Y - D / 2, Square(D), D, INK_GLASS, L, -1, 0.7 * A);
      Write(X, Y - 17, 28, 1, '+', INK_SOFT, A);
    end
    else
    begin
      if (Owner >= 0) or (L > 0.05) then
        Shine(X - Square(D) / 2, Y - D / 2, Square(D), D, T, 0.5 * A, 14);
      Face(FaceTexture(Avatar), X, Y, D, T, L, A);
    end;
    Write(X, 498 + (1 - A) * 40, 17, 1, Ini.NameTemplate[I], Blend(INK_WHITE, INK_SAND, L), A, L > 0.5, 58);
    Write(X, 516 + (1 - A) * 40, 13, 1, 'F' + IntToStr(I + 1), INK_SOFT, 0.85 * A);
    Hit(2, I, X - 31, 420, 62, 112);
  end;
end;

procedure TScreenName.DrawFaces;
var
  I, First, N: integer;
  X, Y, D: single;
  C: TRGB;
begin
  Renderer.CaptureBackdrop;
  Renderer.DrawQuad(0, 0, 0, RenderW, RenderH, 0, 0.01, 0.02, 0.5);
  Glass(40, 46, 720, 500, INK_GLASS, 0, 28);
  Write(400, 62, 32, 1, Format(Language.Translate('NAME_CHOOSE_FACE'), [PlayerNames[PlayerIndex]]), INK_WHITE, 1, true, 660);
  C := GetPlayerColor(Num[PlayerIndex]);
  First := (FaceSel div GRID_W - GRID_H div 2 + 1) * GRID_W;
  First := EnsureRange(First, 0, Max(0, ((High(AvatarsList)) div GRID_W - GRID_H + 1) * GRID_W));
  SetLength(Hits, 0);
  for I := 0 to GRID_W * GRID_H - 1 do
  begin
    N := First + I;
    if N > High(AvatarsList) then
      Break;
    X := 82 + (I mod GRID_W) * 79.5;
    Y := 158 + (I div GRID_W) * 96;
    D := 74;
    if N = FaceSel then
    begin
      Shine(X - Square(92) / 2, Y - 46, Square(92), 92, Ink(C.R, C.G, C.B), 0.7, 22);
      D := 88;
    end;
    if N = FaceSel then
      Face(FaceTexture(N), X, Y, D, Ink(C.R, C.G, C.B), 1)
    else
      Face(FaceTexture(N), X, Y, D, Blend(INK_GLASS, INK_SOFT, 0.3));
    Hit(4, N, X - 38, Y - 46, 76, 92);
  end;
  Write(400, 510, 17, 1, Language.Translate('NAME_FACES_HELP'), INK_SOFT, 1, false, 640);
end;

procedure TScreenName.DrawCamera;
var
  D, T, Flash: single;
  C: TRGB;
  Tint: TInk;
  Left_: integer;
begin
  Renderer.CaptureBackdrop;
  Renderer.DrawQuad(0, 0, 0, RenderW, RenderH, 0, 0.01, 0.02, 0.55);
  Glass(175, 40, 450, 512, INK_GLASS, 0, 30);
  SetLength(Hits, 0);
  C := GetPlayerColor(Num[PlayerIndex]);
  Tint := Ink(C.R, C.G, C.B);
  Write(400, 56, 32, 1, Format(Language.Translate('NAME_PHOTO_TITLE'), [PlayerNames[PlayerIndex]]), INK_WHITE, 1, true, 410);

  if not ShotDone then
    Webcam.GetWebcamFrame;
  D := 330;
  Shine(400 - Square(D) / 2, 275 - D / 2, Square(D), D, Tint, 0.55, 40);
  Glass(400 - Square(D * 1.07) / 2, 275 - D * 1.07 / 2, Square(D * 1.07), D * 1.07, Tint, 0.8, -1);
  if (Webcam.TextureCam <> nil) and (Webcam.PixelsH > 0) then
  begin
    // quadratischer Ausschnitt wie beim gespeicherten Foto
    T := Webcam.PixelsH / Webcam.PixelsW / 2;
    if T < 0.5 then
    begin
      Webcam.TextureCam.TexX1 := 0.5 - T;
      Webcam.TextureCam.TexX2 := 0.5 + T;
    end;
    Picture(Webcam.TextureCam, 400 - Square(D) / 2, 275 - D / 2, Square(D), D, INK_WHITE);
  end
  else
  begin
    Symbol('SymbolKamera', 400, 262, 90, INK_SOFT, 0.7);
    if SDL_GetTicks - CameraTick > 6000 then
      Write(400, 320, 20, 1, Language.Translate('NAME_NO_CAMERA'), INK_SAND, 1, false, 230);
  end;

  if (ShotTick > 0) and not ShotDone then
  begin
    T := (SDL_GetTicks - ShotTick) / 1000;
    Left_ := 3 - Trunc(T);
    if (Left_ > 0) then
      Write(400, 275 - 105, 190, 1, IntToStr(Left_), INK_WHITE, 1 - Frac(T) * 0.7, true)
    else if Length(Webcam.Pixels) > 0 then
    begin
      ShotW := Webcam.PixelsW;
      ShotH := Webcam.PixelsH;
      ShotStride := Webcam.PixelsStride;
      SetLength(ShotData, Length(Webcam.Pixels));
      Move(Webcam.Pixels[0], ShotData[0], Length(ShotData));
      ShotDone := true;
      FlashTick := SDL_GetTicks;
      AudioPlayback.PlaySound(SoundLib.Start);
    end;
  end;
  if ShotDone then
  begin
    Flash := 1 - (SDL_GetTicks - FlashTick) / 450;
    if Flash > 0 then
      Renderer.DrawQuad(0, 0, 0, RenderW, RenderH, 1, 1, 1, Flash * 0.9);
    Glass(205, 484, 185, 44, INK_ACCENT, 1, -1);
    Write(297, 495, 21, 1, Language.Translate('NAME_PHOTO_USE'), INK_WHITE, 1, true, 165);
    Hit(5, 0, 205, 484, 185, 44);
    Glass(410, 484, 185, 44, INK_GLASS, 0, -1);
    Write(502, 495, 21, 1, Language.Translate('NAME_PHOTO_AGAIN'), INK_WHITE, 1, false, 165);
    Hit(7, 0, 410, 484, 185, 44);
  end
  else
  begin
    Glass(290, 484, 220, 44, INK_ACCENT, 1, -1);
    Write(400, 495, 21, 1, Language.Translate('NAME_PHOTO_SHOOT'), INK_WHITE, 1, true, 200);
    Hit(5, 0, 290, 484, 220, 44);
  end;
end;

function TScreenName.DrawModern: boolean;
var
  Age: single;
begin
  Result := true;
  DrawBG;
  if Ini.ReloadNames then
    OnShow;
  Age := (SDL_GetTicks - ShowTick) / 1000;
  SetLength(Hits, 0);
  PaintBegin;
  Write(400, 22, 50, 1, Language.Translate('NAME_NEW_TITLE'), INK_WHITE, Ease(Age * 2.5), true);
  DrawCards(Age);
  DrawActions(Age);
  DrawFavorites(Age);
  Glass(310, 546, 180, 42, INK_ACCENT, 0.55 + 0.45 * Ord(Row = 0), -1, Ease(Age * 2 - 1));
  Write(400, 555, 24, 1, Language.Translate('SING_LEGEND_CONTINUE'), INK_WHITE, Ease(Age * 2 - 1), true);
  Hit(3, 0, 310, 546, 180, 42);
  Write(24, 560, 16, 0, Language.Translate('NAME_HINT_TYPE'), INK_SOFT, 0.9, false, 270);
  Write(776, 560, 16, 2, Language.Translate('NAME_HINT_STORE'), INK_SOFT, 0.9, false, 270);
  if Mode = nmFaces then
    DrawFaces
  else if Mode = nmCamera then
    DrawCamera;
  PaintEnd;
end;
