-- | The Trader Outpost (spec sections 8 and 9): the cards of the
-- Break, buying @hull@ and @repair@ by typing or clicking, what they cost and
-- when they cannot be bought, what happens to the Points and the Round Summary.
module OutpostTests (outpostTests) where

import Data.List (isInfixOf, isPrefixOf)
import Data.Map.Strict qualified as Map
import Data.Text qualified as T
import Renderer
import Data.Set qualified as Set
import Test.HUnit hiding (Node)

import Game.Layout (hudViewHeight)
import Game.Menu
import Game.Outpost (Item (..), Stock (..), WhyNot (..), price, verdict)
import Game.Save (Save, emptySave)
import Game.Scene
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import Game.Summary (upgradesActive)
import ScoringTests (scoredRound)
import StateTests (testWords, tinyCfg)
import TypingTests (enemyAt)
import TestSupport (typeNext)

cfg :: Settings
cfg = tinyCfg { startingLives = 3 }

press :: Settings -> Input -> GameState -> GameState
press c = step c testWords

typeWord :: String -> GameState -> GameState
typeWord = typeWordWith cfg

typeWordWith :: Settings -> String -> GameState -> GameState
typeWordWith c cs st = foldl' (flip (press c)) st (map Key cs)

-- | A Round in its Break after Stage 3, holding this many Points and Lives.
breakWith :: Int -> Int -> GameState
breakWith pts lv =
  (step cfg testWords (Tick 100) (step cfg testWords (Start 7 emptySave) initialState))
    { stageStatus = InBreak, currentStage = 3, roundPoints = pts, lives = lv
    , streak = 12, correctKeys = 30, wrongKeys = 2, typos = 1, kills = 9, firstKeyAt = Just 1, roundTime = 50 }

-- | A press at a place of the Break's menu (its own units).
clickAt :: GameState -> (Double, Double) -> GameState
clickAt st p = press cfg (Press (0.5 + px / (hudViewHeight * a)) (0.5 - py / hudViewHeight)) st
  where
    a = st.viewAspect
    (px, py) = placeUnit BreakMenu a p

clickCard :: Item -> GameState -> GameState
clickCard item st = clickAt st (r.rectX, r.rectY) where r = cardRect item

frame :: Frame
frame = Frame (Viewport 1600 900 (16 / 9)) 20

overlay :: GameState -> [Node]
overlay = (.sceneOverlay) . buildScene defaultSettings frame

texts :: [Node] -> [(String, V2)]
texts = concatMap go
  where
    go (Group _ ns) = texts ns
    go (Text (Transform p _ _) _ _ cs) = [(map fst cs, p)]
    go _ = []

strings :: GameState -> [String]
strings = map fst . texts . overlay

-- | The two states are the same; when they are not, the message names the
-- fields of their text that differ (a state is too long to read whole).
sameState :: String -> GameState -> GameState -> Assertion
sameState what a b = assertBool (what <> " changed: " <> show diff) (a == b)
  where
    diff = [ (x, y) | (x, y) <- zip (pieces a) (pieces b), x /= y ]
    pieces = splitOn ", " . show
    splitOn d t = case breakOn d t of
      (h, Nothing) -> [h]
      (h, Just r) -> h : splitOn d r
    breakOn d t = go "" t
      where
        go acc [] = (reverse acc, Nothing)
        go acc r@(c : cs)
          | d `isPrefixOf` r = (reverse acc, Just (drop (length d) r))
          | otherwise = go (c : acc) cs

-- | What the Round holds that the tests read.
held :: GameState -> (Int, Int, Int, Int, Int)
held st = (st.roundPoints, st.pointsSpent, st.lives, st.maxLives, st.currentStage)

outpostTests :: Test
outpostTests = TestLabel "trader outpost" $ TestList [cards, buying, hullRules, repairRules, otherRules, effectRows, fractionRows, points, settingRows]

-- The cards -----------------------------------------------------------------------

