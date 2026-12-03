-- | Extra Enemies (spec section 4): the late Stages bring Words on top of the
-- paced ones, planned when the Stage starts, spawned in the Waves and never
-- delaying a paced spawn.
module ExtraTests (extraTests) where

import Data.IntMap.Strict qualified as IntMap
import Data.List (nub, sort)
import Data.Text qualified as T
import System.Random.SplitMix (mkSMGen)
import Test.HUnit

import Game.Save (emptySave)
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import TestSupport (typeNext)
import StateTests (testWords)

-- | Stage 11 alone, 40 s of it (Waves of 32/3 s), at 60 words a minute and
-- with a 50% extra share: 100 letters of Extra Enemies, in Words of three
-- letters, which the test list has. Enemies are too slow to arrive.
cfg :: Settings
cfg = defaultSettings
  { startingLives = 100, gracePeriod = 10, startingStage = 11, stageMinis = replicate 18 0, stageBossWords = replicate 18 1, miniLongerChance = 0
  , stageLengths = replicate 18 40, stagePaces = replicate 18 60
  , stageWordLetters = replicate 18 3, stageSpeeds = replicate 18 0.01
  , stageExtraLetters = replicate 18 50
  , extraLettersMin = 3, extraLettersMax = 3 }

start :: Settings -> GameState
start c = step c testWords (Start 1 emptySave) initialState

-- | The states of a Round of 0.1 s Ticks in which every Enemy is Killed after
-- each step (each state is as the step made it, before the Kill), so the
-- field is empty once the Boss has spawned, the Break opens a second later, and
-- Enter ends it at once.
rounds :: Settings -> [GameState]
rounds c = go (start c) (0 :: Int)
  where
    go st i = let s = step c testWords (Tick (100 + 0.1 * fromIntegral i)) st
                  emptied = s { enemies = [] }
              in s : go (if s.stageStatus == InBreak then typeNext c testWords emptied else emptied) (i + 1)

-- | The part of 'rounds' in the first Stage.
clearing :: Settings -> [GameState]
clearing c = takeWhile (\s -> s.currentStage == c.startingStage) (rounds c)

-- | Every state in which a count rose, with the count before it and after.
risesOf :: (GameState -> Int) -> [GameState] -> [GameState]
risesOf count sts = [ b | (a, b) <- zip sts (drop 1 sts), count b > count a ]

extras :: GameState -> Int
extras = sum . IntMap.elems . (.extrasSpawned)

extraTests :: Test
extraTests = TestLabel "extra enemies" $ TestList [planRows, spawnRows]

