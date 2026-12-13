-- | The Rhythm, the Bonus and the Streak as data (spec amendment A2): a full
-- Rhythm pays +N by Charge Step, a Step up keeps it and a Step down clears it,
-- a Typo clears Streak, Rhythm and Bonus, a gap over 1.5 s stops the fill, and
-- neither Streak nor Bonus is carried or saved.
module RhythmTests (rhythmTests) where

import Data.Text qualified as T
import Test.HUnit

import Game.Charge (Charge (..), chargeStep)
import Game.Rhythm (Rhythm (..), bonusAtStep, emptyRhythm)
import Game.Save (LoadedSave (..), decodeSave, emptySave, encodeSave)
import Game.Save qualified as Sv
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import StateTests (testWords, tinyCfg)
import TypingTests (enemyAt, keys, press)

-- | A Round holding one Enemy whose Word is 30 letters of "a", the Charge at
-- the start of Step k (nothing drains: no Tick runs).
atStep :: Int -> GameState
atStep k = (roundWith' [enemyAt 0 (6, 0) (T.replicate 30 (T.pack "a"))])
  { charge = Charge f f 0 }
  where f = fromIntegral (k - 1)

roundWith' :: [Enemy] -> GameState
roundWith' es = (step tinyCfg testWords (Start 1 emptySave) initialState) { enemies = es, nextEnemyId = max 1 (length es) }

-- | One correct letter typed at this Round time.
letterAt :: Double -> GameState -> GameState
letterAt t st = press (Key 'a') st { roundTime = t }

-- | Letters at times 0, dt, 2 dt ... (n of them), as a steady typist.
steady :: Int -> Double -> GameState -> GameState
steady n dt st = foldl' (flip letterAt) st (map (\i -> dt * fromIntegral i) (enumFromTo 0 (n - 1)))

-- | Ticks of 0.1 s for this many seconds, from time 100.
ticksFor :: Double -> GameState -> GameState
ticksFor secs st = foldl' (flip (press . Tick)) st (map (\i -> 100 + 0.1 * fromIntegral i) (enumFromTo 0 n))
  where n = round (secs * 10) :: Int

rhythmTests :: Test
rhythmTests = TestLabel "rhythm" $ TestList [payRows, stepRows, typoRows, gapRows, notSavedRows]

payRows :: Test
payRows = TestLabel "pay" $ TestList
  [ "the Bonus a full Rhythm pays is +1 at Step 1 up to +5 at Step 20, in even groups of four Steps" ~:
      map (bonusAtStep defaultSettings) [1 .. 20] @?= concatMap (replicate 4) [1 .. 5]

  , "a full Rhythm (7 letters, 1 s apart, 6 s of steady typing) pays +N at each Step's table value" ~:
      map (\k -> let st = steady 7 1 (atStep k) in (st.bonus, st.rhythm)) [1, 4, 5, 8, 9, 12, 13, 16, 17, 20 :: Int]
        @?= map (\n -> (n, emptyRhythm { rhLast = Just 6 })) [1, 1, 2, 2, 3, 3, 4, 4, 5, 5]

  , "the Rhythm restarts after paying: another 6 s pay again" ~: do
      let st = steady 13 1 (atStep 5)
      st.bonus @?= 4

  , "a Rhythm not yet full pays nothing and holds its fill" ~: do
      let st = steady 6 1 (atStep 20)
      (st.bonus, st.rhythm.rhFill) @?= (0, 5)

  , "the Bonus is added to each Word's points: 1 + Bonus" ~: do
      let st0 = (atStep 1) { bonus = 3, enemies = [enemyAt 0 (6, 0) (T.pack "cat")], charge = Charge 0 0 0 }
          st = keys "cat" st0
      (st.roundPoints, st.kills) @?= (4, 1)

  , "the Streak has no effect on Points: Streak 500 pays 1 per Kill" ~: do
      let st0 = (atStep 1) { streak = 500, enemies = [enemyAt 0 (6, 0) (T.pack "cat")] }
          st = keys "cat" st0
      (st.streak, st.roundPoints) @?= (501, 1)
  ]

stepRows :: Test
stepRows = TestLabel "step" $ TestList
  [ "going up a Step keeps the Rhythm and the Bonus" ~: do
      let st0 = (atStep 1) { charge = Charge 0.95 0.95 0, rhythm = Rhythm 3 (Just 0), bonus = 2 }
          st = letterAt 1 st0
      chargeStep st.charge @?= 2
      (st.rhythm.rhFill, st.bonus) @?= (4, 2)

  , "going down a Step clears the Rhythm and keeps the Bonus" ~: do
      let st0 = (atStep 2) { charge = Charge 1.05 1.05 0, rhythm = Rhythm 3 (Just 0), bonus = 2 }
          st = ticksFor 3 st0
      chargeStep st.charge @?= 1
      (st.rhythm, st.bonus) @?= (emptyRhythm, 2)

  , "a Rhythm stays while the Step does not fall" ~: do
      let st0 = (atStep 5) { rhythm = Rhythm 3 (Just 0), bonus = 2 }
          st = ticksFor 0.5 st0
      (chargeStep st.charge, st.rhythm.rhFill, st.bonus) @?= (5, 3, 2)
  ]

typoRows :: Test
typoRows = TestLabel "typo" $ TestList
  [ "a Typo clears the Streak, the Rhythm and the Bonus" ~: do
      let st0 = (atStep 3) { streak = 9, bonus = 4, rhythm = Rhythm 2 (Just 0), enemies = [enemyAt 0 (6, 0) (T.pack "cat")] }
          st = keys "cx" st0
      (st.streak, st.bonus, st.rhythm) @?= (0, 0, emptyRhythm)

  , "a Typo in a Bomb Challenge clears them too" ~: do
      let st0 = (atStep 3) { streak = 9, bonus = 4, rhythm = Rhythm 2 (Just 0), bombs = 1 }
          st = press (Key 'Q') (press Enter st0)
      (st.streak, st.bonus, st.rhythm) @?= (0, 0, emptyRhythm)
  ]

gapRows :: Test
gapRows = TestLabel "gap" $ TestList
  [ "a gap over 1.5 s stops the fill: it keeps its value and starts again from the next letter" ~: do
      let st = foldl' (flip letterAt) (atStep 3) [0, 1, 2, 4.1, 5.1]
      st.rhythm.rhFill @?= 3

  , "a gap of exactly 1.5 s still counts" ~: do
      let st = foldl' (flip letterAt) (atStep 3) [0, 1.5, 3]
      st.rhythm.rhFill @?= 3

  , "the gap is a setting" ~: do
      let st0 = atStep 3
          st = foldl' (\s t -> step tinyCfg { rhythmGap = 0.5 } testWords (Key 'a') s { roundTime = t }) st0 [0, 0.4, 1.2]
      st.rhythm.rhFill @?= 0.4
  ]

notSavedRows :: Test
notSavedRows = TestLabel "not saved" $ TestList
  [ "a Round starts with no Streak, Bonus or Rhythm whatever the state before had" ~: do
      let before = (atStep 2) { streak = 12, bonus = 3, rhythm = Rhythm 2 (Just 1), longestStreak = 12, runKills = 12 }
          st = step tinyCfg testWords (Start 2 emptySave) before
      (st.streak, st.bonus, st.rhythm, st.longestStreak) @?= (0, 0, emptyRhythm, 0)

  , "leaving for the start page drops the Streak, Bonus and Rhythm" ~: do
      let st = foldl' (flip press) ((atStep 2) { streak = 12, bonus = 3, rhythm = Rhythm 2 (Just 1) }) [Escape, Key 'q', Key 'u', Key 'i', Key 't']
      (st.phase, st.streak, st.bonus, st.rhythm) @?= (Idle, 0, 0, emptyRhythm)

  , "the progress to save holds neither Streak nor Bonus: a Kill writes only what the save keeps" ~: do
      let before = emptySave { Sv.bolts = 40, Sv.won = True }
          st = keys "cat" ((atStep 1) { streak = 7, bonus = 3, enemies = [enemyAt 0 (6, 0) (T.pack "cat")] })
      progressSave st before @?= before { Sv.furthestStage = Just 1 }

  , "the stored text has no streak or bonus" ~: do
      let txt = encodeSave emptySave { Sv.bolts = 5 }
      (T.isInfixOf (T.pack "streak") txt, T.isInfixOf (T.pack "bonus") txt) @?= (False, False)

  , "a save that holds them is read and the two are dropped" ~: do
      decodeSave (T.pack "{\"version\":2,\"streak\":5,\"bonus\":2,\"bolts\":7,\"hangar\":{},\"comets\":[],\"won\":false}")
        @?= Loaded emptySave { Sv.bolts = 7 }
      decodeSave (T.pack "{\"version\":1,\"streak\":5,\"bonus\":2,\"totalPoints\":9}") @?= Loaded emptySave

  , "Longest Streak counts from 0 each Round, and a Typo keeps the best run" ~: do
      let st0 = (atStep 1) { streak = 40, enemies = map (\i -> enemyAt i (6 + fromIntegral i, 0) (T.pack "cat")) [0, 1, 2] }
          st = keys "catcatcat" st0
      (st.streak, st.longestStreak) @?= (43, 3)
  ]