cards :: Test
cards = TestLabel "cards" $ TestList
  [ "each item has a card with its word, name, effect, ranks and price" ~: do
      let ss = strings (breakWith 100 3)
      mapM_ (\w -> assertBool w (w `elem` ss))
        [ "hull", "Maximum Life", "+1 Life, empty", "Bought 0 of 3", "20 Points"
        , "ward", "Grace Period", "+0.25 s of Grace", "Bought 0 of 5"
        , "drag", "Slower Enemies", "-4% Enemy speed"
        , "loot", "More Points", "+20% Points"
        , "repair", "Repair", "Fills one Life", "Bought 0" ]

  , "a card that cannot be bought says why where the price stands" ~: do
      let ss = strings (breakWith 5 3)
      assertBool "too few Points (hull)" ("Too few Points" `elem` ss)
      assertBool "no empty Life (repair)" ("No empty Life" `elem` ss)
      assertBool "no price" (not (any ("20 Points" `isInfixOf`) ss))
      let ranked = (breakWith 500 3) { lifeRanks = 3 }
      assertBool "all ranks bought" ("All ranks bought" `elem` strings ranked)
      assertBool "no empty Life even with the money" ("No empty Life" `elem` strings ranked)
      assertBool "Too few Points for the repair, not No empty Life" ("Too few Points" `elem` strings (breakWith 5 1))

  , "the price on a card follows what was bought" ~: do
      let st = typeWord "hull" (breakWith 100 3)
      assertBool "30 Points" ("30 Points" `elem` strings st)
      assertBool "ranks" ("Bought 1 of 3" `elem` strings st)

  , "the cards stand in a ring round the ship, the Lives, Points, message and next under it, in the window" ~: do
      let rects = map cardRect [minBound .. maxBound]
          half r = r.rectW / 2
          arc = map cardRect [Repair ..]
          sides = map cardRect [Hull .. Loot]
      assertBool "the arc in the order of the items, left to right" (and (zipWith (\a b -> a.rectX < b.rectX) arc (drop 1 arc)))
      assertBool "no two arc cards touch" (and (zipWith (\a b -> a.rectX + half a < b.rectX - half b) arc (drop 1 arc)))
      assertBool "the arc is centred over the ship" (abs (sum (map (.rectX) arc)) < 1e-9)
      assertBool "two cards down each side, mirrored" (map (.rectX) sides == [-(cardRect Drag).rectX, -(cardRect Drag).rectX, (cardRect Drag).rectX, (cardRect Drag).rectX] && (cardRect Hull).rectY == (cardRect Drag).rectY && (cardRect Ward).rectY == (cardRect Loot).rectY)
      assertBool "no card over the ship" (all (\r -> r.rectY - r.rectH / 2 > 1.3 || abs r.rectX - half r > 5) rects)
      assertBool "no card above the window" (all (\r -> r.rectY + r.rectH / 2 < hudViewHeight / 2) rects)
      let ts = texts (overlay (breakWith 40 2))
          yOf s = case [ y | (t, V2 _ y) <- ts, t == s ] of
            y : _ -> y
            [] -> error s
      assertBool "Lives under the ship" (yOf "Lives 2 of 3" < 0)
      assertBool "Points under the ship" (yOf "Points 40" < yOf "Lives 2 of 3")
      assertBool "message under the Points" (yOf "Stage 3 cleared" < yOf "Points 40")
      assertBool "next under the message" (yOf "next" < yOf "Stage 3 cleared")
      assertBool "next inside the window" (realToFrac (yOf "next") - itemTextHeight / 2 > -hudViewHeight / 2)

  , "the cards are drawn whatever can be bought, and fit a narrow window by shrinking" ~: do
      let narrow = (breakWith 5 3) { viewAspect = 0.5 }
          sc = buildScene defaultSettings (Frame (Viewport 450 900 0.5) 20) narrow
          scales = [ sx | Group (Transform _ _ (V2 sx _)) _ <- sc.sceneOverlay ]
      assertBool "shrunk" (any (< 1) scales)
      assertBool "hull still drawn" ("hull" `elem` map fst (texts sc.sceneOverlay))
  ]

-- Buying ---------------------------------------------------------------------------

