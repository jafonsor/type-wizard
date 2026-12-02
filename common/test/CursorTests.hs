-- | The Cursor (game-improvements spec section 4): the start-time record the
-- step makes and clears, and the brackets 'buildScene' evaluates from it.
-- Rounds are hand-made (seed 1, injected word list), no spawns, so the
-- Enemies are exactly the ones given; the world is the shipped default.
module CursorTests (cursorTests) where

import Data.List (findIndex)
import Renderer
import Test.HUnit hiding (Node)

import Game.Layout
import Game.Save (emptySave)
import Game.Scene
import Game.Settings (Settings (..))
import Game.State
import ScoringTests (scoredRound)
import StateTests (testWords, quietStages, tinyCfg)
import TypingTests (enemyAt)

cfg :: Settings
cfg = tinyCfg { stagePaces = quietStages, maxTickDt = 5, stageSpeeds = replicate 18 1, startingLives = 1 }

-- | The record of a Focus on an Enemy that began at a time, under 'cfg'.
record :: Int -> Double -> CursorAnim
record i t = CursorAnim i t cfg.cursorSnapTime cfg.cursorSnapScale cfg.cursorPulseAmount cfg.cursorPulsePeriod

-- | A Round with these Enemies and its first Tick at 10.
roundOf :: [Enemy] -> GameState
roundOf es = step cfg testWords (Tick 10) (scoredRound cfg emptySave es)

two :: [Enemy]
two = [enemyAt 0 (6, 0) "cat", enemyAt 1 (0, 9) "dog"]

press :: Input -> GameState -> GameState
press = step cfg testWords

typeKeys :: String -> GameState -> GameState
typeKeys ks st = foldl' (flip (press . Key)) st ks

tickTo :: Double -> GameState -> GameState
tickTo t = press (Tick t)

scene :: Double -> GameState -> Scene
scene t = buildScene cfg (Frame (Viewport 1600 900 (16 / 9)) t)

-- | The Cursor nodes: the thin Squares (a side of 'cursorThickness') among the
-- Squares after the last Word Text; a dying Enemy's square is not thin.
cursorOf :: Scene -> [Node]
cursorOf sc = case findIndex isText (reverse sc.sceneWorld) of
  Just i -> filter thin (takeWhile isSquare (drop (length sc.sceneWorld - i) sc.sceneWorld))
  Nothing -> []
  where
    isText (Text {}) = True
    isText _ = False
    isSquare (Square {}) = True
    isSquare _ = False
    thin (Square (Transform _ _ (V2 w h)) _) = near w (realToFrac cursorThickness) || near h (realToFrac cursorThickness)
    thin _ = False

-- | The six Squares as (x, y, w, h, colour).
parts :: [Node] -> [(Float, Float, Float, Float, Colour)]
parts ns = [ (x, y, w, h, c) | Square (Transform (V2 x y) _ (V2 w h)) c <- ns ]

near :: Float -> Float -> Bool
near a b = abs (a - b) < 1e-4

-- | The x of the bar centres (the tall parts): (left, right).
barXs :: [Node] -> (Float, Float)
barXs ns = case [ x | (x, _, w, h, _) <- parts ns, h > w ] of
  [l, r] -> (min l r, max l r)
  other -> error ("bars: " <> show other)

cursorTests :: Test
cursorTests = TestLabel "cursor" $ TestList [recordRows, sceneRows]

recordRows :: Test
recordRows = TestLabel "record" $ TestList
  [ "no Focus, no record" ~: (roundOf two).cursor @?= Nothing

  , "the first Focus creates a record with the Enemy's id and the time Focus began (lastTime)" ~: do
      let st = typeKeys "c" (roundOf two)
      st.cursor @?= Just (record 0 10)

  , "more letters do not restart it" ~: do
      let st = tickTo 11 (typeKeys "c" (roundOf two))
      (typeKeys "a" st).cursor @?= Just (record 0 10)

  , "a Typo and the Lock do not restart it, and the correct letter after does not either" ~: do
      let st = tickTo 11 (typeKeys "c" (roundOf two))
          typo = typeKeys "x" st
      typo.focus @?= Locked 0 1
      typo.cursor @?= Just (record 0 10)
      (typeKeys "a" typo).cursor @?= Just (record 0 10)

  , "repeated wrong letters while Locked keep the record" ~: do
      let st = tickTo 12 (typeKeys "c" (roundOf two))
      (typeKeys "xx" st).cursor @?= Just (record 0 10)

  , "a Focus on a different Enemy replaces it (with the new id and time)" ~: do
      let st = tickTo 11 (typeKeys "c" (roundOf two))
          other = step cfg testWords Tab st
          again = typeKeys "d" (tickTo 12 other)
      again.focus @?= Focused 1 1
      again.cursor @?= Just (record 1 12)

  , "Tab clears it (Tab ends Focus, it does not move it)" ~: do
      let st = tickTo 11 (typeKeys "c" (roundOf two))
      (step cfg testWords Tab st).cursor @?= Nothing

  , "a Kill clears it" ~: do
      let st = typeKeys "cat" (tickTo 11 (typeKeys "c" (roundOf two)))
      st.focus @?= NoFocus
      st.cursor @?= Nothing

  , "Round end clears it" ~: do
      let st = typeKeys "c" (roundOf two)
          over = step cfg testWords (Tick 10.5) st { enemies = st.enemies <> [enemyAt 2 (0.5, 0) "pig"] }
      over.phase @?= Over
      over.cursor @?= Nothing

  , "the first letter after a Tab starts a fresh record, even on the same Enemy" ~: do
      let st = tickTo 11 (typeKeys "c" (roundOf two))
          again = typeKeys "c" (tickTo 13 (step cfg testWords Tab st))
      again.cursor @?= Just (record 0 13)

  , "Ticks and a moving Enemy leave the record alone" ~: do
      let st = typeKeys "c" (roundOf two)
      (tickTo 10.4 st).cursor @?= st.cursor
  ]

