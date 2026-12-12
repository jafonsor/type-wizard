-- | Visible Words (calmer-view spec section 3, ADR 0003): only a Word with some
-- of its text on screen can take the Focus. Rounds are hand-made (seed 1,
-- injected word list). Unless a row says otherwise the view is 40 by 20 (world
-- height 20, aspect 2) around the Camera, so its edges are 20 to each side and
-- 10 above and below.
--
-- A Word's text is 0.54 wide per letter and 0.9 high, centred 1.25 below its
-- Enemy: it reaches from 1.7 to 0.8 below the Enemy's centre, and "cat" 0.81
-- to each side. So "cat" shows on the right while its Enemy's x is under 20.81,
-- and above while its Enemy's y is under 11.7; below, while y is over -9.2.
module VisibilityTests (visibilityTests) where

import Data.Text qualified as T
import Renderer
import Renderer.Internal (glyphAspect)
import Test.HUnit hiding (Node)

import Game.Save (emptySave)
import Game.Scene
import Game.Settings (Settings (..))
import Game.State
import ScoringTests (scoredRound)
import StateTests (testWords, quietStages, tinyCfg)
import TypingTests (enemyAt)

-- | No spawns after the hand-made Enemies, slow Enemies (1 unit/s), long Ticks
-- allowed; the world height, the inset and the time constant pinned, and no
-- follow, so that the Camera targets are round numbers.
cfg :: Settings
cfg = tinyCfg
  { worldHeight = 20, cameraInset = 2, cameraTimeConstant = 0.25, cameraFollow = 0
  , stagePaces = quietStages, maxTickDt = 5, stageSpeeds = replicate 18 1 }

-- | A Round holding these Enemies at aspect 2, before its first Tick.
unticked :: [Enemy] -> GameState
unticked es = step cfg testWords (Aspect 2) (scoredRound cfg emptySave es)

-- | The same with its first Tick at 10 (nothing moves in it).
roundOf :: [Enemy] -> GameState
roundOf = tickTo 10 . unticked

press :: Input -> GameState -> GameState
press = step cfg testWords

typeKeys :: String -> GameState -> GameState
typeKeys cs st = foldl' (flip (press . Key)) st cs

tickTo :: Double -> GameState -> GameState
tickTo t = press (Tick t)

-- | The Focus after the letter 'c' with one "cat" Enemy at this point.
focusAt :: (Double, Double) -> Focus
focusAt p = (typeKeys "c" (roundOf [enemyAt 0 p "cat"])).focus

-- | That 'c' gives the "cat" Enemy at this point the Focus ('shown'), or leaves
-- the whole state as it was ('hidden').
shown, hidden :: String -> (Double, Double) -> Assertion
shown what p = assertEqual (what <> " " <> show p <> ": Visible") (Focused 0 1) (focusAt p)
hidden what p = do
  let st = roundOf [enemyAt 0 p "cat"]
  assertEqual (what <> " " <> show p <> ": hidden") st (typeKeys "c" st)

-- | The Camera's centre as a pair.
centre :: GameState -> (Double, Double)
centre st = let Vec2 x y = cameraNow st in (x, y)

visibilityTests :: Test
visibilityTests = TestLabel "visible words" $ TestList
  [edgeRows, choiceRows, ignoredRows, keptRows, cameraRows, spawnRows]