buying :: Test
buying = TestLabel "buying" $ TestList
  [ "typing an item's word buys it, and so does a click on its card" ~: do
      let st = breakWith 100 2
      held (typeWord "hull" st) @?= (100, 20, 2, 4, 3)
      held (clickCard Hull st) @?= (100, 20, 2, 4, 3)
      held (typeWord "repair" st) @?= (100, 20, 3, 3, 3)
      held (clickCard Repair st) @?= (100, 20, 3, 3, 3)

  , "as often as affordable, the price rising" ~: do
      let st = typeWord "hull" (typeWord "hull" (breakWith 100 3))
      held st @?= (100, 50, 3, 5, 3)
      -- 20 + 30 = 50, and the third (40) leaves 10
      held (typeWord "hull" st) @?= (100, 90, 3, 6, 3)

  , "an item that cannot be bought does nothing, typed or clicked" ~: do
      let poor = breakWith 15 2
      sameState "typeWord 'hull' poor" (typeWord "hull" poor) poor
      sameState "typeWord 'repair' poor" (typeWord "repair" poor) poor
      sameState "clickCard Hull poor" (clickCard Hull poor) poor
      sameState "clickCard Repair poor" (clickCard Repair poor) poor
      let full = breakWith 500 3
      sameState "typeWord 'repair' full" (typeWord "repair" full) full
      sameState "clickCard Repair full" (clickCard Repair full) full

  , "a half-typed word of a card that cannot be bought does not start" ~: do
      let poor = breakWith 15 2
      (typeWord "hu" poor).menuTyping @?= Nothing
      (typeWord "re" poor).heading @?= poor.heading

  , "buying is no Keystroke: no counter moves, the Streak stays, and it stays in the Break" ~: do
      let st = breakWith 100 2
          b = typeWord "repair" (typeWord "hull" st)
      (b.correctKeys, b.wrongKeys, b.typos, b.streak, b.roundTime, b.firstKeyAt) @?= (30, 2, 1, 12, 50, Just 1)
      (b.stageStatus, b.currentStage, b.menuTyping) @?= (InBreak, 3, Nothing)

  , "the ship turns to the card's word" ~: do
      let st = breakWith 100 2
      assertBool "turned" ((typeWord "h" st).heading /= st.heading)

  , "next keeps what was bought: the Lives carry into the next Stage" ~: do
      let st = typeNext cfg testWords (typeWord "hull" (breakWith 100 2))
      (st.currentStage, st.maxLives, st.lives, st.lifeRanks, st.pointsSpent) @?= (4, 4, 2, 1, 20)

  , "what was bought lasts the Round: the next Round starts without it" ~: do
      let bought = typeWord "hull" (breakWith 100 2)
          fresh = step cfg testWords (Start 9 emptySave) bought
      (fresh.maxLives, fresh.lifeRanks, fresh.restores, fresh.pointsSpent, fresh.roundPoints) @?= (3, 0, 0, 0, 0)
      let left = leaveToStart bought
      (left.lifeRanks, left.pointsSpent) @?= (0, 0)
  ]

-- hull -----------------------------------------------------------------------------

hullRules :: Test
hullRules = TestLabel "hull" $ TestList
  [ "adds one maximum Life, which arrives empty" ~: do
      let st = breakWith 100 3
          b = typeWord "hull" st
      (b.maxLives, b.lives) @?= (4, 3)

  , "costs 20 Points plus 10 per rank bought" ~: do
      let prices = [ price cfg (Stock 0 3 3 n 0 0 0 0 0 0 Set.empty Map.empty) Hull | n <- [0 .. 2] ]
      prices @?= ([20, 30, 40] :: [Int])
      let spent = [ (typeWord "hull" st).pointsSpent - st.pointsSpent | n <- [0 .. 2], let st = (breakWith 500 3) { lifeRanks = n } ]
      spent @?= ([20, 30, 40] :: [Int])

  , "stops at the Trader Outpost maximum, however rich" ~: do
      let st = iterate (typeWord "hull") (breakWith 10000 3) !! 6
      (st.lifeRanks, st.maxLives, st.pointsSpent) @?= (3, 6, 20 + 30 + 40)
      verdict cfg (Stock 10000 3 6 3 0 0 0 0 0 0 Set.empty Map.empty) Hull @?= Just FullyRanked

  , "needs the whole price" ~: do
      verdict cfg (Stock 19 3 3 0 0 0 0 0 0 0 Set.empty Map.empty) Hull @?= Just NotEnoughPoints
      verdict cfg (Stock 20 3 3 0 0 0 0 0 0 0 Set.empty Map.empty) Hull @?= Nothing
      let exact = typeWord "hull" (breakWith 20 3)
      (exact.pointsSpent, exact.maxLives) @?= (20, 4)
      let short = breakWith 19 3
      sameState "typeWord 'hull' short" (typeWord "hull" short) short

  , "is on offer when the Lives are full or not" ~: do
      verdict cfg (Stock 100 1 3 0 0 0 0 0 0 0 Set.empty Map.empty) Hull @?= Nothing
      verdict cfg (Stock 100 3 3 0 0 0 0 0 0 0 Set.empty Map.empty) Hull @?= Nothing
  ]

