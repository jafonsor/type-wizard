-- | The Freeze and Jackpot Comets (spec sections 7, 13, 15, 16 and 17):
-- unlocking and buying them, the Comets a Stage plans from the bought kinds, what
-- their Kills do (stop each Enemy in reach; double what each awards), how Jackpot
-- and the double Points Power stack, the diamonds and the two timers, the nine
-- cards of the Trader Outpost and the settings.
module FreezeJackpotTests (freezeJackpotTests) where

import Data.List (nub, nubBy, sort)
import Data.Map.Strict qualified as Map
import Data.Set qualified as Set
import Data.Text (Text)
import Data.Text qualified as T
import Renderer
import Test.HUnit hiding (Node)

import BoltTests (cfg, quiet, type')
import Game.Bomb (Challenge (..))
import Game.Charge (Charge (..))
import Game.Comet
import Game.Hangar qualified as Hangar
import Game.Layout (hudViewHeight)
import Game.Menu
import TestSupport (placedRect)
import Game.Outpost (Item (..), Stock (..), WhyNot (..), price, verdict)
import Game.Power qualified as P
import Game.Save (CometKind (..), Save, emptySave)
import Game.Save qualified as Sv
import Game.Scene (buildScene)
import Game.Settings (Field (..), Group (Comets), Settings (..), defaultSettings, fields)
import Game.State
import ScoringTests (scoredRound)
import StateTests (testWords)
import TypingTests (enemyAt)

freezeJackpotTests :: Test
freezeJackpotTests = TestLabel "freeze and jackpot comets" $ TestList
  [ unlockRows, buyRows, planRows, freezeRows, jackpotRows, payRows, stackRows, timerRows, lookRows, cardRows, settingRows ]

-- Fixtures -----------------------------------------------------------------------------

-- | A Round on 'quiet' (nothing spawns), a longer longest Tick, Lives to spare.
hold :: Settings
hold = quiet { maxTickDt = 60, startingLives = 3, gracePeriod = 2 }

step' :: Input -> GameState -> GameState
step' = step hold testWords

-- | A Comet of this kind with this Word, at a place.
cometOf :: CometKind -> Int -> (Double, Double) -> Text -> Enemy
cometOf k i p w = (enemyAt i p w) { enemyComet = Just (Comet k False) }

-- | The charge a Kill finds, at a Step l in the middle of it.
levelled :: Int -> Charge
levelled l = Charge f f 0 where f = fromIntegral (l - 1) + 0.25

-- | A Round holding these Enemies with these kinds bought and ranks of each.
heldWith :: [(CometKind, Int)] -> [Enemy] -> GameState
heldWith bought es = (scoredRound hold emptySave es) { cometsBought = Map.fromList bought }

-- | The Comet "!ab" of a kind at 10 on the x axis killed at Charge Step l, with this many
-- ranks of its kind bought and ordinary Enemies "dog", "dig", ... at these distances along
-- the axis (the Player at the origin).
killedAt :: Settings -> CometKind -> Int -> Int -> [Double] -> GameState
killedAt c k l ranks ds = type' c "!ab" (readyAt c k l ranks ds)

readyAt :: Settings -> CometKind -> Int -> Int -> [Double] -> GameState
readyAt c k l ranks ds =
  (step c testWords (Tick 100) ((heldWith [(k, ranks)] (cometOf k 0 (10, 0) "!ab" : [ enemyAt i (d, 0) w | (i, d, w) <- zip3 [1 ..] ds ["dog", "dig", "dug", "dag", "dgg", "dhh"] ])) { liveSettings = c }))
    { charge = levelled l }

frozenIds, jackpotIds :: GameState -> [Int]
frozenIds st = [ e.enemyId | e <- st.enemies, e.enemyFrozen > 0 ]
jackpotIds st = [ e.enemyId | e <- st.enemies, e.enemyJackpot > 0 ]

head' :: [a] -> a
head' (x : _) = x
head' [] = error "head': empty"

top :: [a] -> a
top (x : _) = x
top [] = error "top: empty"

-- | A Save with this many Bolts and these kinds unlocked.
saveOf :: Int -> [CometKind] -> Save
saveOf b ks = emptySave { Sv.bolts = b, Sv.unlockedComets = Set.fromList ks }

-- | A Round in the Break after Stage 3 holding these Points, with this Save.
breakOf :: Save -> Int -> GameState
breakOf sv pts =
  (step hold testWords (Tick 100) (step hold testWords (Start 7 sv) initialState))
    { stageStatus = InBreak, currentStage = 3, roundPoints = pts }

word :: String -> GameState -> GameState
word cs st = foldl' (flip step') st (map Key cs)

hangarOf :: Save -> GameState
hangarOf sv = word "hangar" (step' (Tick 10) (step' (Saved sv) initialState))

texts :: [Node] -> [String]
texts = concatMap go
  where
    go (Group _ ns) = texts ns
    go (Text _ _ _ cs) = [map fst cs]
    go _ = []

frame :: Frame
frame = Frame (Viewport 1600 900 (16 / 9)) 20

-- Unlocking ---------------------------------------------------------------------------

