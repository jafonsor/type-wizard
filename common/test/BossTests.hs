-- | Bosses and Breaks (spec sections 3, 4, 6 and 15): the Boss ends each Stage,
-- is a Mini-boss with a hexagon hull and a 2.4 unit Hit distance, and clearing
-- it opens a Break, ended by typing the word next, except at Stage 18, which it wins.
module BossTests (bossTests) where

import Data.Char (isAsciiLower, isAsciiUpper)
import Data.Text (Text)
import Data.Text qualified as T
import Renderer
import Test.HUnit hiding (Node)

import Game.Layout
import Game.Save (Save (..), emptySave)
import Game.Scene
import Game.Settings (Settings (..), defaultSettings, stagePaceAt)
import Game.State
import TestSupport (typeNext, worldAfterShip)
import Game.Summary (endedText)
import Game.Words (Words, mkWords)
import StateTests (handPlaced, typeOut)

-- | Words of 3 to 14 letters, four for each start letter and length.
words' :: Words
words' = mkWords
  [ T.pack (c : replicate (n - 3) 'a' <> e) | n <- [3 .. 14 :: Int], c <- ['a' .. 'z'], e <- ["aa", "ab", "ba", "bb"] ]

-- | Stage 1 of 40 s (Waves of 32 / 3 s), no Mini-boss, a Boss of 3 Words, and
-- every Enemy too slow to arrive. The Tick clamp is lifted so that a Tick of
-- half a second is one of half a second.
cfg :: Settings
cfg = defaultSettings
  { startingLives = 100, gracePeriod = 10, maxTickDt = 60
  , stageLengths = replicate 18 40, stageSpeeds = replicate 18 0.01
  , stageMinis = replicate 18 0, stageBossWords = replicate 18 3 }

start :: Settings -> Int -> GameState
start c seed = step c words' (Start (fromIntegral seed) emptySave) initialState

tickTo :: Settings -> Double -> GameState -> GameState
tickTo c t = step c words' (Tick t)

-- | Ticks of dt seconds from t = 100, from a state: every state after a Tick.
ticksFrom :: Settings -> Double -> Int -> GameState -> [GameState]
ticksFrom c dt n st = drop 1 (scanl (\s i -> tickTo c (100 + dt * fromIntegral i) s) st [0 .. n - 1])

-- | A Round of Ticks of dt seconds from t = 100.
roundOf :: Settings -> Int -> Double -> Int -> [GameState]
roundOf c seed dt n = ticksFrom c dt n (start c seed)

typed :: Settings -> String -> GameState -> GameState
typed c cs st = foldl' (flip (step c words' . Key)) st cs

-- | A Boss of this id, at this place, with these Words on show and these
-- letters still to come, approaching at speed 1.
bossAt :: Int -> (Double, Double) -> [Text] -> [Int] -> Enemy
bossAt i (x, y) ws toShow = case ws of
  top : later -> (plainEnemy i (Vec2 x y) top 1)
    { enemyMini = Just Mini { mbLater = later, mbToShow = toShow, mbDone = 0, mbTotal = length ws + length toShow, mbSpeed = 1, mbSlide = Nothing, mbBoss = True } }
  [] -> error "a Boss has a Word"

-- | A quiet Round (nothing else spawns) with these Enemies, after its first Tick.
quiet :: Settings -> [Enemy] -> GameState
quiet c es = tickTo c' 100 (handPlaced es (start c' 1))
  where c' = c { stagePaces = replicate 18 0.001 }

first :: [a] -> a
first (x : _) = x
first [] = error "first of nothing"

must :: Maybe a -> a
must (Just x) = x
must Nothing = error "must be there"

near :: String -> Double -> Double -> Double -> Assertion
near msg eps want got = assertBool (msg <> ": want " <> show want <> ", got " <> show got) (abs (want - got) <= eps)

-- | The states in which an Enemy has just spawned, with the new Enemy (the
-- first state is the one before the Ticks).
spawns :: [GameState] -> [(GameState, Enemy)]
spawns sts = [ (b, last b.enemies) | (a, b) <- zip sts (drop 1 sts), length b.enemies > length a.enemies ]

bossOf :: GameState -> Enemy
bossOf st = case filter isBoss st.enemies of
  e : _ -> e
  [] -> error "no Boss"