-- repair ---------------------------------------------------------------------------

repairRules :: Test
repairRules = TestLabel "repair" $ TestList
  [ "fills one empty Life" ~: do
      let b = typeWord "repair" (breakWith 100 1)
      (b.lives, b.maxLives, b.restores) @?= (2, 3, 1)

  , "is offered only while one is empty" ~: do
      verdict cfg (Stock 100 3 3 0 0 0 0 0 0 0 Set.empty Map.empty) Repair @?= Just NoEmptyLife
      verdict cfg (Stock 100 2 3 0 0 0 0 0 0 0 Set.empty Map.empty) Repair @?= Nothing
      let two = typeWord "repair" (typeWord "repair" (breakWith 1000 1))
      (two.lives, two.restores) @?= (3, 2)
      typeWord "repair" two @?= two

  , "costs 20 Points plus 10 per restore bought" ~: do
      [ price cfg (Stock 0 0 3 0 n 0 0 0 0 0 Set.empty Map.empty) Repair | n <- [0 .. 3] ] @?= ([20, 30, 40, 50] :: [Int])
      let two = typeWord "repair" (typeWord "repair" (breakWith 1000 0))
      two.pointsSpent @?= 20 + 30

  , "does not count towards the rank price of Maximum Life, nor the other way" ~: do
      let st = typeWord "hull" (typeWord "repair" (breakWith 1000 1))
      st.pointsSpent @?= 20 + 20

  , "a bought Life can be restored in the same Break" ~: do
      let st = typeWord "repair" (typeWord "hull" (breakWith 1000 3))
      (st.lives, st.maxLives) @?= (4, 4)
  ]

-- ward, drag and loot --------------------------------------------------------------

-- | Each of the three: its word, the ranks it counts and the Trader Outpost's
-- maximum (spec sections 8 and 9).
otherRules :: Test
otherRules = TestLabel "ward, drag and loot" $ TestList
  [ TestLabel word $ TestList
      [ "a rank costs 20 Points plus 10 per rank of its own bought" ~: do
          let spent = [ (typeWord word st).pointsSpent - st.pointsSpent | n <- [0 .. 4], let st = (breakWith 1000 3) { graceRanks = n, slowRanks = n, pointsRanks = n } ]
          spent @?= ([20, 30, 40, 50, 60] :: [Int])
          [ price cfg (stockOf (breakWith 1000 3) { graceRanks = n, slowRanks = n, pointsRanks = n }) item | n <- [0 .. 4] ] @?= ([20, 30, 40, 50, 60] :: [Int])

      , "stops at 5 ranks, however rich, with the reason on the card" ~: do
          let st = iterate (typeWord word) (breakWith 100000 3) !! 8
          (rank st, st.pointsSpent) @?= (5, 20 + 30 + 40 + 50 + 60)
          verdict cfg (stockOf st) item @?= Just FullyRanked
          assertBool "All ranks bought" ("All ranks bought" `elem` strings st)
          sameState "typed again" (typeWord word st) st
          sameState "clicked again" (clickCard item st) st

      , "a click on its card buys it too, and a word of the others does not" ~: do
          let st = breakWith 100 3
          rank (clickCard item st) @?= 1
          [ (n, r) | (n, r) <- ranksOfAll (clickCard item st), r > 0 ] @?= [(itemName, 1)]

      , "needs the whole price" ~: do
          let short = breakWith 19 3
          sameState "short" (typeWord word short) short
          rank (typeWord word (breakWith 20 3)) @?= 1

      , "its ranks do not move the price of another kind" ~: do
          let st = typeWord word (typeWord word (breakWith 1000 3))
              others = [ i | i <- [Hull, Ward, Drag, Loot], i /= item ]
          [ price cfg (stockOf st) i | i <- others ] @?= replicate 3 20
          price cfg (stockOf st) Repair @?= 20

      , "is no Keystroke and the Lives stay as they were" ~: do
          let st = breakWith 100 2
              b = typeWord word st
          (b.correctKeys, b.wrongKeys, b.typos, b.streak, b.stageStatus) @?= (30, 2, 1, 12, InBreak)
          (b.lives, b.maxLives) @?= (2, 3)
      ]
  | (word, item, itemName, rank) <-
      [ ("ward", Ward, "grace", (.graceRanks)), ("drag", Drag, "slow", (.slowRanks)), ("loot", Loot, "points", (.pointsRanks)) ]
  ]
  where
    ranksOfAll :: GameState -> [(String, Int)]
    ranksOfAll st = [("life", st.lifeRanks), ("restores", st.restores), ("grace", st.graceRanks), ("slow", st.slowRanks), ("points", st.pointsRanks)]

