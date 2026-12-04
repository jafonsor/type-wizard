-- | Capitals (spec section 5): every Word of a Mini-boss starts with a capital
-- and case must match, a capital and its lowercase are one start letter, the
-- red "HOLD SHIFT FOR CAPITALS" line and the "CAPS LOCK IS ON" line.
module CapitalsTests (capitalsTests) where

import Data.Char (isAsciiLower, isAsciiUpper)
import Data.List (nub)
import Data.Text (Text)
import Data.Text qualified as T
import Renderer
import System.Random.SplitMix (mkSMGen)
import Test.HUnit hiding (Node)

import Game.Save (emptySave)
import Game.Scene (buildScene)
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import Game.Words (Words, drawWord, fullBag, mkWords, startLetter)
import MiniBossTests (firstMini, miniCfg, miniOf, roundOf)
import StateTests (handPlaced)

cfg :: Settings
cfg = defaultSettings { startingLives = 100, gracePeriod = 10, maxTickDt = 60, stageSpeeds = replicate 18 0.001, stagePaces = replicate 18 0.001, stageMinis = replicate 18 0 }

-- | The list: letters a to d, three of each at 3 letters.
list :: Words
list = mkWords (concat [ [ T.pack [c, 'x', 'x'], T.pack [c, 'y', 'y'], T.pack [c, 'z', 'z'] ] | c <- ['a' .. 'd'] ])

-- | A Round holding these Enemies (in the view), at its first Tick.
roundWith :: [Enemy] -> GameState
roundWith es = step cfg list (Tick 100) (handPlaced es (step cfg list (Start 1 emptySave) initialState))

at :: Int -> (Double, Double) -> Text -> Enemy
at i (x, y) w = plainEnemy i (Vec2 x y) w 1

press :: String -> GameState -> GameState
press cs st = foldl' (flip (step cfg list . Key)) st cs

tally :: GameState -> (Int, Int, Int)
tally st = (st.correctKeys, st.wrongKeys, st.typos)

-- | The overlay's text lines in a frame at time t.
lines' :: Double -> GameState -> [String]
lines' t st = [ map fst cs | Text _ _ _ cs <- (buildScene cfg (Frame (Viewport 800 450 (16 / 9)) t) st).sceneOverlay ]

