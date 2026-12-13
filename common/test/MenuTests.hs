-- | The typed menus (spec section 16): the rules of "Game.Menu", how a letter,
-- a press and Escape move through the start page and the Break
-- ("Game.State.Menus"), and what "Game.Scene.Menu" draws.
module MenuTests (menuTests) where

import Data.List (nub)
import Data.Text qualified as T
import Renderer
import Test.HUnit hiding (Node)

import Game.Layout (hudViewHeight, menuControlHeight, menuControlWidth)
import Game.Menu
import Game.Rhythm (emptyRhythm)
import Game.Save (Save (..), SoundFeedback (..), SoundPrefs (..), defaultSound, emptySave, newerSaveNotice, soundFeedback)
import Game.Summary (endedText)
import Game.Scene
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import StateTests (testWords, tinyCfg)

-- States ----------------------------------------------------------------------

-- | A Round at Stage 18 whose Boss has spawned and whose field is empty: the
-- first Tick wins it, at time 100. (The Round Summary of it, @summaryPage@, is
-- after the second.)
wonRound :: GameState
wonRound = step wonCfg testWords (Tick 100) (step wonCfg testWords (Start 7 emptySave) initialState) { bossSpawned = True }

wonCfg :: Settings
wonCfg = tinyCfg { startingStage = 18 }

-- | The Round Summary of the won Round: a Tick a second after the win.
summaryPage :: GameState
summaryPage = press (Tick 101) wonRound

-- | A Round lost in Stage 4 with a Streak: the Summary shows at once.
lostPage :: GameState
lostPage = step tinyCfg testWords (Tick 100) run { currentStage = 4, lives = 1, kills = 9, roundPoints = 12, streak = 5, enemies = [plainEnemy 0 (Vec2 0.5 0) "cat" 4] }
  where run = step tinyCfg testWords (Tick 50) (step tinyCfg testWords (Start 7 emptySave) initialState)

bigResult :: RoundResult
bigResult = RoundResult { resPoints = 12345678, resBolts = 0, resWpm = 123.4, resAccuracy = 100, resKills = 99999, resLongestStreak = 99999, resWon = False, resStage = 18, resLifeRanks = 0, resGraceRanks = 0, resSlowRanks = 0, resPointsRanks = 0 }

-- | The start page: Idle, told the Save and whether the build has Settings, at
-- the aspect 16 to 9, with a Tick so the ship has a clock.
startPage :: Bool -> Save -> GameState
startPage withSettings sv =
  step tinyCfg testWords (Tick 10)
    (step tinyCfg testWords (Saved sv)
      (step tinyCfg testWords (TuningWord withSettings) initialState))

-- | A Round in Stage 3 in its Break, with a Streak, Points and counters that
-- typing in the menu must leave alone.
breakPage :: GameState
breakPage = (step tinyCfg testWords (Tick 100) (step tinyCfg testWords (Start 7 emptySave) initialState))
  { stageStatus = InBreak, currentStage = 3, streak = 12, roundPoints = 40
  , correctKeys = 30, wrongKeys = 2, typos = 1, kills = 9, firstKeyAt = Just 1, roundTime = 50 }

press :: Input -> GameState -> GameState
press = step tinyCfg testWords

leaveToStartViaEscape :: GameState -> GameState
leaveToStartViaEscape = quitFrom . step tinyCfg testWords (Tick 11)

-- | Escape opens the pause menu, then the word @quit@ leaves for the start page.
quitFrom :: GameState -> GameState
quitFrom st = foldl' (flip press) st [Escape, Key 'q', Key 'u', Key 'i', Key 't']

firstOf :: [a] -> a
firstOf (x : _) = x
firstOf [] = error "empty"

typeWord :: String -> GameState -> GameState
typeWord cs st = foldl' (flip press) st (map Key cs)

-- | The places (fractions of the window) of a menu's unit point.
at' :: MenuKind -> Double -> (Double, Double) -> (Double, Double)
at' kind asp p = (0.5 + px / (hudViewHeight * asp), 0.5 - py / hudViewHeight)
  where (px, py) = placeUnit kind asp p

pressAt :: MenuKind -> GameState -> (Double, Double) -> GameState
pressAt kind st p = press (Press fx fy) st
  where (fx, fy) = at' kind st.viewAspect p

-- | The menu's own fields: what typing may change (the rest must not).
menuless :: GameState -> GameState
menuless st = st { menuTyping = Nothing, heading = initialState.heading }

frame :: Double -> Frame
frame asp = Frame (Viewport (realToFrac asp * 900) 900 (realToFrac asp)) 20

sceneAt :: Double -> GameState -> Scene
sceneAt asp = buildScene defaultSettings (frame asp)

-- | Every Text node of a list (inside Groups too): the string, its anchor
-- position and its letters' colours.
textsOf :: [Node] -> [(String, V2, [Colour])]
textsOf = concatMap go
  where
    go (Group _ ns) = textsOf ns
    go (Text (Transform p _ _) _ _ cs) = [(map fst cs, p, map snd cs)]
    go _ = []

strings :: [Node] -> [String]
strings ns = [ s | (s, _, _) <- textsOf ns ]