edgeRows :: Test
edgeRows = TestLabel "edges" $ TestList
  [ "a Word wholly on screen takes the Focus, up to each edge" ~: do
      shown "centre" (5, 3)
      shown "inside the right edge" (19.25, 0)
      shown "inside the left edge" (-19.25, 0)
      shown "inside the top edge" (0, 10.8)
      shown "inside the bottom edge" (0, -8.2)

  , "a Word partly on screen takes the Focus: half of it, or a thousandth of a unit, past each edge" ~: do
      shown "right, half" (20, 0)
      shown "right, a sliver" (20.749, 0)
      shown "left, half" (-20, 0)
      shown "left, a sliver" (-20.749, 0)
      shown "top, half" (0, 11.3)
      shown "top, a sliver" (0, 11.799)
      shown "bottom, half" (0, -8.7)
      shown "bottom, a sliver" (0, -9.199)

  , "a Word that only touches an edge from outside is hidden" ~: do
      hidden "right" (20.75, 0)
      hidden "left" (-20.75, 0)
      hidden "top" (0, 11.8)
      hidden "bottom" (0, -9.2)
      hidden "corner" (20.75, 11.8)

  , "a Word off screen is hidden, past each edge" ~: do
      hidden "right" (25, 0)
      hidden "left" (-25, 0)
      hidden "top" (0, 15)
      hidden "bottom" (0, -15)

  , "it must overlap on both axes: past one edge it is hidden however well it lines up on the other" ~: do
      hidden "level with the view, past the right" (30, 5)
      hidden "x partly inside, y above" (20.5, 12)
      hidden "y partly inside, x past" (21, 11.5)
      shown "partly inside on both: a corner" (20.5, 11.5)

  , "the Word decides, not the Enemy: its square on screen with the Word below the edge is hidden" ~:
      hidden "centre inside the view" (0, -9.9)

  , "the Word decides, not the Enemy: an Enemy wholly above the screen whose Word reaches into it" ~:
      shown "square from 10.7 to 11.7" (0, 11.2)

  , "a longer Word reaches further: at x = 21.9 \"elephant\" shows and \"cat\" does not" ~: do
      (typeKeys "e" (roundOf [enemyAt 0 (21.9, 0) "elephant"])).focus @?= Focused 0 1
      hidden "cat" (21.9, 0)

  , "the screen is the world height in force: the same Word shows at height 30 and not at 20" ~: do
      let tall = cfg { worldHeight = 30 }
          st = step tall testWords (Tick 10) (step tall testWords (Aspect 2) (scoredRound tall emptySave [enemyAt 0 (25, 14) "cat"]))
      (step tall testWords (Key 'c') st).focus @?= Focused 0 1
      -- the height handed in with the key is the one that counts
      (step cfg testWords (Key 'c') st).focus @?= NoFocus
      hidden "height 20" (25, 14)

  , "the screen has the latest aspect: a wider view reveals the Word, a narrower one hides it" ~: do
      let st = roundOf [enemyAt 0 (25, 0) "cat"]
          wide = press (Aspect 3) st
      typeKeys "c" st @?= st
      (typeKeys "c" wide).focus @?= Focused 0 1
      let narrow = press (Aspect 2) wide
      typeKeys "c" narrow @?= narrow

  , "the HUD and the page's controls hide nothing: a Word under the Points line takes the Focus" ~:
      -- the HUD's right-hand lines end 0.6 from the top-right corner
      shown "under the HUD" (17, 10.4)

  , "before the first Tick of a Round the screen is centred on the Player" ~: do
      let st = unticked [enemyAt 0 (20.5, 0) "cat", enemyAt 1 (-25, 0) "dog"]
      st.lastTime @?= Nothing
      (typeKeys "c" st).focus @?= Focused 0 1
      typeKeys "d" st @?= st

  , "what buildScene draws and what can take the Focus agree, edge by edge" ~:
      sequence_
        [ do
            let st = roundOf [enemyAt 0 p "cat"]
            assertEqual (show p) (onScreen (sceneAt 10 st)) ((typeKeys "c" st).focus == Focused 0 1)
        | x <- [-22, -20.9, -20.7, -3, 0, 20.7, 20.9, 22]
        , y <- [-11, -9.3, -9.1, 0, 11.6, 11.8, 13]
        , let p = (x, y) ]
  ]

