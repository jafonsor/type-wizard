module StateTests (stateTests, testWords, runTicks, tinyCfg) where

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

-- | Quick rules: 10 Enemies per Tier, intervals 2 s down to 1 s, Tiers 3 to 4.
-- Lives and Grace are generous (100 Lives, 10 s) so a long scripted Round with
-- parked Enemies does not end before the test is done; the Hit tests set their own.
tinyCfg :: Settings
tinyCfg = defaultSettings
  { enemiesPerTier = 10, firstTier = 3, lastTier = 4
  , intervalStart = 2, intervalEnd = 1, enemySpeed = 1
  , startingLives = 100, gracePeriod = 10 }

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

-- | The first state that has an Enemy.
firstWithEnemy :: [GameState] -> GameState
firstWithEnemy sts = case [ s | s <- sts, not (null s.enemies) ] of
  s : _ -> s
  [] -> error "no Enemy ever spawned"

near :: Double -> Double -> Double -> Bool
near eps a b = abs (a - b) <= eps

assertNear :: String -> Double -> Double -> Double -> Assertion
assertNear msg eps expected actual =
  assertBool (msg <> ": expected " <> show expected <> " got " <> show actual) (near eps expected actual)

stateTests :: Test
stateTests = TestLabel "state" $ TestList
  [ startTests, tickTests, rampTests, tierTests, movementTests, wordTests, startLetterTests, owedTests, determinismTests ]

startTests :: Test
startTests = TestLabel "start" $ TestList
  [ "before Start the state is Idle and Ticks do nothing" ~: do
      initialState.phase @?= Idle
      step tinyCfg testWords (Tick 5) initialState @?= initialState

  , "Start runs the Round: first Tier, empty field, counters 0, Player at the origin" ~: do
      let st = step tinyCfg { firstTier = 5, lastTier = 5 } testWords (Start 42 emptySave) initialState
      st.phase @?= Running
      st.currentTier @?= 5
      st.enemies @?= []
      totalSpawned st @?= 0
      st.playerPos @?= Vec2 0 0
      st.lastTime @?= Nothing

  , "Start snapshots the Settings: later Settings arguments do not change the Round" ~: do
      let cfgA = tinyCfg { enemySpeed = 4 }
          cfgB = tinyCfg { enemySpeed = 0.2, maxTickDt = 0.5 }
          st0 = step cfgA testWords (Start 1 emptySave) initialState
          st1 = foldl' (flip (step cfgB testWords)) st0 [Tick 0, Tick 0.1]
      st1.roundSettings @?= cfgA
      st1.roundSettings.enemySpeed @?= 4

  , "Start resets a Round in progress and keeps the view aspect" ~: do
      let mid = step tinyCfg testWords (Aspect 2) (runTicks tinyCfg testWords 1 0.05 400)
      assertBool "had Enemies" (not (null mid.enemies))
      let again = step tinyCfg { firstTier = 4, lastTier = 4 } testWords (Start 2 emptySave) mid
      again.enemies @?= []
      again.spawnCounts @?= IntMap.empty
      again.currentTier @?= 4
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
      let st0 = (step tinyCfg testWords (Start 1 emptySave) initialState)
            { enemies = [Enemy 0 (Vec2 20 0) "cat" 3] }
          st = foldl' (flip (step tinyCfg testWords)) st0 [Tick 0, Tick 1000]
      case st.enemies of
        [e] -> assertNear "x" 1e-9 (20 - 0.1) e.enemyPos.vx
        _ -> assertFailure "one Enemy"
  ]

-- | Gaps (in ticks of 0.01 s) between spawns, per Enemy index.
rampTests :: Test
rampTests = TestLabel "ramp" $ TestList
  [ "spawn interval formula: Enemy 1, mid and last of a Tier" ~: do
      spawnInterval tinyCfg 1 @?= 2
      assertNear "mid (6 of 10)" 1e-12 (2 - 5 / 9) (spawnInterval tinyCfg 6)
      spawnInterval tinyCfg 10 @?= 1
      spawnInterval tinyCfg 11 @?= 1
      spawnInterval tinyCfg { enemiesPerTier = 10 } 5 @?= 2 - 4 / 9

  , "the Round's spawns follow the ramp (Enemy 1 after intervalStart, last after intervalEnd)" ~: do
      let dt = 0.01
          sts = trace tinyCfg { firstTier = 3, lastTier = 3 } testWords 3 dt 2000
          ts = map fromIntegral (spawnTimes sts) :: [Double]
          gaps = zipWith (-) ts (0 : ts)
          expected = [ spawnInterval tinyCfg k | k <- [1 .. 10] ]
      -- Tick 0 is the zeroth step; a spawn lands on the first tick at or after it is due.
      assertBool ("at least 10 spawns, got " <> show (length ts)) (length ts >= 10)
      sequence_ [ assertNear ("gap before Enemy " <> show k) 1.5 (e / dt) g
                | (k, e, g) <- zip3 [1 :: Int ..] expected gaps ]
  ]