-- | A Round with the Boss out, the field otherwise empty and the Boss killed
-- by the next Tick (the Round's clocks stand where a Stage's end is).
bossGone :: Settings -> GameState
bossGone c = (quiet c []) { stageClock = 1000, bossSpawned = True, roundPoints = 7, streak = 5, lives = 2 }

bossTests :: Test
bossTests = TestLabel "bosses and breaks" $ TestList [spawnRows, bossRows, breakRows, winRows, drawRows, settingRows]

-- Spawning --------------------------------------------------------------------

spawnRows :: Test
spawnRows = TestLabel "spawning" $ TestList
  [ "once the Wave time is over the next spawn due is the Boss, and nothing spawns after it" ~: do
      let sts = roundOf cfg 3 0.5 400
          made = spawns (start cfg 3 : sts)
          bosses = [ (b.stageClock, e) | (b, e) <- made, isBoss e ]
      length bosses @?= 1
      assertBool "the Boss comes after the length (40 s)" (all ((>= 40) . fst) bosses)
      assertBool "the paced Enemies all come before it" (all (\(b, e) -> isBoss e || b.stageClock < 40) made)
      -- nothing more in the 160 s that follow
      let atBoss = fst (first [ (b, e) | (b, e) <- made, isBoss e ])
      totalSpawned (last sts) @?= totalSpawned atBoss
      length (last sts).enemies @?= length atBoss.enemies

  , "it is the next spawn due: it waits out the wait of the spawn before it, counted on after the length is over" ~: do
      let c = cfg { stagePaces = replicate 18 20 }
          st = (start c 4) { stageClock = 40.2, sinceSpawn = 0.5, spawnWait = 3, lastTime = Just 100 }
          sts = ticksFrom c 0.5 8 st { lastTime = Just 99.5 }
      -- 0.5 s since the last spawn, the wait 3 s: the Tick at 102 is the one that reaches it (0.5 s past the length at 100)
      map (any isBoss . (.enemies)) sts @?= [False, False, False, False, True, True, True, True]
      (sts !! 4).bossSpawned @?= True

  , "any Mini-boss not yet spawned comes before the Boss, and the Boss is the last" ~: do
      let c = cfg { stageMinis = [3] <> replicate 17 0, stagePaces = replicate 18 20, miniBossWords = 1 }
          st = (start c 5) { stageClock = 1000, minisSpawned = 1, sinceSpawn = 0.6, spawnWait = 1, lastTime = Just 99.5 }
          sts = ticksFrom c 0.5 120 st
          kinds = [ if isBoss e then "boss" else "mini" | (_, e) <- spawns (st : sts) ]
      kinds @?= ["mini", "mini", "boss"]
      (last sts).minisSpawned @?= 3
      assertBool "no ordinary Enemy among them" (all isMini (last sts).enemies)

  , "with every Mini-boss out, the Boss is the one spawn after the length, whatever the Stage" ~:
      mapM_ (\n -> do
            let c = cfg { startingStage = n, stagePaces = replicate 18 60, stageLengths = replicate 18 20 }
                sts = roundOf c 2 0.5 160
            [ b.currentStage | (b, e) <- spawns sts, isBoss e ] @?= [n]
        ) [1, 7, 18]

  , "the Boss counts as a paced spawn of its Stage, and the next Stage's first Enemy comes at once after the Break" ~: do
      let st = last (roundOf cfg 3 0.5 400)
          ordinary = length [ () | (_, e) <- spawns (start cfg 3 : roundOf cfg 3 0.5 400), not (isBoss e) ]
      spawnedIn st 1 @?= ordinary + 1
  ]

-- The Boss -------------------------------------------------------------------

