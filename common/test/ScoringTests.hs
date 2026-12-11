-- | Points and the Streak as data (spec section 4 and amendment A2), on
-- hand-made Rounds: a Running state (fixed seed) holding chosen Enemies. The
-- Rhythm and the Bonus are in "RhythmTests".
module ScoringTests (scoringTests, scoredRound, killsFrom) where

import Test.HUnit

import Game.Save (Save, emptySave)
import Game.Save qualified as Sv
import Game.Settings (Settings (..))
import Game.State
import StateTests (handPlaced, testWords, tinyCfg)
import TypingTests (enemyAt, keys, press)

-- | A Running Round (seed 1) holding these Enemies, started with the given
-- saved progress and Settings.
scoredRound :: Settings -> Save -> [Enemy] -> GameState
scoredRound cfg sv es = handPlaced es (step cfg testWords (Start 1 sv) initialState)

-- | n Enemies, all with the Word "cat", each half a unit further out than the
-- one before; up to 30 of them are on screen.
cats :: Int -> [Enemy]
cats n = [ enemyAt i (6 + 0.5 * fromIntegral i, 0) "cat" | i <- [0 .. n - 1] ]

-- | The state after each of n Kills (typing "cat" n times), starting from a Round
-- that holds n "cat" Enemies. The list has n elements.
killsFrom :: Settings -> Save -> Int -> [GameState]
killsFrom cfg sv n = killsOf cfg (scoredRound cfg sv (cats n)) n

-- | The same from a given state (with the Bonus or Streak it was made with).
killsOf :: Settings -> GameState -> Int -> [GameState]
killsOf cfg st0 n = drop 1 (scanl (\st _ -> typeCat st) st0 [1 .. n])
  where
    typeCat st = foldl' (flip (step cfg testWords . Key)) st ("cat" :: String)

-- | The Points paid by Kill number i (from 1): the difference of the Round's Points.
payouts :: [GameState] -> [Int]
payouts sts = zipWith (-) (map (.roundPoints) sts) (0 : map (.roundPoints) sts)

scoringTests :: Test
scoringTests = TestLabel "scoring" $ TestList [payoutRows, typoRows, streakRows, startRows]

payoutRows :: Test
payoutRows = TestLabel "payout" $ TestList
  [ "a Kill pays 1 + Bonus: the Bonus is not changed by the Kill itself" ~: do
      let st0 = (scoredRound tinyCfg emptySave (cats 3)) { bonus = 2 }
          sts = killsOf tinyCfg st0 3
      payouts sts @?= [3, 3, 3]
      map (.bonus) sts @?= [2, 2, 2]

  , "the Streak is only data: 30 Kills in a row pay 1 each" ~: do
      let sts = killsFrom tinyCfg emptySave 30
      payouts sts @?= replicate 30 1
      (last sts).streak @?= 30
      (last sts).roundPoints @?= 30

  , "the Streak at a Kill has no effect on what it pays" ~: do
      let st0 = (scoredRound tinyCfg emptySave (cats 1)) { streak = 1000 }
          st = last (killsOf tinyCfg st0 1)
      (st.streak, st.roundPoints) @?= (1001, 1)

  , "the Round's Points accumulate over the Kills" ~: do
      let st0 = (scoredRound tinyCfg emptySave (cats 5)) { bonus = 1 }
          sts = killsOf tinyCfg st0 5
      (last sts).roundPoints @?= 10
      (last sts).kills @?= 5

  , "a Kill saves the Furthest Stage: the rest of the save is as it was" ~: do
      let before = emptySave { Sv.bolts = 40, Sv.won = True }
          st = last (killsFrom tinyCfg before 3)
      progressSave st before @?= before { Sv.furthestStage = Just 1 }
  ]

typoRows :: Test
typoRows = TestLabel "typo" $ TestList
  [ "a Typo clears the Streak and the Bonus at once" ~: do
      let st0 = (scoredRound tinyCfg emptySave [enemyAt 0 (6, 0) "cat"]) { streak = 27, bonus = 2 }
          st = keys "cx" st0
      (st.streak, st.bonus, st.runKills) @?= (0, 0, 0)

  , "the progress to save after a Typo is the one before (the Furthest Stage apart)" ~: do
      let st = keys "cx" (scoredRound tinyCfg emptySave [enemyAt 0 (6, 0) "cat"]) { streak = 27, bonus = 2 }
      progressSave st emptySave { Sv.bolts = 55 } @?= emptySave { Sv.bolts = 55, Sv.furthestStage = Just 1 }

  , "a wrong letter while Locked is not a new Typo: the Typo count and the Streak (already 0) stay" ~: do
      let st1 = keys "cx" (scoredRound tinyCfg emptySave [enemyAt 0 (6, 0) "cat"]) { streak = 27 }
          st2 = keys "yz" st1
      st1.typos @?= 1
      st2.typos @?= 1
      (st2.streak, st2.focus) @?= (0, Locked 0 1)

  , "after a Typo the next Kill starts the Streak again: 1, paying 1" ~: do
      let st = keys "cxat" (scoredRound tinyCfg emptySave [enemyAt 0 (6, 0) "cat"]) { streak = 27, bonus = 4 }
      (st.streak, st.roundPoints, st.kills) @?= (1, 1, 1)

  , "Tab and a letter that matches no Word do not touch the Streak or the Bonus" ~: do
      let st0 = (scoredRound tinyCfg emptySave [enemyAt 0 (6, 0) "cat"]) { streak = 27, bonus = 2 }
          focused = keys "c" st0
      ((press Tab focused).streak, (press Tab focused).bonus) @?= (27, 2)
      ((keys "q" st0).streak, (keys "q" st0).typos) @?= (27, 0)
  ]

streakRows :: Test
streakRows = TestLabel "longest streak" $ TestList
  [ "Longest Streak counts from 0 at Round start, whatever the Streak was: 5 Kills is 5" ~: do
      let st0 = (scoredRound tinyCfg emptySave (cats 5)) { streak = 7 }
          st = last (killsOf tinyCfg st0 5)
      (st.streak, st.longestStreak) @?= (12, 5)

  , "Longest Streak keeps the best run across a Typo" ~: do
      let st0 = scoredRound tinyCfg emptySave (cats 6)
          run3 = keys "catcatcat" st0
          typo = keys "cx" run3
          again = keys "atcat" typo -- finishes the locked Word, then one more Kill
      (run3.streak, run3.longestStreak) @?= (3, 3)
      (typo.streak, typo.longestStreak) @?= (0, 3)
      (again.streak, again.longestStreak) @?= (2, 3)

  , "a new best run after a Typo raises Longest Streak" ~: do
      let st0 = scoredRound tinyCfg emptySave (cats 6)
          st = keys "catcxatcatcatcat" st0
      (st.streak, st.longestStreak) @?= (4, 4)
  ]

startRows :: Test
startRows = TestLabel "start" $ TestList
  [ "a Round starts with the Streak, Bonus and Rhythm at 0 (nothing is carried)" ~: do
      let st = scoredRound tinyCfg emptySave []
      (st.streak, st.bonus, st.roundPoints, st.longestStreak, st.kills) @?= (0, 0, 0, 0, 0)

  , "a second Start resets the Round's counters, the Streak and the Bonus" ~: do
      let st1 = (last (killsFrom tinyCfg emptySave 5)) { bonus = 3 }
          st2 = step tinyCfg testWords (Start 2 emptySave) st1
      (st2.streak, st2.bonus) @?= (0, 0)
      (st2.roundPoints, st2.longestStreak, st2.kills, st2.typos, st2.runKills) @?= (0, 0, 0, 0, 0)
  ]