-- What a rank does ---------------------------------------------------------------

-- | A Round in Stage 3 with one Enemy 20 units out, then a Tick of 1 s (a
-- quiet field, speed 1 in every Stage).
approachAfter :: Settings -> Int -> Enemy -> Double
approachAfter c0 ranks e =
  let st0 = (step c testWords (Tick 100) (step c testWords (Start 7 emptySave) initialState))
        { currentStage = 3, slowRanks = ranks, enemies = [e], lastTime = Just 100 }
      st1 = step c testWords (Tick 101) st0
      c = c0 { maxTickDt = 5 }
  in case st1.enemies of
       x : _ -> distanceFrom st1 x
       [] -> error "gone"
  where
    distanceFrom st x = let Vec2 dx dy = x.enemyPos; Vec2 px py = st.playerPos in sqrt ((dx - px) ^ (2 :: Int) + (dy - py) ^ (2 :: Int))

effectRows :: Test
effectRows = TestLabel "what a rank does" $ TestList
  [ "Grace Period: each rank adds 0.25 s to the Grace Period of the next Hit" ~: do
      let hitWith n = step c testWords (Tick 200) (hitting n)
          c = cfg { gracePeriod = 2 }
          hitting n = (breakWith 0 3) { phase = Running, stageStatus = Fighting, graceRanks = n, enemies = [plainEnemy 0 (Vec2 0.5 0) "cat" 3] }
      map ((.graceLength) . hitWith) [0, 1, 4, 5] @?= ([2, 2.25, 3, 3.25] :: [Double])
      (hitWith 2).lives @?= 2

  , "Grace Period: the ranks are read at the Hit, the setting at the Hit" ~: do
      let c = cfg { gracePeriod = 2, gracePerRank = 1 }
          hit = step c testWords (Tick 200) (breakWith 0 3) { phase = Running, stageStatus = Fighting, graceRanks = 3, enemies = [plainEnemy 0 (Vec2 0.5 0) "cat" 3] }
      hit.graceLength @?= 5

  , "slower Enemies: each rank takes 4% off the speed, and they add up (5 ranks are 20%)" ~: do
      let far = plainEnemy 0 (Vec2 20 0) "cat" 3
      map (\n -> approachAfter cfg n far) [0, 1, 5] `nearList` [19, 19.04, 19.2]
      approachAfter cfg 25 far `near` 20

  , "slower Enemies: a Mini-boss and a Boss are slowed too" ~: do
      let mini boss = (plainEnemy 0 (Vec2 20 0) "cat" 3)
            { enemyMini = Just Mini { mbLater = [], mbToShow = [], mbDone = 0, mbTotal = 1, mbSpeed = 1, mbSlide = Nothing, mbBoss = boss } }
      mapM_ (\boss -> map (\n -> approachAfter cfg n (mini boss)) [0, 5] `nearList` [19, 19.2]) [False, True]

  , "slower Enemies: the percent per rank is a setting, read at the move" ~: do
      let far = plainEnemy 0 (Vec2 20 0) "cat" 3
      approachAfter cfg { slowerPerRank = 10 } 3 far `near` 19.3
      approachAfter cfg { slowerPerRank = 100 } 1 far `near` 20

  , "More Points: each rank adds 20% to an award, and they add up" ~: do
      -- five awards of 1 times 1, 1.2, 1.4, 1.6 and 2.0 (0, 1, 2, 3 and 5 ranks)
      map (sum . (`payoutsWith` 5)) [0, 1, 2, 3, 5] @?= [5, 6, 7, 8, 10]

  , "More Points: it multiplies the Bonus too (Bonus 1: an award of 2, and 4 at 5 ranks)" ~: do
      let withBonus ranks = foldl' (flip (step tinyCfg testWords . Key)) ((scoredRound tinyCfg emptySave [enemyAt 0 (6, 0) "cat"]) { bonus = 1, pointsRanks = ranks }) ("cat" :: String)
      (withBonus 0).roundPoints @?= 2
      (withBonus 5).roundPoints @?= 4
  ]
  where
    near :: Double -> Double -> Assertion
    near a b = assertBool (show a <> " is not " <> show b) (abs (a - b) < 1e-9)
    nearList :: [Double] -> [Double] -> Assertion
    nearList as bs = mapM_ (uncurry near) (zip as bs) >> (length as @?= length bs)

