module StateTests (stateTests, testWords, runTicks, tinyCfg, handPlaced) where

import Data.IntMap.Strict qualified as IntMap
import Data.List (nub, sort, sortOn)
import Data.Text (Text)
import Data.Text qualified as T
import Test.HUnit

import Game.Layout (contactDistance)
import Game.Save (emptySave)
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import Game.Words (Words, mkWords)

-- | Words that start with each of the letters, one for each ending.
lettered :: [Char] -> [Text] -> [Text]
lettered letters ends = [ T.cons c e | c <- letters, e <- ends ]

-- | A tiny injected list: 104 three-letter and 104 four-letter Words (four for
-- each start letter a to z, so up to 52 Enemies fit on screen), and 8
-- five-letter Words (one for each of a to h).
testWords :: Words
testWords = mkWords
  ( lettered ['a' .. 'z'] ["aa", "ab", "ba", "bb"]
  <> lettered ['a' .. 'z'] ["aaa", "aab", "aba", "abb"]
  <> lettered ['a' .. 'h'] ["aaaa"] )

-- | Quick rules: 10 Enemies per Stage, intervals 2 s down to 1 s, Stages 1 to 2.
-- Lives and Grace are generous (100 Lives, 10 s) so a long scripted Round with
-- parked Enemies does not end before the test is done; the Hit tests set their own.
tinyCfg :: Settings
tinyCfg = defaultSettings
  { enemiesPerStage = 10, firstStage = 1, lastStage = 2
  , intervalStart = 2, intervalEnd = 1, enemySpeed = 1
  , startingLives = 100, gracePeriod = 10 }

-- | A Round with these hand-placed Enemies in place of its own. They stand for
-- Enemies already spawned, so the Round's first Enemy (due at once) is not
-- still to come, even with none of them: the next spawn waits its interval.
handPlaced :: [Enemy] -> GameState -> GameState
handPlaced es st = st { enemies = es, nextEnemyId = max 1 (length es) }

-- | Start with a seed, then Ticks every dt seconds from t = 100 for n steps
-- (the first Tick has dt 0).
runTicks :: Settings -> Words -> Seed -> Double -> Int -> GameState
runTicks cfg ws seed dt n = last (trace cfg ws seed dt n)

-- | The state after Start and after each Tick.
trace :: Settings -> Words -> Seed -> Double -> Int -> [GameState]
trace cfg ws seed dt n = scanl (flip (step cfg ws)) (step cfg ws (Start seed emptySave) initialState)
  (ticksOf (\i -> 100 + dt * i) n)

-- | Ticks at times given by a function of the index, for indices 0 to n.
ticksOf :: (Double -> Double) -> Int -> [Input]
ticksOf f n = map (Tick . f . fromIntegral) (enumFromTo 0 n)

-- | Tick indices at which the total spawned went up.
spawnTimes :: [GameState] -> [Int]
spawnTimes sts = [ i | (i, (a, b)) <- zip [0 ..] (zip sts (drop 1 sts)), totalSpawned b > totalSpawned a ]

near :: Double -> Double -> Double -> Bool
near eps a b = abs (a - b) <= eps

assertNear :: String -> Double -> Double -> Double -> Assertion
assertNear msg eps expected actual =
  assertBool (msg <> ": expected " <> show expected <> " got " <> show actual) (near eps expected actual)

stateTests :: Test
stateTests = TestLabel "state" $ TestList
  [ startTests, tickTests, firstSpawnTests, rampTests, stageTests, spawnPlaceTests, movementTests, wordTests
  , startLetterTests, owedTests, determinismTests ]

startTests :: Test
startTests = TestLabel "start" $ TestList
  [ "before Start the state is Idle and Ticks do nothing" ~: do
      initialState.phase @?= Idle
      step tinyCfg testWords (Tick 5) initialState @?= initialState

  , "Start runs the Round: first Stage, empty field, counters 0, Player at the origin" ~: do
      let st = step tinyCfg { firstStage = 3, lastStage = 3 } testWords (Start 42 emptySave) initialState
      st.phase @?= Running
      st.currentStage @?= 3
      st.enemies @?= []
      totalSpawned st @?= 0
      st.playerPos @?= Vec2 0 0
      st.lastTime @?= Nothing

  , "the Settings handed to a step are in force from that input on, in a Round already started" ~: do
      let cfgA = tinyCfg { enemySpeed = 4 }
          cfgB = tinyCfg { enemySpeed = 0.2, maxTickDt = 0.5 }
          st0 = step cfgA testWords (Start 1 emptySave) initialState
          st1 = foldl' (flip (step cfgB testWords)) st0 [Tick 0, Tick 0.1]
      st0.liveSettings @?= cfgA
      st1.liveSettings @?= cfgB

  , "Start resets a Round in progress and keeps the view aspect" ~: do
      let mid = step tinyCfg testWords (Aspect 2) (runTicks tinyCfg testWords 1 0.05 400)
      assertBool "had Enemies" (not (null mid.enemies))
      let again = step tinyCfg { firstStage = 2, lastStage = 2 } testWords (Start 2 emptySave) mid
      again.enemies @?= []
      again.spawnCounts @?= IntMap.empty
      again.currentStage @?= 2
      again.nextEnemyId @?= 0
      again.sinceSpawn @?= 0
      again.spawnOwed @?= False
      again.lastTime @?= Nothing
      again.viewAspect @?= 2

  , "a bad aspect is ignored" ~: do
      let st = step tinyCfg testWords (Start 1 emptySave) initialState
      (step tinyCfg testWords (Aspect 0) st).viewAspect @?= st.viewAspect
      (step tinyCfg testWords (Aspect (-1)) st).viewAspect @?= st.viewAspect
  ]

tickTests :: Test
tickTests = TestLabel "tick" $ TestList
  [ "the first Tick after Start has dt 0" ~: do
      let st = foldl' (flip (step tinyCfg testWords)) initialState [Start 1 emptySave, Tick 1000]
      st.sinceSpawn @?= 0
      st.lastTime @?= Just 1000

  , "dt is clamped to maxTickDt" ~: do
      let st = foldl' (flip (step tinyCfg testWords)) initialState [Start 1 emptySave, Tick 0, Tick 50]
      assertNear "sinceSpawn" 1e-12 tinyCfg.maxTickDt st.sinceSpawn
      st.lastTime @?= Just 50

  , "a Tick that goes back in time has dt 0" ~: do
      let st = foldl' (flip (step tinyCfg testWords)) initialState [Start 1 emptySave, Tick 10, Tick 5]
      st.sinceSpawn @?= 0

  , "a clamped Tick moves Enemies by speed times maxTickDt only" ~: do
      let st0 = handPlaced [Enemy 0 (Vec2 20 0) "cat" 1] (step tinyCfg testWords (Start 1 emptySave) initialState)
          st = foldl' (flip (step tinyCfg testWords)) st0 [Tick 0, Tick 1000]
      case st.enemies of
        [e] -> assertNear "x" 1e-9 (20 - 0.1) e.enemyPos.vx
        _ -> assertFailure "one Enemy"
  ]

-- | A spawn every second after the first, one Stage.
steadyCfg :: Settings
steadyCfg = tinyCfg { firstStage = 1, lastStage = 1, intervalStart = 1, intervalEnd = 1, maxTickDt = 0.5 }

-- | The states after each input.
after :: Settings -> [Input] -> GameState -> [GameState]
after cfg is st = drop 1 (scanl (flip (step cfg testWords)) st is)