bossRows :: Test
bossRows = TestLabel "the Boss" $ TestList
  [ "its Words are the Stage's column: 5 in Stage 1, 7 in Stage 3, up to 3 on show and the rest hidden, each with a capital" ~: do
      let wordsOf c = let b = bossOf (last (filter (any isBoss . (.enemies)) (roundOf c 2 0.5 200))) in (maybe 0 (.mbTotal) b.enemyMini, length (shownWords b), hiddenWords b)
          defaults = cfg { stageBossWords = [5, 6, 7] <> replicate 15 7 }
      wordsOf defaults @?= (5, 3, 2)
      wordsOf defaults { startingStage = 3 } @?= (7, 3, 4)
      let b = bossOf (last (filter (any isBoss . (.enemies)) (roundOf defaults 2 0.5 200)))
      assertBool "a capital, then lowercase" (all (\w -> T.head w >= 'A' && T.head w <= 'Z' && T.all (\c -> c >= 'a' && c <= 'z') (T.tail w)) (shownWords b))
      hullShape b @?= Hexagon

  , "it takes the Mini-boss settings' longer-Word rule too: with 100% and 1 more letter every Word has 4 letters in Stage 1" ~: do
      let c = cfg { miniLongerChance = 100, miniLongerMax = 1, stageBossWords = replicate 18 4 }
          b = bossOf (last (filter (any isBoss . (.enemies)) (roundOf c 2 0.5 200)))
      map T.length (shownWords b) @?= [4, 4, 4]

  , "it spawns with its hexagon hull and its top Word wholly outside the slide window, whatever the aspect" ~:
      mapM_ (\(seed, asp) -> do
            let st0 = step cfg words' (Aspect asp) initialState
                sts = scanl (\s i -> tickTo cfg (100 + 0.5 * fromIntegral i) s) (step cfg words' (Start (fromIntegral seed) emptySave) st0) [0 .. 200 :: Int]
                st = first [ s | s <- sts, any isBoss s.enemies ]
                e = bossOf st
                halfH = (1 + cfg.cameraFollow) * cfg.worldHeight / 2
                halfW = halfH * asp
                Vec2 x y = e.enemyPos
                (tw, th) = wordTextSize (T.length e.enemyWord)
                outside cx cy w h = abs cx - w / 2 >= halfW - 1e-9 || abs cy - h / 2 >= halfH - 1e-9
            assertBool ("hull, seed " <> show seed) (outside x y bossHullWidth bossHullHeight)
            assertBool ("top Word, seed " <> show seed) (outside x (y - bossWordOffset) tw th)
        ) [ (seed, asp) | seed <- enumFromTo 1 (20 :: Int), asp <- ([16 / 9, 1] :: [Double]) ]

  , "it parks at 2.4 units and is a Hit there, which costs one Life; an ordinary Enemy still stops at 1.1" ~: do
      let c = cfg { stageSpeeds = replicate 18 1, gracePeriod = 100000 }
          st = quiet c [bossAt 0 (6, 0) ["Aaa", "Bbb"] [], plainEnemy 1 (Vec2 0 6) "ccc" 1]
          run = last (ticksFrom c 0.5 40 st)
      near "Boss" 1e-6 2.4 (distanceToPlayer run (first run.enemies))
      near "ordinary" 1e-6 1.1 (distanceToPlayer run (run.enemies !! 1))
      assertBool "both Hit, one Life each moment" (run.lives < 100)
      (quiet c [bossAt 0 (2.4, 0) ["Aaa", "Bbb"] []]).lives @?= 99
      (quiet c [bossAt 0 (2.5, 0) ["Aaa", "Bbb"] []]).lives @?= 100

  , "a Hit slides it halfway between where it is and the edge of the view, over 0.3 s, and it keeps its completed Words" ~: do
      let c = cfg { gracePeriod = 5 }
          hitSt = quiet c [bossAt 0 (2.4, 0) ["Aaa", "Bbb", "Ccc"] []]
          sl = must ((first hitSt.enemies).enemyMini >>= (.mbSlide))
          edge = (c.worldHeight / 2) * hitSt.viewAspect
          done = typed c "Aaa" hitSt
      hitSt.lives @?= 99
      sl.slFrom @?= 2.4
      near "halfway to the edge" 1e-9 (2.4 + 0.5 * (edge - 2.4)) sl.slTo
      (first done.enemies).enemyWord @?= "Bbb"
      fmap (.mbDone) (first done.enemies).enemyMini @?= Just 1

  , "it approaches at the speed that makes the way take 1.3 times typing all its characters at the Stage's pace, never more than the Stage's" ~:
      mapM_ (\seed -> do
            let c = cfg { stageSpeeds = replicate 18 100, stageBossWords = replicate 18 5 }
                st = first [ s | s <- roundOf c seed 0.5 200, any isBoss s.enemies ]
                e = bossOf st
                m = must e.enemyMini
                characters = sum (map T.length (shownWords e)) + sum m.mbToShow
                seconds = 1.3 * 12 * fromIntegral characters / stagePaceAt c 1
                way = distanceToPlayer st e - c.bossHitDistance
            near "speed" 1e-9 (way / seconds) m.mbSpeed
            -- at the defaults the Stage's speed is the lower one
            let slow = bossOf (first [ s | s <- roundOf cfg { stageSpeeds = replicate 18 1 } seed 0.5 200, any isBoss s.enemies ])
            near "capped" 1e-12 1 (must slow.enemyMini).mbSpeed
        ) [1 .. 8 :: Int]

  , "each completed Word pays like a Kill's Word and adds 1 to the Streak; the Kill count rises once, with the last, which removes it" ~: do
      let c = cfg
          st0 = (quiet c [bossAt 0 (20, 0) ["Aaa", "Bbb", "Ccc"] []]) { bonus = 1 }
          st1 = typed c "Aaa" st0
          st = typed c "AaaBbbCcc" st0
      (st1.streak, st1.roundPoints, st1.kills, length st1.enemies) @?= (1, 2, 0, 1)
      (st.kills, st.enemies, st.streak, st.roundPoints) @?= (1, [], 3, 2 + 2 + 2)
      map (.kaDying) st.killAnims @?= [Staying, Staying, DyingHull Hexagon 3]

  , "a Boss's start letters count: no other Word of a Boss's list starts a letter a shown Word starts twice" ~: do
      let sts = [ s | s <- roundOf cfg { stageBossWords = replicate 18 8 } 6 0.5 200, any isBoss s.enemies ]
          letters s = map (T.head . T.toLower) (concatMap shownWords s.enemies)
      assertBool "a Boss spawned" (not (null sts))
      assertBool "at most two to a letter" (all (\s -> all (\c -> length (filter (== c) (letters s)) <= 2) ['a' .. 'z']) sts)
  ]

-- Breaks ---------------------------------------------------------------------

breakRows :: Test
breakRows = TestLabel "breaks" $ TestList
  [ "with the Boss out and every other Enemy gone, the field stays empty for a second, keys ignored, and then the Break opens" ~: do
      let st = bossGone cfg
          cleared = tickTo cfg 101 st
          half = tickTo cfg 101.5 cleared
          second = tickTo cfg 102 cleared
      st.stageStatus @?= Fighting
      cleared.stageStatus @?= Cleared 0
      half.stageStatus @?= Cleared 0.5
      second.stageStatus @?= InBreak
      assertBool "nothing spawns meanwhile" (all (null . (.enemies)) [cleared, half, second])
      -- keys, Tab and Enter do nothing in the second
      mapM_ (\i -> step cfg words' i half @?= half) [Key 'a', Key 'A', Tab, Enter]
      -- even with an Enemy there to type at (a state the game does not make), a key does nothing
      let lured = half { enemies = [plainEnemy 9 (Vec2 20 0) "zzz" 1] }
      (step cfg words' (Key 'z') lured).focus @?= NoFocus
      -- the Round's clock stands still in the second
      (half.roundTime, second.roundTime) @?= (cleared.roundTime, cleared.roundTime)

  , "the Break opens only once the Boss and all other Enemies are gone: one Enemy left, no Break" ~: do
      let st = (bossGone cfg) { enemies = [plainEnemy 5 (Vec2 20 0) "zzz" 1], nextEnemyId = 6 }
          later = last (ticksFrom cfg 0.5 20 st)
      later.stageStatus @?= Fighting
      let gone = tickTo cfg 120 later { enemies = [] }
      gone.stageStatus @?= Cleared 0

  , "nothing opens a Break before the Boss has spawned, however empty the field" ~: do
      let st = (quiet cfg []) { stageClock = 1000 }
      (last (ticksFrom cfg 0.5 20 st)).stageStatus @?= Fighting

  , "in the Break keys that start no word do nothing, typing next starts the next Stage with its first Enemy at once, and the Stage's clocks start again" ~: do
      let opened = (tickTo cfg 102 (tickTo cfg 101 (bossGone cfg))) { soundOut = [] }
          idle = tickTo cfg 130 opened
      opened.stageStatus @?= InBreak
      mapM_ (\i -> step cfg words' i opened @?= opened) [Key 'a', Key 'Q', Tab]
      idle.stageStatus @?= InBreak
      (idle.stageClock, length idle.enemies) @?= (opened.stageClock, 0)
      let next = typeNext cfg words' idle
      (next.currentStage, next.stageStatus, next.stageClock, next.bossSpawned, next.minisSpawned) @?= (2, Fighting, 0, False, 0)
      let spawned = tickTo cfg 131 next
      (map (.enemyStage) spawned.enemies, map isMini spawned.enemies) @?= ([2], [False])

  , "a Break ends Focus and the Grace Period; Lives, Points and the Streak carry over" ~: do
      let st = (bossGone cfg) { focus = Focused 3 1, graceStart = Just 99, graceLength = 10, hitAt = Nothing }
          opened = tickTo cfg 102 (tickTo cfg 101 st)
      (opened.focus, opened.graceStart, graceActive opened) @?= (NoFocus, Nothing, False)
      (opened.lives, opened.roundPoints, opened.streak) @?= (2, 7, 5)
      let next = typeNext cfg words' opened
      (next.lives, next.roundPoints, next.streak) @?= (2, 7, 5)

  , "words per minute leaves out Breaks: the Round's clock and the Stage's stand still while the field is empty and in the Break" ~: do
      let st = (bossGone cfg) { correctKeys = 50, firstKeyAt = Just 0, roundTime = 60 }
          cleared = tickTo cfg 101 st
          opened = tickTo cfg 102 cleared
          long = tickTo cfg 5000 opened
      -- the Tick that finds the field empty is the last that counts
      (opened.roundTime, long.roundTime) @?= (cleared.roundTime, cleared.roundTime)
      (long.stageClock, long.currentStage) @?= (cleared.stageClock, 1)
      near "wpm the same however long the Break" 1e-9 (wpm cleared) (wpm long)
      near "wpm as the play alone gives it" 1e-9 (50 / 5 / (cleared.roundTime / 60)) (wpm long)
      -- play goes on from the same clock afterwards
      let next = tickTo cfg 5001 (typeNext cfg words' long)
      (next.roundTime - cleared.roundTime, next.stageClock) @?= (1, 1)

  , "a pause holds the second, and Enter wakes a paused Round without ending the Break" ~: do
      let cleared = tickTo cfg 101 (bossGone cfg)
          held = tickTo cfg 200 (step cfg words' Blur cleared)
      held.stageStatus @?= Cleared 0
      let opened = tickTo cfg 202 (tickTo cfg 201 (bossGone cfg))
          blurred = step cfg words' Blur opened
          woken = step cfg words' Enter (step cfg words' Focus blurred)
      (woken.paused, woken.stageStatus, woken.currentStage) @?= (False, InBreak, 1)

  , "the Furthest Stage is saved as the next Stage starts, not at the Break" ~: do
      let opened = tickTo cfg 102 (tickTo cfg 101 (bossGone cfg))
          next = typeNext cfg words' opened
      progressChanged opened next @?= True
      progressChanged (tickTo cfg 101 (bossGone cfg)) opened @?= False
  ]

-- Winning ---------------------------------------------------------------------

winRows :: Test
winRows = TestLabel "winning" $ TestList
  [ "killing the Stage 18 Boss wins the Round at once; the other Enemies are discarded without Points" ~: do
      let c = cfg { startingStage = 18, streakGroupSize = 100 }
          st0 = quiet c [bossAt 0 (20, 0) ["Aaa", "Bbb"] [], plainEnemy 1 (Vec2 0 20) "ccc" 18, plainEnemy 2 (Vec2 0 (-20)) "ddd" 18]
          st = (typed c "AaaBbb" st0) { bossSpawned = True }
      st.phase @?= Over
      st.enemies @?= []
      fmap (\r -> (r.resWon, r.resStage, r.resPoints, r.resKills)) st.roundResult @?= Just (True, 18, 2, 1)
      st.roundPoints @?= 2
      (endedText <$> st.roundResult) @?= Just "Round won"
      st.stageStatus @?= Fighting
      (progressSave st emptySave).won @?= True

  , "a Stage 18 field left empty after its Boss has spawned also wins" ~: do
      let c = cfg { startingStage = 18 }
          st = tickTo c 101 (bossGone c) { currentStage = 18 }
      (st.phase, fmap (.resWon) st.roundResult) @?= (Over, Just True)

  , "its last Word wins, not an earlier one: the Round goes on after the first Word" ~: do
      let c = cfg { startingStage = 18 }
          st = typed c "Aaa" (quiet c [bossAt 0 (20, 0) ["Aaa", "Bbb"] []])
      (st.phase, length st.enemies) @?= (Running, 1)

  , "killing the Boss of a Stage before the last wins nothing: the Break comes once the field is empty" ~: do
      let c = cfg { startingStage = 17 }
          st = typed c "AaaBbb" (quiet c [bossAt 0 (20, 0) ["Aaa", "Bbb"] []]) { bossSpawned = True }
      (st.phase, st.enemies, st.kills) @?= (Running, [], 1)
      (tickTo c 101 st).stageStatus @?= Cleared 0

  , "an ordinary Kill of an Enemy of Stage 18 does not win" ~: do
      let c = cfg { startingStage = 18 }
          st = typed c "ccc" (quiet c [plainEnemy 0 (Vec2 20 0) "ccc" 18])
      (st.phase, st.kills) @?= (Running, 1)
  ]

-- Drawing ---------------------------------------------------------------------

sceneAt :: Double -> GameState -> Scene
sceneAt t = buildScene cfg (Frame (Viewport 1600 900 (16 / 9)) t)

squaresOf :: Node -> [(V2, V2, Colour)]
squaresOf (Group _ ns) = [ (p, sz, c) | Square (Transform p _ sz) c <- ns ]
squaresOf _ = []

-- | The hull's pixels of a state with one Boss: after the background, the stars,
-- the Player and its meter come the bodies.
hullOf :: Double -> GameState -> [(V2, V2, Colour)]
hullOf t st = concatMap squaresOf (take 1 [ g | g@(Group _ _) <- worldAfterShip (sceneAt t st).sceneWorld ])

drawRows :: Test
drawRows = TestLabel "drawing" $ TestList
  [ "the hull is a hexagon 3.9 by 3.4 in the Stage's colour, built of field pixels, with a ring and a core of the Stage colour mixed half with white" ~: do
      let st = quiet cfg [bossAt 0 (10, 5) ["Aaa", "Bbb", "Ccc"] [4, 4]]
          sqs = hullOf 0 st
          Colour sr sg sb _ = stageColour cfg 1
          outline = [ s | s@(_, _, Colour r g b _) <- sqs, (r, g, b) == (sr, sg, sb) ]
          light = [ s | s@(_, _, Colour r _ _ _) <- sqs, r /= sr ]
          xs = [ x + w / 2 | (V2 x _, V2 w _, _) <- outline ] <> [ x - w / 2 | (V2 x _, V2 w _, _) <- outline ]
          ys = [ y | (V2 _ y, _, _) <- outline ]
      assertBool "built of pixels" (all (\(_, V2 _ h, _) -> abs (h - realToFrac fieldPixel) < 1e-6) sqs)
      assertBool "as wide as the hull (3.9)" (abs (maximum xs - minimum xs - 3.9) < 0.15)
      assertBool "as tall (3.4)" (abs (maximum ys - minimum ys + realToFrac fieldPixel - 3.4) < 0.15)
      -- a hexagon: the widest rows are the middle ones, and the top and bottom rows are about half as wide
      let widthAt y = sum [ w | (V2 _ yy, V2 w _, _) <- outline, abs (yy - y) < 1e-3 ]
          top = maximum ys
      assertBool "flat top about half the width" (abs (widthAt top - 3.9 / 2) < 0.4)
      assertBool "the middle is full width" (abs (maximum [ x + w / 2 | (V2 x _, V2 w _, _) <- outline, let _ = x ] - 3.9 / 2) < 0.15)
      assertBool "a ring and a core inside" (length (filter (\(_, _, Colour _ _ _ a) -> a < 0.99) light) > 0 || not (null light))
      let Colour lr _ _ _ = (\(_, _, c) -> c) (first light)
      near "mixed half with white" 1e-6 ((realToFrac sr + 1) / 2) (realToFrac lr)
      assertBool "no hexagon of the Mini-boss's size: a diamond's hull is 2.3 wide" (maximum xs - minimum xs > 3)

  , "each Word is a plate of the outline: a completed Word dims its plate, the core shrinks and the ring fades as Words go" ~: do
      let withDone d = let e = bossAt 0 (10, 5) ["Aaa", "Bbb", "Ccc", "Ddd"] [] in e { enemyMini = fmap (\m -> m { mbDone = d }) e.enemyMini }
          -- at the pulse's brightest, so the core is at full alpha and only the ring is dimmer
          sqsOf d = hullOf (bossPulsePeriod / 2) (quiet cfg [withDone d])
          dim s = [ w | (_, V2 w _, Colour _ _ _ a) <- s, abs (a - 0.16) < 1e-6 ]
          Colour sr _ _ _ = stageColour cfg 1
          lights s = [ (w, a) | (_, V2 w _, Colour r _ _ a) <- s, abs (r - sr) > 1e-4 ]
          coreWidth s = maximum (0 : [ w | (w, a) <- lights s, a > 0.99 ])
          dimmestLight s = minimum (map snd (lights s))
      (null (dim (sqsOf 0)), length (dim (sqsOf 1)) > 10) @?= (True, True)
      assertBool "a quarter of the outline dims with one of four done" (abs (sum (dim (sqsOf 1)) / sum (dim (sqsOf 2)) - 0.5) < 0.1)
      assertBool "the core shrinks" (coreWidth (sqsOf 2) < coreWidth (sqsOf 0))
      near "the ring is full while no Word is done" 1e-5 1 (realToFrac (dimmestLight (sqsOf 0)))
      near "and fades with the Words left: 0.3 + 0.7 * 1/2 with two of four done" 1e-5 0.65 (realToFrac (dimmestLight (sqsOf 2)))

  , "the core fades in and out: its alpha runs from 0.65 to 1 and back over the pulse period" ~: do
      let e = bossAt 0 (10, 5) ["Aaa", "Bbb"] []
          st = quiet cfg [e { enemyMini = fmap (\m -> m { mbDone = 1 }) e.enemyMini }]
          -- one of two Words done: the ring is at 0.65 too, so the brightest light square is the core's
          Colour sr _ _ _ = stageColour cfg 1
          coreAlphas t = [ a | (_, _, Colour r _ _ a) <- hullOf t st, abs (r - sr) > 1e-4 ]
          atTimes = map (maximum . coreAlphas) [0, bossPulsePeriod / 4, bossPulsePeriod / 2, bossPulsePeriod]
      near "dimmest" 1e-5 0.65 (realToFrac (atTimes !! 0))
      near "between" 1e-5 0.825 (realToFrac (atTimes !! 1))
      near "brightest" 1e-5 1 (realToFrac (atTimes !! 2))
      near "and back" 1e-5 0.65 (realToFrac (atTimes !! 3))
      hullOf 0 st /= hullOf (bossPulsePeriod / 2) st @?= True

  , "the Words stack under the hull as a Mini-boss's do: the top centred 0.72 below its lower edge, 1.1 apart, the two below at 45%" ~: do
      let st = quiet cfg [bossAt 0 (10, 5) ["Aaa", "Bbb", "Ccc"] [4, 4]]
          texts = [ (p, map fst cs, map snd cs) | Text (Transform p _ _) _ _ cs <- worldAfterShip (sceneAt 0 st).sceneWorld ]
          rounded x = fromIntegral (round (x * 1000) :: Int) / 1000 :: Float
      map (\(V2 x y, s, _) -> (x, rounded (y - 5), s)) texts @?= [(10, rounded (negate 3.52), "Bbb"), (10, rounded (negate 4.62), "Ccc"), (10, rounded (negate 2.42), "Aaa")]
      map (\(_, _, cs) -> maximum [ a | Colour _ _ _ a <- cs ]) texts @?= [0.45, 0.45, 1]

  , "the Cursor surrounds the hull and grows with it" ~: do
      let st = typed cfg "A" (quiet cfg [bossAt 0 (10, 5) ["Aaa", "Bbb"] []])
          bars = [ (p, sz) | Square (Transform p _ sz@(V2 _ h)) _ <- (sceneAt 200 st).sceneWorld, abs (h - realToFrac bossCursorBarHeight) < 1e-6 ]
          V2 bx _ = fst (first bars)
      length bars @?= 2
      assertBool "round the hull's width, outside it" (abs (abs (bx - 10) / realToFrac bossCursorRestHalfGap - 1) < 0.1 && abs (bx - 10) > 1.95)

  , "the Stage progress strip ends in a hexagon, dim until the Boss has spawned and then lit" ~: do
      let st = (quiet cfg []) { liveSettings = cfg }
          marks s = [ squaresOf g | g@(Group (Transform (V2 x _) _ _) _) <- (sceneAt 0 s).sceneOverlay, abs (x - 2.3) < 0.15 ]
          colourOf s = case marks s of
            [sqs] -> map (\(_, _, c) -> c) sqs
            other -> error ("not one hexagon: " <> show (length other))
          track = hexColour "#2a3140"
      length (marks st) @?= 1
      all (== track) (colourOf st) @?= True
      all (== stageColour cfg 1) (colourOf st { bossSpawned = True }) @?= True
      -- a hexagon: rows narrower at the top and bottom than in the middle
      case marks st of
        [sqs] -> let ws = [ w | (_, V2 w _, _) <- sqs ] in (maximum ws > minimum ws, length ws) @?= (True, 5)
        _ -> assertFailure "one hexagon"

  , "the Break's menu is drawn in a Break (the word next), and not otherwise" ~: do
      let opened = tickTo cfg 102 (tickTo cfg 101 (bossGone cfg))
          hudTexts s = [ map fst cs | n <- (sceneAt 0 s).sceneOverlay, Text _ _ _ cs <- flatten' n ]
          flatten' (Group _ ns) = concatMap flatten' ns
          flatten' n = [n]
      assertBool "next in the Break" ("[next]" `elem` hudTexts opened)
      assertBool "none in play" ("[next]" `notElem` hudTexts (bossGone cfg))
  ]

-- Settings --------------------------------------------------------------------

settingRows :: Test
settingRows = TestLabel "settings" $ TestList
  [ "the Boss Hit distance takes hold on the next Tick: a Boss Hits at a larger one and moves on past a smaller one" ~: do
      let c = cfg { gracePeriod = 5 }
          at30 = quiet c [bossAt 0 (3.0, 0) ["Aaa", "Bbb"] []]
      at30.lives @?= 100
      (tickTo c { bossHitDistance = 3.1 } 101 at30).lives @?= 99
      let parked = quiet c [bossAt 0 (2.5, 0) ["Aaa", "Bbb"] []]
          closer = tickTo c { bossHitDistance = 1.0 } 100.5 parked
      near "moves on at its speed" 1e-9 2.0 (distanceToPlayer closer (first closer.enemies))

  , "the Boss Words column is read when the Boss spawns; one already out keeps its Words" ~: do
      let before = first [ s | s <- roundOf cfg 4 0.5 200, any isBoss s.enemies ]
          kept = step cfg { stageBossWords = replicate 18 9 } words' (Tick 400) before
          total s = fmap (.mbTotal) (bossOf s).enemyMini
      total before @?= Just 3
      total kept @?= Just 3
      total (first [ s | s <- roundOf cfg { stageBossWords = replicate 18 9 } 4 0.5 200, any isBoss s.enemies ]) @?= Just 9

  , "the same seed gives the same Round with a Boss" ~: do
      let run c = [ (length s.enemies, s.bossSpawned, map (.enemyWord) s.enemies) | s <- roundOf c 11 0.5 120 ]
      run cfg @?= run cfg
      assertBool "and another seed another" (run cfg /= [ (length s.enemies, s.bossSpawned, map (.enemyWord) s.enemies) | s <- roundOf cfg 12 0.5 120 ])

  , "typeOut leaves a Boss's whole list typed" ~: do
      let st = typeOut cfg words' (quiet cfg [bossAt 0 (20, 0) ["Aaa", "Bbb", "Ccc"] []])
      (st.enemies, st.kills, st.streak) @?= ([], 1, 3)
  ]
  where
    _ = (isAsciiLower, isAsciiUpper)