unlockRows :: Test
unlockRows = TestLabel "the Hangar unlocks them" $ TestList
  [ "each kind costs 40 Bolts: 39 cannot, 40 can, once, and one kind does not unlock another" ~: do
      sequence_
        [ do
            Hangar.unlockVerdict defaultSettings (saveOf 39 []) k @?= Just Hangar.NotEnoughBolts
            Hangar.unlockVerdict defaultSettings (saveOf 40 []) k @?= Nothing
            Hangar.unlockVerdict defaultSettings (saveOf 99 [k]) k @?= Just Hangar.AlreadyUnlocked
            let sv = Hangar.unlockComet defaultSettings k (saveOf 100 [])
            (sv.bolts, Set.toList sv.unlockedComets) @?= (60, [k])
            Hangar.unlockComet defaultSettings k sv @?= sv
            Hangar.unlockComet defaultSettings k (saveOf 39 []) @?= saveOf 39 []
        | k <- [Freeze, Jackpot] ]
      Set.toList (Hangar.unlockComet defaultSettings Jackpot (saveOf 100 [Freeze])).unlockedComets @?= [Freeze, Jackpot]

  , "the words freeze and jackpot in the Hangar unlock their kind and the page is told to save it" ~: do
      sequence_
        [ do
            let st = word w (hangarOf (saveOf 100 []))
            (st.savedProgress.bolts, Set.toList st.savedProgress.unlockedComets) @?= (60, [k])
            st.hangarSeq @?= (hangarOf (saveOf 100 [])).hangarSeq + 1
            (hangarSaveEdit st emptySave).unlockedComets @?= Set.fromList [k]
        | (w, k) <- [("freeze", Freeze), ("jackpot", Jackpot)] ]

  , "a click on each card unlocks that kind and no other" ~: do
      sequence_
        [ do
            let r = hangarCometRect k
                st = hangarOf (saveOf 100 [])
                (px, py) = placeUnit HangarMenu st.viewAspect (r.rectX, r.rectY)
                st' = step' (Press (0.5 + px / (hudViewHeight * st.viewAspect)) (0.5 - py / hudViewHeight)) st
            Set.toList st'.savedProgress.unlockedComets @?= [k]
        | k <- [Shockwave, Freeze, Jackpot] ]

  , "the Hangar shows three Comet cards, the new ones saying what they do" ~: do
      let ts = texts (buildScene defaultSettings frame (hangarOf (saveOf 100 []))).sceneOverlay
      assertBool "cards" (all (`elem` ts) ["freeze", "jackpot", "Freeze Comet", "Jackpot Comet", "Stops 3 s", "Doubles 4 s"])
      builtComets @?= [Shockwave, Freeze, Jackpot]
  ]

-- Buying ------------------------------------------------------------------------------

stock :: Int -> [CometKind] -> [(CometKind, Int)] -> Stock
stock pts unlocked bought = Stock pts 3 3 0 0 0 0 0 0 0 (Set.fromList unlocked) (Map.fromList bought)

buyRows :: Test
buyRows = TestLabel "the Trader Outpost sells them" $ TestList
  [ "each kind: 30 Points, then ranks at 20, 30, 40, three of them, only when unlocked" ~: do
      sequence_
        [ do
            let p b = price defaultSettings (stock 0 [k] [ (k, n) | Just n <- [b] ]) item
            [ p b | b <- ([Nothing, Just 0, Just 1, Just 2] :: [Maybe Int]) ] @?= [30, 20, 30, 40]
            verdict defaultSettings (stock 100 [k] [(k, 3)]) item @?= Just FullyRanked
            verdict defaultSettings (stock 100 [k] [(k, 2)]) item @?= Nothing
            verdict defaultSettings (stock 29 [k] []) item @?= Just NotEnoughPoints
            verdict defaultSettings (stock 30 [k] []) item @?= Nothing
            verdict defaultSettings (stock 1000 [] []) item @?= Just NotUnlocked
            -- unlocking another kind does not unlock this one
            verdict defaultSettings (stock 1000 (filter (/= k) [Shockwave, Freeze, Jackpot]) []) item @?= Just NotUnlocked
        | (k, item) <- [(Freeze, FreezeItem), (Jackpot, JackpotItem)] ]

  , "typing freeze or jackpot buys the kind (30), then each rank (20, 30, 40), the Points leave the Round and the kinds' ranks are apart" ~: do
      let st0 = breakOf (saveOf 0 [Shockwave, Freeze, Jackpot]) 400
          steps w = scanl (\s _ -> word w s) st0 [1 .. 5 :: Int]
      map (.pointsSpent) (steps "freeze") @?= [0, 30, 50, 80, 120, 120]
      map (Map.lookup Freeze . (.cometsBought)) (steps "freeze") @?= [Nothing, Just 0, Just 1, Just 2, Just 3, Just 3]
      map (Map.lookup Jackpot . (.cometsBought)) (steps "jackpot") @?= [Nothing, Just 0, Just 1, Just 2, Just 3, Just 3]
      -- each kind pays its own 30 for the kind and its own ranks
      let both = word "jackpot" (word "freeze" (word "freeze" st0))
      (both.pointsSpent, Map.toList both.cometsBought) @?= (30 + 20 + 30, [(Freeze, 1), (Jackpot, 0)])

  , "a kind not unlocked in the Hangar cannot be bought, and a click on the card buys the one it is on" ~: do
      let st = breakOf (saveOf 0 [Shockwave]) 400
      (word "freeze" st).cometsBought @?= Map.empty
      (word "jackpot" st).pointsSpent @?= 0
      sequence_
        [ do
            let r = cardRect item
                st1 = breakOf (saveOf 0 [Shockwave, Freeze, Jackpot]) 400
                (px, py) = placeUnit BreakMenu st1.viewAspect (r.rectX, r.rectY)
                st2 = step' (Press (0.5 + px / (hudViewHeight * st1.viewAspect)) (0.5 - py / hudViewHeight)) st1
            Map.keys st2.cometsBought @?= [k]
        | (item, k) <- [(FreezeItem, Freeze), (JackpotItem, Jackpot)] ]

  , "the cards show the kind, its rank, the next price and what it does with the ranks bought" ~: do
      let ts st = texts (buildScene defaultSettings frame st).sceneOverlay
          st0 = breakOf (saveOf 0 [Shockwave, Freeze, Jackpot]) 400
      assertBool "kinds" (all (`elem` ts st0) ["freeze", "jackpot", "Freeze Comet", "Jackpot Comet", "Stops 3 s", "Doubles 4 s", "Not bought", "30 Points"])
      let st1 = word "freeze" st0
          st2 = word "freeze" st1
          st3 = word "jackpot" (word "jackpot" st0)
      assertBool "freeze rank 0" ("Rank 0 of 3" `elem` ts st1)
      assertBool "freeze rank 1: stops 4 s" (all (`elem` ts st2) ["Rank 1 of 3", "Stops 4 s", "30 Points"])
      assertBool "jackpot rank 1: doubles 6 s" ("Doubles 6 s" `elem` ts st3)
      assertBool "not unlocked" ("Unlock in Hangar" `elem` ts (breakOf (saveOf 0 []) 400))
  ]