-- | The only Enemy of a state is at the spawn place for this aspect.
atSpawnPlace :: Double -> GameState -> Assertion
atSpawnPlace aspect st = case st.enemies of
  [e] -> assertNear ("distance at aspect " <> show aspect) 1e-9
    (spawnDistance st.liveSettings aspect (angleOf st e) (T.length e.enemyWord)) (distanceToPlayer st e)
  es -> assertFailure ("one Enemy, got " <> show (length es))

-- | The angle of the ray from the Player to an Enemy.
angleOf :: GameState -> Enemy -> Double
angleOf st e = atan2 (e.enemyPos.vy - st.playerPos.vy) (e.enemyPos.vx - st.playerPos.vx)

firstSpawnTests :: Test
firstSpawnTests = TestLabel "first Enemy" $ TestList
  [ "Start itself spawns nothing; the first Tick spawns the first Enemy, whatever the interval" ~: do
      let slow = tinyCfg { intervalStart = 10, intervalEnd = 10 }
          st0 = step slow testWords (Start 1 emptySave) initialState
      st0.enemies @?= []
      let st = step slow testWords (Tick 1000) st0
      (length st.enemies, totalSpawned st, st.sinceSpawn, st.spawnOwed) @?= (1, 1, 0, False)
      st.roundTime @?= 0

  , "the first Enemy is placed with the aspect the view reported, before or after Start, not the 16:9 assumed until then" ~: do
      let begin seed is = last (after tinyCfg is (step tinyCfg testWords (Start seed emptySave) initialState))
          early seed = foldl' (flip (step tinyCfg testWords)) initialState [Aspect 0.5, Start seed emptySave, Tick 100]
          late seed = begin seed [Aspect 0.5, Tick 100]
      mapM_ (atSpawnPlace 0.5 . early) [1 .. 20]
      mapM_ (atSpawnPlace 0.5 . late) [1 .. 20]
      -- and the aspect makes a difference for these seeds
      let differs st = case st.enemies of
            [e] -> abs (distanceToPlayer st e - spawnDistance tinyCfg (16 / 9) (angleOf st e) 3) > 1
            _ -> False
      assertBool "some seed would be placed elsewhere at 16:9" (any (differs . late) [1 .. 20])

  , "only the first Enemy has no wait: the second comes its own interval after it, and so on" ~: do
      let sts = trace steadyCfg testWords 1 0.125 24
      spawnTimes sts @?= [0, 8, 16, 24]

  , "a Round started again, from one in progress or from Over, spawns its first Enemy at once, at the carried aspect" ~: do
      let cfg = steadyCfg { startingLives = 1 }
          running = last (after cfg [Aspect 0.5, Tick 100, Tick 100.125] (step cfg testWords (Start 1 emptySave) initialState))
          over = step cfg testWords (Tick 100.25) running { enemies = [Enemy 0 (Vec2 contactDistance 0) "cat" 1] }
      over.phase @?= Over
      sequence_
        [ do
            let again = step cfg testWords (Start seed emptySave) old
                st = step cfg testWords (Tick 200) again
            again.enemies @?= []
            totalSpawned st @?= 1
            atSpawnPlace 0.5 st
        | old <- [running, over], seed <- [2 .. 6] ]
      -- an Aspect that arrives behind the Summary counts too
      let resized = foldl' (flip (step cfg testWords)) over [Aspect 3, Start 2 emptySave, Tick 200]
      atSpawnPlace 3 resized

  , "a Round paused before its first Tick spawns on the first Tick after resuming, and the second Enemy still waits its whole interval" ~: do
      let st0 = step steadyCfg testWords (Start 1 emptySave) initialState
          held = after steadyCfg [Blur, Tick 100, Tick 100.125, Focus, Tick 100.25] st0
      map totalSpawned held @?= replicate 5 0
      let resumed = step steadyCfg testWords (Key 'q') (last held)
          -- this Tick has a dt, which does not count towards the second wait
          sts = after steadyCfg (ticksOf (\i -> 100.375 + 0.125 * i) 10) resumed
      map totalSpawned sts @?= replicate 8 1 <> [2, 2, 2]
      map (.sinceSpawn) (take 1 sts) @?= [0]

  , "a blur right after the first Enemy: the second waits its interval of Round time" ~: do
      let first = step steadyCfg testWords (Tick 100) (step steadyCfg testWords (Start 1 emptySave) initialState)
          back = last (after steadyCfg [Blur, Tick 150, Focus, Key 'q'] first)
          sts = after steadyCfg (ticksOf (\i -> 150.125 + 0.125 * i) 8) back
      totalSpawned back @?= 1
      map totalSpawned sts @?= replicate 7 1 <> [2, 2]

  , "a first Enemy with no Word to draw is owed from the first Tick" ~: do
      let cfg = tinyCfg { firstStage = 5, lastStage = 5 }
          st = step cfg testWords (Tick 100) (step cfg testWords (Start 1 emptySave) initialState)
      (st.enemies, st.spawnOwed) @?= ([], True)
  ]

-- | An Enemy at a point (from the Player) with a Word of n letters, as the
-- centre and half-size of its square (1 by 1) and of its Word's text (0.5 a
-- letter by 1, centred 1.3 below). Written out here, apart from
-- 'Game.Layout', so the rows check the rule's numbers too.
rectsAt :: Int -> (Double, Double) -> [((Double, Double), (Double, Double))]
rectsAt n (x, y) = [ ((x, y), (0.5, 0.5)), ((x, y - 1.3), (0.25 * fromIntegral n, 0.5)) ]

-- | How far a rectangle reaches into a window of this half-size around the
-- Player: positive when they overlap, 0 when they touch, negative when apart.
reachInto :: (Double, Double) -> ((Double, Double), (Double, Double)) -> Double
reachInto (hx, hy) ((x, y), (a, b)) = min (hx + a - abs x) (hy + b - abs y)

-- | The half-size of the slide window.
slideWindow :: Settings -> Double -> (Double, Double)
slideWindow cfg aspect = (half * aspect, half)
  where half = (1 + cfg.cameraFollow) * cfg.worldHeight / 2

-- | The deeper of an Enemy's two rectangles into the slide window, at a
-- distance along a ray.
intoWindow :: Settings -> Double -> Double -> Int -> Double -> Double
intoWindow cfg aspect angle n d =
  maximum (map (reachInto (slideWindow cfg aspect)) (rectsAt n (d * cos angle, d * sin angle)))

-- | 'spawnDistance' at the default settings and a given angle in degrees.
distanceAt :: Settings -> Double -> Double -> Int -> Double
distanceAt cfg aspect degrees = spawnDistance cfg aspect (degrees * pi / 180)