-- Points fractions -----------------------------------------------------------------

-- | The Round after n Kills of "cat" with this many ranks of More Points, from
-- a Streak of 0 (every award is 1 times the factor: the group size is 10).
killWith :: Int -> Save -> Int -> GameState
killWith = killWithIn tinyCfg { streakGroupSize = 100000 }

killWithIn :: Settings -> Int -> Save -> Int -> GameState
killWithIn c ranks sv n = foldl' (\st _ -> typeCat st) start [1 .. n]
  where
    start = (scoredRound c sv [ enemyAt i (6 + 0.5 * fromIntegral i, 0) "cat" | i <- [0 .. n - 1] ]) { pointsRanks = ranks }
    typeCat st = foldl' (flip (step c testWords . Key)) st ("cat" :: String)

-- | What each of n Kills pays, with this many ranks.
payoutsWith :: Int -> Int -> [Int]
payoutsWith ranks n = zipWith (-) pts (0 : pts)
  where pts = [ (killWith ranks emptySave k).roundPoints | k <- [1 .. n] ]

fractionRows :: Test
fractionRows = TestLabel "Points fractions" $ TestList
  [ "five awards of 1.2 pay 6, exactly" ~: do
      payoutsWith 1 5 @?= [1, 1, 1, 1, 2]
      (killWith 1 emptySave 5).pointsRemainder @?= 0
      sum (payoutsWith 1 25) @?= 30

  , "the part not paid is carried: 1.2 pays 1 and keeps a fifth" ~: do
      (killWith 1 emptySave 1).pointsRemainder @?= 1 / 5
      (killWith 1 emptySave 3).pointsRemainder @?= 3 / 5

  , "1.6 over five awards pays 8" ~: do
      payoutsWith 3 5 @?= [1, 2, 1, 2, 2]

  , "a fraction can pay nothing, and there is then no Plus Sign" ~: do
      let st = killWith 1 emptySave 1
      (st.roundPoints, sum [ length k.kaSigns | k <- st.killAnims ]) @?= (1, 1)
      let half = (scoredRound tinyCfg { pointsPerRank = -50 } emptySave [enemyAt 0 (6, 0) "cat"]) { pointsRanks = 1 }
      let tiny = foldl' (flip (step tinyCfg { pointsPerRank = -50 } testWords . Key)) half ("cat" :: String)
      (tiny.roundPoints, sum [ length k.kaSigns | k <- tiny.killAnims ], tiny.pointsRemainder) @?= (0, 0, 1 / 2)

  , "there is one Plus Sign per whole Point, and the Points Counter follows them" ~: do
      let st = killWith 1 emptySave 5
      sum [ length k.kaSigns | k <- st.killAnims ] @?= st.roundPoints
      sum [ k.kaPoints | k <- st.killAnims ] @?= st.roundPoints
      -- all signs landed: the counter says the Points
      let later = step tinyCfg testWords (Tick 1000) st
      assertBool "counter says 6" ("6" `elem` strings later)

  , "the remainder is the Round's: it carries over Stages and is cleared by a new Round" ~: do
      let st = killWith 1 emptySave 3
          carried' = typeNext cfg testWords (st { stageStatus = InBreak })
      carried'.pointsRemainder @?= 3 / 5
      (step cfg testWords (Start 9 emptySave) st).pointsRemainder @?= 0
      (leaveToStart st).pointsRemainder @?= 0

  , "the remainder is not money: spending leaves it alone" ~: do
      let st = typeWord "loot" (killWith 1 emptySave 3) { stageStatus = InBreak, roundPoints = 100 }
      st.pointsRemainder @?= 3 / 5

  , "More Points per rank is read at each award" ~: do
      let c = tinyCfg { pointsPerRank = 50 }
          one = foldl' (flip (step c testWords . Key)) ((scoredRound c emptySave [enemyAt 0 (6, 0) "cat", enemyAt 1 (6.5, 0) "cat"]) { pointsRanks = 1 }) ("catcat" :: String)
      (one.roundPoints, one.pointsRemainder) @?= (3, 0)
  ]

