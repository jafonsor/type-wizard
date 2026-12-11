-- | Mini-bosses (spec sections 4, 5, 6, 7 and 15): where they come among a
-- Stage's Waves, their lists of Words, how they approach, are Hit and pushed
-- back, what a completed Word pays, how they are drawn, and when each of their
-- settings takes hold.
module MiniBossTests (miniBossTests, firstMini, miniCfg, miniOf, roundOf) where

import Data.Char (toLower)
import Data.List (nub, sort, sortOn)
import Data.Maybe (fromMaybe, mapMaybe)
import Data.Text (Text)
import Data.Text qualified as T
import Renderer
import Test.HUnit hiding (Node)

import Game.Layout
import Game.Save (emptySave)
import Game.Scene
import Game.Settings (Settings (..), defaultSettings, stageLettersAt, stagePaceAt, stageSpeedAt)
import Game.State
import TestSupport (typeNext, worldAfterShip)
import Game.Words (Words, mkWords)
import StateTests (handPlaced)

-- | Words of 3 to 14 letters, four for each start letter and length.
miniWords :: Words
miniWords = mkWords
  [ T.pack (c : replicate (n - 3) 'a' <> e) | n <- [3 .. 14 :: Int], c <- ['a' .. 'z'], e <- ["aa", "ab", "ba", "bb"] ]

-- | Stage 1 of 40 s (Waves of 32 / 3 s) with two Mini-bosses, and every Enemy
-- too slow to arrive. The Tick clamp is lifted so that a Tick of half a second
-- is a Tick of half a second.
miniCfg :: Settings
miniCfg = cfg

cfg :: Settings
cfg = defaultSettings
  { startingLives = 100, gracePeriod = 10, maxTickDt = 60
  , stageLengths = replicate 18 40, stageSpeeds = replicate 18 0.01
  , stageMinis = 2 : replicate 17 0 }

start :: Settings -> Int -> GameState
start c seed = step c miniWords (Start (fromIntegral seed) emptySave) initialState

tickTo :: Settings -> Double -> GameState -> GameState
tickTo c t = step c miniWords (Tick t)

-- | A Round of Ticks of dt seconds from t = 100 (the first has no time): every
-- state after a Tick.
roundOf :: Settings -> Int -> Double -> Int -> [GameState]
roundOf c seed dt n = drop 1 (scanl (\s i -> tickTo c (100 + dt * fromIntegral i) s) (start c seed) [0 .. n - 1])

-- | The first state in which a Mini-boss has spawned.
firstMini :: Settings -> Int -> GameState
firstMini c seed = case [ s | s <- roundOf c seed 0.5 200, s.minisSpawned >= 1 ] of
  s : _ -> s
  [] -> error "no Mini-boss spawned"

-- | The Mini-boss of a state (the one).
miniOf :: GameState -> Enemy
miniOf st = case filter (\e -> isMini e && not (isBoss e)) st.enemies of
  e : _ -> e
  [] -> error "no Mini-boss"

-- | The letters of all of a Mini-boss's Words, those on show and those to come.
lettersOf :: Enemy -> [Int]
lettersOf e = map T.length (shownWords e) <> maybe [] (.mbToShow) e.enemyMini

-- | A Mini-boss of this id at this place with these Words on show and these
-- letters still to come; it approaches at a speed given.
miniAt :: Int -> (Double, Double) -> [Text] -> [Int] -> Enemy
miniAt i (x, y) ws toShow = case ws of
  top : later -> (plainEnemy i (Vec2 x y) top 1)
    { enemyMini = Just Mini { mbLater = later, mbToShow = toShow, mbDone = 0, mbTotal = length ws + length toShow, mbSpeed = 1, mbSlide = Nothing, mbBoss = False } }
  [] -> error "a Mini-boss has a Word"

-- | A quiet Round (nothing spawns) with these Enemies, at its first Tick.
quiet :: Settings -> [Enemy] -> GameState
quiet c es = tickTo c' 100 (handPlaced es (step c' miniWords (Start 1 emptySave) initialState))
  where c' = c { stagePaces = replicate 18 0.001, stageMinis = replicate 18 0 }

typed :: Settings -> String -> GameState -> GameState
typed c cs st = foldl' (flip (step c miniWords . Key)) st cs

ticks :: Settings -> Double -> Int -> GameState -> [GameState]
ticks c dt n st = drop 1 (scanl (\s i -> tickTo c (100 + dt * fromIntegral i) s) st [1 .. n])

-- | Two lists of numbers equal to a billionth.
nears :: [Double] -> [Double] -> Assertion
nears want got = do
  length got @?= length want
  mapM_ (\(a, b) -> near "moment" 1e-9 a b) (zip want got)

near :: String -> Double -> Double -> Double -> Assertion
near msg eps want got = assertBool (msg <> ": want " <> show want <> ", got " <> show got) (abs (want - got) <= eps)

-- | Pins a list's type (the test modules read lists as overloaded).
pin :: [a] -> [a]
pin = id

-- | The first of a list, of a test that has one.
first :: [a] -> a
first (x : _) = x
first [] = error "first of nothing"

-- | The value of a Maybe, in a test that has one.
must :: Maybe a -> a
must (Just x) = x
must Nothing = error "must be there"

miniBossTests :: Test
miniBossTests = TestLabel "mini-bosses" $ TestList
  [spawnRows, wordRows, approachRows, hitRows, payRows, drawRows, settingRows]

-- Spawning --------------------------------------------------------------------

