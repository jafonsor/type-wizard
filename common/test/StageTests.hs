-- | A Stage's clock and how the Stages follow one another (spec sections 3 and
-- 4, ADR 0006): three Waves and two breathers, the pace in force, the first
-- Enemy at once, nothing spawned in a breather, the end of a Stage and winning.
-- The Stage table's values are those of spec section 4.
module StageTests (stageClockTests) where

import Data.List (nub)
import Data.Text qualified as T
import Test.HUnit

import Game.Save (emptySave)
import Game.Settings (Settings (..), defaultSettings, stageCount, stageLengthAt, stagePaceAt)
import Game.State
import TestSupport (typeNext)
import Game.Summary (summaryRows)
import StateTests (clearAndContinue, testWords)

-- | The defaults, with Lives and Grace to outlast a Stage.
cfg :: Settings
cfg = defaultSettings { startingLives = 100, gracePeriod = 10, stageMinis = replicate 18 0, stageBossWords = replicate 18 1, miniLongerChance = 0 }

near :: String -> Double -> Double -> Assertion
near msg want got = assertBool (msg <> ": want " <> show want <> ", got " <> show got) (abs (want - got) < 1e-6)

start :: Settings -> GameState
start c = step c testWords (Start 1 emptySave) initialState

-- | Ticks of 0.1 s from a time, one after the other; the states after each.
tickStates :: Settings -> Double -> Int -> GameState -> [GameState]
tickStates c t0 n st = drop 1 (scanl (\s i -> step c testWords (Tick (t0 + 0.1 * fromIntegral i)) s) st [0 .. n - 1])

-- | The Round after ticks, with every Enemy typed out after each one (as if all
-- were Killed at once) and each Break ended by Enter.
clearing :: Settings -> Int -> GameState -> [GameState]
clearing c n st0 = drop 1 (scanl (\s i -> clearAndContinue c testWords (step c testWords (Tick (100 + 0.1 * fromIntegral i)) s)) st0 [0 .. n - 1])

stageClockTests :: Test
stageClockTests = TestLabel "stage clock" $ TestList [wavesRows, paceRows, flowRows, winRows]

wavesRows :: Test
wavesRows = TestLabel "waves" $ TestList
  [ "Stage 1 (35 s, breathers of 4 s): three Waves of 9 s, and no Wave time in a breather" ~: do
      let at = waveTimeAt cfg 1
      mapM_ (\(clock, wave) -> near ("at " <> show clock) wave (at clock))
        [(0, 0), (4.5, 4.5), (9, 9), (11, 9), (13, 9), (17.5, 13.5), (22, 18), (24, 18), (26, 18), (30, 22), (35, 27), (40, 27)]

  , "the breathers are 9 to 13 s and 22 to 26 s, the Waves around them" ~:
      map (inBreather cfg 1) [0, 8.9, 9.1, 12, 12.9, 13.1, 21.9, 22.1, 25.9, 26.1, 34.9, 35] @?=
        [False, False, True, True, True, False, False, True, True, False, False, False]

  , "every Stage's Wave time is its length less two breathers" ~:
      sequence_ [ near ("Stage " <> show s) (stageLengthAt cfg s - 8) (waveTimeAt cfg s (stageLengthAt cfg s)) | s <- [1 .. stageCount] ]

  , "breathers that do not fit a Stage's length shrink to leave a second of Wave time" ~: do
      let c = cfg { breather = 30, stageLengths = 11 : drop 1 cfg.stageLengths }
      near "Wave time" 1 (waveTimeAt c 1 11)
      near "inside the first breather" (1 / 3) (waveTimeAt c 1 4)
      map (inBreather c 1) [0.2, 0.4, 5, 10.9] @?= [False, True, True, False]

  , "the breather is a setting: none gives one Wave time of the Stage's length" ~: do
      let c = cfg { breather = 0 }
      near "Stage 1" 20 (waveTimeAt c 1 20)
      map (inBreather c 1) [0, 10, 34.9] @?= [False, False, False]
  ]