-- | The last Group of an overlay (the menu's).
lastGroup :: [Node] -> Node
lastGroup ns = case reverse [ g | g@(Group {}) <- ns ] of
  g : _ -> g
  [] -> error "no menu group"

-- | The scale of the last Group of an overlay (the menu's).
menuGroupScale :: [Node] -> Float
menuGroupScale ns = case reverse [ sx | Group (Transform _ _ (V2 sx _)) _ <- ns ] of
  sx : _ -> sx
  [] -> error "no menu group"

squares :: [Node] -> [(V2, V2, Colour)]
squares = concatMap go
  where
    go (Group _ ns) = squares ns
    go (Square (Transform p _ sz) c) = [(p, sz, c)]
    go _ = []

menuTests :: Test
menuTests = TestLabel "menus" $ TestList [ rules, typing, clicks, escapes, scene, endScreens, pausedNotice, settingsMenu ]

-- The rules of Game.Menu -------------------------------------------------------

rules :: Test
rules = TestLabel "rules" $ TestList
  [ "every word of a menu starts with a different character, case counted" ~: do
      let firsts = map (T.head . itemWord)
      mapM_ (\ws -> length (nub (firsts ws)) @?= length ws) [startItems True, startItems False, summaryItems, settingsItems]
      -- the Break's extra Power Enemies (medics, doubles) share a first letter with hull and drag and are told apart by the second
      length (nub (map (T.take 2 . itemWord) breakItems)) @?= length breakItems
      -- the Hangar's Powers (heal, double) share a first letter with an Upgrade (hull, drag) and are told apart by the second
      length (nub (map (T.take 2 . itemWord) hangarItems)) @?= length hangarItems

  , "typing a word's letters in order finishes it with its action; the first letter alone selects it" ~: do
      let items = startItems True
          step1 = typeKey items 'p' Nothing
      step1 @?= (Just (MenuTyping "play" 1 False), Nothing)
      let go (t, _) c = typeKey items c t
      foldl' go (Nothing, Nothing) "pla" @?= (Just (MenuTyping "play" 3 False), Nothing)
      foldl' go (Nothing, Nothing) "play" @?= (Nothing, Just Play)
      foldl' go (Nothing, Nothing) "settings" @?= (Nothing, Just OpenSettings)
      foldl' go (Nothing, Nothing) "tuning" @?= (Nothing, Just OpenTuning)

  , "a letter that starts no word does nothing, and case counts" ~: do
      typeKey (startItems True) 'x' Nothing @?= (Nothing, Nothing)
      typeKey (startItems True) 'P' Nothing @?= (Nothing, Nothing)

  , "a wrong letter locks the word and nothing moves until the expected letter is typed" ~: do
      let items = startItems True
          (locked, _) = typeKey items 'x' (Just (MenuTyping "play" 2 False))
      locked @?= Just (MenuTyping "play" 2 True)
      typeKey items 'z' locked @?= (locked, Nothing)
      -- the expected letter (a) unlocks and moves on
      typeKey items 'a' locked @?= (Just (MenuTyping "play" 3 False), Nothing)
      -- a capital is a wrong letter
      fst (typeKey items 'L' (Just (MenuTyping "play" 1 False))) @?= Just (MenuTyping "play" 1 True)

  , "settings is on the start page of every build, and tuning (the web Settings page) only in the local one" ~: do
      map itemWord (startItems False) @?= ["play", "settings", "hangar"]
      map itemWord (startItems True) @?= ["play", "settings", "hangar", "tuning"]
      hintLine StartMenu False 0 @?= "Type play, hangar or settings"
      hintLine StartMenu True 0 @?= "Type play, hangar, settings or tuning"
      foldl' (\(t, _) c -> typeKey (startItems True) c t) (Nothing, Nothing) ("tuning" :: String) @?= (Nothing, Just OpenTuning)

  , "the menu is drawn at full size unless the window is too narrow for its width, and then it shrinks to fit" ~: do
      menuScale StartMenu (16 / 9) @?= 1
      assertBool "exactly fitting" (menuScale StartMenu (menuWidth StartMenu / hudViewHeight) > 1 - 1e-9)
      assertBool "the Break's ring is full size in a wide window and shrinks in a narrow one" (menuScale BreakMenu 4 == 1 && menuScale BreakMenu 0.5 < 1)
      assertBool "just wider than the menu is still full size" (menuScale StartMenu (1.01 * menuWidth StartMenu / hudViewHeight) == 1)
      assertBool "just narrower shrinks" (menuScale StartMenu (0.99 * menuWidth StartMenu / hudViewHeight) < 1)
      let narrow = 0.5
      assertBool "narrow shrinks" (menuScale StartMenu narrow < 1)
      assertBool "fits" (abs (menuScale StartMenu narrow * menuWidth StartMenu - narrow * hudViewHeight) < 1e-9)
      toMenuUnits StartMenu 2 (0.5, 0.5) @?= (0, 0)
      -- a press a quarter of the way in at aspect 2 is 0.25 * 26 * 2 units left of the middle
      fst (toMenuUnits StartMenu 2 (0.25, 0.5)) @?= (-0.25 * hudViewHeight * 2)
  ]

-- Typing in the state ----------------------------------------------------------

typing :: Test
typing = TestLabel "typing" $ TestList
  [ "on the start page the first letter of a word begins it and turns the ship to it" ~: do
      let st = typeWord "p" (startPage True emptySave)
          item = firstOf (startItems True)
      st.menuTyping @?= Just (MenuTyping "play" 1 False)
      let h = st.heading
      near (sin h.haTo) (sin (itemAngle item))
      near (cos h.haTo) (cos (itemAngle item))
      h.haStart @?= 10
      let st2 = typeWord "s" (startPage True emptySave)
      near (sin (turnsTo st2)) (sin (itemAngle (startItems True !! 1)))

  , "a finished start page word is a request for the page, counted once more each time" ~: do
      let st = typeWord "play" (startPage True emptySave)
      (st.menuRequest, st.menuSeq, st.menuTyping, st.phase) @?= (Just Play, 1, Nothing, Idle)
      let st2 = typeWord "tuning" st
      (st2.menuRequest, st2.menuSeq) @?= (Just OpenTuning, 2)
      let st3 = typeWord "play" st2
      (st3.menuRequest, st3.menuSeq) @?= (Just Play, 3)

  , "without a Settings page, tuning is not a word" ~: do
      let st = typeWord "tuning" (startPage False emptySave)
      (st.menuRequest, st.menuSeq, st.menuTyping) @?= (Nothing, 0, Nothing)

  , "in the Break, typing next starts the next Stage; the menu's typing is dropped" ~: do
      let st = typeWord "nex" breakPage
      st.menuTyping @?= Just (MenuTyping "next" 3 False)
      (st.currentStage, st.stageStatus) @?= (3, InBreak)
      let done = typeWord "t" st
      (done.currentStage, done.stageStatus, done.menuTyping) @?= (4, Fighting, Nothing)

  , "a wrong letter turns the word red and costs nothing; typing in a menu counts towards no Streak, Bonus, words per minute or Accuracy" ~: do
      let st = typeWord "nzxq" breakPage
      st.menuTyping @?= Just (MenuTyping "next" 1 True)
      menuless st @?= menuless breakPage
      (st.streak, st.typos, st.correctKeys, st.wrongKeys, st.kills, st.roundTime) @?= (12, 1, 30, 2, 9, 50)
      accuracy st @?= accuracy breakPage
      wpm st @?= wpm breakPage
      st.bonus @?= breakPage.bonus
      let start = typeWord "pzzplay" (startPage True emptySave)
      (start.typos, start.correctKeys, start.wrongKeys, start.firstKeyAt, start.streak) @?= (0, 0, 0, Nothing, 0)

  , "the right letter after a wrong one carries on" ~: do
      let st = typeWord "nzext" breakPage
      st.currentStage @?= 4

  , "Tab drops a half-typed word" ~: do
      mapM_ (\base -> (press Tab (typeWord "pl" base)).menuTyping @?= Nothing) [startPage True emptySave]
      (press Tab (typeWord "ne" breakPage)).menuTyping @?= Nothing
      let again = typeWord "next" (press Tab (typeWord "ne" breakPage))
      again.currentStage @?= 4

  , "Enter does nothing on a menu" ~: do
      let st = typeWord "ne" breakPage
      press Enter st @?= st
      press Enter breakPage @?= breakPage
      let sp = typeWord "pl" (startPage True emptySave)
      press Enter sp @?= sp

  , "the menu ignores what is not a letter, and a letter of no word does not begin one" ~: do
      press (Key '1') breakPage @?= breakPage
      press (Key 'q') breakPage @?= breakPage
      press (Key 'N') breakPage @?= breakPage
  ]
  where
    turnsTo st = st.heading.haTo
    near a b = assertBool (show (a, b)) (abs (a - b) < 1e-9)

-- Clicks -----------------------------------------------------------------------

clicks :: Test
clicks = TestLabel "clicks" $ TestList
  [ "a press on a word of the start page does what typing it does" ~: do
      let sp = startPage True emptySave
          (play, sett) = case startItems True of
            a : b : _ -> (a, b)
            _ -> error "two words"
      pressAt StartMenu sp (itemX play, itemY play) @?= typeWord "play" sp
      pressAt StartMenu sp (itemX sett, itemY sett) @?= typeWord "settings" sp
      let tun = firstOf [ i | i <- startItems True, i.itemAction == OpenTuning ]
      pressAt StartMenu sp (itemX tun, itemY tun) @?= typeWord "tuning" sp

  , "a press on next in the Break does what typing next does" ~: do
      let n = firstOf [ i | i <- breakItems, i.itemAction == Next ]
      pressAt BreakMenu breakPage (itemX n, itemY n) @?= typeWord "next" breakPage

  , "a press where no word is does nothing" ~: do
      pressAt BreakMenu breakPage (-6, -2) @?= breakPage
      let sp = startPage True emptySave
      pressAt StartMenu sp (0, 8) @?= sp

  , "a press works at a narrow window too, where the menu is drawn smaller" ~: do
      let narrow = (startPage True emptySave) { viewAspect = 0.5 }
          play = firstOf (startItems True)
      pressAt StartMenu narrow (itemX play, itemY play) @?= typeWord "play" narrow

  , "Reset progress: the first press arms it, the second asks for the reset" ~: do
      let sp = startPage True emptySave
          c = (resetRect.rectX, resetRect.rectY)
          one = pressAt StartMenu sp c
          two = pressAt StartMenu one c
      (one.resetArmed, one.menuRequest, one.menuSeq) @?= (True, Nothing, 0)
      (two.resetArmed, two.menuRequest, two.menuSeq) @?= (False, Just ResetProgress, 1)
      (pressAt StartMenu two c).resetArmed @?= True

  , "the Menu control of the HUD leaves a Round (and the second before the Summary of a won Round) for the start page; no screen after has one" ~: do
      let run = step tinyCfg testWords (Tick 200) (step tinyCfg testWords (Start 3 emptySave) initialState)
          at p = press (uncurry Press (toFr run.viewAspect p)) run
          inside = (menuControlRect.rectX, menuControlRect.rectY)
      (at inside).phase @?= Idle
      (at (menuControlRect.rectX + menuControlWidth / 2 - 0.1, menuControlRect.rectY - menuControlHeight / 2 + 0.1)).phase @?= Idle
      (at (menuControlRect.rectX + menuControlWidth / 2 + 0.3, menuControlRect.rectY)).phase @?= Running
      (at (0, 0)).phase @?= Running
      let ctl s = (press (uncurry Press (toFr run.viewAspect inside)) run { phase = Over, overScreen = s }).phase
      ctl (WinWait 199.5) @?= Idle
      ctl SummaryScreen @?= Over
      ctl SummaryScreen @?= Over

  , "a press resumes a paused Round and is not a click on anything" ~: do
      let run = step tinyCfg testWords (Tick 200) (step tinyCfg testWords (Start 3 emptySave) initialState)
          holding = step tinyCfg testWords Focus (step tinyCfg testWords Blur run)
          inside = (menuControlRect.rectX, menuControlRect.rectY)
          woken = press (uncurry Press (toFr run.viewAspect inside)) holding
      (woken.phase, woken.paused) @?= (Running, False)
  ]
  where
    toFr asp (x, y) = (0.5 + x / (hudViewHeight * asp), 0.5 - y / hudViewHeight)

-- Escape and leaving -----------------------------------------------------------

escapes :: Test
escapes = TestLabel "escape" $ TestList
  [ "Escape does nothing on the start page" ~: do
      let sp = typeWord "pl" (startPage True emptySave)
      press Escape sp @?= sp

  , "Escape in a Break opens the pause menu; quit abandons the Round: the start page again, with no Streak, Bonus or Rhythm and the page's progress kept" ~: do
      let st = quitFrom (typeWord "ne" breakPage)
      (st.phase, st.menuTyping, st.enemies) @?= (Idle, Nothing, [])
      (st.streak, st.bonus, st.rhythm) @?= (0, 0, emptyRhythm)
      (press Escape breakPage).pauseMenu @?= True

  , "Escape in a Round in play pauses it with the pause menu; the Summary's Escape still leaves" ~: do
      let run = step tinyCfg testWords (Start 3 emptySave) initialState
          pm = press Escape run
      (pm.phase, pm.paused, pm.pauseMenu, menuKind pm) @?= (Running, True, True, Just PauseMenu)
      (press Escape run { phase = Over }).phase @?= Idle

  , "the pause menu: resume (typed, clicked or Escape) goes on, quit leaves, other keys do not wake the Round" ~: do
      let run = step tinyCfg testWords (Start 3 emptySave) initialState
          pm = press Escape run
      (press Escape pm).paused @?= False
      (press Escape pm).pauseMenu @?= False
      (typeWord "resume" pm).paused @?= False
      (typeWord "resume" pm).pauseMenu @?= False
      (press (Key 'x') pm).paused @?= True
      (press Click pm).paused @?= True
      (press Enter pm).paused @?= True
      let item w = firstOf [ i | i <- pauseItems, i.itemWord == w ]
          clickOn w = let i = item w in press (Press (fst (at' PauseMenu run.viewAspect (i.itemX, i.itemY))) (snd (at' PauseMenu run.viewAspect (i.itemX, i.itemY)))) pm
      (clickOn "resume").paused @?= False
      (clickOn "quit").phase @?= Idle
      (quitFrom run).phase @?= Idle

  , "with the settings panel open, Escape closes it as the Settings button does and abandons nothing" ~: do
      let st = press (SettingsPanel True) breakPage
      press Escape st @?= press (SettingsPanel False) st
      (press Escape st).phase @?= Running
      let run = step tinyCfg testWords (Start 3 emptySave) initialState
          open = press (SettingsPanel True) run
          closed = press Escape open
      closed @?= press (SettingsPanel False) open
      (closed.phase, closed.panelOpen, closed.paused) @?= (Running, False, True)
      -- the next key resumes it (swallowed), as after the button
      (press (Key 'a') closed).paused @?= False
      -- a second Escape, the panel now closed, leaves as ever
      (press Escape closed).pauseMenu @?= True
      let sp = press (SettingsPanel True) (startPage True emptySave)
      (press Escape sp).panelOpen @?= False

  , "leaving the Round does not make the page save: the Furthest Stage and the Streak are as they were" ~: do
      let run = step tinyCfg testWords (Start 3 emptySave) initialState
          left = quitFrom run
      progressChanged run left @?= False

  , "what the page told the start page survives starting a Round and leaving it" ~: do
      let sv = emptySave { furthestStage = Just 5, bolts = 4 }
          sp = startPage True sv
          run = step tinyCfg testWords (Start 3 sv) sp
          left = quitFrom run
      left.savedProgress @?= sv
      left.tuningWord @?= True
      run.menuSeq @?= sp.menuSeq
  ]

-- The scene --------------------------------------------------------------------

scene :: Test
scene = TestLabel "scene" $ TestList
  [ "the start page shows 18 Stage cells; before the first Round none is lit and no Furthest Stage is written" ~: do
      let ov = (sceneAt (16 / 9) (startPage True emptySave)).sceneOverlay
          cells = [ c | (_, V2 w h, c) <- squares ov, abs (w - realToFrac startCellSize) < 1e-6, abs (h - realToFrac startCellSize) < 1e-6 ]
      length cells @?= 18
      length (nub cells) @?= 1
      assertBool "no Furthest Stage line" (not (any ("Furthest" `isPrefixOf'`) (strings ov)))

  , "the start page of a newer build's save shows the one notice line, and an ordinary page none" ~: do
      let page n = (sceneAt (16 / 9) (step tinyCfg testWords (SaveNewer n) (startPage True emptySave))).sceneOverlay
          lines' = ["Progress is from a newer version", "and will not be saved"]
      -- two lines, each narrower than the 18-unit start menu (it clipped as one)
      mapM_ (\l -> length [ () | s <- strings (page True), s == l ] @?= 1) lines'
      assertBool "none on an ordinary page" (all (`notElem` strings (page False)) lines')
      assertBool "each line fits the start menu" (all (\l -> fromIntegral (length l) * 0.5 * 1 <= (18 :: Double)) lines')
      -- it is the text of the Save module, and it stays on the page through a Round and back
      T.unpack newerSaveNotice @?= unwords lines'
      let back = leaveToStartViaEscape (step tinyCfg testWords (Start 3 emptySave) (step tinyCfg testWords (SaveNewer True) (startPage True emptySave)))
      all (`elem` strings (sceneAt (16 / 9) back).sceneOverlay) lines' @? "kept after a Round"

  , "toMenuUnits undoes placeUnit on the rings at every window, in the ramp near the axes too" ~: do
      sequence_
        [ do
            let (px, py) = placeUnit kind asp p
                back = toMenuUnits kind asp (0.5 + px / (hudViewHeight * asp), 0.5 - py / hudViewHeight)
            assertBool (show (kind, asp, p)) (abs (fst back - fst p) < 1e-6 && abs (snd back - snd p) < 1e-6)
        | kind <- [BreakMenu, HangarMenu], asp <- ([0.5, 1, 16 / 9] :: [Double]), p <- [(0, 0), (1, 1), (-2, 5), (12, -0.5), (-20, 6), (0, 7.3), (30, -9 :: Double)] ]

  , "the Furthest Stage lights the cells up to it in the Stage colours, and says its number" ~: do
      let ov = (sceneAt (16 / 9) (startPage True emptySave { furthestStage = Just 7 })).sceneOverlay
          cells = [ c | (_, V2 w _, c) <- squares ov, abs (w - realToFrac startCellSize) < 1e-6 ]
      length (nub (take 7 cells)) @?= 3
      length (nub (drop 7 cells)) @?= 1
      assertBool "the dim cells differ from the lit ones" (firstOf (drop 7 cells) `notElem` take 7 cells)
      assertBool "its line" ("Furthest Stage: 7" `elem` strings ov)

  , "once a Round was won the Furthest Stage is gold: every cell and the line say so" ~: do
      let ov = (sceneAt (16 / 9) (startPage True emptySave { furthestStage = Just 9, won = True })).sceneOverlay
          cells = [ c | (_, V2 w _, c) <- squares ov, abs (w - realToFrac startCellSize) < 1e-6 ]
      nub cells @?= [goldColour]
      assertBool "its line" ("Furthest Stage: Won" `elem` strings ov)
      let line = [ cs | (s, _, cs) <- textsOf ov, s == "Furthest Stage: Won" ]
      map nub line @?= [[goldColour]]

  , "the start page has the title, Reset progress, the hint line and the words, and no Streak or Bonus line" ~: do
      let ov = (sceneAt (16 / 9) (startPage True emptySave)).sceneOverlay
          ss = strings ov
      assertBool "no Streak or Bonus line" (not (any (isInfix "Streak") ss || any (isInfix "Bonus") ss))
      mapM_ (\w -> assertBool w (w `elem` ss)) ["TYPE", "WIZARD", "[play]", "[settings]", "[tuning]", "Reset progress", "Type play, hangar, settings or tuning", "[hangar]", "Bolts 0"]
      assertBool "no Words: line" (not (any ("Words" `isPrefixOf'`) ss))

  , "the deployed build's start page has the settings word and no tuning word" ~: do
      let ss = strings (sceneAt (16 / 9) (startPage False emptySave)).sceneOverlay
      assertBool "play" ("[play]" `elem` ss)
      assertBool "settings" ("[settings]" `elem` ss)
      assertBool "no tuning" ("[tuning]" `notElem` ss)
      assertBool "hint" ("Type play, hangar or settings" `elem` ss)

  , "Reset progress reads Really reset? once armed" ~: do
      let sp = startPage True emptySave
          c = (resetRect.rectX, resetRect.rectY)
          armed = pressAt StartMenu sp c
      assertBool "armed" ("Really reset?" `elem` strings (sceneAt (16 / 9) armed).sceneOverlay)
      assertBool "not armed" ("Reset progress" `elem` strings (sceneAt (16 / 9) sp).sceneOverlay)

  , "the typed letters of a word are in the typed colour, and a wrong letter is red" ~: do
      let cfg = defaultSettings
          letters st w = firstOf [ cs | (s, _, cs) <- textsOf (sceneAt (16 / 9) st).sceneOverlay, s == w ]
          typedC = goldColour
          lockC = hexColourOf cfg.letterLockColour
          plainC = hexColourOf "#ffffff"
          sp = startPage True emptySave
      letters (typeWord "pl" sp) "[play]" @?= [plainC, typedC, typedC, plainC, plainC, plainC]
      letters (typeWord "plx" sp) "[play]" @?= [plainC, typedC, typedC, lockC, plainC, plainC]
      letters (typeWord "pl" sp) "[settings]" @?= replicate 10 plainC

  , "CAPS LOCK IS ON shows on the start page and in the Break" ~: do
      let on st = st { capsLock = True }
      assertBool "start" ("CAPS LOCK IS ON" `elem` strings (sceneAt (16 / 9) (on (startPage True emptySave))).sceneOverlay)
      assertBool "break" ("CAPS LOCK IS ON" `elem` strings (sceneAt (16 / 9) (on breakPage)).sceneOverlay)
      assertBool "off" ("CAPS LOCK IS ON" `notElem` strings (sceneAt (16 / 9) breakPage).sceneOverlay)

  , "the Break shows the Stage cleared, the word next and its hint line, and nothing about Enter" ~: do
      let ss = strings (sceneAt (16 / 9) breakPage).sceneOverlay
      mapM_ (\w -> assertBool w (w `elem` ss)) ["Stage 3 cleared", "[next]", "Type a word to buy, or next for Stage 4"]
      assertBool "no Enter" (not (any (\s -> "Enter" `isInfix` s) ss))

  , "the Menu control is drawn on the canvas in a Round: a framed Menu, right of the Stage line, where its press lands" ~: do
      let run = step tinyCfg testWords (Tick 200) (step tinyCfg testWords (Start 3 emptySave) initialState)
          ov = (sceneAt (16 / 9) run).sceneOverlay
          V2 mx my = case [ p | ("Menu", p, _) <- textsOf ov ] of
            p : _ -> p
            [] -> error "no Menu control"
      assertBool "x" (abs (realToFrac mx - menuControlRect.rectX) < 1e-4)
      assertBool "y" (abs (realToFrac my - menuControlRect.rectY) < 1e-4)
      -- its frame: four bars round the rectangle
      let bars = [ () | (V2 x y, _, _) <- squares ov, abs (realToFrac x - menuControlRect.rectX) < menuControlWidth / 2 + 0.1, abs (realToFrac y - menuControlRect.rectY) < menuControlHeight / 2 + 0.1 ]
      assertBool "framed" (length bars >= 4)

  , "the start page has no HUD: no Points, no Menu control, and the ship without the Streak Meter and Lives" ~: do
      let sc = sceneAt (16 / 9) (startPage True emptySave)
      assertBool "no Points" ("Points" `notElem` strings sc.sceneOverlay)
      assertBool "no Menu control" ("Menu" `notElem` strings sc.sceneOverlay)
      -- the world: background, stars and the ship
      length sc.sceneWorld @?= 3

  , "a menu is drawn at full size in a wide window and shrinks only in a narrow one" ~: do
      menuGroupScale (sceneAt (16 / 9) (startPage True emptySave)).sceneOverlay @?= 1
      menuGroupScale (sceneAt 1 (startPage True emptySave)).sceneOverlay @?= 1
      menuGroupScale (sceneAt (16 / 9) breakPage).sceneOverlay @?= realToFrac (menuScale BreakMenu (16 / 9))
      menuGroupScale (sceneAt 4 breakPage { viewAspect = 4 }).sceneOverlay @?= 1
      let narrow = realToFrac (menuScale StartMenu 0.5) :: Float
      assertBool "shrinks" (narrow < 1)
      menuGroupScale (sceneAt 0.5 (startPage True emptySave)).sceneOverlay @?= narrow
      menuGroupScale (sceneAt 0.5 breakPage { viewAspect = 0.5 }).sceneOverlay @?= realToFrac (menuScale BreakMenu 0.5)

  , "everything a menu writes is inside the window, in a narrow one too: from 1 to 2 up to wide" ~:
      sequence_
        [ do
            let sc = sceneAt asp st { viewAspect = asp }
                halfW = realToFrac hudViewHeight * realToFrac asp / 2 :: Float
                s = menuGroupScale sc.sceneOverlay
                spans = [ (x0 * s, x1 * s, str)
                        | Group (Transform _ _ (V2 sx _)) ns <- [lastGroup sc.sceneOverlay], sx == s
                        , Text (Transform (V2 x _ ) _ _) anchor h cs <- ns
                        , let str = map fst cs
                              w = fromIntegral (length str) * 0.5 * h
                              (x0, x1) = case anchor of
                                AnchorLeft -> (x, x + w)
                                AnchorRight -> (x - w, x)
                                AnchorCentre -> (x - w / 2, x + w / 2) ]
            assertBool ("some text at asp " <> show asp) (not (null spans))
            sequence_ [ assertBool (str <> " in the window at asp " <> show asp <> ": " <> show (x0, x1) <> " of " <> show halfW) (x0 >= negate halfW - 1e-3 && x1 <= halfW + 1e-3)
                      | (x0, x1, str) <- spans ]
        | asp <- [0.5, 0.55, 0.7, 1, 16 / 9]
        , st <- [startPage True emptySave { bolts = 123456 }, breakPage { currentStage = 17 }, summaryPage, lostPage { roundResult = Just bigResult }] ]
  ]
  where
    isPrefixOf' p s = take (length p) s == p
    isInfix p s = any (isPrefixOf' p) (tails' s)
    tails' [] = [[]]
    tails' s@(_ : r) = s : tails' r
    hexColourOf = hexColour

-- The Round Summary ---------------------------------------

endScreens :: Test
endScreens = TestLabel "Round Summary" $ TestList
  [ "killing the Boss of Stage 18 wins: the field stands for a second, then the Round Summary opens" ~: do
      (wonRound.phase, wonRound.overScreen) @?= (Over, WinWait 100)
      menuKind wonRound @?= Nothing
      (press (Tick 100.99) wonRound).overScreen @?= WinWait 100
      (press (Tick 101) wonRound).overScreen @?= SummaryScreen
      (press (Tick 150) wonRound).overScreen @?= SummaryScreen
      menuKind summaryPage @?= Just SummaryMenu
      -- the field is shown with the HUD until then
      assertBool "the HUD" ("Points" `elem` strings (sceneAt (16 / 9) (press (Tick 100.5) wonRound)).sceneOverlay)
      assertBool "no title yet" ("Round won" `notElem` strings (sceneAt (16 / 9) (press (Tick 100.5) wonRound)).sceneOverlay)

  , "during the second nothing is typed" ~: do
      let st = press (Tick 100.5) wonRound
      typeWord "continue" st @?= st
      press Enter st @?= st

  , "a won Round's Summary says Round won over the ship, which 18 darts, one in each Stage's colour, ring" ~: do
      let ov = (sceneAt (16 / 9) summaryPage).sceneOverlay
          darts = [ (p, d, c) | Sprite (Transform p _ _) Dart d c <- concatMap flat' ov ]
      assertBool "title" ("Round won" `elem` strings ov)
      length darts @?= 18
      length (nub [ c | (_, _, c) <- darts ]) @?= 6
      length (nub [ p | (p, _, _) <- darts ]) @?= 18
      -- all at one distance from the ship, which stands at the middle
      length (nub [ round (1000 * sqrt (x * x + y * y)) :: Int | (V2 x y, _, _) <- darts ]) @?= 1
      -- each in the colour of its Stage: three Stages to a colour, in order
      map (\(_, _, c) -> c) darts @?= map (\n -> stageColour defaultSettings n) [1 .. 18]
      assertBool "no meter or Lives behind it" (length (sceneAt (16 / 9) summaryPage).sceneWorld == 3)

  , "a lost Round's Summary has no ring of darts" ~: do
      let darts = [ () | Sprite _ Dart _ _ <- concatMap flat' (sceneAt (16 / 9) lostPage).sceneOverlay ]
      length darts @?= 0

  , "there is no again, hangar or start word on the Summary; its one word is continue" ~: do
      map itemWord summaryItems @?= ["continue"]
      let ov = (sceneAt (16 / 9) summaryPage).sceneOverlay
      assertBool "continue" ("[continue]" `elem` strings ov)
      mapM_ (\w -> assertBool w (("[" <> w <> "]") `notElem` strings ov)) ["again", "hangar", "start", "summary"]
      -- typing them does nothing
      mapM_ (\w -> (typeWord w summaryPage).phase @?= Over) ["again", "hangar", "start", "summary"]
      (typeWord "hangar" summaryPage).hangarFrom @?= Nothing

  , "continue, Escape and a click on the word leave for the start page" ~: do
      (typeWord "continue" summaryPage).phase @?= Idle
      (typeWord "continue" lostPage).phase @?= Idle
      (typeWord "continue" summaryPage).menuRequest @?= Nothing
      (press Escape summaryPage).phase @?= Idle
      (press Escape lostPage).phase @?= Idle
      mapM_ (\i -> let r = itemRect i in (pressAt SummaryMenu summaryPage (r.rectX, r.rectY)).phase @?= Idle) summaryItems
      -- the Summary is not left by a press elsewhere, nor by the Menu control (it is not drawn)
      (pressAt SummaryMenu summaryPage (0, -8)).phase @?= Over
      let panel = press (SettingsPanel True) summaryPage
      press Escape panel @?= press (SettingsPanel False) panel
      (press Escape panel).phase @?= Over

  , "Enter does nothing on every menu, half-typed or not; Escape does nothing on the start page" ~: do
      let sp = startPage True emptySave
          menus = [sp, typeWord "pl" sp, breakPage, typeWord "ne" breakPage, summaryPage, typeWord "co" summaryPage, lostPage, typeWord "co" lostPage, sp { hangarFrom = Just StartMenu }]
      mapM_ (\m -> press Enter m @?= m { soundOut = [] }) menus
      press Escape sp @?= sp

  , "a lost Round shows the Summary at once" ~: do
      (lostPage.phase, lostPage.overScreen) @?= (Over, SummaryScreen)
      menuKind lostPage @?= Just SummaryMenu

  , "the Summary lists how the Round ended, the Furthest Stage and the statistics in order" ~: do
      let ov = (sceneAt (16 / 9) lostPage { savedProgress = emptySave { furthestStage = Just 4 } }).sceneOverlay
      strings ov @?=
        [ "Lost in Stage 4", "Furthest Stage: 4", "Points: 12", "Bolts: 0", "Words per minute: 0.0", "Accuracy: 100.0%"
        , "Kills: 9", "Longest Streak: 0", "[continue]", "Type continue to go back to the start page", "Tab: drop target" ]
      fmap endedText lostPage.roundResult @?= Just "Lost in Stage 4"

  , "the Summary's 18 Stages are lit up to the last one passed, in their colours" ~: do
      let cells st = [ c | (_, V2 w _, c) <- squares (sceneAt (16 / 9) st).sceneOverlay, abs (w - realToFrac startCellSize) < 1e-6 ]
          lost = cells lostPage
          wonCells = cells summaryPage
      (length lost, length wonCells) @?= (18, 18)
      length (filter (/= head' (drop 17 lost)) lost) @?= 3
      length (nub (drop 3 lost)) @?= 1
      length (nub wonCells) @?= 6
      assertBool "Stage 1 to 3 are one colour" (length (nub (take 3 wonCells)) == 1)

  , "a won Round's Summary says so, and the Furthest Stage as Won" ~: do
      let ov = (sceneAt (16 / 9) summaryPage { savedProgress = emptySave { furthestStage = Just 18, won = True } }).sceneOverlay
      take 2 (strings ov) @?= ["Round won", "Furthest Stage: Won"]
      (strings ov !! 0, strings ov !! 8) @?= ("Round won", "[continue]")

  , "typing in the Summary is no Keystroke: no counter moves, and a wrong letter costs nothing" ~: do
      let st = typeWord "cox" lostPage
      st.menuTyping @?= Just (MenuTyping "continue" 2 True)
      (st.correctKeys, st.wrongKeys, st.typos, st.streak, st.roundPoints) @?= (lostPage.correctKeys, lostPage.wrongKeys, lostPage.typos, lostPage.streak, lostPage.roundPoints)
      st.roundResult @?= lostPage.roundResult

  , "the Summary shows no caps line and hides the meter and Lives behind it" ~: do
      let st = (press (CapsLock True) summaryPage)
      assertBool "no caps line" ("CAPS LOCK IS ON" `notElem` strings (sceneAt (16 / 9) st).sceneOverlay)
      length (sceneAt (16 / 9) summaryPage).sceneWorld @?= 3
  ]
  where
    head' (x : _) = x
    head' [] = error "empty"
    flat' (Group _ ns) = concatMap flat' ns
    flat' n = [n]

-- The paused notice ----------------------------------------------------------------

pausedNotice :: Test
pausedNotice = TestLabel "paused notice" $ TestList
  [ "a blurred Round dims the field and says how to go on, on the canvas" ~: do
      let run = step tinyCfg testWords (Tick 100) (step tinyCfg testWords (Start 7 emptySave) initialState)
          blurred = press Blur run
          ov st = (sceneAt (16 / 9) st).sceneOverlay
          note = "Paused, click or press any key to resume"
      blurred.paused @?= True
      assertBool "the line" (note `elem` strings (ov blurred))
      assertBool "the field is dimmed" (any (\(_, _, Colour _ _ _ a) -> a > 0.5 && a < 0.9) (squares (ov blurred)))
      assertBool "not before" (note `notElem` strings (ov run))
      -- it goes with the first key or press, which is swallowed
      let back = press (Key 'z') (press Focus blurred)
      (back.paused, back.correctKeys, back.wrongKeys) @?= (False, 0, 0)
      assertBool "gone" (note `notElem` strings (ov back))
      assertBool "a press resumes it too" (note `notElem` strings (ov (press (Press 0.5 0.5) (press Focus blurred))))

  , "with the settings panel open the field is in full view; there is no notice on the start page" ~: do
      let run = step tinyCfg testWords (Tick 100) (step tinyCfg testWords (Start 7 emptySave) initialState)
          opened = press (SettingsPanel True) run
          note = "Paused, click or press any key to resume"
      opened.paused @?= True
      assertBool "hidden under the panel" (note `notElem` strings (sceneAt (16 / 9) opened).sceneOverlay)
      assertBool "hidden under the panel, blurred too" (note `notElem` strings (sceneAt (16 / 9) (press Blur opened)).sceneOverlay)
      assertBool "the start page" (note `notElem` strings (sceneAt (16 / 9) (press Blur (startPage True emptySave))).sceneOverlay)
      assertBool "the notice shrinks to a narrow window" (menuFits 0.5 (press Blur run { viewAspect = 0.5 }))
  ]
  where
    menuFits asp st =
      let ov = (sceneAt asp st).sceneOverlay
          halfW = realToFrac hudViewHeight * realToFrac asp / 2 :: Float
      in and [ x0 >= negate halfW - 1e-3 && x1 <= halfW + 1e-3
             | Group (Transform _ _ (V2 sx _)) ns <- ov
             , Text (Transform (V2 x _) _ _) _ h cs <- ns
             , let w = fromIntegral (length cs) * 0.5 * h * sx, let x0 = x * sx - w / 2, let x1 = x * sx + w / 2 ]

-- The Settings menu --------------------------------------------------------------

-- | The Settings menu open on the start page.
settingsPage :: GameState
settingsPage = typeWord "settings" (startPage True emptySave)

-- | The window's fractions of a place of the Settings menu.
atBar :: GameState -> Double -> (Double, Double)
atBar st x = at' SettingsMenu st.viewAspect (x, effectsBarRect.rectY)

settingsMenu :: Test
settingsMenu = TestLabel "settings menu" $ TestList
  [ "settings opens the menu, in a build with or without the tuning word; back and Escape return" ~: do
      mapM_ (\w -> do
        let st = typeWord "settings" (startPage w emptySave)
        (st.settingsOpen, menuKind st, st.menuRequest) @?= (True, Just SettingsMenu, Nothing)
        (typeWord "back" st).settingsOpen @?= False
        (press Escape st).settingsOpen @?= False
        menuKind (press Escape st) @?= Just StartMenu) [True, False]

  , "the words start with different letters (s, l, q, t, b) and so do the start page's (p, h, s, t)" ~: do
      map (T.head . itemWord) settingsItems @?= "slqtb"
      map (T.head . itemWord) (startItems True) @?= "psht"

  , "sound flips master, typing flips the key clicks; each change is saved at once and counted" ~: do
      let off = typeWord "sound" settingsPage
      (off.savedProgress.sound, off.soundSeq) @?= (defaultSound { masterOn = False }, 1)
      let on = typeWord "sound" off
      (on.savedProgress.sound, on.soundSeq) @?= (defaultSound, 2)
      let noType = typeWord "typing" on
      (noType.savedProgress.sound.typingOn, noType.soundSeq) @?= (False, 3)
      (soundSaveEdit noType emptySave).sound @?= defaultSound { typingOn = False }

  , "quieter and louder move one step per word, within 0 and 10; at the ends nothing changes" ~: do
      let q3 = iterate (typeWord "quieter") settingsPage !! 3
      (q3.savedProgress.sound.effectsStep, q3.soundSeq) @?= (7, 3)
      (typeWord "louder" settingsPage).soundSeq @?= 0
      let q10 = iterate (typeWord "quieter") settingsPage !! 12
      (q10.savedProgress.sound.effectsStep, q10.soundSeq, q10.savedProgress.sound.masterOn) @?= (0, 10, True)
      (typeWord "louder" q10).savedProgress.sound.effectsStep @?= 1

  , "a press on the bar sets the step, a drag moves it while held, and a release lets go" ~: do
      let (px, py) = atBar settingsPage (effectsBarRect.rectX - effectsBarRect.rectW / 2 + 0.3 * effectsBarRect.rectW)
          held = press (Press px py) settingsPage
      (held.savedProgress.sound.effectsStep, held.barHeld, held.soundSeq) @?= (3, True, 1)
      let (dx, dy) = atBar settingsPage (effectsBarRect.rectX - effectsBarRect.rectW / 2 + 0.7 * effectsBarRect.rectW)
          dragged = press (BarDrag dx dy) held
      (dragged.savedProgress.sound.effectsStep, dragged.soundSeq) @?= (7, 2)
      let off = press (BarDrag 0 dy) dragged
      off.savedProgress.sound.effectsStep @?= 0
      let freed = press Release off
      freed.barHeld @?= False
      press (BarDrag dx dy) freed @?= freed
      -- the same step again is no change
      (press (BarDrag 0 dy) off).soundSeq @?= off.soundSeq

  , "effectsBarStep is 0 at the left end, 10 at the right and the nearest tenth between, whatever the drag does beyond" ~: do
      let l = effectsBarRect.rectX - effectsBarRect.rectW / 2
      map effectsBarStep [l - 5, l, l + effectsBarRect.rectW / 2, l + effectsBarRect.rectW, l + 50] @?= [0, 0, 5, 10, 10]

  , "a press on a switch's row flips it and a press on louder is one step" ~: do
      let s = pressAt SettingsMenu settingsPage (settingsSwitchX, soundRowY)
      s.savedProgress.sound.masterOn @?= False
      let t = pressAt SettingsMenu settingsPage (settingsSwitchX, typingRowY)
      t.savedProgress.sound.typingOn @?= False
      let q = pressAt SettingsMenu settingsPage (settingsWordX, quieterRowY)
      q.savedProgress.sound.effectsStep @?= 9

  , "feedback: a step plays the sample, typing on the click, master on the chime, off is silent" ~: do
      soundFeedback defaultSound defaultSound { effectsStep = 4 } @?= [StepSample]
      soundFeedback defaultSound { typingOn = False } defaultSound @?= [TypingClick]
      soundFeedback defaultSound { masterOn = False } defaultSound @?= [MasterChime]
      soundFeedback defaultSound defaultSound { masterOn = False, typingOn = False } @?= []

  , "the choices survive leaving the menu, starting a Round and leaving it" ~: do
      let st = typeWord "sound" settingsPage
          run = step tinyCfg testWords (Start 3 st.savedProgress) (press Escape st)
          left = press Escape run
      (left.savedProgress.sound, left.soundSeq) @?= (defaultSound { masterOn = False }, 1)

  , "the menu reads at 600x400 and at narrow windows: every word and control is inside the window" ~: do
      mapM_ (\asp -> do
        let s = menuScale SettingsMenu asp
            halfW = asp * hudViewHeight / 2
            inside r = s * (abs r.rectX + r.rectW / 2) <= halfW + 1e-9 && s * (abs r.rectY + r.rectH / 2) <= hudViewHeight / 2 + 1e-9
        assertBool ("scale " ++ show asp) (s > 0 && s <= 1)
        mapM_ (\r -> assertBool (show (asp, r)) (inside r))
          ([ itemRect i | i <- settingsItems, i.itemAction `notElem` [ToggleSound, ToggleTyping] ] <> [effectsBarRect, settingsSwitchRect soundRowY, settingsSwitchRect typingRowY])) [0.5, 0.75, 1, 1.5, 600 / 400, 16 / 9]

  , "the scene draws the menu: its words in brackets, the switches, the bar and the title, at the menu's scale" ~: do
      let sc = sceneAt (600 / 400) (typeWord "sound" settingsPage)
          ss = strings sc.sceneOverlay
      mapM_ (\w -> assertBool w (w `elem` ss)) ["[sound]", "[louder]", "[quieter]", "[typing]", "[back]", "Settings", "Effects 10/10"]
      assertBool "scaled to fit" (menuGroupScale sc.sceneOverlay > 0)
      -- the bar fills in tenths: no fill at 0
      let quiet = iterate (typeWord "quieter") settingsPage !! 10
      assertBool "step shown" ("Effects 0/10" `elem` strings (sceneAt 1.5 quiet).sceneOverlay)
  ]