spawnRows :: Test
spawnRows = TestLabel "spawning" $ TestList
  [ "the Stage's Mini-bosses are spread evenly through the Wave time: the i-th of n is due at i / (n + 1) of it" ~: do
      let w = 32 :: Double -- the Wave time: 40 s less two breathers of 4 s
      nears (pin [w / 3, 2 * w / 3]) [ miniMoment cfg 1 i | i <- [0, 1] ]
      nears (map (\k -> w * fromIntegral k / 6) ([1 .. 5] :: [Int])) [ miniMoment cfg { stageMinis = [5] <> replicate 17 0 } 1 i | i <- [0 .. 4] ]

  , "each takes the place of the ordinary spawn that follows its moment, and no other (two in Stage 1, no more, no fewer)" ~: do
      let sts = roundOf cfg 3 0.1 400
          spawns = [ (waveTimeAt cfg 1 b.stageClock, isMini (last b.enemies))
                   | (a, b) <- zip sts (drop 1 sts), length b.enemies > length a.enemies ]
          (m0, m1) = (miniMoment cfg 1 0, miniMoment cfg 1 1)
          kind lo hi = [ m | (t, m) <- spawns, t >= lo, t < hi ]
      length (filter snd spawns) @?= 2
      -- before the first moment only ordinary Enemies; the first spawn after it is a Mini-boss
      assertBool "ordinary before the first moment" (not (or (kind 0 m0)))
      take 1 (kind m0 100) @?= [True]
      -- the next one, after the second moment
      assertBool "no second Mini-boss before its moment" (not (or (drop 1 (takeWhile (< m1) [ t | (t, _) <- spawns, t >= m0 ] `seq` kind m0 m1))))
      take 1 (kind m1 100) @?= [True]
      assertBool "ordinary ones come in between" (length spawns > 6)

  , "a Mini-boss counts as a paced spawn of its Stage" ~: do
      let st = last (roundOf cfg 3 0.1 400)
      spawnedIn st 1 @?= length st.enemies
      st.minisSpawned @?= 2

  , "all its characters count towards the pace: the next spawn waits 12 * characters / pace after it" ~: do
      let st = firstMini cfg 5
          e = miniOf st
          characters = sum (lettersOf e)
          wave = waveTimeAt cfg 1 st.stageClock
      near "wait" 1e-9 (12 * fromIntegral characters / paceInForce cfg 1 wave) st.spawnWait

  , "a Stage with no Mini-boss spawns none, and the next Stage counts its own" ~: do
      let c = cfg { stageMinis = replicate 18 0 }
      assertBool "none" (not (any (any (\e -> isMini e && not (isBoss e)) . (.enemies)) (roundOf c 3 0.5 120)))
      let two = cfg { stageMinis = replicate 18 1 }
          late = (quiet two []) { stageClock = 1000, minisSpawned = 1, bossSpawned = True }
          next = typeNext two miniWords (tickTo two 102 (tickTo two 101 late))
      (next.currentStage, next.minisSpawned) @?= (2, 0)

  , "a Mini-boss spawns with its hull and its top Word wholly outside the slide window (touching its edge counts as outside)" ~:
      mapM_ (\seed -> do
            let st = firstMini cfg { stageSpeeds = replicate 18 0.01 } seed
                aspectSt = st
                e = miniOf aspectSt
                halfH = (1 + cfg.cameraFollow) * cfg.worldHeight / 2
                halfW = halfH * aspectSt.viewAspect
                Vec2 x y = e.enemyPos
                (tw, th) = wordTextSize (T.length e.enemyWord)
                outside cx cy w h = abs cx - w / 2 >= halfW - 1e-9 || abs cy - h / 2 >= halfH - 1e-9
            assertBool ("hull, seed " <> show seed) (outside x y miniHullWidth miniHullHeight)
            assertBool ("top Word, seed " <> show seed) (outside x (y - miniWordOffset) tw th)
        ) ([1 .. 40] :: [Int])

  , "and for a narrow view too (aspect 1)" ~:
      mapM_ (\seed -> do
            let st = case [ s | s <- scanl (\s i -> tickTo cfg (100 + 0.5 * fromIntegral i) s) (step cfg miniWords (Start (fromIntegral seed) emptySave) (step cfg miniWords (Aspect 1) initialState)) [0 .. 200 :: Int], s.minisSpawned >= 1 ] of
                  s : _ -> s
                  [] -> error "none"
                e = miniOf st
                halfH = (1 + cfg.cameraFollow) * cfg.worldHeight / 2
                Vec2 x y = e.enemyPos
                (tw, th) = wordTextSize (T.length e.enemyWord)
                outside cx cy w h = abs cx - w / 2 >= halfH - 1e-9 || abs cy - h / 2 >= halfH - 1e-9
            st.viewAspect @?= 1
            assertBool "hull" (outside x y miniHullWidth miniHullHeight)
            assertBool "top Word" (outside x (y - miniWordOffset) tw th)
        ) ([1 .. 20 :: Int] :: [Int])

  , "no Break opens while a Mini-boss is alive after the Boss, and one does a second after it is gone" ~: do
      let late = (quiet cfg [miniAt 0 (30, 0) ["aaa", "bbb"] []]) { stageClock = 1000, bossSpawned = True }
          held = tickTo cfg 101 late
      (held.currentStage, held.stageStatus) @?= (1, Fighting)
      (tickTo cfg 102 held).stageStatus @?= Fighting
      let gone = tickTo cfg 103 held { enemies = [] }
      gone.stageStatus @?= Cleared 0
      (tickTo cfg 104 gone).stageStatus @?= InBreak
  ]

-- Words -----------------------------------------------------------------------