spawnPlaceTests :: Test
spawnPlaceTests = TestLabel "spawn place" $ TestList
  [ "square and Word are wholly outside the slide window, one touches it, nothing nearer does, nothing further comes back" ~:
      sequence_
        [ do
            let cfg = defaultSettings { worldHeight = h, cameraFollow = f }
                d = distanceAt cfg aspect degrees n
                into = intoWindow cfg aspect (degrees * pi / 180) n
                row = show (h, f, aspect, degrees, n, d)
            assertBool ("outside " <> row) (into d <= 1e-9)
            assertBool ("touching " <> row) (into d >= -1e-9)
            assertBool ("just nearer overlaps " <> row) (into (d - 1e-6) > 1e-9)
            assertBool ("every nearer distance overlaps " <> row) (all (\k -> into (d * k / 40) > 0) [0 .. 39])
            assertBool ("further stays outside " <> row) (all (\k -> into (d + k) <= 1e-9) [0.001, 0.1, 0.5, 1, 2, 5, 20, 200])
        | h <- [8, 26, 60], f <- [0, 0.1, 0.6], aspect <- [0.3, 0.46, 1, 4 / 3, 16 / 9, 21 / 9, 32 / 9, 5]
        , degrees <- [0, 5 .. 355], n <- [3, 8] ]

  , "at the defaults on 16:9, straight up, down and sideways, Words of 3 and 8 letters" ~: do
      -- the window's half-size: 1.1 * 17.5 high, 1.1 * 17.5 * 16 / 9 wide
      let side = 1.1 * 17.5 * 16 / 9
          at = distanceAt defaultSettings (16 / 9)
      sequence_
        [ do
            -- up, the Word is the last part to leave: its bottom is 1.8 below the centre
            assertNear "up" 1e-9 (19.25 + 1.8) (at 90 n)
            -- down, the square is: its top is 0.5 above
            assertNear "down" 1e-9 (19.25 + 0.5) (at 270 n)
            assertNear "right" 1e-9 (side + text) (at 0 n)
            assertNear "left" 1e-9 (side + text) (at 180 n)
        | (n, text) <- [(3 :: Int, 0.75 :: Double), (8, 2)] ]

  , "diagonals: the part that leaves last decides, so the Word's length counts only where its sides do" ~: do
      let s2 = sqrt 2
      -- 16:9: up the top edge is reached first, and the Word's bottom decides
      assertNear "16:9 up right" 1e-9 (21.05 * s2) (distanceAt defaultSettings (16 / 9) 45 3)
      assertNear "16:9 down left" 1e-9 (19.75 * s2) (distanceAt defaultSettings (16 / 9) 225 8)
      -- a square view: up the Word's side decides for 3 letters, its bottom for 8
      assertNear "1:1 up right, 3" 1e-9 (20 * s2) (distanceAt defaultSettings 1 45 3)
      assertNear "1:1 up left, 8" 1e-9 (21.05 * s2) (distanceAt defaultSettings 1 135 8)
      assertNear "1:1 down right, 8" 1e-9 (19.75 * s2) (distanceAt defaultSettings 1 315 8)
      -- a narrow view: the sides decide
      assertNear "1:2 up right, 8" 1e-9 ((9.625 + 2) * s2) (distanceAt defaultSettings 0.5 45 8)

  , "spawnRadius is extra distance along the ray" ~:
      sequence_
        [ assertNear (show (radius, aspect, degrees, n)) 1e-9
            (distanceAt defaultSettings aspect degrees n + radius)
            (distanceAt defaultSettings { spawnRadius = radius } aspect degrees n)
        | radius <- [0.25, 1, 5], aspect <- [0.46, 16 / 9, 32 / 9], degrees <- [0, 30, 90, 135, 200, 270, 315], n <- [3, 8] ]

  , "with cameraFollow 0 the window is the default view; a stronger follow moves the place out" ~: do
      let at f = distanceAt defaultSettings { cameraFollow = f } (16 / 9)
      assertNear "up" 1e-9 (17.5 + 1.8) (at 0 90 3)
      assertNear "down" 1e-9 (17.5 + 0.5) (at 0 270 3)
      assertNear "right" 1e-9 (17.5 * 16 / 9 + 2) (at 0 0 8)
      assertNear "up, follow 0.6" 1e-9 (1.6 * 17.5 + 1.8) (at 0.6 90 3)

  , "in play every Enemy appears at its spawn place, for the reported aspect and its Word's length, around the Player" ~:
      sequence_
        [ do
            let ws = mkWords (lettered ['a' .. 'z'] [T.replicate (n - 1) "a"])
                cfg = tinyCfg { firstStage = n - 2, lastStage = n - 2, intervalStart = 0.5, intervalEnd = 0.5, spawnRadius = radius }
                st0 = (step cfg ws (Start 3 emptySave) (step cfg ws (Aspect aspect) initialState)) { playerPos = Vec2 5 (-3) }
                sts = scanl (flip (step cfg ws)) st0 (ticksOf (\i -> 0.1 * i) 120)
                new = [ (b, e) | (a, b) <- zip sts (drop 1 sts), e <- drop (length a.enemies) b.enemies ]
            assertBool "many spawns" (length new >= 20)
            sequence_
              [ do
                  let rel = (e.enemyPos.vx - 5, e.enemyPos.vy + 3)
                      d = distanceToPlayer st e
                      into = intoWindow cfg { spawnRadius = 0 } aspect (angleOf st e) n
                  T.length e.enemyWord @?= n
                  assertNear "distance" 1e-9 (spawnDistance cfg aspect (angleOf st e) n) d
                  assertNear "the window is touched spawnRadius nearer" 1e-9 0 (into (d - radius))
                  assertBool "outside" (all ((<= 1e-9) . reachInto (slideWindow cfg aspect)) (rectsAt n rel))
              | (st, e) <- new ]
        | n <- [3, 8], aspect <- [0.46, 16 / 9, 32 / 9], radius <- [0, 2] ]
  ]

-- | Gaps (in ticks of 0.01 s) between spawns, per Enemy index.
rampTests :: Test
rampTests = TestLabel "ramp" $ TestList
  [ "spawn interval formula: Enemy 1, mid and last of a Stage" ~: do
      spawnInterval tinyCfg 1 @?= 2
      assertNear "mid (6 of 10)" 1e-12 (2 - 5 / 9) (spawnInterval tinyCfg 6)
      spawnInterval tinyCfg 10 @?= 1
      spawnInterval tinyCfg 11 @?= 1
      spawnInterval tinyCfg { enemiesPerStage = 10 } 5 @?= 2 - 4 / 9

  , "the Round's spawns follow the ramp (Enemy 1 at once, Enemy 2 its interval later, up to intervalEnd before the last)" ~: do
      let dt = 0.01
          sts = trace tinyCfg { firstStage = 1, lastStage = 1 } testWords 3 dt 2000
          ts = map fromIntegral (spawnTimes sts) :: [Double]
          gaps = zipWith (-) ts (0 : ts)
          expected = 0 : [ spawnInterval tinyCfg k | k <- [2 .. 10] ]
      -- Tick 0 is the zeroth step; a spawn lands on the first tick at or after it is due.
      assertBool ("at least 10 spawns, got " <> show (length ts)) (length ts >= 10)
      sequence_ [ assertNear ("gap before Enemy " <> show k) 1.5 (e / dt) g
                | (k, e, g) <- zip3 [1 :: Int ..] expected gaps ]
  ]