choiceRows :: Test
choiceRows = TestLabel "choice" $ TestList
  [ "a nearer hidden match loses to a farther Visible one" ~: do
      -- 11 away below, its Word off screen; 19 away to the side, on screen
      let st = roundOf [enemyAt 0 (0, -11) "cab", enemyAt 1 (19, 0) "cow"]
      (typeKeys "c" st).focus @?= Focused 1 1

  , "among Visible matches the closest still wins, hidden ones left out" ~: do
      let st = roundOf [enemyAt 0 (0, -11) "cab", enemyAt 1 (19, 0) "cow", enemyAt 2 (15, 0) "cub", enemyAt 3 (30, 0) "cap"]
      (typeKeys "c" st).focus @?= Focused 2 1

  , "a tie goes to the earlier spawn among the Visible: an earlier hidden one at the same distance does not take it" ~: do
      let st = roundOf [enemyAt 0 (0, -11) "cab", enemyAt 1 (11, 0) "cow", enemyAt 2 (-11, 0) "cub"]
      (typeKeys "c" st).focus @?= Focused 1 1

  , "a hidden Word's first letter is ignored, and the next letter starts afresh on a Visible Word" ~: do
      let st = roundOf [enemyAt 0 (30, 0) "dog", enemyAt 1 (5, 0) "cat"]
      typeKeys "d" st @?= st
      (typeKeys "dc" st).focus @?= Focused 1 1
  ]

ignoredRows :: Test
ignoredRows = TestLabel "ignored" $ TestList
  [ "a letter that matches only hidden Words changes nothing: no Keystroke, no Typo, Streak and Accuracy untouched" ~: do
      let start = tickTo 10 (step cfg testWords (Aspect 2)
                    (scoredRound cfg emptySave [enemyAt 0 (30, 0) "dog", enemyAt 1 (0, -15) "den"]) { streak = 7 })
          st = typeKeys "dddqd" start
      st @?= start
      (st.correctKeys, st.wrongKeys, st.typos, st.streak, accuracy st, st.firstKeyAt) @?= (0, 0, 0, 7, 100, Nothing)

  , "after some typing, a hidden-only letter still changes no counter, the Camera or the Cursor" ~: do
      let st0 = roundOf [enemyAt 0 (5, 0) "cat", enemyAt 1 (30, 0) "dog", enemyAt 2 (6, 0) "pig"]
          typed = typeKeys "cx" st0
          done = press Tab typed
      accuracy done @?= 50
      typeKeys "d" done @?= done
      -- and the next Visible Word is taken as usual
      (typeKeys "dp" done).focus @?= Focused 2 1

  , "the WPM clock does not start on an ignored letter" ~: do
      let st = typeKeys "d" ((roundOf [enemyAt 0 (30, 0) "dog"]) { roundTime = 5 })
      st.firstKeyAt @?= Nothing
  ]

keptRows :: Test
keptRows = TestLabel "kept" $ TestList
  [ "Focus lasts when the Word leaves the screen: letters advance, a Typo locks, and the last one Kills" ~: do
      gone.focus @?= Focused 0 1
      assertBool "off screen" (not (any (wordVisible gone) gone.enemies))
      (tickTo 11 gone).focus @?= Focused 0 1
      (typeKeys "a" gone).focus @?= Focused 0 2
      (typeKeys "x" gone).focus @?= Locked 0 1
      (typeKeys "xat" gone).kills @?= 1

  , "Tab ends it, and then the hidden Word cannot take the Focus again" ~: do
      let tabbed = press Tab gone
      tabbed.focus @?= NoFocus
      typeKeys "c" tabbed @?= tabbed
  ]
  where
    -- Focus taken in a wide view, which then narrows to 10 by 20
    gone = press (Aspect 0.5) (typeKeys "c" (press (Aspect 3) (roundOf [enemyAt 0 (25, 0) "cat"])))

-- | "cat" cut by the right edge: Focusing it pans to x = 3.25.
cat :: Enemy
cat = enemyAt 0 (20.5, 0) "cat"

-- | "pig" cut by the left edge, on screen while the Camera's x is under 1.25.
pig :: Enemy
pig = enemyAt 2 (-19.5, 0) "pig"

-- | "dog" past the right edge, on screen once the Camera's x is over 2.25.
dog :: Enemy
dog = enemyAt 1 (23, 0) "dog"