wordRows :: Test
wordRows = TestLabel "words" $ TestList
  [ "each Word is the Stage's letters, or with the chance 70% longer by 1 to 3 evenly (Stage 1: 3, or 4 to 6)" ~: do
      let sizes = concat [ lettersOf (miniOf (firstMini cfg seed)) | seed <- [1 .. 150] ]
          longer = filter (> 3) sizes
          share = fromIntegral (length longer) / fromIntegral (length sizes) :: Double
      sort (nub sizes) @?= [3, 4, 5, 6]
      assertBool ("about 70% longer, got " <> show share) (share > 0.6 && share < 0.8)
      sequence_ [ assertBool ("evenly: " <> show n) (length (filter (== n) sizes) > 35) | n <- [4, 5, 6] ]

  , "in Stage 10 and later the longer lengths are 13 and 14" ~: do
      let c = cfg { startingStage = 10, stageMinis = replicate 9 0 <> [2] <> replicate 8 0 }
          sizes = concat [ lettersOf (miniOf (firstMini c seed)) | seed <- [1 .. 100] ]
      sort (nub sizes) @?= [12, 13, 14]

  , "the chance and the length are settings: 0% keeps the Stage's letters, 100% with 1 more makes them 4" ~: do
      let lengthsAt c = nub (concat [ lettersOf (miniOf (firstMini c seed)) | seed <- [1 .. 30] ])
      lengthsAt cfg { miniLongerChance = 0 } @?= [3]
      lengthsAt cfg { miniLongerChance = 100, miniLongerMax = 1 } @?= [4]
      lengthsAt cfg { miniLongerChance = 100, miniLongerMax = 0 } @?= [3]
      sort (lengthsAt cfg { miniLongerChance = 100, miniLongerMax = 2 }) @?= [4, 5]

  , "it has the setting's number of Words, up to 3 on show and the rest hidden, each starting with a capital" ~: do
      let e n = miniOf (firstMini cfg { miniBossWords = n, miniLongerChance = 0 } 4)
      [ (length (shownWords (e n)), hiddenWords (e n), maybe 0 (.mbTotal) (e n).enemyMini) | n <- [1, 2, 3, 5, 8] ]
        @?= pin [(1, 0, 1), (2, 0, 2), (3, 0, 3), (3, 2, 5), (3, 5, 8 :: Int)]
      assertBool "a capital, then lowercase" (all (\w -> T.head w >= 'A' && T.head w <= 'Z' && T.all (\c -> c >= 'a' && c <= 'z') (T.tail w)) (shownWords (e 5)))

  , "the Words on show count for the start letters: no letter starts more than two Words on show in a whole Round" ~:
      mapM_ (\s -> do
            let perLetter = [ length (filter (== c) (mapMaybe (fmap (toLower . fst) . T.uncons) (concatMap shownWords s.enemies))) | c <- ['a' .. 'z'] ]
            assertBool "at most two" (maximum perLetter <= 2)
        ) (roundOf cfg { stageMinis = [4] <> replicate 17 0, miniBossWords = 3 } 9 0.5 80)

  , "when no other Word fits, the start letter limit is ignored for a Word of the list" ~: do
      -- only "a" Words have 4 letters, and the Mini-boss has three of them
      let only = mkWords ([ T.pack (l : "aa") | l <- ['a' .. 'z'] ] <> [ "aaab", "aaba", "aabb", "abaa", "abab", "abba" ])
          c = cfg { miniLongerChance = 100, miniLongerMax = 1, miniBossWords = 3 }
          shownAt seed = case [ s | s <- scanl (\s' i -> step c only (Tick (100 + 0.5 * fromIntegral i)) s') (step c only (Start seed emptySave) initialState) [0 .. 200 :: Int], s.minisSpawned >= 1 ] of
            s : _ -> shownWords (miniOf s)
            [] -> error "no Mini-boss spawned"
      mapM_ (\seed -> do
          let ws = shownAt seed
          length ws @?= 3
          map T.length ws @?= [4, 4, 4]
          nub (map (toLower . T.head) ws) @?= "a"
          -- no Word twice, a capital and its lowercase being the same Word
          length (nub (map T.toLower ws)) @?= 3
        ) [1 .. 12]

  , "with Words to choose from, the three on show start with three letters" ~: do
      let ws = shownWords (miniOf (firstMini cfg { miniLongerChance = 100, miniLongerMax = 1, miniBossWords = 3 } 2))
      length (nub (map (toLower . T.head) ws)) @?= 3

  , "only the top Word takes Focus: a letter that starts only a lower Word does nothing" ~: do
      let st = quiet cfg [miniAt 0 (10, 10) ["aaa", "bbb", "ccc"] []]
      (typed cfg "b" st).focus @?= NoFocus
      (typed cfg "c" st).focus @?= NoFocus
      (typed cfg "a" st).focus @?= Focused 0 1

  , "only the top Word counts as Visible: with the top Word just above the view and the second wholly inside it, nothing takes Focus" ~: do
      let c = cfg { stageSpeeds = replicate 18 0.01 }
          st = quiet c [miniAt 0 (0, 19.55) ["aaa", "bbb", "ccc"] []]
          inView = quiet c [miniAt 0 (0, 19.0) ["aaa", "bbb", "ccc"] []]
      wordVisible st (first st.enemies) @?= False
      (typed c "a" st).focus @?= NoFocus
      (typed c "b" st).focus @?= NoFocus
      (typed c "a" inView).focus @?= Focused 0 1

  , "a completed Word brings the next on top, and a Word shows in the freed place, drawn then with the letters it was given" ~: do
      let st = quiet cfg [miniAt 0 (10, 10) ["aaa", "bbb", "ccc"] [4]]
          after = typed cfg "aaa" st
          e = first after.enemies
      (e.enemyWord, fmap (.mbDone) e.enemyMini) @?= ("bbb", Just 1)
      map T.length (drop 1 (shownWords e)) @?= [3, 4]
      take 1 (drop 1 (shownWords e)) @?= ["ccc"]
      hiddenWords e @?= 0
      assertBool "the new one starts a letter not carried twice" (T.head (shownWords e !! 2) `notElem` "bc")
      after.focus @?= NoFocus

  , "Tab keeps the Words already completed, and drops the Focus" ~: do
      let st = quiet cfg [miniAt 0 (10, 10) ["aaa", "bbb", "ccc"] []]
          after = typed cfg "aaab" st
      after.focus @?= Focused 0 1
      let tabbed = step cfg miniWords Tab after
          e = first tabbed.enemies
      tabbed.focus @?= NoFocus
      (e.enemyWord, fmap (.mbDone) e.enemyMini) @?= ("bbb", Just 1)
      (typed cfg "b" tabbed).focus @?= Focused 0 1
  ]

