-- | Power Enemies (spec sections 4, 7, 12, 15, 16 and 17): which
-- spawns carry a Power, what a Kill without a Typo gives (restoring a Life,
-- doubling Points for a time the Charge Step sets), and how it is shown.
module PowerTests (powerTests) where

import Data.List (nub, sort)
import Data.Text qualified as T
import Renderer
import Test.HUnit hiding (Node)

import BoltTests (cfg, lose, quiet, rounds, spawnedIn', stageOf, start, type')
import Game.Charge (Charge (..))
import Game.Power (Power (..), builtPowers, doubleLongest, doubleSeconds)
import Game.Save (emptySave)
import Game.Scene (buildScene)
import Game.Settings (Field (..), Group (Powers, Spawning), Settings (..), defaultSettings, fieldBounds, fields, renderDefaultsFile)
import Game.Settings qualified as S
import Game.State
import ScoringTests (scoredRound)
import StateTests (testWords)
import TestSupport (typeNext)
import TypingTests (enemyAt)

powerTests :: Test
powerTests = TestLabel "power enemies" $ TestList [markRows, typoRows, effectRows, doubleRows, drawRows, settingRows]

powers :: [Enemy] -> Int
powers es = length [ () | e <- es, Just _ <- [e.enemyPower] ]

-- | A Power Enemy "cat" at a place.
powerCat :: Int -> (Double, Double) -> Power -> Enemy
powerCat i p pw = (enemyAt i p "cat") { enemyPower = Just pw }

-- | A Round on 'quiet' (nothing spawns), with a longer longest Tick, holding these Enemies.
held :: [Enemy] -> GameState
held = scoredRound hold emptySave

hold :: Settings
hold = quiet { maxTickDt = 60, startingLives = 3, gracePeriod = 2 }