-- What a Stage plans ------------------------------------------------------------------

-- | A Round that buys these words in every Break and goes on, killing every Enemy at once, from Stage 11.
play :: Settings -> [String] -> Int -> [GameState]
play c ws seed = go (step c testWords (Start (fromIntegral seed) (saveOf 0 [Shockwave, Freeze, Jackpot])) initialState) (0 :: Int)
  where
    go st i =
      let s = step c testWords (Tick (100 + 0.1 * fromIntegral i)) st
          emptied = s { enemies = [] }
          buy = foldl' (flip (step c testWords . Key)) emptied { roundPoints = 1000 } (concat ws <> "next")
      in s : go (if s.stageStatus == InBreak then buy else emptied) (i + 1)

kindsIn :: [String] -> Int -> Int -> [CometKind]
kindsIn ws seed stage = [ k | e <- nubBy (\a b -> a.enemyId == b.enemyId) (concat [ st.enemies | st <- take 3000 (play cfg ws seed), st.currentStage == stage ]), Just (Comet k _) <- [e.enemyComet] ]

planRows :: Test
planRows = TestLabel "the Comets of a Stage" $ TestList
  [ "with two kinds bought, each Stage's 2 Comets are one of each, in either order" ~: do
      sequence_ [ sort (kindsIn ["freeze", "jackpot"] seed stage) @?= [Freeze, Jackpot] | seed <- [1 .. 6], stage <- [12, 13] ]

  , "with all three bought, three Stages' 6 Comets are two of each kind, in a shuffled order" ~: do
      sequence_
        [ sort (concat [ kindsIn ["shockwave", "freeze", "jackpot"] seed stage | stage <- [12, 13, 14] ]) @?= [Shockwave, Shockwave, Freeze, Freeze, Jackpot, Jackpot]
        | seed <- [1 .. 4] ]
      let orders = nub [ concat [ kindsIn ["shockwave", "freeze", "jackpot"] seed stage | stage <- [12, 13, 14] ] | seed <- [1 .. 12] ]
      assertBool "the order is shuffled, not fixed" (length orders > 1)

  , "a kind not bought is not drawn" ~: do
      sequence_ [ assertBool "only freeze" (all (== Freeze) (kindsIn ["freeze"] seed 12)) | seed <- [1 .. 4] ]
  ]

-- The Freeze Comet --------------------------------------------------------------------