-- Approach --------------------------------------------------------------------

approachRows :: Test
approachRows = TestLabel "approach" $ TestList
  [ "it is given the speed at which reaching the Player takes 1.3 times as long as typing its characters at the Stage's pace" ~:
      mapM_ (\seed -> do
            let c = cfg { stageSpeeds = replicate 18 100 }
                st = firstMini c seed
                e = miniOf st
                m = must e.enemyMini
                characters = sum (lettersOf e)
                seconds = 1.3 * 12 * fromIntegral characters / stagePaceAt c 1
                way = distanceToPlayer st e - c.miniHitDistance
            near "speed" 1e-9 (way / seconds) m.mbSpeed
        ) ([1 .. 12] :: [Int])

  , "and never more than the Stage's Enemy speed (Stage 1's is 0.01 here, 1 at the defaults)" ~: do
      mbSpeed' (miniOf (firstMini cfg 3)) @?= 0.01
      assertBool "at the defaults it is below 1.0" (all (\s -> mbSpeed' (miniOf (firstMini defaultSettings { maxTickDt = 60 } s)) <= stageSpeedAt defaultSettings 1) [1 .. 8])

  , "it takes that long to arrive: parked at its Hit distance after the approach time" ~: do
      let c = cfg { stageSpeeds = replicate 18 100, startingLives = 1000, gracePeriod = 100000, stagePaces = [20] <> replicate 17 20 }
          st = firstMini c 6
          e = miniOf st
          seconds = 1.3 * 12 * fromIntegral (sum (lettersOf e)) / 20
          later dt = distanceToPlayer (tickTo c (orZero st.lastTime + dt) st) (miniOf (tickTo c (orZero st.lastTime + dt) st))
      near "just before" 0.3 (c.miniHitDistance + 0.2 * mbSpeed' e * 1) (later (seconds - 0.2))
      near "arrived" 1e-6 c.miniHitDistance (later (seconds + 1))

  , "the Hit distance of an ordinary Enemy is still 1.1: it stops there while a Mini-boss stops at 1.6" ~: do
      let c = cfg { stageSpeeds = replicate 18 1, gracePeriod = 100000 }
          st = quiet c [miniAt 0 (6, 0) ["aaa", "bbb"] [], plainEnemy 1 (Vec2 0 6) "ccc" 1]
          run = last (ticks c 0.5 40 st)
      near "Mini-boss" 1e-6 1.6 (distanceToPlayer run (first run.enemies))
      near "ordinary" 1e-6 1.1 (distanceToPlayer run (run.enemies !! 1))
  ]

mbSpeed' :: Enemy -> Double
mbSpeed' e = maybe 0 (.mbSpeed) e.enemyMini

orZero :: Maybe Double -> Double
orZero = fromMaybe 0

-- Hits ------------------------------------------------------------------------

hitRows :: Test
hitRows = TestLabel "hit and pushback" $ TestList
  [ "a Hit at 1.6 units costs one Life and the Mini-boss survives with its Words, its completed ones too" ~: do
      let c = cfg { gracePeriod = 5 }
          done = typed c "aaa" (quiet c [miniAt 0 (1.6, 0) ["aaa", "bbb", "ccc"] []])
      done.lives @?= 100 - 1 -- the first Tick of 'quiet' already Hit it
      let e = first done.enemies
      (e.enemyWord, fmap (.mbDone) e.enemyMini, shownWords e) @?= ("bbb", Just 1, ["bbb", "ccc"])

  , "it slides to halfway between where it is and the edge of the default view along the line from the Player, over 0.3 s" ~: do
      let c = cfg { gracePeriod = 0.2 }
          hitSt = quiet c [(miniAt 0 (1.6, 0) ["aaa", "bbb"] []) ]
          sl = must ((first hitSt.enemies).enemyMini >>= (.mbSlide))
          edge = (c.worldHeight / 2) * hitSt.viewAspect
          to = 1.6 + 0.5 * (edge - 1.6)
      hitSt.lives @?= 99
      (sl.slFrom, sl.slTo) @?= (1.6, to)
      let sts = ticks c 0.1 6 hitSt
          dist s = distanceToPlayer s (first s.enemies)
      -- eased out: three quarters of the way by half the time
      near "after 0.1 s" 1e-9 (1.6 + (to - 1.6) * (1 - (1 - 1 / 3) * (1 - 1 / 3))) (dist (first sts))
      near "after 0.2 s" 1e-9 (1.6 + (to - 1.6) * (1 - (1 / 3) * (1 / 3))) (dist (sts !! 1))
      near "after 0.3 s" 1e-9 to (dist (sts !! 2))
      sequence_ [ assertBool "no longer sliding" (not (sliding' (first s.enemies))) | s <- drop 3 sts ]
      assertBool "and no second Hit while it slides" (all (\s -> s.lives == 99) (take 3 sts))

  , "the slide goes along the line from the Player, whichever way it came (a corner, the edge at the top)" ~: do
      let c = cfg { gracePeriod = 0.2 }
          hitSt = quiet c [miniAt 0 (0, -1.6) ["aaa", "bbb"] [], miniAt 1 (1.13137, 1.13137) ["ccc", "ddd"] []]
          a = must ((first hitSt.enemies).enemyMini >>= (.mbSlide))
          b = must ((hitSt.enemies !! 1).enemyMini >>= (.mbSlide))
      near "below: the top and bottom edge is 17.5" 1e-9 (1.6 + 0.5 * (17.5 - 1.6)) a.slTo
      near "diagonal: the edge is 17.5 / sin 45 or less" 1e-6 (1.6 + 0.5 * (17.5 / sin (pi / 4) - 1.6)) b.slTo

  , "afterwards it approaches again, at the same speed" ~: do
      let c = cfg { gracePeriod = 0.2, stageSpeeds = replicate 18 100 }
          hitSt = quiet c [miniAt 0 (1.6, 0) ["aaa", "bbb"] []]
          sts = ticks c 0.1 8 hitSt
          dist s = distanceToPlayer s (first s.enemies)
          speed = 1 -- miniAt's
      near "step after the slide" 1e-6 (speed * 0.1) (dist (sts !! 3) - dist (sts !! 4))
      near "and the one after" 1e-6 (speed * 0.1) (dist (sts !! 4) - dist (sts !! 5))

  , "a Hit costs the Life only once however many touch, and every Mini-boss touching is pushed" ~: do
      let c = cfg { gracePeriod = 5 }
          st = quiet c [miniAt 0 (1.6, 0) ["aaa", "bbb"] [], miniAt 1 (0, 1.6) ["ccc", "ddd"] [], plainEnemy 2 (Vec2 (-1.1) 0) "eee" 1]
      st.lives @?= 99
      map sliding' (take 2 st.enemies) @?= [True, True]
      sliding' (st.enemies !! 2) @?= False

  , "an ordinary Enemy's Hit pushes no Mini-boss that is not touching" ~: do
      let st = quiet cfg { gracePeriod = 5 } [miniAt 0 (6, 0) ["aaa", "bbb"] [], plainEnemy 1 (Vec2 (-1.1) 0) "eee" 1]
      st.lives @?= 99
      sliding' (first st.enemies) @?= False

  , "in the Grace Period it parks at 1.6 untouched, and the Hit and the slide come when the Grace ends" ~: do
      let c = cfg { gracePeriod = 1 }
          st = quiet c [plainEnemy 0 (Vec2 1.1 0) "zzz" 1, miniAt 1 (0, 2.0) ["aaa", "bbb"] []]
          states = ticks c 0.1 14 st
          mini s = s.enemies !! 1
      st.lives @?= 99 -- the ordinary Enemy's Hit
      assertBool "it arrives while the Grace Period runs" (distanceToPlayer (states !! 5) (mini (states !! 5)) < 1.7)
      assertBool "no slide and no Hit in the Grace Period" (all (\s -> not (sliding' (mini s)) && s.lives == 99) (take 8 states))
      let after = last states
      (after.lives, sliding' (mini after) || distanceToPlayer after (mini after) > 3) @?= (98, True)

  ]

sliding' :: Enemy -> Bool
sliding' = isSliding

-- Pay -------------------------------------------------------------------------

payRows :: Test
payRows = TestLabel "payment" $ TestList
  [ "each completed Word adds 1 to the Streak, pays the Kill's Points (1 + Bonus) and fires a Shot, and the Mini-boss stays" ~: do
      let c = cfg
          st0 = (quiet c [miniAt 0 (20, 0) ["aaa", "bbb", "ccc"] []]) { bonus = 1 }
          st1 = typed c "aaa" st0
          st2 = typed c "bbb" st1
      (st1.streak, st1.roundPoints, st1.kills, length st1.enemies, length st1.killAnims) @?= (1, 2, 0, 1, 1)
      (st2.streak, st2.roundPoints, st2.kills, length st2.enemies, length st2.killAnims) @?= (2, 2 + 2, 0, 1, 2)
      (st1.runKills, st2.runKills, st2.longestStreak) @?= (1, 2, 2)
      map (.kaDying) st2.killAnims @?= [Staying, Staying]
      map (.kaPoints) st2.killAnims @?= [2, 2]
      st1.focus @?= NoFocus

  , "the Kill count rises once, with the last Word, which removes it and pays too" ~: do
      let c = cfg
          st = typed c "aaabbbccc" (quiet c [miniAt 0 (20, 0) ["aaa", "bbb", "ccc"] []]) { bonus = 1 }
      (st.kills, st.enemies, st.streak, st.roundPoints) @?= (1, [], 3, 2 + 2 + 2)
      map (.kaDying) st.killAnims @?= [Staying, Staying, DyingHull Diamond 3]
      st.focus @?= NoFocus

  , "each Word pays 1 + Bonus whatever the Streak is, as for any Kill" ~: do
      let st = typed cfg "aaabbb" (quiet cfg [miniAt 0 (20, 0) ["aaa", "bbb", "ccc"] []]) { streak = 40, bonus = 2 }
      (st.streak, st.roundPoints) @?= (42, 3 + 3)

  , "a Typo in a Word of the list clears the Streak and Locks it, and the Word stays to be typed" ~: do
      let st0 = (quiet cfg [miniAt 0 (20, 0) ["aaa", "bbb"] []]) { streak = 5 }
          locked = typed cfg "aaz" st0
      (locked.focus, locked.streak, locked.typos) @?= (Locked 0 2, 0, 1)
      let again = typed cfg "aaabbb" st0
      (again.kills, again.enemies, again.streak) @?= (1, [], 7)

  ]

-- Drawing ---------------------------------------------------------------------

-- | The scene of a state at a frame time, and its world's nodes after the
-- background, the stars, the Player and the meter group.
sceneAt' :: Double -> GameState -> Scene
sceneAt' t = buildScene cfg (Frame (Viewport 1600 900 (16 / 9)) t)

-- | The Enemy bodies (one for each Enemy: after the background, the stars, the
-- Player and its meter) and everything after them.
bodiesAndWords :: Int -> Scene -> ([Node], [Node])
bodiesAndWords n sc = (take n bodies, [ x | x <- rest, not (isBody x) ] <> drop n bodies)
  where
    rest = worldAfterShip sc.sceneWorld
    bodies = filter isBody rest
    isBody (Group _ _) = True
    isBody (Sprite {}) = True
    isBody _ = False

squaresOf :: Node -> [(V2, V2, Colour)]
squaresOf (Group _ ns) = [ (p, sz, c) | Square (Transform p _ sz) c <- ns ]
squaresOf _ = []

texts :: [Node] -> [(V2, String, [Colour])]
texts ns = [ (p, map fst cs, map snd cs) | Text (Transform p _ _) _ _ cs <- ns ]

drawRows :: Test
drawRows = TestLabel "drawing" $ TestList
  [ "the hull is a diamond 2.3 by 1.6 in the Stage's colour, built of field pixels, with a core of the Stage colour mixed half with white" ~: do
      let st = quiet cfg [miniAt 0 (10, 5) ["aaa", "bbb"] []]
          (bodies, _) = bodiesAndWords 1 (sceneAt' 100 st)
          sqs = concatMap squaresOf bodies
          Colour sr sg sb _ = stageColour cfg 1
          ring = [ s | s@(_, _, Colour r g b _) <- sqs, (r, g, b) == (sr, sg, sb) ]
          core = [ s | s@(_, _, Colour r _ _ _) <- sqs, r /= sr ]
          ys = [ y | (V2 _ y, _, _) <- ring ]
      length bodies @?= 1
      assertBool "built of pixels, a row a field pixel tall" (all (\(_, V2 _ h, _) -> abs (h - realToFrac fieldPixel) < 1e-6) sqs)
      assertBool "the ring is as wide as the hull (2.3, within a pixel or two)" (abs ((maximum [ x + w / 2 | (V2 x _, V2 w _, _) <- ring ] - minimum [ x - w / 2 | (V2 x _, V2 w _, _) <- ring ]) - 2.3) < 0.15)
      assertBool "and as tall (1.6)" (abs (maximum ys - minimum ys + realToFrac fieldPixel - 1.6) < 0.15)
      assertBool "it has a core inside" (not (null core))
      let Colour cr _ _ _ = (\(_, _, c) -> c) (first core)
      near "mixed half with white" 1e-6 ((realToFrac sr + 1) / 2) (realToFrac cr)

  , "each Word is a plate of the outline: a completed Word dims its plate, and the core shrinks as Words go" ~: do
      let withDone d = let e = miniAt 0 (10, 5) ["aaa", "bbb"] [] in e { enemyMini = fmap (\m -> m { mbDone = d }) e.enemyMini }
          sqsOf d = concatMap squaresOf (fst (bodiesAndWords 1 (sceneAt' 100 (quiet cfg [withDone d]))))
          dim s = [ w | (_, V2 w _, Colour _ _ _ a) <- s, abs (a - 0.16) < 1e-6 ]
          bright s = [ w | (_, V2 w _, Colour _ _ _ a) <- s, abs (a - 1) < 1e-6 ]
          Colour sr _ _ _ = stageColour cfg 1
          coreWidth s = maximum ([ w | (_, V2 w _, Colour r _ _ _) <- s, abs (r - sr) > 1e-4 ] <> [0])
      (length (dim (sqsOf 0)), length (dim (sqsOf 1)) > 10) @?= (0, True)
      assertBool "about half the outline is dim with one of two Words done" (abs (sum (dim (sqsOf 1)) - 0.5 * sum (dim (sqsOf 1) <> filter (> 0) (bright (sqsOf 1)))) < 5)
      assertBool "the core shrinks" (coreWidth (sqsOf 1) < coreWidth (sqsOf 0))

  , "the Words stack under the hull: the top centred 0.72 below its lower edge, 1.1 apart, the two below at 45% opacity" ~: do
      let st = quiet cfg [miniAt 0 (10, 5) ["aaa", "bbb", "ccc"] [4, 4]]
          (_, rest) = bodiesAndWords 1 (sceneAt' 100 st)
          ts = sortOn (\(_, s, _) -> s) (texts rest)
      map (\(V2 x y, s, _) -> (x, round' (y - 5), s)) ts @?= [(10, round' (negate 1.52), "aaa"), (10, round' (negate 2.62), "bbb"), (10, round' (negate 3.72), "ccc")]
      map (\(_, _, cs) -> maximum [ a | Colour _ _ _ a <- cs ]) ts @?= [1, 0.45, 0.45]

  , "typed and Lock colours show on the top Word only" ~: do
      let st = typed cfg "aa" (quiet cfg [miniAt 0 (10, 10) ["aaa", "aab", "aac"] []])
          ts = sortOn (\(_, s, _) -> s) (texts (snd (bodiesAndWords 1 (sceneAt' 100 st))))
          typedC = hexColour cfg.letterTypedColour
          colours = [ [ c | Colour r g b _ <- cs, let c = Colour r g b 1 ] | (_, _, cs) <- ts ]
      take 2 (first colours) @?= [typedC, typedC]
      assertBool "the others stay default" (all (notElem typedC) (drop 1 colours))

  , "one small square in the Stage's colour under the third Word for each hidden Word" ~: do
      let st = quiet cfg [miniAt 0 (10, 5) ["aaa", "bbb", "ccc"] [4, 4]]
          (_, rest) = bodiesAndWords 1 (sceneAt' 100 st)
          small = [ (p, sz) | Square (Transform p _ sz@(V2 w _)) (Colour r g b _) <- rest, abs (w - realToFrac miniSquareSize) < 1e-6, Colour r g b 1 == stageColour cfg 1 ]
          none = quiet cfg [miniAt 0 (10, 5) ["aaa", "bbb", "ccc"] []]
      length small @?= 2
      assertBool "under the third Word (3.72 below the hull's centre and a little more)" (all (\(V2 _ y, _) -> y < 5 - 3.72 - 0.5) small)
      length [ () | Square (Transform _ _ (V2 w _)) _ <- snd (bodiesAndWords 1 (sceneAt' 100 none)), abs (w - realToFrac miniSquareSize) < 1e-6 ] @?= 0

  , "Draw Order: the Words below a list's top one are drawn below the bodies and every other Word; the top Words keep the distance order" ~: do
      let near' = miniAt 0 (8, 0) ["aaa", "bbb"] []
          far' = miniAt 1 (14, 0) ["ccc", "ddd"] []
          sc = sceneAt' 100 (quiet cfg [near', far', plainEnemy 2 (Vec2 11 0) "eee" 1])
          world = worldAfterShip sc.sceneWorld
          (bodies, rest) = bodiesAndWords 3 sc
          order = [ s | (_, s, _) <- texts rest ]
          at s = length (takeWhile (\n -> s `notElem` [ w | (_, w, _) <- texts [n] ]) world)
          firstBody = length (takeWhile (\n -> case n of { Group _ _ -> False; Sprite {} -> False; _ -> True }) world)
      length bodies @?= 3
      order @?= ["ddd", "bbb", "ccc", "eee", "aaa"]
      assertBool "the lower Words come before every body" (at "ddd" < firstBody && at "bbb" < firstBody)
      assertBool "and the top Words after them" (all (> firstBody) [at "ccc", at "eee", at "aaa"])
      -- below everything: only the background and the stars (the first two nodes) are lower than them
      let everything = sc.sceneWorld
          afterStars = drop 2 everything
          firstOther = length (takeWhile (\n -> case n of { Group _ _ -> False; Sprite {} -> False; _ -> True }) afterStars)
          lowerAt s = length (takeWhile (\n -> s `notElem` [ w | (_, w, _) <- texts [n] ]) afterStars)
      assertBool "the lower Words are before the ship, circles and bodies" (all (\s -> lowerAt s < firstOther) ["bbb", "ddd"])

  , "the Words below the top one are not drawn while the top Word is not Visible, and are once it is" ~: do
      let c = cfg { stageSpeeds = replicate 18 0.01 }
          lowerTexts y = [ s | (_, s, _) <- texts (snd (bodiesAndWords 1 (sceneAt' 100 (quiet c [miniAt 0 (0, y) ["aaa", "bbb", "ccc"] []])))) ]
      filter (/= "aaa") (lowerTexts 19.55) @?= []
      lowerTexts 19.0 @?= ["bbb", "ccc", "aaa"]

  , "the squares for hidden Words are drawn as before, also while the top Word is not Visible" ~: do
      let c = cfg { stageSpeeds = replicate 18 0.01 }
          smalls y = length [ () | Square (Transform _ _ (V2 w _)) _ <- snd (bodiesAndWords 1 (sceneAt' 100 (quiet c [miniAt 0 (0, y) ["aaa", "bbb", "ccc"] [4, 4]]))), abs (w - realToFrac miniSquareSize) < 1e-6 ]
      smalls 19.0 @?= 2
      smalls 19.55 @?= 2

  , "the Cursor surrounds the hull and grows with it" ~: do
      let st = typed cfg "a" (quiet cfg [miniAt 0 (10, 5) ["aaa", "bbb"] []])
          bars = [ (p, sz) | Square (Transform p _ sz@(V2 _ h)) _ <- (sceneAt' 200 st).sceneWorld, abs (h - realToFrac miniCursorBarHeight) < 1e-6 ]
          V2 bx _ = fst (first bars)
      length bars @?= 2
      assertBool "round the hull's width, outside it" (abs (abs (bx - 10) - realToFrac (miniCursorRestHalfGap)) < 0.1 && abs (bx - 10) > 1.15)

  , "the Camera brings only the top Word into view: its target is that of the top Word below the hull's edge" ~: do
      let e = miniAt 0 (0, -20) ["aaaaaa", "bbb"] []
          Vec2 _ y = cameraTarget defaultSettings (16 / 9) (Vec2 0 0) e
      -- the Word's text centre is 1.52 below the Enemy: the shift brings its top edge 0.1 inside the view
      near "y" 1e-9 (negate 20 - 1.52 - 0.5 + 17.4) y

  , "the Stage progress strip marks each Mini-boss as it comes: a diamond under the Waves, lit once it has spawned" ~: do
      let marksOf st = [ (x, c) | Square (Transform (V2 x _) r (V2 w _)) c <- (sceneAt' 100 st).sceneOverlay, abs (r - pi / 4) < 1e-6, abs (w - 0.3) < 1e-6 ]
          st0 = (quiet cfg []) { liveSettings = cfg }
          lit st = [ c == stageColour cfg 1 | (_, c) <- marksOf st ]
          segW = realToFrac waveSegmentSize :: Float
          gap = realToFrac waveSegmentGap :: Float
      length (marksOf st0) @?= 2
      lit st0 @?= [False, False]
      lit st0 { minisSpawned = 1 } @?= [True, False]
      lit st0 { minisSpawned = 2 } @?= [True, True]
      -- the two moments are at a third and two thirds of the Wave time: the start of the second and third Waves
      map fst (marksOf st0) @?= [negate segW / 2, segW + gap - segW / 2]
      length (marksOf ((quiet cfg []) { currentStage = 5, liveSettings = defaultSettings })) @?= 4
  ]
  where
    round' :: Float -> Float
    round' x = fromIntegral (round (x * 1000) :: Int) / 1000

-- Settings --------------------------------------------------------------------

settingRows :: Test
settingRows = TestLabel "settings" $ TestList
  [ "Mini-boss Hit distance takes hold on the next Tick: a Mini-boss Hits at a larger one and moves on past a smaller one" ~: do
      let c = cfg { gracePeriod = 5 }
          at24 = quiet c [miniAt 0 (2.4, 0) ["aaa", "bbb"] []]
      at24.lives @?= 100
      (tickTo c { miniHitDistance = 2.5 } 101 at24).lives @?= 99
      let parked = quiet c [miniAt 0 (1.7, 0) ["aaa", "bbb"] []] -- not touching at 1.6
          closer = tickTo c { miniHitDistance = 1.0 } 100.5 parked
      near "moves on at its speed" 1e-9 1.2 (distanceToPlayer closer (first closer.enemies))

  , "pushback share: 100% slides it to the edge, 0% leaves it where it is" ~: do
      let slideTo share = let st = quiet cfg { miniPushback = share, gracePeriod = 5 } [miniAt 0 (1.6, 0) ["aaa", "bbb"] []]
                          in fmap (.slTo) ((first st.enemies).enemyMini >>= (.mbSlide))
          edge = (cfg.worldHeight / 2) * (16 / 9)
      fmap (\v -> abs (v - edge) < 1e-9) (slideTo 100) @?= Just True
      slideTo 0 @?= Just 1.6

  , "the Words, the chance, the length and the approach time are read at the spawn, so Mini-bosses already out keep theirs" ~: do
      let before = firstMini cfg { miniBossWords = 2 } 4
          kept = step cfg { miniBossWords = 5, miniApproach = 9 } miniWords (Tick 400) before
          e0 = miniOf before
          e1 = first (filter ((== e0.enemyId) . (.enemyId)) kept.enemies)
      (shownWords e1, fmap (.mbTotal) e1.enemyMini, fmap (.mbSpeed) e1.enemyMini)
        @?= (shownWords e0, fmap (.mbTotal) e0.enemyMini, fmap (.mbSpeed) e0.enemyMini)
      let slow = firstMini cfg { stageSpeeds = replicate 18 100, miniApproach = 2.6 } 4
          fast = firstMini cfg { stageSpeeds = replicate 18 100, miniApproach = 1.3 } 4
      lettersOf (miniOf slow) @?= lettersOf (miniOf fast)
      near "twice the approach time, half the speed" 1e-9 (mbSpeed' (miniOf fast)) (mbSpeed' (miniOf slow) * 2)

  , "the Stage's Mini-boss count is read when its next one falls due" ~: do
      let st = firstMini cfg 4
          more = step cfg { stageMinis = [3] <> replicate 17 0 } miniWords (Tick 100.5) st
      -- the next moment is now a third and two thirds of ... 3 Mini-bosses: due at 3/4 of the Wave time, not 2/3
      miniMoment cfg { stageMinis = [3] <> replicate 17 0 } 1 1 @?= 16
      more.minisSpawned @?= 1

  , "a seed gives the same Round with Mini-bosses" ~: do
      let run = [ (length s.enemies, s.minisSpawned, map (.enemyWord) s.enemies) | s <- roundOf cfg 11 0.5 80 ]
      run @?= [ (length s.enemies, s.minisSpawned, map (.enemyWord) s.enemies) | s <- roundOf cfg 11 0.5 80 ]
      assertBool "and a different seed another" (run /= [ (length s.enemies, s.minisSpawned, map (.enemyWord) s.enemies) | s <- roundOf cfg 12 0.5 80 ])

  , "edgeDistance: along an axis the half-width or half-height, on a diagonal the nearer edge" ~: do
      near "x" 1e-9 15.5 (edgeDistance 20 1.55 (Vec2 3 0))
      near "y" 1e-9 10 (edgeDistance 20 1.55 (Vec2 0 (-3)))
      near "diagonal" 1e-9 (10 * sqrt 2) (edgeDistance 20 1.55 (Vec2 1 1))
      near "steep" 1e-6 (10 / sin (atan2 5 1)) (edgeDistance 20 1.55 (Vec2 1 5))
  ]
  where
    _ = stageLettersAt