paceRows :: Test
paceRows = TestLabel "pace" $ TestList
  [ "the pace in force rises from 92% to 108% of P * T / W: Stage 1 at the start and the end" ~: do
      near "start" (20 * 35 / 27 * 0.92) (paceInForce cfg 1 0)
      near "mid" (20 * 35 / 27) (paceInForce cfg 1 13.5)
      near "end" (20 * 35 / 27 * 1.08) (paceInForce cfg 1 27)

  , "a Stage averages its pace over its whole length, whatever the shares and the breather" ~:
      sequence_
        [ do
            let steps = 20000 :: Int
                w = stageLengthAt c s - 2 * c.breather
                dw = w / fromIntegral steps
                -- characters of words a minute over the Wave time, spread over the whole length
                total = sum (map (\i -> paceInForce c s ((fromIntegral i + 0.5) * dw) * dw) (enumFromTo 0 (steps - 1)))
            near ("Stage " <> show s) (stagePaceAt c s) (total / stageLengthAt c s)
        | c <- [cfg, cfg { breather = 1, wavePaceStart = 50, wavePaceEnd = 150 }], s <- [1, 7, 18] ]

  , "the next spawn waits 12 * characters / pace" ~: do
      let st = step cfg testWords (Tick 100) (start cfg)
      case st.enemies of
        [e] -> near "wait" (12 * fromIntegral (T.length e.enemyWord) / paceInForce cfg 1 0) st.spawnWait
        other -> assertFailure (show other)
      near "four letters" (12 * 4 / paceInForce cfg 2 0) (waitAfter 2 4)
  ]
  where waitAfter s n = 12 * n / paceInForce cfg s 0

flowRows :: Test
flowRows = TestLabel "flow" $ TestList
  [ "a Round starts at Stage 1, with its clock at 0" ~: do
      let st = start cfg
      (st.currentStage, st.stageClock, st.spawnWait) @?= (1, 0, 0)

  , "the first Enemy spawns at once, on the first Tick" ~: do
      let st = step cfg testWords (Tick 100) (start cfg)
      (length st.enemies, st.stageClock) @?= (1, 0)

  , "Stage 1 spawns about P * T / 36 Enemies, none of them in a breather, and none once its length is over" ~: do
      let sts = tickStates cfg 100 400 (step cfg testWords (Tick 100) (start cfg))
          spawnedAt = [ b | (a, b) <- zip sts (drop 1 sts), totalSpawned b > totalSpawned a ]
          final = last sts
      assertBool ("spawns: " <> show (length spawnedAt + 1)) (length spawnedAt + 1 >= 18 && length spawnedAt + 1 <= 21)
      [ b.stageClock | b <- spawnedAt, inBreather cfg 1 b.stageClock ] @?= []
      final.stageClock > 35 @?= True
      assertBool "the field is not empty, so Stage 1 goes on" (final.currentStage == 1 && not (null final.enemies))
      -- once the length is over the only spawn is the Boss, and nothing after it
      [ isBoss (last b.enemies) | b <- spawnedAt, b.stageClock >= 35 ] @?= [True]
      length [ () | b <- spawnedAt, b.stageClock > 30, b.stageClock < 35 ] @?= length [ () | b <- spawnedAt, b.stageClock > 30, b.stageClock < 35, not (isBoss (last b.enemies)) ]

  , "Waves are used in full: a spawn falls in each of the three Waves" ~: do
      let sts = tickStates cfg 100 400 (step cfg testWords (Tick 100) (start cfg))
          clocks = [ b.stageClock | (a, b) <- zip sts (drop 1 sts), totalSpawned b > totalSpawned a ]
          wave c = if c < 9 then 1 else if c < 22 then 2 else 3 :: Int
      nub (map wave clocks) @?= [1, 2, 3]

  , "the rule of ticket 10 is gone: a Stage whose length is over and whose field is empty does not end, the Boss comes" ~: do
      let sts = tickStates cfg 100 360 (step cfg testWords (Tick 100) (start cfg))
          late = last sts
          slow = cfg { maxTickDt = 60 }
          emptied = step slow testWords (Tick 140) late { enemies = [], bossSpawned = False }
      late.currentStage @?= 1
      emptied.currentStage @?= 1
      (emptied.stageStatus, map isBoss emptied.enemies) @?= (Fighting, [True])

  , "once the Boss is out and every Enemy gone, a second later the Break opens, and Enter starts the next Stage, its first Enemy at once" ~: do
      let sts = tickStates cfg 100 360 (step cfg testWords (Tick 100) (start cfg))
          late = last sts
          slow = cfg { maxTickDt = 60 }
          cleared = step slow testWords (Tick 136.1) late { enemies = [], bossSpawned = True }
          opened = step slow testWords (Tick 137.1) cleared
          next = step slow testWords (Tick 137.1) (typeNext slow testWords opened)
      cleared.stageStatus @?= Cleared 0
      opened.stageStatus @?= InBreak
      next.currentStage @?= 2
      (next.stageClock, length next.enemies) @?= (0, 1)
      map (.enemyStage) next.enemies @?= [2]
      map (T.length . (.enemyWord)) next.enemies @?= [4]
      spawnedIn next 2 @?= 1
      near "Stage 2's wait, for its first Word" (12 * 4 / paceInForce cfg 2 0) next.spawnWait

  , "a Stage with its length not yet over does not end, whatever the field" ~: do
      let st = step cfg testWords (Tick 100) (start cfg)
          emptied = step cfg testWords (Tick 100.1) st { enemies = [] }
      (emptied.currentStage, emptied.stageClock > 0) @?= (1, True)

  , "Stage 1 ends in a Round of Kills at every Tick once its 35 s are over (the field never holds Enemies for long)" ~: do
      let sts = clearing cfg 400 (step cfg testWords (Tick 99.9) (start cfg))
      assertBool "reached Stage 2" (any ((== 2) . (.currentStage)) sts)
      (last sts).currentStage @?= 2
  ]