tierTests :: Test
tierTests = TestLabel "tiers" $ TestList
  [ "Tier advances after enemiesPerTier spawns, not before" ~: do
      let sts = trace tinyCfg testWords 5 0.02 3000
          afterN n = [ st | st <- sts, totalSpawned st == n ]
      case (afterN 9, afterN 10, afterN 11) of
        (a : _, b : _, c : _) -> do
          a.currentTier @?= 3
          b.currentTier @?= 4
          spawnedIn b 3 @?= 10
          c.currentTier @?= 4
          spawnedIn c 4 @?= 1
          map (.enemyTier) c.enemies @?= replicate 10 3 <> [4]
          map (T.length . (.enemyWord)) c.enemies @?= replicate 10 3 <> [4]
        _ -> assertFailure "not enough spawns"

  , "at the default settings the ramp spans 100 spawns: 2 s at the first, 0.7 s at the 100th, then Tier 4 starts again at 2 s" ~: do
      let cfg = defaultSettings { startingLives = 100, gracePeriod = 10 }
          -- No letter starts more than two Words on screen, so 100 Enemies
          -- never fit: the field is emptied after every Tick (all Killed).
          cleared st = st { enemies = [] }
          sts = scanl (\st i -> step cfg testWords i (cleared st)) (step cfg testWords (Start 5 emptySave) initialState)
            (ticksOf (\i -> 100 + 0.1 * i) 2500)
          afterN n = [ st | st <- sts, totalSpawned st == n ]
      assertNear "spawn 1" 1e-12 2 (spawnInterval defaultSettings 1)
      assertNear "spawn 100" 1e-9 0.7 (spawnInterval defaultSettings 100)
      assertNear "spawn 101 is the next Tier's first" 1e-12 2 (spawnInterval defaultSettings 1)
      case (afterN 99, afterN 100, afterN 101) of
        (a : _, b : _, c : _) -> do
          a.currentTier @?= 3
          b.currentTier @?= 4
          spawnedIn b 3 @?= 100
          c.currentTier @?= 4
          spawnedIn c 4 @?= 1
          map (.enemyTier) c.enemies @?= [4]
        _ -> assertFailure "not enough spawns"

  , "the ramp restarts at each Tier" ~: do
      let sts = trace tinyCfg testWords 5 0.01 4000
          ts = map fromIntegral (spawnTimes sts) :: [Double]
          gaps = zipWith (-) ts (0 : ts)
          tier4Gaps = take 10 (drop 10 gaps)
      assertBool "20 spawns" (length gaps >= 20)
      sequence_ [ assertNear ("Tier 4 gap " <> show k) 1.5 (spawnInterval tinyCfg k / 0.01) g
                | (k, g) <- zip [1 ..] tier4Gaps ]

  , "the last Tier is endless and holds at intervalEnd" ~: do
      let cfg = tinyCfg { firstTier = 3, lastTier = 3 }
          sts = trace cfg testWords 6 0.01 4000
          ts = map fromIntegral (spawnTimes sts) :: [Double]
          gaps = zipWith (-) ts (0 : ts)
          lateGaps = take 10 (drop 10 gaps)
      assertBool "20+ spawns" (length gaps >= 20)
      mapM_ (assertNear "late gap = intervalEnd" 1.5 (1 / 0.01)) lateGaps
      let final = last sts
      final.currentTier @?= 3
      assertBool "more than enemiesPerTier spawned in the last Tier" (spawnedIn final 3 > 10)

  , "firstTier from the Settings is where the Round starts" ~: do
      let st = runTicks tinyCfg { firstTier = 4, lastTier = 4 } testWords 1 0.05 400
      assertBool "spawned" (not (null st.enemies))
      map (.enemyTier) st.enemies @?= map (const 4) st.enemies
  ]