-- Points ---------------------------------------------------------------------------

points :: Test
points = TestLabel "points" $ TestList
  [ "spent Points leave the HUD count, which shows the Points less the Points spent" ~: do
      let st = breakWith 100 3
          -- the Break covers the HUD's Points, so read it back in the Stage
          shown s = [ t | (t, _) <- texts (overlay s { stageStatus = Fighting }), t `elem` ["100", "80", "50"] ]
      shown st @?= (["100"] :: [String])
      shown (typeWord "hull" st) @?= (["80"] :: [String])
      shown (typeWord "hull" (typeWord "hull" st)) @?= (["50"] :: [String])

  , "the Round Summary still counts every Point earned and lists the bought Upgrades" ~: do
      let st = typeWord "hull" (typeWord "hull" (breakWith 100 3))
          lost = step cfg testWords (Tick 200) st { phase = Running, stageStatus = Fighting, lives = 1, enemies = [plainEnemy 0 (Vec2 0.5 0) "cat" 3] }
      r <- maybe (assertFailure "no result" >> pure undefinedResult) pure lost.roundResult
      (r.resPoints, r.resLifeRanks) @?= (100, 2)
      upgradesActive Map.empty r @?= ["Maximum Life: 0 + 2"]
      assertBool "drawn" ("Maximum Life: 0 + 2" `elem` strings lost)
      assertBool "Points row" ("Points: 100" `elem` strings lost)

  , "the Round Summary lists every bought rank of all four Upgrades, in the cards' order" ~: do
      let st = foldl' (flip typeWord) (breakWith 100000 3) (concat (zipWith replicate [2, 3, 4, 5] ["hull", "ward", "drag", "loot"]))
          lost = step cfg testWords (Tick 200) st { phase = Running, stageStatus = Fighting, lives = 1, enemies = [plainEnemy 0 (Vec2 0.5 0) "cat" 3] }
      r <- maybe (assertFailure "no result" >> pure undefinedResult) pure lost.roundResult
      (r.resLifeRanks, r.resGraceRanks, r.resSlowRanks, r.resPointsRanks) @?= (2, 3, 4, 5)
      upgradesActive Map.empty r @?= ["Maximum Life: 0 + 2", "Grace Period: 0 + 3", "Slower Enemies: 0 + 4", "More Points: 0 + 5"]
      mapM_ (\l -> assertBool l (l `elem` strings lost)) (map T.unpack (upgradesActive Map.empty r))
      assertBool "heading" ("Active Upgrades: Hangar + Trader Outpost ranks" `elem` strings lost)

  , "a Round that bought nothing lists no Upgrade" ~: do
      let lost = step cfg testWords (Tick 200) (breakWith 100 3) { phase = Running, stageStatus = Fighting, lives = 1, enemies = [plainEnemy 0 (Vec2 0.5 0) "cat" 3] }
      assertBool "ended" (lost.phase == Over)
      assertBool "no line" (not (any ("Bought" `isInfixOf`) (strings lost)))

  , "Points still being earned count: the money is the Points earned less the spent" ~: do
      let st = (typeWord "hull" (breakWith 25 3)) { roundPoints = 25 + 10 }
      -- 35 earned, 20 spent: 15 left, and the next rank costs 30
      verdict cfg (stockOf st) Hull @?= Just NotEnoughPoints
      verdict cfg (stockOf st { roundPoints = 49 }) Hull @?= Just NotEnoughPoints
      verdict cfg (stockOf st { roundPoints = 50 }) Hull @?= Nothing
  ]