winRows :: Test
winRows = TestLabel "winning" $ TestList
  [ "clearing Stage 18 wins the Round; the Summary says so" ~: do
      let c = cfg { stageLengths = replicate 18 9, stageWordLetters = replicate 18 3, startingStage = 18 }
          st = start c
          sts = clearing c 120 st
          final = last sts
      final.phase @?= Over
      fmap (\r -> (r.resWon, r.resStage)) final.roundResult @?= Just (True, 18)
      (take 1 . summaryRows <$> final.roundResult) @?= Just [("result", "Result", "Won")]
      -- not before its length is over
      assertBool "still running at 8 s" ((sts !! 70).phase == Running)

  , "the climb from Stage 17 passes through Stage 18, and only clearing that wins" ~: do
      let c = cfg { stageLengths = replicate 18 9, stageWordLetters = replicate 18 3, startingStage = 17 }
          sts = clearing c 250 (start c)
          stages = nub [ s.currentStage | s <- sts ]
      stages @?= [17, 18]
      (last sts).phase @?= Over
      fmap (.resWon) (last sts).roundResult @?= Just True

  , "a Round lost says in which Stage" ~: do
      let c = cfg { startingLives = 1, stageWordLetters = replicate 18 3, startingStage = 4 }
          st = step c testWords (Tick 100) (start c)
          over = step c testWords (Tick 100.1) st { enemies = [plainEnemy 0 (Vec2 1 0) "cat" 4] }
      over.phase @?= Over
      fmap (\r -> (r.resWon, r.resStage)) over.roundResult @?= Just (False, 4)
      (take 1 . summaryRows <$> over.roundResult) @?= Just [("result", "Result", "Lost in Stage 4")]

  , "Stage 18 is the last: a Round of the defaults has 18 Stages" ~: stageCount @?= 18
  ]