stageTests :: Test
stageTests = TestLabel "stages" $ TestList
  [ "a Stage's Words are two letters longer than its number" ~:
      map stageLetters [1 .. 6] @?= [3 .. 8]

  , "in play, the Words of each of Stages 1 to 6 are its number plus 2 letters long" ~: do
      let (spawned, _) = climb 11
      nub [ (s, T.length w) | (_, w, s, _, _) <- spawned ] @?= [ (s, s + 2) | s <- [1 .. 6] ]

  , "with Words of up to 14 letters in the list, Rounds spawn only 3 to 8, each its Stage's length" ~:
      sequence_
        [ do
            let (spawned, final) = climbWith longClimbWords seed
            [ (w, s) | (_, w, s, _, _) <- spawned, T.length w /= stageLetters s ] @?= []
            sort (nub [ T.length w | (_, w, _, _, _) <- spawned ]) @?= [3 .. 8]
            final.currentStage @?= 6
        | seed <- [1 .. 20] ]

  , "Words of 9 letters and more in the list change nothing: a seed gives the same Round" ~:
      sequence_ [ climbWith longClimbWords seed @?= climb seed | seed <- [1 .. 20] ]

  , "a spawn with no free Word of its Stage's length is owed, never given a longer one" ~:
      sequence_
        [ do
            let own = lettered "ab" [T.replicate (stageLetters s - 1) "a"]
                ws = mkWords (own <> lettered ['a' .. 'h'] [ T.replicate (n - 1) "b" | n <- [stageLetters s + 1 .. 14] ])
                st = runTicks tinyCfg { firstStage = s, lastStage = s } ws 3 0.125 320
            sort (map (.enemyWord) st.enemies) @?= own
            st.spawnOwed @?= True
        | s <- [1 .. 6] ]

  , "Stage advances after enemiesPerStage spawns, not before" ~: do
      let sts = trace tinyCfg testWords 5 0.02 3000
          afterN n = [ st | st <- sts, totalSpawned st == n ]
      case (afterN 9, afterN 10, afterN 11) of
        (a : _, b : _, c : _) -> do
          a.currentStage @?= 1
          b.currentStage @?= 2
          spawnedIn b 1 @?= 10
          c.currentStage @?= 2
          spawnedIn c 2 @?= 1
          map (.enemyStage) c.enemies @?= replicate 10 1 <> [2]
          map (T.length . (.enemyWord)) c.enemies @?= replicate 10 3 <> [4]
        _ -> assertFailure "not enough spawns"

  , "at the default settings the ramp spans 100 spawns: 2 s at the first, 0.7 s at the 100th, then Stage 2 starts again at 2 s" ~: do
      let cfg = defaultSettings { startingLives = 100, gracePeriod = 10 }
          -- No letter starts more than two Words on screen, so 100 Enemies
          -- never fit: the field is emptied after every Tick (all Killed).
          cleared st = st { enemies = [] }
          sts = scanl (\st i -> step cfg testWords i (cleared st)) (step cfg testWords (Start 5 emptySave) initialState)
            (ticksOf (\i -> 100 + 0.1 * i) 2500)
          afterN n = [ st | st <- sts, totalSpawned st == n ]
      assertNear "spawn 1" 1e-12 2 (spawnInterval defaultSettings 1)
      assertNear "spawn 100" 1e-9 0.7 (spawnInterval defaultSettings 100)
      assertNear "spawn 101 is the next Stage's first" 1e-12 2 (spawnInterval defaultSettings 1)
      case (afterN 99, afterN 100, afterN 101) of
        (a : _, b : _, c : _) -> do
          a.currentStage @?= 1
          b.currentStage @?= 2
          spawnedIn b 1 @?= 100
          c.currentStage @?= 2
          spawnedIn c 2 @?= 1
          map (.enemyStage) c.enemies @?= [2]
        _ -> assertFailure "not enough spawns"

  , "the ramp restarts at each Stage" ~: do
      let sts = trace tinyCfg testWords 5 0.01 4000
          ts = map fromIntegral (spawnTimes sts) :: [Double]
          gaps = zipWith (-) ts (0 : ts)
          stage2Gaps = take 10 (drop 10 gaps)
      assertBool "20 spawns" (length gaps >= 20)
      sequence_ [ assertNear ("Stage 2 gap " <> show k) 1.5 (spawnInterval tinyCfg k / 0.01) g
                | (k, g) <- zip [1 ..] stage2Gaps ]

  , "the last Stage is endless and holds at intervalEnd" ~: do
      let cfg = tinyCfg { firstStage = 1, lastStage = 1 }
          sts = trace cfg testWords 6 0.01 4000
          ts = map fromIntegral (spawnTimes sts) :: [Double]
          gaps = zipWith (-) ts (0 : ts)
          lateGaps = take 10 (drop 10 gaps)
      assertBool "20+ spawns" (length gaps >= 20)
      mapM_ (assertNear "late gap = intervalEnd" 1.5 (1 / 0.01)) lateGaps
      let final = last sts
      final.currentStage @?= 1
      assertBool "more than enemiesPerStage spawned in the last Stage" (spawnedIn final 1 > 10)

  , "firstStage from the Settings is where the Round starts" ~: do
      let st = runTicks tinyCfg { firstStage = 2, lastStage = 2 } testWords 1 0.05 400
      assertBool "spawned" (not (null st.enemies))
      map (.enemyStage) st.enemies @?= map (const 2) st.enemies
  ]

movementTests :: Test
movementTests = TestLabel "movement" $ TestList
  [ "spawn angles vary" ~: do
      let st = runTicks tinyCfg { firstStage = 1, lastStage = 1 } testWords 1 0.05 1000
          angles = [ atan2 e.enemyPos.vy e.enemyPos.vx | e <- st.enemies ]
      assertBool "ten Enemies or more" (length angles >= 10)
      assertBool "not all the same angle" (length (nub (map (\a -> round (a * 100) :: Int) angles)) > 5)
      assertBool "both signs of x and y appear" (any (\e -> e.enemyPos.vx > 0) st.enemies && any (\e -> e.enemyPos.vx < 0) st.enemies
        && any (\e -> e.enemyPos.vy > 0) st.enemies && any (\e -> e.enemyPos.vy < 0) st.enemies)

  , "an Enemy moves toward the Player at enemySpeed units per second, along its ray" ~: do
      let slow = tinyCfg { intervalStart = 10, intervalEnd = 10 }
          st0 = handPlaced [Enemy 0 (Vec2 6 8) "cat" 1] (step slow testWords (Start 1 emptySave) initialState)
          st = foldl' (flip (step slow testWords)) st0 (ticksOf (\i -> i * 0.1) 20)
      case st.enemies of
        [e] -> do
          assertNear "distance after 2 s at speed 1" 1e-9 8 (distanceToPlayer st e)
          assertNear "same ray (x/y)" 1e-9 (6 / 8) (e.enemyPos.vx / e.enemyPos.vy)
        _ -> assertFailure "one Enemy"

  , "an Enemy stops at contact distance and parks; the Player does not move" ~: do
      let cfg = tinyCfg { intervalStart = 10, intervalEnd = 10, enemySpeed = 5 }
          st0 = handPlaced [Enemy 0 (Vec2 6 8) "cat" 1] (step cfg testWords (Start 1 emptySave) initialState)
          ticks n = foldl' (flip (step cfg testWords)) st0 (ticksOf (\i -> i * 0.1) n)
          parked = ticks 40
          later = ticks 80
      assertNear "contact distance is 0.6 + 0.5" 1e-12 1.1 contactDistance
      case (parked.enemies, later.enemies) of
        ([e], [l]) -> do
          assertNear "contact distance" 1e-9 contactDistance (distanceToPlayer parked e)
          assertNear "x unchanged" 1e-9 e.enemyPos.vx l.enemyPos.vx
          assertNear "y unchanged" 1e-9 e.enemyPos.vy l.enemyPos.vy
        _ -> assertFailure "one Enemy"
      parked.playerPos @?= Vec2 0 0
      later.playerPos @?= Vec2 0 0

  , "an Enemy does not overshoot in the Tick that reaches contact" ~: do
      let cfg = tinyCfg { intervalStart = 10, intervalEnd = 10, enemySpeed = 5, maxTickDt = 0.5 }
          st0 = handPlaced [Enemy 0 (Vec2 1.5 0) "cat" 1] (step cfg testWords (Start 1 emptySave) initialState)
          st = foldl' (flip (step cfg testWords)) st0 [Tick 0, Tick 0.5]
      case st.enemies of
        [e] -> assertNear "x" 1e-9 contactDistance e.enemyPos.vx
        _ -> assertFailure "one Enemy"
  ]