capsLines :: Double -> GameState -> [String]
capsLines t st = [ l | l <- lines' t st, l `elem` ["HOLD SHIFT FOR CAPITALS", "CAPS LOCK IS ON"] ]

capitalsTests :: Test
capitalsTests = TestLabel "capitals" $ TestList [wordRows, caseRows, startRows, lineRows]

wordRows :: Test
wordRows = TestLabel "words" $ TestList
  [ "every Word of a Mini-boss starts with a capital and the rest are lowercase, in every Stage" ~: do
      let ws seed = concatMap shownWords [ e | s <- take 1 [ firstMini miniCfg { startingStage = k } seed | k <- [1, 6, 18] ], e <- [miniOf s] ]
          okWord w = T.length w > 1 && isAsciiUpper (T.head w) && T.all isAsciiLower (T.tail w)
      mapM_ (\seed -> assertBool ("a capital then lowercase: " <> show (ws seed)) (all okWord (ws seed))) [1 .. 6]

  , "the Words of ordinary Enemies stay lowercase" ~: do
      let st = last (roundOf miniCfg { stageMinis = replicate 18 0 } 3 0.5 60)
      assertBool "some Enemies" (not (null st.enemies))
      assertBool "all lowercase" (all (T.all isAsciiLower . (.enemyWord)) st.enemies)
  ]

caseRows :: Test
caseRows = TestLabel "case" $ TestList
  [ "with nothing Focused a lowercase letter does not start a capital Word, and the capital does" ~: do
      let st = roundWith [at 0 (8, 0) "Axx"]
      (press "a" st).focus @?= NoFocus
      tally (press "a" st) @?= (0, 0, 0)
      (press "A" st).focus @?= Focused 0 1
      tally (press "A" st) @?= (1, 0, 0)

  , "with nothing Focused a capital does not start a lowercase Word" ~: do
      let st = roundWith [at 0 (8, 0) "axx"]
      (press "A" st).focus @?= NoFocus
      tally (press "A" st) @?= (0, 0, 0)

  , "when Focused the wrong case is a Typo, and the right case goes on" ~: do
      let st = roundWith [at 0 (8, 0) "Axx"]
      tally (press "AX" st) @?= (1, 1, 1)
      (press "AX" st).focus @?= Locked 0 1
      tally (press "Axx" st) @?= (3, 0, 0)
      (press "Axx" st).kills @?= 1
      let lower = roundWith [at 0 (8, 0) "axx"]
      tally (press "aX" lower) @?= (1, 1, 1)

  , "the capitals are Keystrokes when they are right" ~: do
      let st = roundWith [at 0 (8, 0) "Axx", at 1 (0, 10) "bxx"]
      (press "B" st).focus @?= NoFocus
      (press "b" st).focus @?= Focused 1 1
      (press "A" st).focus @?= Focused 0 1

  , "a press that is no letter changes nothing" ~: do
      let st = roundWith [at 0 (8, 0) "Axx"]
      mapM_ (\c -> step cfg list (Key c) st @?= st) ['1', ' ', '-', '\n']
  ]

startRows :: Test
startRows = TestLabel "start letters" $ TestList
  [ "a capital and its lowercase are one start letter" ~: do
      startLetter "Axx" @?= Just 'a'
      startLetter "axx" @?= Just 'a'
      startLetter "" @?= Nothing

  , "a carried capital Word uses the lowercase letter: two of them close the letter to a drawn Word" ~: do
      let ws = mkWords ["axx", "ayy", "bxx"]
          draws carried = [ w | s <- [1 .. 20], Just (w, _, _) <- [drawWord ws 3 carried fullBag (mkSMGen s)] ]
      nub (draws ["Aqq", "Arr"]) @?= ["bxx"]

  , "a carried capital Word is the same Word as its lowercase: it is never drawn again" ~: do
      let ws = mkWords ["axx", "ayy"]
          draws carried = [ w | s <- [1 .. 20], Just (w, _, _) <- [drawWord ws 3 carried fullBag (mkSMGen s)] ]
      nub (draws ["Axx"]) @?= ["ayy"]
  ]

lineRows :: Test
lineRows = TestLabel "red lines" $ TestList
  [ "a lowercase letter that matches nothing while its capital starts a Visible Word shows the line for 2 s" ~: do
      let st = press "a" (roundWith [at 0 (8, 0) "Axx"])
      capsLines 100.5 st @?= ["HOLD SHIFT FOR CAPITALS"]
      capsLines 101.9 st @?= ["HOLD SHIFT FOR CAPITALS"]
      capsLines 102.1 st @?= []
      capsLines 99.9 (roundWith [at 0 (8, 0) "Axx"]) @?= []

  , "the press is neither a Typo nor a Keystroke" ~: do
      let st = roundWith [at 0 (8, 0) "Axx"]
          st' = press "a" st
      tally st' @?= tally st
      st'.focus @?= NoFocus
      st'.firstKeyAt @?= st.firstKeyAt

  , "another such press restarts the time" ~: do
      let st = step cfg list (Tick 101.5) (press "a" (roundWith [at 0 (8, 0) "Axx"]))
          again = press "a" st
      capsLines 102.5 st @?= []
      capsLines 102.5 again @?= ["HOLD SHIFT FOR CAPITALS"]
      capsLines 103.4 again @?= ["HOLD SHIFT FOR CAPITALS"]

  , "a Focus removes the line" ~: do
      let st = press "a" (roundWith [at 0 (8, 0) "Axx", at 1 (0, 10) "bxx"])
      capsLines 100.5 st @?= ["HOLD SHIFT FOR CAPITALS"]
      capsLines 100.5 (press "b" st) @?= []
      -- and it does not come back when the Focus ends within the 2 s
      capsLines 100.5 (step cfg list Tab (press "b" st)) @?= []

  , "no line when the lowercase letter starts nothing, even in capitals, or the Word is lowercase" ~: do
      capsLines 100.5 (press "z" (roundWith [at 0 (8, 0) "Axx"])) @?= []
      capsLines 100.5 (press "a" (roundWith [at 0 (8, 0) "axx"])) @?= []
      capsLines 100.5 (press "A" (roundWith [at 0 (8, 0) "Axx"])) @?= []

  , "no line when the Word with the capital is not Visible" ~: do
      capsLines 100.5 (press "a" (roundWith [at 0 (80, 0) "Axx"])) @?= []

  , "the line is red and sits above the Streak line" ~: do
      let st = press "a" (roundWith [at 0 (8, 0) "Axx"])
          nodes = (buildScene cfg (Frame (Viewport 800 450 (16 / 9)) 100.5) st).sceneOverlay
          line s = [ (p, cs) | Text (Transform p _ _) _ _ cs <- nodes, map fst cs == s ]
      case (line "HOLD SHIFT FOR CAPITALS", [ p | (p, _) <- line "Streak 0" ]) of
        ([(V2 _ y, cs)], [V2 _ ys]) -> do
          assertBool "above" (y > ys)
          assertBool "red" (all ((\(Colour r g b _) -> r > 0.8 && g < 0.4 && b < 0.4) . snd) cs)
        other -> assertFailure ("lines: " <> show (map fst (fst other)))

  , "Caps Lock on shows \"CAPS LOCK IS ON\" in place of the other line, and off removes it" ~: do
      let st = roundWith [at 0 (8, 0) "Axx"]
          on = step cfg list (CapsLock True) st
      capsLines 100.5 on @?= ["CAPS LOCK IS ON"]
      capsLines 100.5 (press "a" on) @?= ["CAPS LOCK IS ON"]
      capsLines 100.5 (step cfg list (CapsLock False) on) @?= []
      capsLines 100.5 (press "a" (step cfg list (CapsLock False) on)) @?= ["HOLD SHIFT FOR CAPITALS"]

  , "Caps Lock stays reported over a new Round" ~: do
      (step cfg list (Start 2 emptySave) (step cfg list (CapsLock True) (roundWith []))).capsLock @?= True
  ]