-- | The Camera at x = 3.25 with nothing Focused: "cat" was Focused at 10 and
-- the Tab at 12 has just started the way back. The Enemies stand still.
panned :: [Enemy] -> GameState
panned es = press Tab (stillTick 12 (typeKeys "c" (roundOf (cat : es))))

-- | A Tick that moves the Camera's clock and leaves the Enemies where they are.
stillTick :: Double -> GameState -> GameState
stillTick t st = (tickTo t st) { enemies = st.enemies }

cameraRows :: Test
cameraRows = TestLabel "camera" $ TestList
  [ "a Word past the view around the Player takes the Focus while the Camera is panned towards it" ~: do
      typeKeys "d" (roundOf [cat, dog]) @?= roundOf [cat, dog]
      let st = panned [dog]
      assertBool (show (centre st)) (abs (fst (centre st) - 3.25) < 0.01)
      -- the Camera is heading back to the Player: where it is counts, not where it goes
      st.camera.caTarget @?= Vec2 0 0
      (typeKeys "d" st).focus @?= Focused 1 1

  , "mid-slide, on the way back: shown while the centre is still far enough out, hidden once it is nearly back" ~: do
      let early = tickTo 12.05 (panned [dog]) -- the centre is about 2.66, the Enemy at 22.95
          late = tickTo 12.15 (panned [dog]) -- about 1.78, the Enemy at 22.85
      assertBool (show (centre early)) (fst (centre early) > 2.4)
      assertBool (show (centre late)) (fst (centre late) < 1.9)
      (typeKeys "d" early).focus @?= Focused 1 1
      typeKeys "d" late @?= late

  , "mid-slide, on the way out: hidden while the centre is short, shown once it is far enough" ~: do
      -- a Kill ("cat") leaves the Camera where the last frame had it
      let focused = typeKeys "c" (roundOf [cat, enemyAt 1 (23, 0) "dog"])
          short = typeKeys "at" (tickTo 10.1 focused) -- about 1.07
          far = typeKeys "at" (tickTo 10.4 focused) -- about 2.59
      short.kills @?= 1
      assertBool (show (centre short)) (fst (centre short) < 1.2)
      assertBool (show (centre far)) (fst (centre far) > 2.5)
      typeKeys "d" short @?= short { soundOut = [] } -- the key empties the last input's sounds
      (typeKeys "d" far).focus @?= Focused 1 1

  , "a Word in the view around the Player is hidden while the Camera is panned away from it" ~: do
      (typeKeys "p" (roundOf [cat, pig])).focus @?= Focused 2 1
      let away = panned [pig]
      typeKeys "p" away @?= away
      -- and takes the Focus again once the Camera is back
      (typeKeys "p" (tickTo 12.5 away)).focus @?= Focused 2 1

  , "the Camera's height counts too: a Word above the view takes the Focus while the Camera is panned up" ~: do
      -- "ant" is cut by the top edge and pans to y = 2.2; "bee" shows from 0.7
      let st0 = roundOf [enemyAt 0 (0, 11) "ant", enemyAt 1 (0, 12.5) "bee"]
          up = press Tab (stillTick 12 (typeKeys "a" st0))
      typeKeys "b" st0 @?= st0
      assertBool (show (centre up)) (abs (snd (centre up) - 2.2) < 0.01)
      (typeKeys "b" up).focus @?= Focused 1 1
      let back = stillTick 13 up
      typeKeys "b" back @?= back

  , "the screen is the last frame drawn: at every frame of a slide out and back, a letter takes the Focus exactly when that frame's Camera shows the Word" ~: do
      -- the page draws the state it has at Frame.time and then applies the Tick
      -- of that time, before any later key
      let still = cfg { stageSpeeds = replicate 18 0 }
          input i = step still testWords i
          frames st (t : ts) =
            let drawn = sceneAt t st
                after = input (Tick t) st
            in (drawn, after) : frames after ts
          frames _ [] = []
          check name probe (drawn, after) = do
            let want = onScreen' probe after drawn
                typed = input (Key (T.head probe.enemyWord)) after
                got = focusInfo typed.focus == Just (probe.enemyId, 1)
            assertEqual (name <> " at " <> show after.lastTime) want got
            pure want
          -- "cat" is Focused on the way out, so each probe there Tabs first
          st0 = step still testWords (Tick 10) (step still testWords (Aspect 2) (scoredRound still emptySave [cat, dog]))
          slid = input (Key 'c') st0
          out = frames slid [ 10 + 0.01 * i | i <- [1 .. 100] ]
          -- Tab between two frames: the next key still sees the last frame
          tabbed = input Tab (snd (last out))
          home = frames tabbed [ 11 + 0.01 * i | i <- [1 .. 100] ]
      seenOut <- mapM (check "out" dog . fmap (input Tab)) out
      seenHome <- mapM (check "home" dog) home
      assertBool "hidden, then shown, on the way out" (not (and (take 1 seenOut)) && last seenOut)
      assertBool "shown, then hidden, on the way back" (and (take 1 seenHome) && not (last seenHome))

  , "a retarget between two frames does not move the screen the next letter sees" ~: do
      let st = tickTo 10.4 (typeKeys "c" (roundOf [cat, dog]))
          before = centre st
      centre (typeKeys "at" st) @?= before
      centre (press Tab st) @?= before
  ]