-- | The scene at time t of a Round Focused at 10.
sceneRows :: Test
sceneRows = TestLabel "scene" $ TestList
  [ "no Focus: no Cursor nodes (the world ends with the Words)" ~: do
      cursorOf (scene 10.2 (roundOf two)) @?= []
      length (parts (cursorOf (scene 10.2 (typeKeys "c" (roundOf two))))) @?= 6

  , "two brackets of three Squares: a bar and two arms each, arms pointing at the Enemy" ~: do
      let ns = parts (cursorOf (scene 100 focused))
          bars = [ p | p@(_, _, w, h, _) <- ns, h > w ]
          arms = [ p | p@(_, _, w, h, _) <- ns, w > h ]
      length bars @?= 2
      length arms @?= 4
      -- sizes
      sequence_ [ assertBool "bar size" (near w (realToFrac cursorThickness) && near h (realToFrac cursorBarHeight)) | (_, _, w, h, _) <- bars ]
      sequence_ [ assertBool "arm size" (near w (realToFrac cursorArmLength) && near h (realToFrac cursorThickness)) | (_, _, w, h, _) <- arms ]
      -- the left bracket's arms lie to the right of its bar's centre, the right's to the left
      let (lx, rx) = barXs (cursorOf (scene 100 focused))
      sequence_ [ assertBool "left arm points in" (if x < 6 then x > lx else x < rx) | (x, _, _, _, _) <- arms ]
      -- arms sit at the bar's top and bottom ends
      sequence_ [ assertBool "arm at an end" (near (abs y) (realToFrac cursorBarHeight / 2 - realToFrac cursorThickness / 2)) | (_, y, _, _, _) <- arms ]

  , "gap at the start is cursorSnapScale times rest" ~: do
      let (l, r) = barXs (cursorOf (scene 10 focused))
      assertBool "right" (near (r - 6) (realToFrac (cfg.cursorSnapScale * cursorRestHalfGap)))
      assertBool "left" (near (6 - l) (realToFrac (cfg.cursorSnapScale * cursorRestHalfGap)))

  , "at cursorSnapTime the gap is exactly rest: continuous into the pulse" ~: do
      let (l, r) = barXs (cursorOf (scene (10 + cfg.cursorSnapTime) focused))
      assertBool "right" (near (r - 6) (realToFrac cursorRestHalfGap))
      assertBool "left" (near (6 - l) (realToFrac cursorRestHalfGap))

  , "the snap is a quadratic ease-out: halfway in time is 3/4 of the way closed" ~: do
      let (_, r) = barXs (cursorOf (scene (10 + cfg.cursorSnapTime / 2) focused))
          want = cursorRestHalfGap * (cfg.cursorSnapScale + (1 - cfg.cursorSnapScale) * 0.75)
      assertBool "gap" (near (r - 6) (realToFrac want))

  , "the pulse peaks at rest * (1 + amount) a quarter period after the snap and dips at three quarters" ~: do
      let gapAt dt = let (_, r) = barXs (cursorOf (scene (10 + cfg.cursorSnapTime + dt) focused)) in r - 6
      assertBool "peak" (near (gapAt (cfg.cursorPulsePeriod / 4)) (realToFrac (cursorRestHalfGap * (1 + cfg.cursorPulseAmount))))
      assertBool "dip" (near (gapAt (3 * cfg.cursorPulsePeriod / 4)) (realToFrac (cursorRestHalfGap * (1 - cfg.cursorPulseAmount))))
      assertBool "back to rest" (near (gapAt cfg.cursorPulsePeriod) (realToFrac cursorRestHalfGap))

  , "only the gap scales: bar and arm sizes are the same at the start (spread) and at rest" ~: do
      let sizes t = [ (w, h) | (_, _, w, h, _) <- parts (cursorOf (scene t focused)) ]
      sizes 10 @?= sizes 100
      assertBool "bars tall, arms long" (all (\(w, h) -> (near w (realToFrac cursorThickness) && near h (realToFrac cursorBarHeight)) || (near w (realToFrac cursorArmLength) && near h (realToFrac cursorThickness))) (sizes 10))

  , "the brackets follow the Enemy: moving it moves them, vertically centred on it" ~: do
      let moved = focused { enemies = [ e { enemyPos = Vec2 (-4) 3 } | e <- take 1 focused.enemies ] <> drop 1 focused.enemies }
          ns = parts (cursorOf (scene 100 moved))
          (l, r) = barXs (cursorOf (scene 100 moved))
      assertBool "centre x" (near ((l + r) / 2) (-4))
      assertBool "bar y" (and [ near y 3 | (_, y, w, h, _) <- ns, h > w ])

  , "typed colour while Focused, Lock colour while Locked, typed again after the correct letter" ~: do
      let colours st = [ c | (_, _, _, _, c) <- parts (cursorOf (scene 100 st)) ]
          typed = hexColour cfg.letterTypedColour
          lock = hexColour cfg.letterLockColour
          locked = typeKeys "x" focused
      colours focused @?= replicate 6 typed
      colours locked @?= replicate 6 lock
      colours (typeKeys "a" locked) @?= replicate 6 typed
      assertBool "the two colours differ" (typed /= lock)

  , "drawn after every Word and before the kill nodes" ~: do
      let st = typeKeys "c" (roundOf two)
          killed = typeKeys "cat" st
          ws = (scene 100 st).sceneWorld
          lastText = maximum [ i | (i, Text {}) <- zip [0 :: Int ..] ws ]
      -- the six Cursor Squares are the last six nodes while no Kill is in flight
      drop (lastText + 1) ws @?= cursorOf (scene 100 st)
      length (cursorOf (scene 100 st)) @?= 6
      -- a Kill in flight: the Focus is gone, so no Cursor, and the dying square comes after the Words
      cursorOf (scene 10 killed) @?= []

  , "a Cursor drawn with a Kill of another Enemy in flight still comes before the kill nodes" ~: do
      let st = typeKeys "cat" (roundOf two)
          again = typeKeys "d" (tickTo 10.01 st)
          ws = (scene 10.02 again).sceneWorld
          lastText = maximum [ i | (i, Text {}) <- zip [0 :: Int ..] ws ]
          afterWords = drop (lastText + 1) ws
      length st.killAnims @?= 1
      length again.killAnims @?= 1
      assertBool "the first six after the Words are the Cursor" (take 6 afterWords == take 6 (cursorOf (scene 10.02 again)) && length (cursorOf (scene 10.02 again)) == 6)
      assertBool "the kill nodes follow" (length afterWords > 6)

  , "the brackets end above the top of the Focused Word's text at every moment of the snap-in and pulse" ~: do
      let steps = ceiling ((cfg.cursorSnapTime + cfg.cursorPulsePeriod) / 0.01) :: Int
          times = map (\i -> 10 + 0.01 * fromIntegral i) ([0 .. steps] :: [Int])
      sequence_
        [ do
            let sc = scene t focused
                bottoms = [ y - h / 2 | (_, y, _, h, _) <- parts (cursorOf sc) ]
            case [ y + h / 2 | Text (Transform (V2 _ y) _ _) _ h cs <- sc.sceneWorld, map fst cs == "cat" ] of
              [textTop] -> do
                length bottoms @?= 6
                assertBool ("at " <> show t <> " the brackets reach " <> show (minimum bottoms) <> ", the text's top is " <> show textTop)
                  (all (> textTop + 1e-4) bottoms)
              other -> assertFailure ("one Focused Word expected: " <> show other)
        | t <- times ]

  , "none for a dying Enemy (the Kill draws its square without brackets)" ~: do
      let killed = typeKeys "cat" (typeKeys "c" (roundOf two))
      length killed.killAnims @?= 1
      cursorOf (scene 10 killed) @?= []
      -- the dying square is the last node before the Shot, a plain Enemy-sized square
      assertBool "an Enemy-sized square is drawn" (any (\(_, _, w, h, _) -> near w (realToFrac enemySize) && near h (realToFrac enemySize)) (parts (scene 10 killed).sceneWorld))
  ]
  where
    focused = typeKeys "c" (roundOf two)