markRows :: Test
markRows = TestLabel "which Enemies carry a Power" $ TestList
  [ "a Stage has 2 Power Enemies at the defaults, whatever the seed" ~:
      sequence_ [ powers (spawnedIn' 11 (stageOf cfg seed)) @?= 2 | seed <- [1 .. 12] ]

  , "the number is the setting's (0, 1, 5) and each Stage of a Round has its full number" ~: do
      sequence_ [ powers (spawnedIn' 11 (stageOf cfg { powerEnemies = n } 3)) @?= n | n <- [0, 1, 5] ]
      let sts = take 9000 (rounds cfg { startingStage = 3 } 5)
      map (\s -> powers (spawnedIn' s sts)) ([3, 4, 5] :: [Int]) @?= [2, 2, 2]

  , "a Power Enemy takes the place of an ordinary spawn: the Words, places and number of spawns are those of a Stage without any" ~: do
      let strip e = (e.enemyId, e.enemyWord, e.enemyPos, e.enemyMini == Nothing, e.enemyBolt)
          withP = spawnedIn' 11 (stageOf cfg 4)
          without = spawnedIn' 11 (stageOf cfg { powerEnemies = 0 } 4)
      map strip withP @?= map strip without
      powers withP @?= 2

  , "never a Bolt Enemy, a Mini-boss, a Boss or an Extra Enemy; the Bolt Enemies are as many as ever" ~: do
      sequence_
        [ do let spawned = spawnedIn' 11 (stageOf cfg seed)
             assertBool "the Stage has Mini-bosses" (length [ () | e <- spawned, isMini e ] >= 3)
             [ e.enemyId | e <- spawned, Just _ <- [e.enemyPower], e.enemyBolt || isMini e ] @?= []
             length (filter (.enemyBolt) spawned) @?= 4
             powers spawned @?= 2
        | seed <- [1 .. 8] ]
      -- an Extra Enemy that comes due while a Power Enemy is due is not the one given the Power
      let s1 = step cfg testWords (Tick 100) ((start cfg 2) { powerPlan = [], boltPlan = [] })
          s2 = s1 { enemies = [], powerPlan = [(0, Restore)], extraPlan = [(0, 3)], sinceSpawn = 0, spawnWait = 50 }
          s3 = step cfg testWords (Tick 100.1) s2
      (map (.enemyPower) s3.enemies, s3.powerPlan) @?= ([Nothing], [(0, Restore)])

  , "when a Bolt Enemy is due too, it takes the spawn and the Power Enemy waits for the next ordinary one" ~: do
      let s1 = step cfg testWords (Tick 100) ((start cfg 2) { powerPlan = [], boltPlan = [] })
          due = s1 { enemies = [], powerPlan = [(0, DoublePoints)], boltPlan = [0], sinceSpawn = 0, spawnWait = 0.05 }
          s2 = step cfg testWords (Tick 100.1) due
      (map (\e -> (e.enemyBolt, e.enemyPower)) s2.enemies, s2.boltPlan, s2.powerPlan) @?= ([(True, Nothing)], [], [(0, DoublePoints)])
      let s3 = step cfg testWords (Tick 101.1) s2 { sinceSpawn = 99 }
      map (\e -> (e.enemyBolt, e.enemyPower)) (take 1 (drop 1 s3.enemies)) @?= [(False, Just DoublePoints)]
      s3.powerPlan @?= []
      assertBool "and no other is given one" (powers s3.enemies == 1)

  , "the moments are in the Wave time, soonest first, apart from the Bolt Enemies', and made when the Stage starts" ~: do
      let st = start cfg 1
          plan = map fst st.powerPlan
      length plan @?= 2
      plan @?= sort plan
      assertBool "in the Waves" (all (\t -> t >= 0 && t < 32) plan)
      assertBool "random" (length (nub [ map fst (start cfg seed).powerPlan | seed <- [1 .. 5] ]) > 1)
      assertBool "not the Bolt Enemies' moments" (plan /= take 2 st.boltPlan)

  , "planning leaves the Round's generator alone, and the Bolt Enemies' moments, so a seed's Words are the same with or without Power Enemies" ~: do
      (start cfg 9).rng @?= (start cfg { powerEnemies = 0 } 9).rng
      (start cfg 9).boltPlan @?= (start cfg { powerEnemies = 0 } 9).boltPlan

  , "the kinds are drawn in shuffled sets of four: each set has each kind once, and the sets differ" ~: do
      let kinds seed = map snd (start cfg { powerEnemies = 8 } seed).powerPlan
          n = length builtPowers
          sets xs = if length xs >= n then sort (take n xs) : sets (drop n xs) else []
      sort builtPowers @?= [Restore, Freeze, PushBack, DoublePoints]
      sequence_ [ sets (kinds seed) @?= replicate 2 (sort builtPowers) | seed <- [1 .. 6] ]
      assertBool "in different orders" (length (nub [ kinds seed | seed <- [1 .. 12] ]) > 1)

  , "the set runs on across Stages: two a Stage still deal each of the four kinds once in two Stages" ~: do
      let c = cfg { powerEnemies = 2, maxTickDt = 60 }
          first = start c 3
          over = typeNext c testWords (step c testWords (Tick 102) (step c testWords (Tick 100.5) (first { enemies = [], stageClock = 1000, bossSpawned = True })))
      over.currentStage @?= 12
      sort (map snd (first.powerPlan <> over.powerPlan)) @?= sort builtPowers
      length over.powerPlan @?= 2
  ]

typoRows :: Test
typoRows = TestLabel "Typo, Tab and Hit" $ TestList
  [ "a Typo removes the Power at once, and the Kill then gives nothing" ~: do
      let st0 = held [powerCat 0 (6, 0) Restore]
      map (.enemyPower) st0.enemies @?= [Just Restore]
      let typo = type' hold "cx" st0 { lives = 1 }
      (map (.enemyPower) typo.enemies, typo.typos) @?= ([Nothing], 1)
      let done = type' hold "at" typo
      (done.enemies, done.lives, done.doubleLeft) @?= ([], 1, 0)

  , "a Typo leaves other Power Enemies theirs" ~: do
      let typo = type' hold "cx" (held [powerCat 0 (6, 0) Restore, powerCat 1 (7, 0) DoublePoints])
      map (.enemyPower) typo.enemies @?= [Nothing, Just DoublePoints]

  , "Tab keeps the Power" ~: do
      let st = step hold testWords Tab (type' hold "ca" (held [powerCat 0 (6, 0) Restore]))
      (st.focus, map (.enemyPower) st.enemies) @?= (NoFocus, [Just Restore])
      (type' hold "cat" st) { lives = 1 }.lives @?= 1
      let hurt = type' hold "cat" st { lives = 1 }
      hurt.lives @?= 2

  , "a Hit leaves the Power, and the Kill after it gives it" ~: do
      let st0 = held [powerCat 0 (0.5, 0) Restore]
          hit = step hold testWords (Tick 100) st0
      (hit.lives, map (.enemyPower) hit.enemies) @?= (2, [Just Restore])
      (type' hold "cat" hit).lives @?= 3
  ]

effectRows :: Test
effectRows = TestLabel "restoring a Life" $ TestList
  [ "it fills one empty Life" ~: do
      let st = type' hold "cat" (held [powerCat 0 (6, 0) Restore]) { lives = 1 }
      (st.lives, st.maxLives) @?= (2, 3)

  , "only one of several empty Lives" ~: do
      let st = type' hold "cat" ((held [powerCat 0 (6, 0) Restore, enemyAt 1 (7, 0) "cat"]) { lives = 1 })
      st.lives @?= 2

  , "it is wasted when no Life is empty, and gives nothing else" ~: do
      let st = type' hold "cat" (held [powerCat 0 (6, 0) Restore])
      (st.lives, st.doubleLeft, st.roundPoints) @?= (3, 0, 1)

  , "an Enemy without a Power restores nothing" ~: do
      let st = type' hold "cat" ((held [enemyAt 0 (6, 0) "cat"]) { lives = 1 })
      st.lives @?= 1
  ]

-- | The charge a Kill finds, at a Step l in the middle of it.
levelled :: Int -> Charge
levelled l = Charge f f 0 where f = fromIntegral (l - 1) + 0.25

doubleRows :: Test
doubleRows = TestLabel "double Points" $ TestList
  [ "the Charge Step at the Kill sets the time: 4 s at Step 1 and 12 s at Step 20, in 20 even steps" ~: do
      let after l = (type' hold "cat" ((held [powerCat 0 (6, 0) DoublePoints]) { charge = levelled l })).doubleLeft
      map after [1, 20] @?= [4, 12]
      map (doubleSeconds hold) [0, 1, 20, 21] @?= [4, 4, 12, 12]
      assertBool "even steps" (and [ abs (doubleSeconds hold k - (4 + 8 * fromIntegral (k - 1) / 19)) < 1e-9 | k <- [1 .. 20] ])
      assertBool "read by the Step" (abs (after 11 - 4 - 80 / 19) < 1e-9)
      doubleLongest hold @?= 12

  , "the last letter counts: a Kill whose last letter lifts the Charge to Step 2 reads Step 2" ~: do
      let st0 = (held [powerCat 0 (6, 0) DoublePoints]) { charge = Charge 0.7 0.7 0 }
          before = type' hold "ca" st0
      (before.charge.chFill < 1, type' hold "t" before == before) @?= (True, False)
      assertBool "Step 2's time" (abs ((type' hold "cat" st0).doubleLeft - doubleSeconds hold 2) < 1e-9)
      assertBool "not Step 1's" (doubleSeconds hold 2 > doubleSeconds hold 1)

  , "it does not double the Kill that fired it, but the next Kill's award" ~: do
      let st1 = type' hold "cat" (held [powerCat 0 (6, 0) DoublePoints, enemyAt 1 (3, 0) "dog"])
      (st1.roundPoints, st1.doubleLeft > 0) @?= (1, True)
      (type' hold "dog" st1).roundPoints @?= 1 + 2

  , "it doubles the Bonus and More Points as well, and keeps their fractions" ~: do
      let st0 = (held [enemyAt 0 (3, 0) "cat", enemyAt 1 (3.5, 0) "cat"]) { doubleLeft = 5, pointsRanks = 1, bonus = 1 }
          st = type' hold "cat" st0
      -- Bonus 1: (1 + 1) x 1.2 x 2 = 4.8
      (st.roundPoints, st.pointsRemainder) @?= (4, 4 / 5)

  , "it doubles a Bolt Enemy's Bolts" ~: do
      let st = type' hold "cat" ((held [(enemyAt 0 (3, 0) "cat") { enemyBolt = True }]) { doubleLeft = 5 })
      (st.roundBolts, st.roundPoints) @?= (2, 0)

  , "only a Kill inside the reach circle is doubled, Bonus included; just outside pays as normal" ~: do
      let paidAt d l bn = (type' hold "cat" ((held [enemyAt 0 (d, 0) "cat"]) { doubleLeft = 5, bonus = bn, charge = levelled l })).roundPoints
      -- Step 1 reaches 4: the edge counts, a little further does not
      (paidAt 3.9 1 0, paidAt 4 1 0, paidAt 4.1 1 0) @?= (2, 2, 1)
      -- the Bonus is doubled inside and not outside
      (paidAt 3 1 2, paidAt 5 1 2) @?= (6, 3)
      -- the circle follows the Charge Step at the Kill: 5 is outside at Step 1 and inside at Step 20 (12.5)
      (paidAt 5 1 0, paidAt 5 20 0, paidAt 12.6 20 0) @?= (1, 2, 1)

  , "double Points inside the circle stacks with a Jackpot, outside it the Jackpot pays alone" ~: do
      let paidAt d = (type' hold "cat" ((held [(enemyAt 0 (d, 0) "cat") { enemyJackpot = 5 }]) { doubleLeft = 5 })).roundPoints
      (paidAt 3, paidAt 6) @?= (4, 2)

  , "without it nothing is doubled" ~: do
      let st = type' hold "cat" (held [enemyAt 0 (6, 0) "cat"])
      st.roundPoints @?= 1

  , "gaining it again adds time, it does not get stronger" ~: do
      let c = hold
          st = type' c "cat" (type' c "cat" (held [powerCat 0 (3, 0) DoublePoints, powerCat 1 (3.5, 0) DoublePoints]))
      (st.doubleLeft, st.roundPoints) @?= (8, 1 + 2)

  , "it runs down with the Ticks, to 0 and no further, and then awards are not doubled" ~: do
      let st0 = (held [enemyAt 0 (6, 0) "cat"]) { doubleLeft = 3 }
          t1 = step hold testWords (Tick 100) st0
          t2 = step hold testWords (Tick 101) t1
          t3 = step hold testWords (Tick 105) t2
      (t1.doubleLeft, t2.doubleLeft, t3.doubleLeft) @?= (3, 2, 0)
      (type' hold "cat" t3).roundPoints @?= 1

  , "it does not run while the Round is paused" ~: do
      let st0 = (held [enemyAt 0 (6, 0) "cat"]) { doubleLeft = 3 }
          t1 = step hold testWords (Tick 100) st0
          frozen = step hold testWords (Tick 103) (step hold testWords Blur t1)
      frozen.doubleLeft @?= 3

  , "what is left ends at the Break" ~: do
      let st0 = (held []) { doubleLeft = 50, stageClock = 1000, bossSpawned = True }
          clear = step hold testWords (Tick 100) st0
          opened = step hold testWords (Tick 102) (step hold testWords (Tick 100.5) clear)
      (opened.stageStatus, opened.doubleLeft) @?= (InBreak, 0)
      (typeNext hold testWords opened).doubleLeft @?= 0

  , "a new Round starts without it" ~: do
      (step hold testWords (Start 4 emptySave) ((held []) { doubleLeft = 9 })).doubleLeft @?= 0

  , "the Round ending and a Kill of Stage 18's Boss keep the Round's result as ever" ~: do
      let st = lose hold ((held []) { doubleLeft = 9 })
      fmap (.resWon) st.roundResult @?= Just False
  ]

-- | The overlay's squares, as (centre x, centre y, width, height), groups unfolded.
squares :: [Node] -> [(Float, Float, Float, Float, Colour)]
squares = concatMap go
  where
    go n = case n of
      Group _ ns -> concatMap go ns
      Square (Transform (V2 x y) _ (V2 w h)) c -> [(x, y, w, h, c)]
      _ -> []

drawRows :: Test
drawRows = TestLabel "what is drawn" $ TestList
  [ "a Power Enemy has a ring and an icon that an ordinary Enemy and one that has lost its Power lack" ~: do
      let nodes st = length (squares (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) 20) st).sceneWorld)
          one e = nodes (held [e])
          plain = one (enemyAt 0 (6, 0) "cat")
      assertBool "ring and icon" (one (powerCat 0 (6, 0) Restore) > plain + 28)
      assertBool "its own icon" (one (powerCat 0 (6, 0) DoublePoints) /= one (powerCat 0 (6, 0) Restore))
      -- after a Typo the Enemy is drawn as a plain one is (the Cursor and the Lock are the same)
      nodes (type' hold "cx" (held [powerCat 0 (6, 0) Restore])) @?= nodes (type' hold "cx" (held [enemyAt 0 (6, 0) "cat"]))

  , "the ring fades in and out, about every 3 s" ~: do
      let at' t e = squares (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) t) (held [e])).sceneWorld
          ring t = [ a | (_, _, w, _, Colour _ _ _ a) <- at' t (powerCat 0 (6, 0) Restore) \\\ at' t (enemyAt 0 (6, 0) "cat"), w > 0.12, w < 0.13 ]
      length (ring 0) @?= 28 + 27 -- the ring and the heart
      assertBool "dim at 0 s, bright at 1.5 s" (minimum (ring 0) < 0.5 && minimum (ring 1.5) > 0.95)
      assertBool "and dim again 3 s on" (abs (minimum (ring 3) - minimum (ring 0)) < 1e-4)

  , "a ×2 icon with a bar that shrinks shows only while double Points runs, at the bottom right" ~: do
      let ov asp secs = (buildScene defaultSettings (Frame (Viewport 1600 900 asp) 20) ((held []) { doubleLeft = secs })).sceneOverlay
          added asp secs = squares (ov asp secs) \\\ squares (ov asp 0)
          barSq asp secs = [ s | s@(_, _, _, h, _) <- added asp secs, h == 0.25 ]
          barWidth asp secs = sum [ w | (_, _, w, _, _) <- take 1 (reverse (barSq asp secs)) ]
      added (16 / 9) 0 @?= []
      assertBool "icon and bar" (length (added (16 / 9) 6) > 10)
      assertBool "at the right and bottom" (all (\(x, y, _, _, _) -> x > 0 && y < 0) (added (16 / 9) 6))
      let full = barWidth (16 / 9) 12
      assertBool "a bar" (full > 1)
      barWidth (16 / 9) 6 @?= full / 2
      barWidth (16 / 9) 100 @?= full

  , "it keeps clear of the Charge and the window's edge, narrow windows too" ~: do
      sequence_
        [ do let base = squares (buildScene defaultSettings (Frame (Viewport 1600 900 asp) 20) (held [])).sceneOverlay
                 withD = squares (buildScene defaultSettings (Frame (Viewport 1600 900 asp) 20) ((held []) { doubleLeft = 12 })).sceneOverlay
                 added = withD \\\ base
                 chargeRight = maximum [ x + w / 2 | (x, y, w, _, _) <- base, y < -11, abs x < 13 * asp ]
                 rim = 13 * asp
             assertBool ("timer clear of the Charge at " <> show asp) (minimum [ x - w / 2 | (x, _, w, _, _) <- added ] >= chargeRight)
             assertBool "inside the window" (maximum [ x + w / 2 | (x, _, w, _, _) <- added ] <= rim)
        | asp <- [16 / 9, 1, 0.6, 0.45] ]
  ]

-- | The elements of the first list that are not in the second (each match used once).
(\\\) :: Eq a => [a] -> [a] -> [a]
xs \\\ ys = foldl' (\acc y -> removeOne y acc) xs ys
  where
    removeOne y zs = case break (== y) zs of
      (a, _ : b) -> a <> b
      (a, []) -> a

fieldOf :: T.Text -> Field
fieldOf key = case [ x | x <- fields, x.fieldKey == key ] of
  f : _ -> f
  [] -> error ("no field " <> T.unpack key)

settingRows :: Test
settingRows = TestLabel "settings" $ TestList
  [ "Power Enemies per Stage: 2 by default, 0 to 100, in the defaults file" ~: do
      let f = fieldOf "powerEnemies"
      (defaultSettings.powerEnemies, f.fieldGroup) @?= (2, Spawning)
      case f.fieldSpec of
        S.Num n -> fieldBounds n defaultSettings @?= (0, 100)
        S.Colour _ -> assertFailure "a number"
      assertBool "in the file" ("powerEnemies" `T.isInfixOf` renderDefaultsFile defaultSettings)

  , "double Points lasts 4 s at Step 1 and 12 s at Step 20 by default, 0 to 600, in the Powers group and the defaults file" ~: do
      let keys = ["doubleSecondsStep1", "doubleSecondsStep20"]
      map ((.fieldGroup) . fieldOf) keys @?= replicate 2 Powers
      [ fieldBounds n defaultSettings | k <- keys, S.Num n <- [(fieldOf k).fieldSpec] ] @?= replicate 2 (0, 600)
      map (doubleSeconds defaultSettings) [1, 20] @?= [4, 12]
      sequence_ [ assertBool "in the file" (k `T.isInfixOf` renderDefaultsFile defaultSettings) | k <- keys ]

  , "the number is read when a Stage starts: a change mid-Stage leaves the plan, the next Stage has the new number" ~: do
      let st = start cfg 1
          mid = step cfg { powerEnemies = 9 } testWords (Tick 100) st
      length mid.powerPlan + powers mid.enemies @?= 2
      let c = cfg { powerEnemies = 9, maxTickDt = 60 }
          over = typeNext c testWords (step c testWords (Tick 102) (step c testWords (Tick 100.5) (mid { enemies = [], stageClock = 1000, bossSpawned = True })))
      length over.powerPlan @?= 9

  , "the time is read at the Kill" ~: do
      let c = hold { doubleSecondsStep1 = 30 }
          st = held [powerCat 0 (6, 0) DoublePoints]
      (type' c "cat" st).doubleLeft @?= 30
  ]