spawnRows :: Test
spawnRows = TestLabel "new Enemy" $ TestList
  [ "an Enemy is hidden when it spawns, even where it touches the screen's edge (no follow), and takes the Focus once it has walked in" ~:
      sequence_
        [ do
            let c = tinyCfg { cameraFollow = follow, stageSpeeds = replicate 18 5, maxTickDt = 0.1 }
                st = step c testWords (Tick 100) (step c testWords (Start seed emptySave) (step c testWords (Aspect a) initialState))
            case st.enemies of
              [e] -> do
                let key = Key (T.head e.enemyWord)
                    row = show (follow, a, seed, e)
                assertEqual ("ignored " <> row) st (step c testWords key st)
                -- 12 s later (60 units at this speed) it has arrived
                let later = foldl' (\s i -> step c testWords (Tick (100 + 0.1 * i)) s) st { sinceSpawn = -1000 } [1 .. 120]
                assertEqual ("taken " <> row) (Focused e.enemyId 1) (step c testWords key later).focus
              es -> assertFailure ("one Enemy, got " <> show (length es))
        | follow <- [0, 0.1, 0.6], a <- [0.46, 1, 16 / 9, 32 / 9], seed <- [1 .. 60] ]
  ]

-- | The Scene of a state at a frame time, at aspect 2.
sceneAt :: Double -> GameState -> Scene
sceneAt t = buildScene cfg (Frame (Viewport 1800 900 2) t)

-- | Whether the Scene draws some of its only Word inside its Camera's view: read
-- from the Text node alone, with the renderer's numbers (a glyph cell is
-- 'glyphAspect' of the height wide).
onScreen :: Scene -> Bool
onScreen sc = case [ w | w@(Text {}) <- sc.sceneWorld ] of
  [w] -> textShows sc.sceneCamera w
  ws -> error ("one Word expected: " <> show ws)

-- | The same for the Word of one Enemy among several, at its place in the state
-- (an Enemy stands still in the rows that use this).
onScreen' :: Enemy -> GameState -> Scene -> Bool
onScreen' probe st sc =
  case [ w | w@(Text _ _ _ cs) <- sc.sceneWorld, map fst cs == T.unpack probe.enemyWord ] of
    [w] | probe `elem` st.enemies -> textShows sc.sceneCamera w
    _ -> error "the probe's Word is not drawn"

textShows :: Camera -> Node -> Bool
textShows (Camera (V2 cx cy) h _) (Text (Transform (V2 x y) _ _) _ th cs) =
  -- at aspect 2 the view reaches h to each side
  abs (x - cx) < h + th * glyphAspect * fromIntegral (length cs) / 2 && abs (y - cy) < h / 2 + th / 2
textShows _ _ = False