-- Settings -------------------------------------------------------------------------

settingRows :: Test
settingRows = TestLabel "settings" $ TestList
  [ "the defaults are 1 Life a rank, 3 ranks, 20 (+10) a rank and 20 (+10) a restore" ~:
      (defaultSettings.lifePerRank, defaultSettings.outpostLifeRanks, defaultSettings.upgradeRankPrice, defaultSettings.upgradeRankStep, defaultSettings.restorePrice, defaultSettings.restoreStep)
        @?= (1, 3, 20, 10, 20, 10)

  , "the defaults of the other three: 0.25 s, 4% and 20% a rank, 5 ranks each" ~:
      (defaultSettings.gracePerRank, defaultSettings.slowerPerRank, defaultSettings.pointsPerRank)
        @?= (0.25, 4, 20)
  , "the other three's ranks at the Trader Outpost are 5 each" ~:
      (defaultSettings.outpostGraceRanks, defaultSettings.outpostSlowerRanks, defaultSettings.outpostPointsRanks) @?= (5, 5, 5)

  , "outpostGraceRanks, outpostSlowerRanks and outpostPointsRanks: each limit is read at the purchase" ~: do
      let c = cfg { outpostGraceRanks = 1, outpostSlowerRanks = 2, outpostPointsRanks = 0 }
          st = foldl' (flip (typeWordWith c)) (breakWith 100000 3) (concat (replicate 3 ["ward", "drag", "loot"]))
      (st.graceRanks, st.slowRanks, st.pointsRanks) @?= (1, 2, 0)
      let more = foldl' (flip (typeWordWith cfg)) st (concat (replicate 6 ["ward", "drag", "loot"]))
      (more.graceRanks, more.slowRanks, more.pointsRanks) @?= (5, 5, 5)

  , "lifePerRank: a rank adds that many Lives, empty" ~: do
      let b = typeWordWith cfg { lifePerRank = 2 } "hull" (breakWith 100 3)
      (b.maxLives, b.lives) @?= (5, 3)

  , "outpostLifeRanks: the limit is read at the purchase" ~: do
      let two = cfg { outpostLifeRanks = 2 }
          st = typeWordWith two "hull" (typeWordWith two "hull" (breakWith 1000 3))
      let again = typeWordWith two "hull" st
      (again.lifeRanks, again.maxLives, again.pointsSpent) @?= (st.lifeRanks, st.maxLives, st.pointsSpent)
      (typeWordWith cfg { outpostLifeRanks = 3 } "hull" st).lifeRanks @?= 3
      (typeWordWith cfg { outpostLifeRanks = 0 } "hull" (breakWith 1000 3)).lifeRanks @?= 0

  , "upgradeRankPrice and upgradeRankStep: read at the purchase" ~: do
      let c = cfg { upgradeRankPrice = 7, upgradeRankStep = 3 }
          st = typeWordWith c "hull" (typeWordWith c "hull" (breakWith 100 3))
      st.pointsSpent @?= 7 + 10

  , "restorePrice and restoreStep: read at the purchase" ~: do
      let c = cfg { restorePrice = 5, restoreStep = 4 }
          st = typeWordWith c "repair" (typeWordWith c "repair" (breakWith 100 0))
      st.pointsSpent @?= 5 + 9

  , "a price of 0 is bought for nothing" ~: do
      let c = cfg { upgradeRankPrice = 0, upgradeRankStep = 0 }
      held (typeWordWith c "hull" (breakWith 0 3)) @?= (0, 0, 3, 4, 3)
  ]

-- | Never read: 'assertFailure' has already stopped the test.
undefinedResult :: RoundResult
undefinedResult = RoundResult 0 0 0 0 0 0 False 0 0 0 0 0
