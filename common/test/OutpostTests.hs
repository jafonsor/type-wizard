-- | The Trader Outpost (spec sections 8 and 9, ticket 18): the cards of the
-- Break, buying @hull@ and @repair@ by typing or clicking, what they cost and
-- when they cannot be bought, what happens to the Points and the Round Summary.
module OutpostTests (outpostTests) where

import Data.List (isInfixOf, isPrefixOf)
import Renderer
import Test.HUnit hiding (Node)

import Game.Layout (hudViewHeight)
import Game.Menu
import Game.Outpost (Item (..), Stock (..), WhyNot (..), price, verdict)
import Game.Save (emptySave)
import Game.Scene
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import Game.Summary (upgradesLine)
import StateTests (testWords, tinyCfg)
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
clickAt st (x, y) = press cfg (Press (0.5 + x * s / (hudViewHeight * a)) (0.5 - y * s / hudViewHeight)) st
  where
    a = st.viewAspect
    s = menuScale BreakMenu a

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
outpostTests = TestLabel "trader outpost" $ TestList [cards, buying, hullRules, repairRules, points, settingRows]

-- The cards -----------------------------------------------------------------------

cards :: Test
cards = TestLabel "cards" $ TestList
  [ "each item has a card with its word, name, effect, ranks and price" ~: do
      let ss = strings (breakWith 100 3)
      mapM_ (\w -> assertBool w (w `elem` ss))
        [ "hull", "Maximum Life", "+1 Life, empty", "Bought 0 of 3", "20 Points"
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

  , "the cards stand either side of the ship, the Lives and Points under it, in the window" ~: do
      let hull = cardRect Hull
          repair = cardRect Repair
      assertBool "hull left" (hull.rectX < 0)
      assertBool "repair right" (repair.rectX > 0)
      assertBool "no card over the ship" (hull.rectX + hull.rectW / 2 < 0 && repair.rectX - repair.rectW / 2 > 0)
      assertBool "no card over the other" (hull.rectX + hull.rectW / 2 < repair.rectX - repair.rectW / 2)
      assertBool "inside the menu's width" (repair.rectX + repair.rectW / 2 <= menuWidth BreakMenu / 2)
      -- the Lives line (up to "Lives 99 of 99") clears the cards
      assertBool "Lives line clear of the cards" (fromIntegral (length ("Lives 99 of 99" :: String)) * 0.5 / 2 < repair.rectX - repair.rectW / 2)
      let ts = texts (overlay (breakWith 40 2))
          yOf s = case [ y | (t, V2 _ y) <- ts, t == s ] of
            y : _ -> y
            [] -> error s
      assertBool "Lives under the ship" (yOf "Lives 2 of 3" < 0)
      assertBool "Points under the ship" (yOf "Points 40" < yOf "Lives 2 of 3")
      assertBool "next under both" (yOf "next" < yOf "Points 40")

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
      let prices = [ price cfg (Stock 0 3 3 n 0) Hull | n <- [0 .. 2] ]
      prices @?= ([20, 30, 40] :: [Int])
      let spent = [ (typeWord "hull" st).pointsSpent - st.pointsSpent | n <- [0 .. 2], let st = (breakWith 500 3) { lifeRanks = n } ]
      spent @?= ([20, 30, 40] :: [Int])

  , "stops at the Trader Outpost maximum, however rich" ~: do
      let st = iterate (typeWord "hull") (breakWith 10000 3) !! 6
      (st.lifeRanks, st.maxLives, st.pointsSpent) @?= (3, 6, 20 + 30 + 40)
      verdict cfg (Stock 10000 3 6 3 0) Hull @?= Just FullyRanked

  , "needs the whole price" ~: do
      verdict cfg (Stock 19 3 3 0 0) Hull @?= Just NotEnoughPoints
      verdict cfg (Stock 20 3 3 0 0) Hull @?= Nothing
      let exact = typeWord "hull" (breakWith 20 3)
      (exact.pointsSpent, exact.maxLives) @?= (20, 4)
      let short = breakWith 19 3
      sameState "typeWord 'hull' short" (typeWord "hull" short) short

  , "is on offer when the Lives are full or not" ~: do
      verdict cfg (Stock 100 1 3 0 0) Hull @?= Nothing
      verdict cfg (Stock 100 3 3 0 0) Hull @?= Nothing
  ]

-- repair ---------------------------------------------------------------------------

repairRules :: Test
repairRules = TestLabel "repair" $ TestList
  [ "fills one empty Life" ~: do
      let b = typeWord "repair" (breakWith 100 1)
      (b.lives, b.maxLives, b.restores) @?= (2, 3, 1)

  , "is offered only while one is empty" ~: do
      verdict cfg (Stock 100 3 3 0 0) Repair @?= Just NoEmptyLife
      verdict cfg (Stock 100 2 3 0 0) Repair @?= Nothing
      let two = typeWord "repair" (typeWord "repair" (breakWith 1000 1))
      (two.lives, two.restores) @?= (3, 2)
      typeWord "repair" two @?= two

  , "costs 20 Points plus 10 per restore bought" ~: do
      [ price cfg (Stock 0 0 3 0 n) Repair | n <- [0 .. 3] ] @?= ([20, 30, 40, 50] :: [Int])
      let two = typeWord "repair" (typeWord "repair" (breakWith 1000 0))
      two.pointsSpent @?= 20 + 30

  , "does not count towards the rank price of Maximum Life, nor the other way" ~: do
      let st = typeWord "hull" (typeWord "repair" (breakWith 1000 1))
      st.pointsSpent @?= 20 + 20

  , "a bought Life can be restored in the same Break" ~: do
      let st = typeWord "repair" (typeWord "hull" (breakWith 1000 3))
      (st.lives, st.maxLives) @?= (4, 4)
  ]

-- Points ---------------------------------------------------------------------------

points :: Test
points = TestLabel "points" $ TestList
  [ "spent Points leave the HUD count, which shows the Points less the Points spent" ~: do
      let st = breakWith 100 3
          shown s = [ t | (t, _) <- texts (overlay s), t `elem` ["100", "80", "50"] ]
      shown st @?= (["100"] :: [String])
      shown (typeWord "hull" st) @?= (["80"] :: [String])
      shown (typeWord "hull" (typeWord "hull" st)) @?= (["50"] :: [String])

  , "the Round Summary still counts every Point earned and lists the bought Upgrades" ~: do
      let st = typeWord "hull" (typeWord "hull" (breakWith 100 3))
          lost = step cfg testWords (Tick 200) st { phase = Running, stageStatus = Fighting, lives = 1, enemies = [plainEnemy 0 (Vec2 0.5 0) "cat" 3] }
      r <- maybe (assertFailure "no result" >> pure undefinedResult) pure lost.roundResult
      (r.resPoints, r.resLifeRanks) @?= (100, 2)
      upgradesLine r @?= Just "Bought: Maximum Life x2"
      assertBool "drawn" ("Bought: Maximum Life x2" `elem` strings lost)
      assertBool "Points row" ("Points: 100" `elem` strings lost)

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

  , "lifePerRank: a rank adds that many Lives, empty" ~: do
      let b = typeWordWith cfg { lifePerRank = 2 } "hull" (breakWith 100 3)
      (b.maxLives, b.lives) @?= (5, 3)

  , "outpostLifeRanks: the limit is read at the purchase" ~: do
      let two = cfg { outpostLifeRanks = 2 }
          st = typeWordWith two "hull" (typeWordWith two "hull" (breakWith 1000 3))
      typeWordWith two "hull" st @?= st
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
undefinedResult = RoundResult 0 0 0 0 0 0 False 0 0