planRows :: Test
planRows = TestLabel "plan" $ TestList
  [ "a Stage plans Extra Enemies from the Stage's share of P * T / 12 letters, the last one carrying it over" ~: do
      let plan = (start cfg).extraPlan
          letters = map snd plan
          target = 0.5 * 60 * 40 / 12 :: Double
      assertBool "reaches the share" (fromIntegral (sum letters) >= target)
      assertBool "and not before its last Word" (fromIntegral (sum (init letters)) < target)
      nub letters @?= [3]

  , "each moment is in the Wave time (0 to 32 s of it), and they are soonest first" ~: do
      let times = map fst (start cfg).extraPlan
      assertBool "in the Wave time" (all (\t -> t >= 0 && t < 32) times)
      times @?= sort times
      assertBool "spread out, not one moment" (length (nub times) > 5)

  , "the Words' letters are random between the fewest and the most, whichever way round the settings are" ~: do
      let c = cfg { extraLettersMin = 5, extraLettersMax = 8 }
          letters = map snd (start c).extraPlan
      assertBool "all in 5 to 8" (all (\n -> n >= 5 && n <= 8) letters)
      sort (nub letters) @?= [5, 6, 7, 8]
      (start c { extraLettersMin = 8, extraLettersMax = 5 }).extraPlan @?= (start c).extraPlan

  , "a Stage with no extra letters plans none and leaves the generator alone (Stages 1 to 10 at the defaults)" ~: do
      let c = defaultSettings { startingStage = 10 }
          st = start c
      st.extraPlan @?= []
      st.rng @?= Rng (mkSMGen 1)
      [ (start defaultSettings { startingStage = n }).extraPlan == [] | n <- [1 .. 10] ] @?= replicate 10 True
      assertBool "Stage 11 has some" (not (null (start defaultSettings { startingStage = 11 }).extraPlan))

  , "the share is the table's: 4% more each Stage from Stage 11, so Stage 18 plans more letters than Stage 11" ~: do
      let lettersIn n = sum (map snd (start defaultSettings { startingStage = n }).extraPlan)
      assertBool "11 plans a few" (lettersIn 11 >= 15)
      assertBool "18 plans many" (lettersIn 18 >= 250)
      assertBool "rising" (lettersIn 18 > 5 * lettersIn 11)

  , "the next Stage plans its own when it starts" ~: do
      let over c = typeNext c' testWords (step c' testWords (Tick 102) (step c' testWords (Tick 100.5) ((start c) { enemies = [], stageClock = 1000, bossSpawned = True })))
            where c' = c { maxTickDt = 60 } -- Stage 11's Boss is gone: the Break opens a second later, Enter starts Stage 12
          none = cfg { stageExtraLetters = replicate 11 50 <> [0] <> replicate 6 50 }
      (over cfg).currentStage @?= 12
      assertBool "Stage 12 plans some" (not (null (over cfg).extraPlan))
      (over none).extraPlan @?= []
  ]

spawnRows :: Test
spawnRows = TestLabel "spawning" $ TestList
  [ "every planned Extra Enemy spawns in its Stage, with a Word of the planned letters, at the Stage's number" ~: do
      let sts = clearing cfg
          plan = (start cfg).extraPlan
          lastClock = (last sts).stageClock
          expected = length [ () | (due, _) <- plan, due <= waveTimeAt cfg 11 lastClock ]
      extras (last sts) @?= expected
      assertBool "most of them" (expected >= length plan - 3)
      (last sts).extrasSpawned @?= IntMap.fromList [(11, expected)]

  , "they spawn in a Wave, never in a breather, and not after the length is over" ~: do
      let sts = clearing cfg
          clocks = map (.stageClock) (risesOf extras sts)
      assertBool "some spawned" (length clocks > 20)
      [ c | c <- clocks, inBreather cfg 11 c || c >= 40 ] @?= []

  , "one that falls due as a breather begins waits for the next Wave" ~: do
      -- Waves of 32/3 s: the first ends at 10.67 s and the breather runs to 14.67 s
      let st0 = step cfg testWords (Tick 100) (start cfg)
          ready = st0 { enemies = [], extraPlan = [(10.6, 3)], stageClock = 10.62, spawnWait = 1000 }
          inBreath = step cfg testWords (Tick 100.1) ready
          after = step cfg testWords (Tick 100.2) inBreath { stageClock = 14.7 }
      (inBreather cfg 11 inBreath.stageClock, extras inBreath, length inBreath.extraPlan) @?= (True, 0, 1)
      (extras after, length after.extraPlan, length after.enemies) @?= (1, 0, 1)

  , "an Extra Enemy is a lowercase Word of the planned letters, in its Stage" ~: do
      let c = cfg { extraLettersMin = 3, extraLettersMax = 4 }
          sts = clearing c
          born = [ e | (a, b) <- zip sts (drop 1 sts), extras b > extras a, e <- b.enemies ]
      assertBool "some" (length born > 20)
      [ e.enemyStage | e <- born ] @?= replicate (length born) 11
      assertBool "lowercase, 3 or 4 letters" (all (\e -> T.length e.enemyWord `elem` [3, 4] && T.all (`elem` ['a' .. 'z']) e.enemyWord) born)
      sort (nub (map (T.length . (.enemyWord)) born)) @?= [3, 4]

  , "they never delay a paced spawn: the paced spawns come at the same moments with and without them" ~: do
      let pacedAt c = map (.stageClock) (risesOf totalSpawned (clearing c))
          without = cfg { stageExtraLetters = replicate 18 0 }
      assertBool "paced spawns happen" (length (pacedAt without) > 30)
      pacedAt cfg @?= pacedAt without
      extras (last (clearing without)) @?= 0

  , "Extra Enemies are not counted among the paced spawns" ~: do
      let st = last (clearing cfg)
      totalSpawned st @?= totalSpawned (last (clearing cfg { stageExtraLetters = replicate 18 0 }))
      assertBool "yet they were enemies (ids)" (st.nextEnemyId > totalSpawned st)

  , "one that finds no Word stays planned and is tried again; the Stage ends all the same, its rest dropped" ~: do
      -- 12-letter Words: the test list has none, so no Extra Enemy can spawn
      let c = cfg { extraLettersMin = 12, extraLettersMax = 12 }
          sts = clearing c
          planned = length (start c).extraPlan
      assertBool "planned some" (planned > 0)
      assertBool "all still waiting late in the Stage" (any (\s -> length s.extraPlan == planned && s.stageClock > 30) sts)
      extras (last sts) @?= 0
      (rounds c !! length sts).currentStage @?= 12
  ]