movementTests :: Test
movementTests = TestLabel "movement" $ TestList
  [ "an Enemy appears on the ring: half-diagonal of the default view plus spawnRadius" ~: do
      let ring = sqrt ((26 * 16 / 9) ^ (2 :: Int) + 26 ^ (2 :: Int)) / 2 + 1
          at = firstWithEnemy (trace tinyCfg testWords 1 0.01 400)
      assertNear "ring formula" 1e-9 ring (spawnRingRadius tinyCfg (16 / 9))
      case at.enemies of
        [e] -> assertNear "distance at spawn" 1e-9 ring (distanceToPlayer at e)
        _ -> assertFailure "one Enemy at the first spawn"

  , "at the default world height 26 and aspect 16:9 the ring lies just outside the view's corner" ~: do
      let hh = defaultSettings.worldHeight / 2
          halfDiagonal = sqrt ((hh * 16 / 9) ^ (2 :: Int) + hh ^ (2 :: Int))
          ring = spawnRingRadius defaultSettings (16 / 9)
      assertNear "half-diagonal of the 26-high view plus spawnRadius" 1e-9 (halfDiagonal + defaultSettings.spawnRadius) ring
      assertBool "outside the view corner" (ring > halfDiagonal)

  , "the ring follows the aspect, the world height and spawnRadius" ~: do
      let cfg = tinyCfg { spawnRadius = 3, worldHeight = 10 }
          st0 = step cfg testWords (Aspect 2) (step cfg testWords (Start 1 emptySave) initialState)
          at = firstWithEnemy (scanl (flip (step cfg testWords)) st0 (ticksOf (\i -> i * 0.1) 40))
      case at.enemies of
        [e] -> assertNear "radius" 1e-9 (sqrt (20 ^ (2 :: Int) + 10 ^ (2 :: Int)) / 2 + 3) (distanceToPlayer at e)
        _ -> assertFailure "one Enemy at the first spawn"

  , "the ring is centred on the Player, not the origin" ~: do
      let st0 = (step tinyCfg testWords (Start 1 emptySave) initialState) { playerPos = Vec2 5 (-3) }
          at = firstWithEnemy (scanl (flip (step tinyCfg testWords)) st0 (ticksOf (\i -> i * 0.1) 40))
      case at.enemies of
        [e] -> do
          assertNear "distance from the Player" 1e-9 (spawnRingRadius tinyCfg (16 / 9)) (distanceToPlayer at e)
          assertBool "and not from the origin" (abs (sqrt (e.enemyPos.vx ^ (2 :: Int) + e.enemyPos.vy ^ (2 :: Int)) - spawnRingRadius tinyCfg (16 / 9)) > 0.1)
        _ -> assertFailure "one Enemy at the first spawn"

  , "spawn angles vary" ~: do
      let st = runTicks tinyCfg { firstTier = 3, lastTier = 3 } testWords 1 0.05 1000
          angles = [ atan2 e.enemyPos.vy e.enemyPos.vx | e <- st.enemies ]
      assertBool "ten Enemies or more" (length angles >= 10)
      assertBool "not all the same angle" (length (nub (map (\a -> round (a * 100) :: Int) angles)) > 5)
      assertBool "both signs of x and y appear" (any (\e -> e.enemyPos.vx > 0) st.enemies && any (\e -> e.enemyPos.vx < 0) st.enemies
        && any (\e -> e.enemyPos.vy > 0) st.enemies && any (\e -> e.enemyPos.vy < 0) st.enemies)

  , "an Enemy moves toward the Player at enemySpeed units per second, along its ray" ~: do
      let st0 = (step tinyCfg { intervalStart = 10, intervalEnd = 10 } testWords (Start 1 emptySave) initialState)
            { enemies = [Enemy 0 (Vec2 6 8) "cat" 3] }
          st = foldl' (flip (step tinyCfg testWords)) st0 (ticksOf (\i -> i * 0.1) 20)
      case st.enemies of
        [e] -> do
          assertNear "distance after 2 s at speed 1" 1e-9 8 (distanceToPlayer st e)
          assertNear "same ray (x/y)" 1e-9 (6 / 8) (e.enemyPos.vx / e.enemyPos.vy)
        _ -> assertFailure "one Enemy"

  , "an Enemy stops at contact distance and parks; the Player does not move" ~: do
      let cfg = tinyCfg { intervalStart = 10, intervalEnd = 10, enemySpeed = 5 }
          st0 = (step cfg testWords (Start 1 emptySave) initialState) { enemies = [Enemy 0 (Vec2 6 8) "cat" 3] }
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
          st0 = (step cfg testWords (Start 1 emptySave) initialState) { enemies = [Enemy 0 (Vec2 1.5 0) "cat" 3] }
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

  , "a Word is of its Tier's length" ~: do
      let st = runTicks tinyCfg testWords 4 0.05 3000
      assertBool "Enemies" (length st.enemies > 10)
      mapM_ (\e -> T.length e.enemyWord @?= e.enemyTier) st.enemies

  , "a bucket smaller than the Enemies needed owes the spawn: never a duplicate, never a crash" ~: do
      let cfg = tinyCfg { firstTier = 5, lastTier = 5, intervalStart = 0.5, intervalEnd = 0.5 }
          sts = trace cfg testWords 3 0.05 2000
          final = last sts
      length final.enemies @?= 8 -- the 8 five-letter Words
      length (nub (map (.enemyWord) final.enemies)) @?= 8
      totalSpawned final @?= 8
      final.spawnOwed @?= True

  , "a Tier with no Words spawns nothing and does not crash" ~: do
      let cfg = tinyCfg { firstTier = 7, lastTier = 7 }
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
      let cfg = tinyCfg { firstTier = 5, lastTier = 5, intervalStart = 0.5, intervalEnd = 0.5 }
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

-- | One Tier, a spawn every second.
ruleCfg :: Settings
ruleCfg = tinyCfg { firstTier = 3, lastTier = 3, intervalStart = 1, intervalEnd = 1 }

-- | An Enemy at a distance to the right of the Player.
enemyOn :: Int -> Double -> Text -> Enemy
enemyOn i d w = Enemy i (Vec2 d 0) w (T.length w)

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

-- | Types the Word of the Enemy a first letter Focuses (the closest with it).
killClosest :: Settings -> Words -> Char -> GameState -> GameState
killClosest cfg ws c st = case focusedEnemy focused of
  Just e -> foldl' (flip (step cfg ws . Key)) focused (T.unpack (T.drop 1 e.enemyWord))
  Nothing -> st
  where focused = step cfg ws (Key c) st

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
      let tie i w j v = [ enemyOn 0 20 "ant", Enemy i (Vec2 5 0) w 3, Enemy j (Vec2 0 (-5)) v 3 ]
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

  , "a letter with no Word of the Tier's length is skipped for the next closest" ~:
      lettersOver [ enemyOn 0 20 "ant", enemyOn 1 3 "door", enemyOn 2 5 "bee", enemyOn 3 12 "cat" ] @?= [Just 'b']

  , "Words of every Tier on screen count" ~: do
      lettersOver [ enemyOn 0 20 "bear", enemyOn 1 3 "cart" ] @?= [Just 'a']
      lettersOver [ enemyOn 0 3 "bear", enemyOn 1 4 "bush", enemyOn 2 9 "cart", enemyOn 3 12 "ant" ] @?= [Just 'c']

  , "no letter starts more than two Words: nothing spawns" ~:
      lettersOver [ enemyOn 0 3 "ant", enemyOn 1 4 "apt", enemyOn 2 5 "bat", enemyOn 3 6 "bee", enemyOn 4 7 "cat", enemyOn 5 8 "cow" ]
        @?= [Nothing]

  , "first letters are distinct until they run out, then repeat the closest first, up to the limit" ~:
      sequence_
        [ do
            let ws = mkWords (lettered "abcdefgh" ["aa", "bb", "cc"])
                cfg = tinyCfg { firstTier = 3, lastTier = 3, enemiesPerTier = 200, intervalStart = 0.5, intervalEnd = 0.5 }
                st = runTicks cfg ws seed 0.05 600
                (once, again) = splitAt 8 (firstLetters st)
            sort once @?= "abcdefgh"
            -- without Kills the closest Enemy is the earliest spawned
            again @?= once
            assertBool "no equal Words" (screenHolds st)
        | seed <- [1 .. 20] ]

  , "the same holds with the closest Enemies parked on the Player" ~:
      sequence_
        [ do
            let ws = mkWords (lettered "abcdefgh" ["aa", "bb"])
                cfg = tinyCfg { firstTier = 3, lastTier = 3, enemiesPerTier = 200, intervalStart = 5, intervalEnd = 5, enemySpeed = 5 }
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
          cfg = ruleCfg { enemiesPerTier = 1000 }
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

-- | A Round of two Tiers with a Kill every few Ticks, checking every Tick
-- against the rule as the spec words it. Gives the breaches, and how many
-- spawns took an Available Letter, how many repeated one and how many Ticks
-- ended with a spawn owed.
checkRound :: Seed -> ([String], (Int, Int, Int))
checkRound seed = go (0 :: Int) (step cfg ws (Start seed emptySave) initialState) [] (0, 0, 0)
  where
    ws = mkWords unevenList
    cfg = tinyCfg { firstTier = 3, lastTier = 4, enemiesPerTier = 40, intervalStart = 0.5, intervalEnd = 0.5, enemySpeed = 3 }
    go i st bad tally@(a, r, o)
      | i > 1500 = (bad, tally)
      | otherwise =
          let ticked = step cfg ws (Tick (100 + 0.125 * fromIntegral i)) st
              new = drop (length st.enemies) ticked.enemies
              -- the other Enemies where they are at the spawn
              others = take (length st.enemies) ticked.enemies
              used = map (T.head . (.enemyWord)) others
              words' = map (.enemyWord) others
              tierList = [ w | w <- unevenList, T.length w == st.currentTier ]
              hasWordOffScreen c = any (\w -> T.head w == c && w `notElem` words') tierList
              available = [ c | c <- nub (map T.head tierList), c `notElem` used ]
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
                  in ( [ b | not (allowed c && e.enemyWord `elem` tierList && e.enemyWord `notElem` words'), b <- breach ("spawned " <> T.unpack e.enemyWord) ]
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

-- | Six Enemies fill the letters a, b and c; Tiers of seven.
owedCfg :: Settings
owedCfg = tinyCfg { firstTier = 3, lastTier = 4, enemiesPerTier = 7, intervalStart = 1, intervalEnd = 1, maxTickDt = 0.5 }

-- | A Round that has had a spawn owed for a long time, and its last Tick time.
blocked :: (GameState, Double)
blocked = (runTicks owedCfg abcWords 3 0.125 320, 140)

-- | Ticks 0.125 s apart after a time; gives the states.
tickOn :: Double -> Int -> GameState -> [GameState]
tickOn t0 n st = drop 1 (scanl (\s i -> step owedCfg abcWords (Tick (t0 + 0.125 * fromIntegral i)) s) st [1 .. n])

owedTests :: Test
owedTests = TestLabel "owed spawns" $ TestList
  [ "while nothing can spawn the Tier counters, ids, bags and generator stay" ~: do
      let (st, t) = blocked
          later = last (tickOn t 400 st)
      length st.enemies @?= 6
      sort (firstLetters st) @?= "aabbcc"
      st.spawnOwed @?= True
      later.spawnOwed @?= True
      (totalSpawned later, spawnedIn later 3, later.currentTier, later.nextEnemyId) @?= (6, 6, 3, 6)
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
      (next.currentTier, spawnedIn next 3) @?= (4, 7)

  , "only one spawn is owed: the next comes a full interval after it, not in a burst" ~: do
      let (st, t) = blocked
          freed = foldl' (flip (killClosest owedCfg abcWords)) st ("abc" :: String)
          -- 24 Ticks: the third spawn ends Tier 3, and a fourth would be due on
          -- the 25th with Tier 4's letter d free
          sts = freed : tickOn t 24 freed
          totals = map totalSpawned sts
          spawnTicks = [ i | (i, a, b) <- zip3 [1 :: Int ..] totals (drop 1 totals), b > a ]
      length freed.enemies @?= 3
      -- 1 s is 8 Ticks
      spawnTicks @?= [1, 9, 17]

  , "a spawn made on time keeps the time past its wait" ~: do
      let sts = trace ruleCfg { maxTickDt = 0.5 } testWords 1 0.375 12
      -- due at 1, 2, 3 and 4 s; Tick i is at 0.375 i s
      spawnTimes sts @?= [3, 6, 8, 11]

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

  , "another seed gives another game" ~: do
      let a = runTicks tinyCfg testWords 1 0.05 1500
          b = runTicks tinyCfg testWords 2 0.05 1500
      assertBool "different Enemies" (a.enemies /= b.enemies)
      assertBool "same count (the schedule does not depend on the seed)" (totalSpawned a == totalSpawned b)
  ]