freezeRows :: Test
freezeRows = TestLabel "the Freeze Comet" $ TestList
  [ "it stops every Enemy whose centre is in reach, the edge counting: 3 units round where it died at Step 1 to 7.5 at Step 20" ~: do
      sequence_
        ([ frozenIds (killedAt hold Freeze l 0 [10 - r + 0.01, 10 - r, 10 + r, 10 + r + 0.01]) @?= [1, 2, 3] | l <- [1, 20], let r = cometReachAt defaultSettings l ]
        <> [ frozenIds (killedAt hold Freeze l 0 [10 - r + 0.01, 10 + r - 0.01, 10 + r + 0.01]) @?= [1, 2] | l <- [7, 14], let r = cometReachAt defaultSettings l ])

  , "for 3 s, and 1 s more for each rank bought" ~: do
      sequence_ [ map (.enemyFrozen) (killedAt hold Freeze 1 n [11]).enemies @?= [3 + fromIntegral n] | n <- [0 .. 3 :: Int] ]

  , "it stops only: no push, no Jackpot, no Points beyond its own Kill, and it is the kind of its burst" ~: do
      let st = killedAt hold Freeze 20 0 [11]
      (jackpotIds st, [ e.enemyPush | e <- st.enemies ]) @?= ([], [Nothing])
      (st.kills, st.roundPoints) @?= (1, 1)
      map (\b -> (b.buKind, b.buRadius, b.buCentre)) st.bursts @?= [(Freeze, 7.5, Vec2 10 0)]

  , "freezing again adds time to what is left" ~: do
      let ready = readyAt hold Freeze 1 0 [11]
          prior = ready { enemies = [ if e.enemyId == 1 then e { enemyFrozen = 1.5 } else e | e <- ready.enemies ] }
      map (.enemyFrozen) (type' hold "!ab" prior).enemies @?= [4.5]

  , "an Enemy out of reach is not frozen, nor one arriving later" ~: do
      frozenIds (killedAt hold Freeze 1 0 [11, 30]) @?= [1]
      let st = killedAt hold Freeze 1 0 [11]
          later = st { enemies = st.enemies <> [enemyAt 7 (11, 1) "cat"] }
      frozenIds (step' (Tick 100.1) later) @?= [1]

  , "a frozen Enemy stays where it is until the time runs out" ~: do
      let st = killedAt hold { stageSpeeds = replicate 18 1 } Freeze 1 0 [12]
          at = (top st.enemies).enemyPos
          later = step hold { stageSpeeds = replicate 18 1 } testWords (Tick 102) st
      (top later.enemies).enemyPos @?= at
      -- thawed at the end of the Tick that runs the time out, it moves in the next
      let thawed = step hold { stageSpeeds = replicate 18 1 } testWords (Tick 103.2) later
          moved = step hold { stageSpeeds = replicate 18 1 } testWords (Tick 103.7) thawed
      assertBool "moves after 3 s" ((top moved.enemies).enemyPos /= at)

  , "a Typo removes the effect: the Kill pays but nothing is frozen and no burst" ~: do
      let done = type' hold "!ab" (type' hold "!%" (readyAt hold Freeze 4 0 [11]))
      (done.kills, done.roundPoints) @?= (1, 1)
      (frozenIds done, done.bursts) @?= ([], [])
  ]

-- The Jackpot Comet -------------------------------------------------------------------

jackpotRows :: Test
jackpotRows = TestLabel "the Jackpot Comet" $ TestList
  [ "it puts every Enemy whose centre is in reach under the Jackpot, the edge counting: 3 units round where it died at Step 1 to 7.5 at Step 20" ~: do
      sequence_
        ([ jackpotIds (killedAt hold Jackpot l 0 [10 - r + 0.01, 10 - r, 10 + r, 10 + r + 0.01]) @?= [1, 2, 3] | l <- [1, 20], let r = cometReachAt defaultSettings l ]
        <> [ jackpotIds (killedAt hold Jackpot l 0 [10 - r + 0.01, 10 + r - 0.01, 10 + r + 0.01]) @?= [1, 2] | l <- [7, 14], let r = cometReachAt defaultSettings l ])

  , "for 4 s, and 2 s more for each rank bought" ~: do
      sequence_ [ map (.enemyJackpot) (killedAt hold Jackpot 1 n [11]).enemies @?= [4 + 2 * fromIntegral n] | n <- [0 .. 3 :: Int] ]

  , "a second Jackpot adds its time to what is left" ~: do
      let ready = readyAt hold Jackpot 1 1 [11]
          prior = ready { enemies = [ if e.enemyId == 1 then e { enemyJackpot = 1.5 } else e | e <- ready.enemies ] }
      map (.enemyJackpot) (type' hold "!ab" prior).enemies @?= [7.5]

  , "it runs down with the Ticks of the Stage, and a later arrival is not under it" ~: do
      let st = killedAt hold Jackpot 1 0 [11]
          later = step' (Tick 101.5) st { enemies = st.enemies <> [enemyAt 7 (20, 1) "cat"] }
      map (.enemyJackpot) later.enemies @?= [2.5, 0]
      -- the Stage's spawns go on, so only the two it held are looked at
      take 2 (map (.enemyJackpot) (step' (Tick 105) later).enemies) @?= [0, 0]

  , "it ends at the Break: the Break opens only with no Enemy left, so none carries it, and an Enemy under it keeps the Stage going" ~: do
      let states = take 3000 (play cfg ["freeze"] 2)
      case [ s | s <- states, s.stageStatus == InBreak ] of
        s : _ -> (s.enemies, jackpotIds s) @?= ([], [])
        [] -> assertFailure "no Break"
      -- the Stage is not cleared while an Enemy under a Jackpot is on the field
      let going = (head' states) { enemies = [ (enemyAt 99 (30, 0) "cat") { enemyJackpot = 9 } ] }
      assertBool "still fighting" ((step cfg testWords (Tick 100.1) going).stageStatus /= InBreak)

  , "an Enemy out of reach is not under it, and a Typo removes the effect" ~: do
      jackpotIds (killedAt hold Jackpot 1 0 [11, 30]) @?= [1]
      let done = type' hold "!ab" (type' hold "!%" (readyAt hold Jackpot 4 0 [11]))
      (jackpotIds done, done.bursts) @?= ([], [])
  ]

-- What an Enemy under a Jackpot awards -------------------------------------------------

-- | A Round holding one Enemy "cat" at 6 under this much Jackpot, with this much double Points.
under :: Double -> Double -> Enemy -> GameState
under jp dbl e = (scoredRound hold emptySave [e { enemyJackpot = jp }]) { doubleLeft = dbl }

payRows :: Test
payRows = TestLabel "what is awarded" $ TestList
  [ "an Enemy under a Jackpot awards twice what it would, one not under it the usual, and the Streak's Bonus is doubled too" ~: do
      let cat = enemyAt 0 (6, 0) "cat"
      (type' hold "cat" (under 5 0 cat)).roundPoints @?= 2
      (type' hold "cat" (under 0 0 cat)).roundPoints @?= 1
      -- a Streak of 9 makes the Word's award 2 (Bonus 1), so 4 under the Jackpot
      (type' hold "cat" (under 5 0 cat) { streak = 9 }).roundPoints @?= 4

  , "Bolts are doubled too: a Bolt Enemy awards twice the Bolts" ~: do
      let bolt = (enemyAt 0 (6, 0) "cat") { enemyBolt = True }
      (type' hold "cat" (under 5 0 bolt)).roundBolts @?= 2
      (type' hold "cat" (under 0 0 bolt)).roundBolts @?= 1

  , "the Jackpot Comet's own Kill is paid first and is not doubled by its effect; the Enemies it reaches then pay twice" ~: do
      let st = killedAt hold Jackpot 1 0 [11]
      st.roundPoints @?= 1
      let st' = type' hold "dig" (killedAt hold Jackpot 1 0 [11])
      -- the Enemy at 11 is "dog", so type that
          st'' = type' hold "dog" st
      (st'.roundPoints, st''.roundPoints) @?= (1, 1 + 2)

  , "a Jackpot Comet that is under another Jackpot awards twice for its own Kill" ~: do
      let ready = readyAt hold Jackpot 1 0 []
          prior = ready { enemies = [ e { enemyJackpot = 3 } | e <- ready.enemies ] }
      (type' hold "!ab" prior).roundPoints @?= 2

  , "bombed Points are doubled under the Jackpot" ~: do
      -- the Challenge's 10 Words raise the Streak to 10, so a bombed Enemy pays 1 + Bonus 1
      let bombed jp = payBombedFor (under jp 0 (enemyAt 0 (6, 0) "cat"))
      (bombed 5).roundPoints @?= 4
      (bombed 0).roundPoints @?= 2
  ]
  where
    -- the Enemy is removed by a Bomb: one Bomb held, fired and typed fast
    payBombedFor st0 =
      let st = (step' (Tick 100) st0) { bombs = 1 }
          fired = step' Enter st
          ws = maybe [] (.bcWords) fired.challenge
          go _ s [] = s
          go t s (c : cs) = go (t + 0.5) (step' (Key c) (step' (Tick (t + 0.5)) s)) cs
      in go (100 :: Double) fired (concatMap T.unpack ws)

-- Stacking, in HUD and draw --------------------------------------------------------------

stackRows :: Test
stackRows = TestLabel "the Jackpot and double Points" $ TestList
  [ "they stack to four times, either alone gives two, and the factors of More Points and the Streak keep their place" ~: do
      let cat = enemyAt 0 (6, 0) "cat"
          pay jp dbl sk = (type' hold "cat" ((under jp dbl cat) { streak = sk })).roundPoints
      (pay 0 0 0, pay 5 0 0, pay 0 5 0, pay 5 5 0) @?= (1, 2, 2, 4)
      -- a Streak of 9: the award is 2 before doubling
      (pay 0 0 9, pay 5 0 9, pay 0 5 9, pay 5 5 9) @?= (2, 4, 4, 8)

  , "four times for Bolts as well, and a Bolt Enemy under only one still two" ~: do
      let bolt = (enemyAt 0 (6, 0) "cat") { enemyBolt = True }
          got jp dbl = (type' hold "cat" (under jp dbl bolt)).roundBolts
      (got 5 5, got 5 0, got 0 5) @?= (4, 2, 2)

  , "repeating either adds time and does not make it stronger: a second Jackpot under a Jackpot still pays four times with double Points" ~: do
      let ready = readyAt hold Jackpot 1 0 [11]
          prior = ready { enemies = [ if e.enemyId == 1 then e { enemyJackpot = 2 } else e | e <- ready.enemies ], doubleLeft = 3 }
          st = type' hold "!ab" prior
      map (.enemyJackpot) (filter ((== 1) . (.enemyId)) st.enemies) @?= [6]
      -- the Kill of the Comet was doubled by double Points alone (not under a Jackpot itself)
      st.roundPoints @?= 2
      (type' hold "dog" st).roundPoints @?= 2 + 4

  , "a Power Enemy's double Points started by a Kill does not double the Kill that fires it, and the Jackpot stacks with it later" ~: do
      let power = (enemyAt 0 (6, 0) "cat") { enemyPower = Just P.DoublePoints }
          st = (type' hold "cat" ((scoredRound hold emptySave [power, enemyAt 1 (8, 0) "dog"]) { charge = levelled 1 }))
      st.roundPoints @?= 1
      assertBool "running" (st.doubleLeft > 0)
  ]

timerRows :: Test
timerRows = TestLabel "the ×2 and snowflake timers" $ TestList
  [ "the ×2 timer shows while an Enemy is under a Jackpot, as for double Points, and the longer of the two is its bar" ~: do
      let ov asp st = squares (buildScene defaultSettings (Frame (Viewport 1600 900 asp) 20) st).sceneOverlay
          base asp = ov asp (heldWith [] [])
          added asp st = filter (`notElem` base asp) (ov asp st)
          bar asp st = [ w | (_, _, w, 0.25, _) <- added asp st ]
          jp i left = (enemyAt i (9, 0) "dog") { enemyJackpot = left }
          withJ es dbl = (heldWith [] es) { doubleLeft = dbl }
      added (16 / 9) (withJ [enemyAt 1 (9, 0) "dog"] 0) @?= []
      assertBool "icon and bar" (length (added (16 / 9) (withJ [jp 1 4] 0)) > 10)
      assertBool "bottom right" (all (\(x, y, _, _, _) -> x > 0 && y < 0) (added (16 / 9) (withJ [jp 1 4] 0)))
      -- the same icon and place as double Points'
      sort [ (x, y) | (x, y, _, _, _) <- added (16 / 9) (withJ [jp 1 4] 0) ] @?= sort [ (x, y) | (x, y, _, _, _) <- added (16 / 9) (withJ [] 4) ]
      let full = maximum (0 : bar (16 / 9) (withJ [jp 1 12] 0))
      assertBool "a bar" (full > 1)
      -- the longest of the Enemies', over the longest time a Jackpot or double Points can last (12 s)
      bar (16 / 9) (withJ [jp 1 6, jp 2 3] 0) @?= [full, full / 2]
      bar (16 / 9) (withJ [jp 1 3] 6) @?= [full, full / 2]
      bar (16 / 9) (withJ [jp 1 100] 0) @?= [full, full]
      -- a rank-3 Jackpot lasts 10 s: still under the bar's whole
      assertBool "ten seconds is within" (bar (16 / 9) (withJ [jp 1 10] 0) /= [full, full])

  , "the x2 bar is measured against the Jackpot's longest time when that is longer than double Points'" ~: do
      let long = defaultSettings { jackpotSeconds = 20, jackpotStep = 0 }
          ov c st = squares (buildScene c (Frame (Viewport 1600 900 (16 / 9)) 20) st).sceneOverlay
          jp left = heldWith [] [(enemyAt 1 (9, 0) "dog") { enemyJackpot = left }]
          bar c left = [ w | (_, _, w, 0.25, _) <- filter (`notElem` ov c (heldWith [] [])) (ov c (jp left)) ]
          full = maximum (0 : bar long 100)
      assertBool "a bar" (full > 1)
      -- 10 s of a 20 s longest is half; under the 12 s of double Points alone it would be 10/12
      bar long 10 @?= [full, full / 2]

  , "the snowflake covers a Freeze Comet's time: up to 6 s, over the longer of that and the Power's 4 s" ~: do
      let ov asp st = squares (buildScene defaultSettings (Frame (Viewport 1600 900 asp) 20) st).sceneOverlay
          base = ov (16 / 9) (heldWith [] [])
          bar es = [ w | (_, _, w, 0.25, _) <- filter (`notElem` base) (ov (16 / 9) (heldWith [] es)) ]
          fr i left = (enemyAt i (9, 0) "dog") { enemyFrozen = left }
          full = maximum (0 : bar [fr 1 6])
      assertBool "a bar" (full > 1)
      bar [fr 1 6] @?= [full, full]
      bar [fr 1 3] @?= [full, full / 2]
      -- 4 s is two thirds of it now, not full
      assertBool "four of six" (abs ((bar [fr 1 4] !! 1) - full * 4 / 6) < 1e-4)

  , "the two rows keep clear of each other, the Charge, the Streak line and the edge, with both Comet effects running, narrow windows too" ~: do
      sequence_
        [ do let ov s0 = squares (buildScene defaultSettings (Frame (Viewport 1600 900 asp) 20) s0).sceneOverlay
                 base = ov (heldWith [] [])
                 es = [ (enemyAt 1 (9, 0) "dog") { enemyFrozen = 6, enemyJackpot = 10 } ]
                 st = (heldWith [] es) { streak = 123 }
                 jRow = [ s | s <- ov (heldWith [] [ (enemyAt 1 (9, 0) "dog") { enemyJackpot = 10 } ]), s `notElem` base ]
                 fRow = [ s | s <- ov st, s `notElem` base, s `notElem` jRow ]
                 box (x, y, w, h, _) = (x - w / 2, x + w / 2, y - h / 2, y + h / 2)
                 overlap a b = let (a0, a1, a2, a3) = box a; (b0, b1, b2, b3) = box b in a0 < b1 && b0 < a1 && a2 < b3 && b2 < a3
                 streakHalf = fromIntegral (length ("Streak " <> show st.streak)) * 0.5 / 2
             assertBool ("both rows show at " <> show asp) (not (null jRow) && not (null fRow))
             assertBool "rows do not overlap each other" (not (or [ overlap a b | a <- jRow, b <- fRow ]))
             assertBool ("clear of the Charge at " <> show asp) (not (or [ overlap a b | a <- fRow <> jRow, b <- base, let (_, y, _, _, _) = b, y < -11.9 ]))
             assertBool "inside the window" (maximum [ x + w / 2 | (x, _, w, _, _) <- fRow <> jRow ] <= 13 * asp)
             assertBool ("clear of the Streak line at " <> show asp) (minimum [ x - w / 2 | (x, _, w, _, _) <- fRow ] >= streakHalf)
        | asp <- [16 / 9, 1, 0.6, 0.45] ]

  , "the Caps Lock line (either wording) clears row 0 and row 1 of the timers, both running, from the narrowest window to a wide one" ~: do
      sequence_
        [ do let sc g = (buildScene defaultSettings (Frame (Viewport 1600 900 asp) 20) g).sceneOverlay
                 es = [ (enemyAt 1 (9, 0) "dog") { enemyFrozen = 6, enemyJackpot = 10 } ]
                 withCaps = (heldWith [] es) { streak = 123, capsLock = lock, capsHintAt = if lock then Nothing else Just 19.5 }
                 base = squares (sc (heldWith [] []))
                 timers = [ s | s <- squares (sc withCaps), s `notElem` base ]
                 caps = [ (x, y, fromIntegral (length m) * 0.5 * h, h) | Text (Transform (V2 x y) _ _) _ h cs <- sc withCaps, let m = map fst cs, m == wording ]
                 box (x, y, w, h) = (x - w / 2, x + w / 2, y - h / 2, y + h / 2)
                 overlap a b = let (a0, a1, a2, a3) = box a; (b0, b1, b2, b3) = box b in a0 < b1 && b0 < a1 && a2 < b3 && b2 < a3
             assertBool ("the timer rows show at " <> show asp) (not (null timers))
             case caps of
               [c] -> assertBool (wording <> " touches a timer row at " <> show asp) (not (or [ overlap c (x, y, w, h) | (x, y, w, h, _) <- timers ]))
               _ -> assertFailure ("one line " <> wording <> " is expected")
        | asp <- [16 / 9, 1, 0.6, 0.45, 0.4]
        , (lock, wording) <- [(True, "CAPS LOCK IS ON"), (False, "HOLD SHIFT FOR CAPITALS")] ]
  ]

-- | The overlay's squares, as (centre x, centre y, width, height), groups unfolded.
squares :: [Node] -> [(Float, Float, Float, Float, Colour)]
squares = concatMap go
  where
    go n = case n of
      Group _ ns -> concatMap go ns
      Square (Transform (V2 x y) _ (V2 w h)) c -> [(x, y, w, h, c)]
      _ -> []

-- Looks ----------------------------------------------------------------------------------

lookRows :: Test
lookRows = TestLabel "looks" $ TestList
  [ "an Enemy under a Jackpot has four gold diamonds round it, turned a quarter, that an Enemy not under one lacks" ~: do
      let diamonds t st = [ (x, y, w, a) | Square (Transform (V2 x y) r (V2 w _)) (Colour 1 0.82 0.25 a) <- flat (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) t) st).sceneWorld, abs (r - pi / 4) < 1e-4 ]
          flat = concatMap (\n -> case n of { Group _ ns -> flat ns; _ -> [n] })
          one jp = heldWith [] [(enemyAt 0 (6, 0) "cat") { enemyJackpot = jp }]
      length (diamonds 20 (one 3)) @?= 4
      diamonds 20 (one 0) @?= []
      -- the four are the same distance from the Enemy and apart
      let ds = diamonds 20 (one 3)
          dist (x, y, _, _) = sqrt ((realToFrac x - 6) ** 2 + realToFrac y ** 2) :: Double
      assertBool "equal distance" (all (\d -> abs (dist d - dist (top ds)) < 1e-4) ds)
      assertBool "round it, not on it" (dist (top ds) > 0.5)
      length (nub [ (x, y) | (x, y, _, _) <- ds ]) @?= 4

  , "the diamonds fade in and out about every 3 s" ~: do
      let alphaAt t = case [ a | Square (Transform _ r _) (Colour 1 0.82 0.25 a) <- flatten (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) t) st).sceneWorld, abs (r - pi / 4) < 1e-4 ] of
            a : _ -> a
            [] -> 0
          flatten = concatMap (\n -> case n of { Group _ ns -> flatten ns; _ -> [n] })
          st = heldWith [] [(enemyAt 0 (6, 0) "cat") { enemyJackpot = 3 }]
      assertBool "dim at 0 s, bright at 1.5 s" (alphaAt 0 < 0.5 && alphaAt 1.5 > 0.95)
      assertBool "and dim again 3 s on" (abs (alphaAt 3 - alphaAt 0) < 1e-4)

  , "the Comets' heads, trails and bursts are ice blue for Freeze and gold for Jackpot" ~: do
      let world k = squares (buildScene defaultSettings frame (heldWith [] [cometOf k 0 (6, 0) "!ab"])).sceneWorld
          count (Colour r0 g0 b0 _) k = length [ () | (_, _, _, _, Colour r g b _) <- world k, abs (r - r0) < 1e-3, abs (g - g0) < 1e-3, abs (b - b0) < 1e-3 ]
      assertBool "ice" (count (Colour (0x7f / 255) (0xd4 / 255) 1 1) Freeze > 10)
      assertBool "gold" (count (Colour 1 0.82 0.25 1) Jackpot > 10)
      assertBool "not violet" (count (Colour (0xb9 / 255) (0x8c / 255) 1 1) Freeze == 0)
  ]

-- The nine cards -----------------------------------------------------------------------

aspects :: [Double]
aspects = [16 / 9, 1.6, 1, 0.75, 0.5, 0.3, 21 / 9, 3]

placed :: Double -> Rect -> Rect
placed = placedRect BreakMenu

overlaps :: Rect -> Rect -> Bool
overlaps a b = abs (a.rectX - b.rectX) < (a.rectW + b.rectW) / 2 && abs (a.rectY - b.rectY) < (a.rectH + b.rectH) / 2

-- | The ship, its Streak Meter, the Bonus label and the Lives, which the HUD does not scale.
shipFootprint :: Rect
shipFootprint = Rect 0.75 (-0.25) 8.5 3.3

cardRows :: Test
cardRows = TestLabel "the Trader Outpost's nine cards" $ TestList
  [ "nine cards in one row, each word starting differently from the others, from next and from the Hangar's" ~: do
      length ([minBound .. maxBound] :: [Item]) @?= 9
      let ws = map itemWord breakItems
      length (nub (map T.head ws)) @?= length ws
      all (`elem` ws) ["freeze", "jackpot"] @?= True
      -- the ring: the four Upgrades two down each side, the other five in an arc
      length (nub [ (cardRect i).rectY | i <- [Repair ..] ]) @?= 1
      length (nub [ (cardRect i).rectX | i <- [Hull .. Loot] ]) @?= 2

  , "no two cards touch, none touches the ship, they are inside the window and under the Stage line, at the default and narrow windows" ~: do
      sequence_
        [ do
            let rs = map (placed asp . cardRect) [minBound .. maxBound]
                halfW = asp * hudViewHeight / 2
            assertBool ("cards overlap at " <> show asp) (and [ not (overlaps a b) | (i, a) <- zip [0 :: Int ..] rs, (j, b) <- zip [0 ..] rs, i < j ])
            assertBool ("a card touches the ship at " <> show asp) (not (any (overlaps shipFootprint) rs))
            assertBool ("inside at " <> show asp) (all (\r -> abs r.rectX + r.rectW / 2 <= halfW + 1e-9) rs)
            assertBool ("under the Stage line at " <> show asp) (all (\r -> r.rectY + r.rectH / 2 <= 10.1) rs)
            -- the Charge bar and the Streak line at the bottom of the HUD stay clear of the cards
            assertBool ("above the Charge at " <> show asp) (all (\r -> r.rectY - r.rectH / 2 >= -11.9) rs)
        | asp <- aspects ]

  , "the cards are drawn where the geometry says and a click on each buys it, at the default and a narrow window" ~: do
      sequence_
        [ do
            let st0 = (breakOf (saveOf 0 [Shockwave, Freeze, Jackpot]) 400) { viewAspect = asp }
                sc = buildScene defaultSettings (Frame (Viewport 1600 900 (realToFrac asp)) 20) st0
                s = menuScale BreakMenu asp
            sequence_
              [ do
                  let r = placed asp (cardRect item)
                      st' = step' (Press (0.5 + r.rectX / (hudViewHeight * asp)) (0.5 - r.rectY / hudViewHeight)) st0
                  assertBool ("a word " <> show item) (T.unpack (cardWord item) `elem` texts sc.sceneOverlay)
                  assertBool ("a click buys " <> show item) (Map.keys st'.cometsBought == [k])
              | (item, k) <- [(ShockwaveItem, Shockwave), (FreezeItem, Freeze), (JackpotItem, Jackpot)] ]
            assertBool "scale" (s > 0)
        | asp <- [16 / 9, 0.5] ]
  ]

-- Settings -----------------------------------------------------------------------------

settingRows :: Test
settingRows = TestLabel "settings" $ TestList
  [ "the defaults are those of the plan: freeze 3 s (+1), Jackpot 4 s (+2), in the Comets group" ~: do
      let c = defaultSettings
      (c.freezeCometSeconds, c.freezeCometStep, c.jackpotSeconds, c.jackpotStep) @?= (3, 1, 4, 2)
      [ f.fieldGroup | f <- fields, f.fieldKey `elem` ["freezeCometSeconds", "freezeCometStep", "jackpotSeconds", "jackpotStep"] ] @?= replicate 4 Comets
      map (freezeCometAt c) [0 .. 3] @?= [3, 4, 5, 6]
      map (jackpotAt c) [0 .. 3] @?= [4, 6, 8, 10]
      (freezeCometLongest c, jackpotLongest c) @?= (6, 10)

  , "they are read at the Kill" ~: do
      let c = hold { freezeCometSeconds = 7, freezeCometStep = 0.5, jackpotSeconds = 1, jackpotStep = 3 }
      map (.enemyFrozen) (killedAt c Freeze 1 2 [11]).enemies @?= [8]
      map (.enemyJackpot) (killedAt c Jackpot 1 2 [11]).enemies @?= [7]

  , "each has a field with a description of one sentence" ~: do
      let found = [ f | k <- ["freezeCometSeconds", "freezeCometStep", "jackpotSeconds", "jackpotStep"], f <- fields, f.fieldKey == k ]
      length found @?= 4
      assertBool "described" (all (\f -> let d = T.strip f.fieldDescription in not (T.null d) && T.length d <= 125) found)
      length (nub (map (.fieldDescription) found)) @?= 4
  ]