wordTests :: Test
wordTests = TestLabel "words in play" $ TestList
  [ "no two Words on screen are equal, at any point of a long Round" ~:
      sequence_ [ assertBool ("duplicate at step " <> show i) (length (nub ws') == length ws')
                | (i, st) <- zip [0 :: Int ..] (trace tinyCfg testWords 4 0.05 4000)
                , let ws' = map (.enemyWord) st.enemies ]

  , "a Word is of its Stage's length" ~: do
      let st = runTicks tinyCfg testWords 4 0.05 3000
      assertBool "Enemies" (length st.enemies > 10)
      mapM_ (\e -> T.length e.enemyWord @?= e.enemyStage + 2) st.enemies

  , "a bucket smaller than the Enemies needed owes the spawn: never a duplicate, never a crash" ~: do
      let cfg = tinyCfg { firstStage = 3, lastStage = 3, intervalStart = 0.5, intervalEnd = 0.5 }
          sts = trace cfg testWords 3 0.05 2000
          final = last sts
      length final.enemies @?= 8 -- the 8 five-letter Words
      length (nub (map (.enemyWord) final.enemies)) @?= 8
      totalSpawned final @?= 8
      final.spawnOwed @?= True

  , "a Stage with no Words spawns nothing and does not crash" ~: do
      let cfg = tinyCfg { firstStage = 5, lastStage = 5 }
          final = runTicks cfg testWords 3 0.05 600
      final.enemies @?= []
      final.phase @?= Running

  , "a Round keeps its bag: with every Enemy gone at once, each Word is spawned once before any repeats" ~:
      sequence_
        [ do
            -- twelve three-letter Words; the field is emptied before every Tick
            let go i st
                  | i > 72 = []
                  | otherwise =
                      let next = step ruleCfg abcWords (Tick (100 + fromIntegral i)) st { enemies = [], sinceSpawn = 1 }
                      in map (.enemyWord) next.enemies <> go (i + 1) next
                spawned = go (1 :: Int) (step ruleCfg abcWords (Start seed emptySave) initialState)
            length spawned @?= 72
            sequence_ [ length (nub (take 12 (drop (12 * k) spawned))) @?= 12 | k <- [0 .. 5] ]
        | seed <- [1 .. 10] ]

  , "a Word freed from the screen is drawn again once its letter goes back into the bag" ~: do
      -- all 8 Words used; remove one Enemy; the next spawn must be that Word
      let cfg = tinyCfg { firstStage = 3, lastStage = 3, intervalStart = 0.5, intervalEnd = 0.5 }
          full = runTicks cfg testWords 3 0.05 2000
          freed = case full.enemies of
            e : rest -> (e.enemyWord, full { enemies = rest })
            [] -> error "no Enemies"
          (gone, st1) = freed
          st2 = foldl' (flip (step cfg testWords)) st1 (ticksOf (\i -> 1000 + i * 0.05) 60)
      assertBool "respawned the freed Word" (gone `elem` map (.enemyWord) st2.enemies)
  ]

-- | The three places (first spawned, middle, last) for a letter's Word.
orders :: [(Text, Text, Text)]
orders = [("ant", "bee", "cat"), ("cat", "ant", "bee"), ("bee", "cat", "ant")]

-- | Three-letter Words, four for each of the letters a, b and c, and four-letter
-- Words for a to d.
abcWords :: Words
abcWords = mkWords
  ( ["ant", "apt", "arm", "ash", "bat", "bed", "bee", "bud", "cab", "cat", "cow", "cub"]
  <> ["axle", "bear", "cart", "door"] )

-- | One Stage, a spawn every second.
ruleCfg :: Settings
ruleCfg = tinyCfg { firstStage = 1, lastStage = 1, intervalStart = 1, intervalEnd = 1 }

-- | An Enemy at a distance to the right of the Player.
enemyOn :: Int -> Double -> Text -> Enemy
enemyOn i d w = Enemy i (Vec2 d 0) w (T.length w - 2)

-- | A Round with these Enemies on screen and a spawn falling due at the Tick
-- time 100.
dueWith :: Seed -> [Enemy] -> GameState
dueWith seed es = (step ruleCfg abcWords (Start seed emptySave) initialState)
  { enemies = es, nextEnemyId = 100, lastTime = Just 100, sinceSpawn = 1 }

-- | The start letter of the Word spawned by a Tick ('Nothing': no spawn).
spawnedLetter :: Double -> GameState -> Maybe Char
spawnedLetter t st = case drop (length st.enemies) (step ruleCfg abcWords (Tick t) st).enemies of
  [e] -> Just (T.head e.enemyWord)
  _ -> Nothing

-- | The start letters spawned over several seeds with these Enemies on screen.
lettersOver :: [Enemy] -> [Maybe Char]
lettersOver es = nub [ spawnedLetter 100 (dueWith seed es) | seed <- [1 .. 30] ]

-- | Types the Word of the closest Enemy whose Word starts with the letter. The
-- rows that use it are about spawning, and some of their Enemies have only just
-- spawned, off screen: the letters are typed in a view so high that every Word
-- is Visible, and the Round's own world height is put back afterwards.
killClosest :: Settings -> Words -> Char -> GameState -> GameState
killClosest cfg ws c st = case focusedEnemy focused of
  Just e -> restore (foldl' (flip (step seeing ws . Key)) focused (T.unpack (T.drop 1 e.enemyWord)))
  Nothing -> st
  where
    seeing = cfg { worldHeight = 1e6 }
    focused = step seeing ws (Key c) st
    restore s = s { liveSettings = st.liveSettings }

firstLetters :: GameState -> [Char]
firstLetters st = map (T.head . (.enemyWord)) st.enemies

-- | At most two Words on screen start with a letter, and no two are equal.
screenHolds :: GameState -> Bool
screenHolds st =
  all (\c -> length (filter (== c) (firstLetters st)) <= 2) (firstLetters st)
  && length (nub ws) == length ws
  where ws = map (.enemyWord) st.enemies

startLetterTests :: Test
startLetterTests = TestLabel "start letters" $ TestList
  [ "an Available Letter is taken before any repeat, however close the others" ~:
      lettersOver [ enemyOn 0 20 "ant", enemyOn 1 3 "bee" ] @?= [Just 'c']

  , "the letter repeated is the closest Enemy's, neither the first nor the last spawned" ~:
      sequence_
        [ lettersOver [ enemyOn 0 20 first, enemyOn 1 5 closest, enemyOn 2 12 lastOne ] @?= [Just (T.head closest)]
        | (first, closest, lastOne) <- orders ]

  , "the closest is read from the positions, not from the order of the Enemies" ~:
      lettersOver [ enemyOn 2 12 "cat", enemyOn 1 5 "bee", enemyOn 0 20 "ant" ] @?= [Just 'b']

  , "a tie in the distance goes to the earlier spawn" ~: do
      let tie i w j v = [ enemyOn 0 20 "ant", Enemy i (Vec2 5 0) w 1, Enemy j (Vec2 0 (-5)) v 1 ]
      lettersOver (tie 1 "bee" 2 "cat") @?= [Just 'b']
      lettersOver (tie 1 "cat" 2 "bee") @?= [Just 'c']
      -- and the list's order does not decide
      lettersOver (tie 2 "cat" 1 "bee") @?= [Just 'b']

  , "distances equal to a millionth of a unit tie, as for Focus" ~:
      lettersOver [ enemyOn 0 20 "ant", enemyOn 1 (5 + 1e-9) "bee", enemyOn 2 5 "cat" ] @?= [Just 'b']

  , "the distance is the one at the spawn, after the Tick's movement" ~: do
      -- Enemy 2 is parked; Enemy 1 reaches contact in this Tick, so they tie
      let es = [ enemyOn 0 20 "ant", enemyOn 1 1.15 "bee", enemyOn 2 contactDistance "cat" ]
          due seed = (dueWith seed es) { sinceSpawn = 0.9375 }
      nub [ spawnedLetter 100.0625 (due seed) | seed <- [1 .. 30] ] @?= [Just 'b']

  , "a letter with no Word of the Stage's length is skipped for the next closest" ~:
      lettersOver [ enemyOn 0 20 "ant", enemyOn 1 3 "door", enemyOn 2 5 "bee", enemyOn 3 12 "cat" ] @?= [Just 'b']

  , "Words that are not Visible count too: their letters are taken, and the closest is repeated" ~: do
      -- both far off the screen
      let hidden = [ enemyOn 0 100 "ant", enemyOn 1 60 "bee" ]
      assertBool "hidden" (not (any (wordVisible (dueWith 1 hidden)) hidden))
      lettersOver hidden @?= [Just 'c']
      -- the closest Enemy of all is hidden, below the screen
      let below = Enemy 2 (Vec2 0 (-30)) "cat" 1
          full = [ enemyOn 0 40 "ant", enemyOn 1 45 "bee", below ]
      assertBool "hidden below" (not (wordVisible (dueWith 1 full) below))
      lettersOver full @?= [Just 'c']

  , "Words of every Stage on screen count" ~: do
      lettersOver [ enemyOn 0 20 "bear", enemyOn 1 3 "cart" ] @?= [Just 'a']
      lettersOver [ enemyOn 0 3 "bear", enemyOn 1 4 "bush", enemyOn 2 9 "cart", enemyOn 3 12 "ant" ] @?= [Just 'c']

  , "no letter starts more than two Words: nothing spawns" ~:
      lettersOver [ enemyOn 0 3 "ant", enemyOn 1 4 "apt", enemyOn 2 5 "bat", enemyOn 3 6 "bee", enemyOn 4 7 "cat", enemyOn 5 8 "cow" ]
        @?= [Nothing]

  , "first letters are distinct until they run out, then repeat the closest first, up to the limit" ~:
      sequence_
        [ do
            let ws = mkWords (lettered "abcdefgh" ["aa", "bb", "cc"])
                -- standing Enemies: how close each is stays as it spawned
                cfg = tinyCfg { firstStage = 1, lastStage = 1, enemiesPerStage = 200, intervalStart = 0.5, intervalEnd = 0.5, enemySpeed = 0 }
                st = runTicks cfg ws seed 0.05 600
                (once, again) = splitAt 8 (firstLetters st)
                closestFirst = sortOn (\e -> (distanceKey st e, e.enemyId)) (take 8 st.enemies)
            sort once @?= "abcdefgh"
            again @?= map (T.head . (.enemyWord)) closestFirst
            assertBool "no equal Words" (screenHolds st)
        | seed <- [1 .. 20] ]

  , "the same holds with the closest Enemies parked on the Player" ~:
      sequence_
        [ do
            let ws = mkWords (lettered "abcdefgh" ["aa", "bb"])
                cfg = tinyCfg { firstStage = 1, lastStage = 1, enemiesPerStage = 200, intervalStart = 5, intervalEnd = 5, enemySpeed = 5 }
                st = runTicks cfg ws seed 0.1 1000
                (once, again) = splitAt 8 (firstLetters st)
            length st.enemies @?= 16
            assertBool "the first eight are parked" (all (\e -> distanceToPlayer st e < contactDistance + 1e-6) (take 8 st.enemies))
            again @?= once
        | seed <- [1 .. 5] ]

  , "after a Kill a Repeated Letter can be repeated again" ~: do
      -- a is used twice; of the others b is the closest
      let st = dueWith 1 [ enemyOn 0 3 "ant", enemyOn 1 2 "apt", enemyOn 2 6 "bee", enemyOn 3 9 "cat" ]
          killed = killClosest ruleCfg abcWords 'a' st
      spawnedLetter 100 st @?= Just 'b'
      map (.enemyWord) killed.enemies @?= ["ant", "bee", "cat"]
      nub [ spawnedLetter 100 (killClosest ruleCfg abcWords 'a' (dueWith seed st.enemies)) | seed <- [1 .. 30] ] @?= [Just 'a']

  , "after a Kill a letter with no Word left on screen is available again" ~: do
      -- b, the closest, would be repeated; killing the only a-Word frees a
      let es = [ enemyOn 0 9 "ant", enemyOn 1 2 "bee", enemyOn 2 6 "cat" ]
          killed seed = killClosest ruleCfg abcWords 'a' (dueWith seed es)
      lettersOver es @?= [Just 'b']
      map (.enemyWord) (killed 1).enemies @?= ["bee", "cat"]
      nub [ spawnedLetter 100 (killed seed) | seed <- [1 .. 30] ] @?= [Just 'a']

  , "a Repeated Letter is available only when both its Words are gone" ~: do
      let es = [ enemyOn 0 3 "ant", enemyOn 1 2 "apt", enemyOn 2 6 "bee", enemyOn 3 9 "bud", enemyOn 4 12 "cat" ]
          both seed = killClosest ruleCfg abcWords 'a' (killClosest ruleCfg abcWords 'a' (dueWith seed es))
      lettersOver es @?= [Just 'c']
      nub [ spawnedLetter 100 (both seed) | seed <- [1 .. 30] ] @?= [Just 'a']

  , "in play, a letter freed by a Kill comes back about as often as any other free letter" ~: do
      -- Ten letters, six on screen after each Kill: four are free, one of them
      -- just freed. A pick that favoured passed-over Words would mostly take it.
      let ws = mkWords (lettered ['a' .. 'j'] [ T.pack [x, y] | x <- "abc", y <- "abc" ])
          cfg = ruleCfg { enemiesPerStage = 1000 }
          spawnOne i st = step cfg ws (Tick (100 + fromIntegral i)) st { sinceSpawn = 1 }
          play seed = go (1 :: Int) (step cfg ws (Start seed emptySave) initialState)
          go i st
            | i > 200 = []
            | length st.enemies < 6 = go (i + 1) (spawnOne i st)
            | otherwise = case st.enemies of
                oldest : _ ->
                  let freed = T.head oldest.enemyWord
                      next = spawnOne i (killClosest cfg ws freed st)
                  in case reverse next.enemies of
                       new : _ -> (T.head new.enemyWord == freed) : go (i + 1) next
                       [] -> []
                [] -> []
          back = concatMap play [1 .. 5]
          share = fromIntegral (length (filter id back)) / fromIntegral (length back) :: Double
      assertBool "many Kills" (length back > 800)
      assertBool ("the freed letter came back in " <> show share <> " of the spawns (a quarter expected)")
        (share > 0.15 && share < 0.35)

  , "every spawn of Rounds with Kills follows the rule (an independent reading of it)" ~: do
      let tallies = [ checkRound seed | seed <- [1 .. 25] ]
      mapM_ (\(bad, _) -> bad @?= []) tallies
      -- the Rounds reach every case
      let total f = sum (map (f . snd) tallies)
      assertBool "Available Letter spawns" (total (\(a, _, _) -> a) > 100)
      assertBool "repeat spawns" (total (\(_, r, _) -> r) > 100)
      assertBool "Ticks with a spawn owed" (total (\(_, _, o) -> o) > 100)
  ]

-- | The list of 'checkRound': seven start letters with one to five Words of each
-- length, so letters run out, have no Word and exhaust the bag.
unevenList :: [Text]
unevenList = concat
  [ lettered "a" ["aa", "bb", "cc", "dd", "ee"], lettered "b" ["aa", "bb", "cc", "dd"]
  , lettered "c" ["aa", "bb", "cc"], lettered "d" ["aa", "bb"], lettered "e" ["aa"]
  , lettered "a" ["aaa"], lettered "d" ["aaa", "bbb"], lettered "f" ["aaa", "bbb"]
  , lettered "g" ["aaa"] ]

-- | A Round of two Stages with a Kill every few Ticks, checking every Tick
-- against the rule as the spec words it. Gives the breaches, and how many
-- spawns took an Available Letter, how many repeated one and how many Ticks
-- ended with a spawn owed.
checkRound :: Seed -> ([String], (Int, Int, Int))
checkRound seed = go (0 :: Int) (step cfg ws (Start seed emptySave) initialState) [] (0, 0, 0)
  where
    ws = mkWords unevenList
    cfg = tinyCfg { firstStage = 1, lastStage = 2, enemiesPerStage = 40, intervalStart = 0.5, intervalEnd = 0.5, enemySpeed = 3 }
    go i st bad tally@(a, r, o)
      | i > 1500 = (bad, tally)
      | otherwise =
          let ticked = step cfg ws (Tick (100 + 0.125 * fromIntegral i)) st
              new = drop (length st.enemies) ticked.enemies
              -- the other Enemies where they are at the spawn
              others = take (length st.enemies) ticked.enemies
              used = map (T.head . (.enemyWord)) others
              words' = map (.enemyWord) others
              stageList = [ w | w <- unevenList, T.length w == st.currentStage + 2 ]
              hasWordOffScreen c = any (\w -> T.head w == c && w `notElem` words') stageList
              available = [ c | c <- nub (map T.head stageList), c `notElem` used ]
              repeats = [ T.head e.enemyWord
                        | e <- sortOn (\e -> (distanceKey ticked e, e.enemyId)) others
                        , let c = T.head e.enemyWord, length (filter (== c) used) == 1, hasWordOffScreen c ]
              allowed c
                | not (null available) = c `elem` available
                | otherwise = take 1 repeats == [c]
              breach msg = [ "seed " <> show seed <> " tick " <> show i <> ": " <> msg ]
              (bad', tally') = case new of
                [e] ->
                  let c = T.head e.enemyWord
                  in ( [ b | not (allowed c && e.enemyWord `elem` stageList && e.enemyWord `notElem` words'), b <- breach ("spawned " <> T.unpack e.enemyWord) ]
                     , if null available then (a, r + 1, o) else (a + 1, r, o) )
                [] ->
                  ( [ b | ticked.spawnOwed, not (null available && null repeats), b <- breach "owed though a Word could be drawn" ]
                  , if ticked.spawnOwed then (a, r, o + 1) else tally )
                _ -> (breach "two spawns in a Tick", tally)
              -- Kill one Enemy now and then, a different place in the list each time
              killed = case drop ((i * 7) `mod` max 1 (length ticked.enemies)) ticked.enemies of
                e : _ | i `mod` 6 == 5 -> killClosest cfg ws (T.head e.enemyWord) ticked
                _ -> ticked
              held = [ b | not (screenHolds killed), b <- breach "three Words of a letter, or equal Words" ]
          in go (i + 1) killed (bad <> bad' <> held) tally'

-- | Six Enemies fill the letters a, b and c; Stages of seven.
owedCfg :: Settings
owedCfg = tinyCfg { firstStage = 1, lastStage = 2, enemiesPerStage = 7, intervalStart = 1, intervalEnd = 1, maxTickDt = 0.5 }

-- | A Round that has had a spawn owed for a long time, and its last Tick time.
blocked :: (GameState, Double)
blocked = (runTicks owedCfg abcWords 3 0.125 320, 140)

-- | Ticks 0.125 s apart after a time; gives the states.
tickOn :: Double -> Int -> GameState -> [GameState]
tickOn t0 n st = drop 1 (scanl (\s i -> step owedCfg abcWords (Tick (t0 + 0.125 * fromIntegral i)) s) st [1 .. n])

owedTests :: Test
owedTests = TestLabel "owed spawns" $ TestList
  [ "while nothing can spawn the Stage counters, ids, bags and generator stay" ~: do
      let (st, t) = blocked
          later = last (tickOn t 400 st)
      length st.enemies @?= 6
      sort (firstLetters st) @?= "aabbcc"
      st.spawnOwed @?= True
      later.spawnOwed @?= True
      (totalSpawned later, spawnedIn later 1, later.currentStage, later.nextEnemyId) @?= (6, 6, 1, 6)
      later.bags @?= st.bags
      later.rng @?= st.rng

  , "the owed spawn is made on the first Tick a Word can be drawn, and not by the Kill itself" ~: do
      let (st, t) = blocked
          killed = killClosest owedCfg abcWords 'b' st
      length killed.enemies @?= 5
      totalSpawned killed @?= 6
      -- even a Tick with dt 0
      let next = step owedCfg abcWords (Tick t) killed
      totalSpawned next @?= 7
      next.spawnOwed @?= False
      next.sinceSpawn @?= 0
      (next.currentStage, spawnedIn next 1) @?= (2, 7)

  , "only one spawn is owed: the next comes a full interval after it, not in a burst" ~: do
      let (st, t) = blocked
          freed = foldl' (flip (killClosest owedCfg abcWords)) st ("abc" :: String)
          -- 24 Ticks: the third spawn ends Stage 1, and a fourth would be due on
          -- the 25th with Stage 2's letter d free
          sts = freed : tickOn t 24 freed
          totals = map totalSpawned sts
          spawnTicks = [ i | (i, a, b) <- zip3 [1 :: Int ..] totals (drop 1 totals), b > a ]
      length freed.enemies @?= 3
      -- 1 s is 8 Ticks
      spawnTicks @?= [1, 9, 17]

  , "a spawn made on time keeps the time past its wait" ~: do
      let sts = trace ruleCfg { maxTickDt = 0.5 } testWords 1 0.375 12
      -- after the first at once, due at 1, 2, 3 and 4 s; Tick i is at 0.375 i s
      spawnTimes sts @?= [0, 3, 6, 8, 11]

  , "a paused Round does not make the owed spawn" ~: do
      let (st, t) = blocked
          killed = step owedCfg abcWords Blur (killClosest owedCfg abcWords 'a' st)
      totalSpawned (last (tickOn t 20 killed)) @?= 6
  ]

determinismTests :: Test
determinismTests = TestLabel "determinism" $ TestList
  [ "the same seed and inputs give the same states" ~:
      trace tinyCfg testWords 77 0.05 1500 @?= trace tinyCfg testWords 77 0.05 1500

  , "a seed gives a fixed sequence of Words, with Kills freeing letters on the way" ~: do
      let cfg = ruleCfg { intervalStart = 0.5, intervalEnd = 0.5 }
          play seed = go (0 :: Int) (step cfg abcWords (Start seed emptySave) initialState)
          go i st
            | i > 800 = []
            | otherwise =
                let ticked = step cfg abcWords (Tick (100 + 0.125 * fromIntegral i)) st
                    new = map (.enemyWord) (drop (length st.enemies) ticked.enemies)
                    next = if i `mod` 9 == 8 then killClosest cfg abcWords ("abc" !! (i `mod` 3)) ticked else ticked
                in new <> go (i + 1) next
      assertBool "many spawns" (length (play 5) > 50)
      play 5 @?= play 5
      assertBool "another seed, another sequence" (play 5 /= play 6)

  , "a seed gives these Words and angles (recorded from the build before the spawn places changed)" ~: do
      let sts = trace tinyCfg testWords 7 0.1 400
          spawned = take 8 [ (e.enemyWord, angleOf b e) | (a, b) <- zip sts (drop 1 sts), e <- drop (length a.enemies) b.enemies ]
          recorded =
            [ ("qbb", 2.326313950272582), ("zba", 1.7009813918201324), ("obb", -2.6649202904689973)
            , ("sbb", 1.3408707827945077), ("wba", -9.404293680192245e-2), ("eba", -0.8435746212666697)
            , ("hba", -2.348110608025429), ("aaa", 1.3350524394990357) ]
      map fst spawned @?= map fst recorded
      sequence_ [ assertNear ("angle of " <> T.unpack w) 1e-9 x y | ((w, x), (_, y)) <- zip recorded spawned ]

  , "a seed gives this Round across the Stages (Ticks, Words and Stages recorded before the Stages took their name; places re-recorded for the 35-unit view and the 8 by 16 text)" ~: do
      let (spawned, final) = climb 11
          -- Tick, Word, Stage and place of each spawn
          recordedSpawns =
            [ (0, "fbb", 1, -34.72222222222222, -19.695312281356603)
            , (17, "aaa", 1, -12.60255185833995, -19.75)
            , (31, "cbb", 1, 34.97222222222222, -12.07763776269337)
            , (41, "dbb", 1, 18.935329926076403, 21.05)
            , (48, "baa", 1, -34.97222222222222, -9.543954319862712)
            , (68, "gaac", 2, -14.81894611894742, 21.05)
            , (85, "haac", 2, -0.9818921683836315, 21.05)
            , (98, "abbb", 2, -6.047940724809795, 21.05)
            , (108, "eaac", 2, 6.138573615327304, -19.75)
            , (115, "caaa", 2, -35.22222222222222, 15.800079137041674)
            , (135, "baaac", 3, -1.2200496001735741, -19.75)
            , (152, "faaaa", 3, -8.928911367672443e-2, 21.05)
            , (166, "daaaa", 3, 1.0712303837830069e-2, -19.75)
            , (176, "gbbbb", 3, -35.47222222222222, 13.031729472739848)
            , (183, "ebbbb", 3, -12.376869207118528, -19.75)
            , (203, "hbbbbb", 4, -20.12309450391244, -19.75)
            , (220, "aaaaac", 4, -34.66169538110514, -19.75)
            , (233, "baaaac", 4, -35.72222222222222, 0.36187189935926795)
            , (243, "caaaaa", 4, -6.662504479765228, -19.75)
            , (250, "faaaac", 4, -9.0332169033452, -19.75)
            , (270, "dbbbbbb", 5, -16.830425099540665, -19.75)
            , (287, "gaaaaac", 5, 35.97222222222222, 1.641921323969608)
            , (301, "eaaaaaa", 5, -5.829660354905517, 21.05)
            , (311, "caaaaaa", 5, 16.369124066593866, 21.05)
            , (318, "faaaaac", 5, -35.97222222222222, 17.130516450623738)
            , (338, "hbbbbbbb", 6, 36.22222222222222, -5.1523504864545)
            , (355, "aaaaaaaa", 6, 7.073567618248422, -19.75)
            ]
          -- id and place of each Enemy left at the end
          recordedLeft =
            [ (18, -2.922666891388743, -8.663809725042258)
            , (19, -4.4579134218495104, -9.746670651617272)
            , (20, -10.99295060093284, -12.899898433008069)
            , (21, 28.67981472675211, 1.309065619478507)
            , (22, -4.254965991701436, 15.364022717026195)
            , (23, 13.361169797113769, 17.181898254606427)
            , (24, -32.180244331383484, 15.324719209682513)
            , (25, 34.044146400471234, -4.842534872412784)
            , (26, 6.904976812637228, -19.279280189217225)
            ]
          steps = map (\(i, w, s, _, _) -> (i, w, s))
      steps spawned @?= steps recordedSpawns
      sequence_
        [ do
            assertNear ("x of " <> T.unpack w) 1e-9 x x'
            assertNear ("y of " <> T.unpack w) 1e-9 y y'
        | ((_, w, _, x, y), (_, _, _, x', y')) <- zip recordedSpawns spawned ]
      map (.enemyId) final.enemies @?= map (\(i, _, _) -> i) recordedLeft
      sequence_
        [ do
            assertNear ("x of Enemy " <> show i) 1e-9 x e.enemyPos.vx
            assertNear ("y of Enemy " <> show i) 1e-9 y e.enemyPos.vy
        | ((i, x, y), e) <- zip recordedLeft final.enemies ]
      -- the Stage reached, Kills, Points and Lives
      (final.currentStage, final.kills, final.roundPoints, final.lives) @?= (6, 18, 27, 100)

  , "another seed gives another game" ~: do
      let a = runTicks tinyCfg testWords 1 0.05 1500
          b = runTicks tinyCfg testWords 2 0.05 1500
      assertBool "different Enemies" (a.enemies /= b.enemies)
      assertBool "same count (the schedule does not depend on the seed)" (totalSpawned a == totalSpawned b)
  ]

-- | Words of 3 to 8 letters, three for each of the start letters a to h.
climbWords :: Words
climbWords = mkWords (climbList [3 .. 8])

-- | 'climbWords' with the Words of 9 to 14 letters too.
longClimbWords :: Words
longClimbWords = mkWords (climbList [3 .. 14])

-- | Three Words of each of these lengths for each of the start letters a to h.
climbList :: [Int] -> [Text]
climbList lengths = concat
  [ lettered ['a' .. 'h'] [ T.replicate (n - 1) "a", T.replicate (n - 1) "b", T.snoc (T.replicate (n - 2) "a") 'c' ]
  | n <- lengths ]

-- | The default rules with 5 Enemies in each of the six Stages, and Lives and
-- Grace to outlast the Round.
climbCfg :: Settings
climbCfg = defaultSettings
  { enemiesPerStage = 5, firstStage = 1, lastStage = 6, startingLives = 100, gracePeriod = 10 }

-- | 45 s of a Round that Kills its oldest Enemy every 2.5 s: every spawn (Tick
-- number, Word, Stage and place), and the state at the end.
climb :: Seed -> ([(Int, Text, Int, Double, Double)], GameState)
climb = climbWith climbWords

-- | 'climb' with a word list.
climbWith :: Words -> Seed -> ([(Int, Text, Int, Double, Double)], GameState)
climbWith ws seed = go 0 (step climbCfg ws (Start seed emptySave) initialState)
  where
    go :: Int -> GameState -> ([(Int, Text, Int, Double, Double)], GameState)
    go i st
      | i > 360 = ([], st)
      | otherwise =
          let ticked = step climbCfg ws (Tick (100 + 0.125 * fromIntegral i)) st
              new = [ (i, e.enemyWord, e.enemyStage, e.enemyPos.vx, e.enemyPos.vy)
                    | e <- drop (length st.enemies) ticked.enemies ]
              next = case ticked.enemies of
                e : _ | i `mod` 20 == 19 -> killClosest climbCfg ws (T.head e.enemyWord) ticked
                _ -> ticked
              (later, end) = go (i + 1) next
          in (new <> later, end)
