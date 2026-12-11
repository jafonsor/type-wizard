-- | The Shockwave Comet (spec sections 4, 5, 9, 10, 13, 15 and 17):
-- unlocking it in the Hangar and buying it at the Trader Outpost, the Comets a
-- Stage plans, a Word of symbols, its flight and its Hit, what its Kill does,
-- and how it and its burst look.
module CometTests (cometTests) where

import Data.List (nub, nubBy, sort, sortOn)
import Data.Map.Strict qualified as Map
import Data.Set qualified as Set
import Data.Text (Text)
import Data.Text qualified as T
import Renderer
import System.Random.SplitMix (mkSMGen)
import Test.HUnit hiding (Node)

import BoltTests (cfg, quiet, rounds, spawnedIn', type')
import Game.Bomb (Challenge (..))
import Game.Charge (Charge (..))
import Game.Comet
import Game.Hangar qualified as Hangar
import Game.Layout (hudViewHeight)
import Game.Power qualified as P
import Game.Reach (Reach (..))
import Game.Menu
import Game.Outpost (Item (..), Stock (..), WhyNot (..), price, ranksOf, verdict)
import Game.Save (CometKind (..), Save, emptySave)
import Game.Save qualified as Sv
import Game.Scene (buildScene, hexColour)
import Game.Settings (Field (..), Group (Comets), Settings (..), defaultSettings, fields)
import Game.State
import ScoringTests (scoredRound)
import StateTests (testWords)
import TestSupport (placedRect)
import TypingTests (enemyAt)

cometTests :: Test
cometTests = TestLabel "shockwave comet" $ TestList
  [ unlockRows, buyRows, switchRows, wordRows, keyRows, planRows, flightRows, hitRows, killRows, bombRows, lookRows, hangarCardRows, settingRows ]

-- Fixtures -----------------------------------------------------------------------------

-- | A Round on 'quiet' (nothing spawns), a longer longest Tick, Lives to spare.
hold :: Settings
hold = quiet { maxTickDt = 60, startingLives = 3, gracePeriod = 2 }

-- | The Shockwave Comet "!ab" or other Word, as an Enemy.
comet :: Int -> (Double, Double) -> Text -> Enemy
comet i p w = (enemyAt i p w) { enemyComet = Just (Comet Shockwave False) }

-- | A Round under these settings holding these Enemies, with Shockwave bought and this many ranks of it.
heldUnder :: Settings -> Int -> [Enemy] -> GameState
heldUnder c ranks es = (scoredRound c emptySave es) { cometsBought = Map.fromList [(Shockwave, ranks)] }

heldWith :: Int -> [Enemy] -> GameState
heldWith = heldUnder hold

-- | The charge a Kill finds, at a Step l in the middle of it.
levelled :: Int -> Charge
levelled l = Charge f f 0 where f = fromIntegral (l - 1) + 0.25

-- | Types these characters (a Comet's Word included) under the 'hold' settings.
typed :: String -> GameState -> GameState
typed = type' hold

-- | A Save with this many Bolts and Shockwave unlocked or not.
saveOf :: Int -> Bool -> Save
saveOf b unlocked = emptySave { Sv.bolts = b, Sv.ownedPowers = Set.fromList P.builtPowers, Sv.unlockedComets = if unlocked then Set.fromList [Shockwave] else Set.empty }

step' :: Input -> GameState -> GameState
step' = step hold testWords

-- | A Round in the Break after Stage 3 holding these Points, with this Save.
breakOf :: Save -> Int -> GameState
breakOf sv pts =
  (step hold testWords (Tick 100) (step hold testWords (Start 7 sv) initialState))
    { stageStatus = InBreak, currentStage = 3, roundPoints = pts }

-- | Types a menu word (a Key per character).
word :: String -> GameState -> GameState
word cs st = foldl' (flip step') st (map Key cs)

-- | The Hangar opened from the start page of a Save.
hangarOf :: Save -> GameState
hangarOf sv = word "hangar" (step' (Tick 10) (step' (Saved sv) initialState))

-- | The rects of the world's and overlay's squares, any depth, with the Group offsets added.
squares :: [Node] -> [(Float, Float, Float, Float, Colour)]
squares = concatMap go
  where
    go n = case n of
      Group (Transform (V2 gx gy) _ _) ns -> [ (x + gx, y + gy, w, h, c) | (x, y, w, h, c) <- concatMap go ns ]
      Square (Transform (V2 x y) _ (V2 w h)) c -> [(x, y, w, h, c)]
      _ -> []

texts :: [Node] -> [String]
texts = concatMap go
  where
    go (Group _ ns) = texts ns
    go (Text _ _ _ cs) = [map fst cs]
    go _ = []

frame :: Frame
frame = Frame (Viewport 1600 900 (16 / 9)) 20

-- | The violet of a Shockwave Comet and the grey of a spoiled one.
violet, grey :: Colour
violet = Colour (0xb9 / 255) (0x8c / 255) 1 1
grey = Colour (0x7d / 255) (0x85 / 255) (0x90 / 255) 1

near :: Double -> Double -> Bool
near a b = abs (a - b) < 1e-9

-- Unlocking -------------------------------------------------------------------------

unlockRows :: Test
unlockRows = TestLabel "the Hangar unlocks it" $ TestList
  [ "it costs 40 Bolts: 39 cannot, 40 can, once" ~: do
      Hangar.unlockVerdict defaultSettings (saveOf 39 False) Shockwave @?= Just Hangar.NotEnoughBolts
      Hangar.unlockVerdict defaultSettings (saveOf 40 False) Shockwave @?= Nothing
      Hangar.unlockVerdict defaultSettings (saveOf 99 True) Shockwave @?= Just Hangar.AlreadyUnlocked
      let sv = Hangar.unlockComet defaultSettings Shockwave (saveOf 100 False)
      (sv.bolts, Set.toList sv.unlockedComets) @?= (60, [Shockwave])
      -- no second charge, no unlock for too few Bolts
      Hangar.unlockComet defaultSettings Shockwave sv @?= sv
      Hangar.unlockComet defaultSettings Shockwave (saveOf 39 False) @?= saveOf 39 False

  , "the word shockwave in the Hangar unlocks it and the page is told to save it" ~: do
      let st = word "shockwave" (hangarOf (saveOf 100 False))
      (st.savedProgress.bolts, Set.toList st.savedProgress.unlockedComets) @?= (60, [Shockwave])
      st.hangarSeq @?= (hangarOf (saveOf 100 False)).hangarSeq + 1
      -- the page's save takes the unlock with the ranks and the Bolts
      (hangarSaveEdit st emptySave).unlockedComets @?= Set.fromList [Shockwave]
      -- once unlocked, the word offers nothing more (it starts no word of the menu)
      let again = word "shockwave" st
      again.savedProgress @?= st.savedProgress

  , "with too few Bolts the word does nothing, and the card says so" ~: do
      let st = hangarOf (saveOf 39 False)
      (word "shockwave" st).savedProgress @?= st.savedProgress
      assertBool "too few" ("Too few Bolts" `elem` texts (buildScene defaultSettings frame st).sceneOverlay)

  , "a click on its card unlocks it" ~: do
      let r = hangarCometRect Shockwave
          st = hangarOf (saveOf 100 False)
          (px, py) = placeUnit HangarMenu st.viewAspect (r.rectX, r.rectY)
          st' = step' (Press (0.5 + px / (hudViewHeight * st.viewAspect)) (0.5 - py / hudViewHeight)) st
      Set.toList st'.savedProgress.unlockedComets @?= [Shockwave]

  , "the card shows the price, then Unlocked" ~: do
      let ts st = texts (buildScene defaultSettings frame st).sceneOverlay
      assertBool "price" ("40 Bolts" `elem` ts (hangarOf (saveOf 100 False)))
      assertBool "unlocked: the switch word stands where the price did" ("Shockwave" `elem` ts (hangarOf (saveOf 100 True)) && length (filter (== "40 Bolts") (ts (hangarOf (saveOf 100 True)))) == 2)
      assertBool "name and effect" (all (`elem` ts (hangarOf (saveOf 100 False))) ["Shockwave Comet", "Pushes 4 units"])
  ]

-- The switches --------------------------------------------------------------------------

-- | A Save with all three kinds unlocked and these switched off.
offOf :: [CometKind] -> Save
offOf ks = emptySave { Sv.unlockedComets = Set.fromList [Shockwave, Freeze, Jackpot], Sv.cometsOff = Set.fromList ks }

-- | A Break holding a rank-less purchase of every kind, under this Save, planned as the next Stage's start plans.
plannedUnder :: Save -> GameState
plannedUnder sv = planComets (breakOf sv 0) { cometsBought = Map.fromList [(Shockwave, 0), (Freeze, 0), (Jackpot, 0)] }

switchRows :: Test
switchRows = TestLabel "the Hangar's switches for the kinds" $ TestList
  [ "a kind switched off is not sold: the Outpost leaves it out, says why, and typing it buys nothing" ~: do
      let st = breakOf (offOf [Freeze]) 1000
      verdict defaultSettings (stockOf st) FreezeItem @?= Just NotUnlocked
      verdict defaultSettings (stockOf st) ShockwaveItem @?= Nothing
      assertBool "not offered" (T.pack "freeze" `notElem` map itemWord (menuItems BreakMenu st))
      assertBool "offered" (T.pack "shockwave" `elem` map itemWord (menuItems BreakMenu st))
      let after = word "freeze" st
      (after.pointsSpent, after.cometsBought) @?= (0, Map.empty)
      assertBool "why" ("Switched off in Hangar" `elem` texts (buildScene defaultSettings frame st).sceneOverlay)
      -- switched on again, it is sold
      (word "freeze" (breakOf (offOf []) 1000)).cometsBought @?= Map.fromList [(Freeze, 0)]

  , "a kind switched off is not drawn for the Stage's Comets: only the others are" ~: do
      let kindsOf sv = sort (map snd (plannedUnder sv).cometPlan)
      length (plannedUnder (offOf [])).cometPlan @?= 2
      assertBool "no Freeze, still 2" (Freeze `notElem` kindsOf (offOf [Freeze]) && length (kindsOf (offOf [Freeze])) == 2)
      kindsOf (offOf [Freeze, Jackpot]) @?= [Shockwave, Shockwave]

  , "with every kind off a Stage has no Comets, though kinds were bought" ~: do
      (plannedUnder (offOf [Shockwave, Freeze, Jackpot])).cometPlan @?= []
      -- and a whole Round of it spawns none
      let cometsIn sv = length (filter isComet (nubBy (\a b -> a.enemyId == b.enemyId) (concat [ s.enemies | s <- take 3000 (playWith sv cfg 3), s.currentStage == 12 ])))
      cometsIn (offOf [Shockwave, Freeze, Jackpot]) @?= 0
      cometsIn (offOf []) @?= 2

  , "a rank bought earlier in the Round stays when the kind is switched off" ~: do
      let st = (breakOf (offOf []) 1000) { cometsBought = Map.fromList [(Shockwave, 2)] }
          off = st { savedProgress = offOf [Shockwave] }
      off.cometsBought @?= Map.fromList [(Shockwave, 2)]
      ranksOf (stockOf off) ShockwaveItem @?= 2
  ]

-- Buying -------------------------------------------------------------------------------

stock :: Int -> Bool -> Maybe Int -> Stock
stock pts unlocked bought =
  Stock pts 3 3 0 0 0 0 0 0 0 (if unlocked then Set.fromList [Shockwave] else Set.empty) (maybe Map.empty (Map.singleton Shockwave) bought)

buyRows :: Test
buyRows = TestLabel "the Trader Outpost sells it" $ TestList
  [ "the kind costs 30, then ranks 20, 30 and 40 up to 3" ~: do
      [ price defaultSettings (stock 0 True b) ShockwaveItem | b <- ([Nothing, Just 0, Just 1, Just 2] :: [Maybe Int]) ] @?= [30, 20, 30, 40]
      verdict defaultSettings (stock 100 True (Just 3)) ShockwaveItem @?= Just FullyRanked
      verdict defaultSettings (stock 100 True (Just 2)) ShockwaveItem @?= Nothing

  , "money decides after the rest: 29 Points cannot buy the kind, 30 can" ~: do
      verdict defaultSettings (stock 29 True Nothing) ShockwaveItem @?= Just NotEnoughPoints
      verdict defaultSettings (stock 30 True Nothing) ShockwaveItem @?= Nothing
      verdict defaultSettings (stock 19 True (Just 0)) ShockwaveItem @?= Just NotEnoughPoints
      verdict defaultSettings (stock 20 True (Just 0)) ShockwaveItem @?= Nothing

  , "a kind not unlocked in the Hangar cannot be bought, whatever the Points: the card says why" ~: do
      verdict defaultSettings (stock 1000 False Nothing) ShockwaveItem @?= Just NotUnlocked
      let st = breakOf (saveOf 0 False) 1000
          st' = word "shockwave" st
      (st'.pointsSpent, st'.cometsBought) @?= (0, Map.empty)
      assertBool "why" ("Unlock in Hangar" `elem` texts (buildScene defaultSettings frame st).sceneOverlay)

  , "typing shockwave buys the kind (30), then each rank (20, 30, 40), and the Points leave the Round" ~: do
      let st0 = breakOf (saveOf 0 True) 200
          steps = scanl (\s _ -> word "shockwave" s) st0 [1 .. 5 :: Int]
      map (.pointsSpent) steps @?= [0, 30, 50, 80, 120, 120]
      map (Map.lookup Shockwave . (.cometsBought)) steps @?= [Nothing, Just 0, Just 1, Just 2, Just 3, Just 3]

  , "a click on the card buys it as typing does" ~: do
      let r = cardRect ShockwaveItem
          st = breakOf (saveOf 0 True) 200
          (px, py) = placeUnit BreakMenu st.viewAspect (r.rectX, r.rectY)
          st' = step' (Press (0.5 + px / (hudViewHeight * st.viewAspect)) (0.5 - py / hudViewHeight)) st
      st'.pointsSpent @?= 30

  , "the card shows the kind, then its rank and the next price" ~: do
      let ts st = texts (buildScene defaultSettings frame st).sceneOverlay
          st0 = breakOf (saveOf 0 True) 200
      assertBool "kind" (all (`elem` ts st0) ["shockwave", "Shockwave Comet", "Not bought", "30 Points"])
      let st1 = word "shockwave" st0
      assertBool "rank 0" (all (`elem` ts st1) ["Rank 0 of 3", "20 Points", "Pushes 4 units"])
      let st2 = word "shockwave" st1
      assertBool "rank 1" (all (`elem` ts st2) ["Rank 1 of 3", "30 Points", "Pushes 6 units"])

  , "the bought kinds and ranks end with the Round and are not saved" ~: do
      let st = word "shockwave" (breakOf (saveOf 0 True) 200)
          next = step' (Start 3 st.savedProgress) st
      next.cometsBought @?= Map.empty

  , "its word starts with a character no other word of the Break or the Hangar starts with" ~: do
      let firsts items = map (T.head . itemWord) items
      length (nub (firsts breakItems)) @?= length breakItems
      length (nub (map (T.take 2 . itemWord) hangarItems)) @?= length hangarItems
  ]

-- The Word -----------------------------------------------------------------------------

drawn :: Settings -> [Text] -> Int -> Maybe Text
drawn c carried seed = fst <$> drawCometWord c carried (mkSMGen (fromIntegral seed))

wordRows :: Test
wordRows = TestLabel "the Word of symbols" $ TestList
  [ "3 to 5 symbols of the thirteen, every length coming up" ~: do
      let ws = [ w | seed <- [1 .. 300], Just w <- [drawn defaultSettings [] seed] ]
      length ws @?= 300
      assertBool "symbols only" (all (T.all (`elem` ("!%()+,-./:=?_" :: String))) ws)
      sort (nub (map T.length ws)) @?= [3, 4, 5]
      cometSymbols @?= "!%()+,-./:=?_"

  , "the length follows the settings (and the two swap when set the wrong way round)" ~: do
      let lens c = nub [ T.length w | seed <- [1 .. 100], Just w <- [drawn c [] seed] ]
      lens defaultSettings { cometSymbolsMin = 4, cometSymbolsMax = 4 } @?= [4]
      sort (lens defaultSettings { cometSymbolsMin = 6, cometSymbolsMax = 2 }) @?= [2, 3, 4, 5, 6]

  , "the first symbol follows the start-letter rules: a symbol no carried Word starts, then the closest one that starts one, never a third" ~: do
      -- with "!" and "%" carried, a Comet starts with neither while others are free
      let firsts carried = [ T.head w | seed <- [1 .. 200], Just w <- [drawn defaultSettings carried seed] ]
      assertBool "free ones" (all (`notElem` ("!%" :: String)) (firsts ["!ab", "%ab"]))
      -- every symbol carried once: the closest carried one is repeated
      let once = [ T.pack [s, 'a'] | s <- cometSymbols ]
      nub (firsts once) @?= ['!']
      -- every symbol carried twice: none can start a Word, the spawn is owed
      let twice = once <> [ T.pack [s, 'b'] | s <- cometSymbols ]
      drawn defaultSettings twice 1 @?= Nothing

  , "a Word carried already is not drawn again" ~: do
      let c = defaultSettings { cometSymbolsMin = 1, cometSymbolsMax = 1 }
          carried = [ T.pack [s] | s <- drop 1 cometSymbols ]
      -- only "!" is free as a first symbol, and it is the whole Word
      [ drawn c carried seed | seed <- [1 .. 20] ] @?= replicate 20 (Just "!")
      drawn c (T.pack "!" : carried) 1 @?= Nothing
  ]

-- Typing --------------------------------------------------------------------------------

keyRows :: Test
keyRows = TestLabel "symbols are Keystrokes" $ TestList
  [ "a letter or one of the thirteen symbols is a Keystroke; digits, space and others are not" ~: do
      map isKeystroke ("aZ!%()+,-./:=?_" :: String) @?= replicate 15 True
      map isKeystroke ("1 *;&<>@#[]\\{}|\"'^`~" :: String) @?= replicate 20 False

  , "a symbol picks the Comet whose Word starts with it, and the whole Word is a Kill" ~: do
      let st = typed "!" (heldWith 0 [comet 0 (6, 0) "!ab", enemyAt 1 (7, 0) "dog"])
      focusInfo st.focus @?= Just (0, 1)
      let done = typed "ab" st
      (done.kills, map (.enemyId) done.enemies, done.focus) @?= (1, [1], NoFocus)

  , "a symbol that starts no Word is neither a Typo nor a Keystroke" ~: do
      let st = heldWith 0 [comet 0 (6, 0) "!ab"]
          st' = typed "%" st
      (st'.typos, st'.wrongKeys, st'.correctKeys, st'.focus) @?= (0, 0, 0, NoFocus)

  , "a wrong symbol on a Focused Comet is a Typo; the right ones count as letters for Accuracy and the Streak" ~: do
      let st = typed "!%" (heldWith 0 [comet 0 (6, 0) "!ab"])
      (st.typos, st.wrongKeys, st.correctKeys) @?= (1, 1, 1)
      st.focus @?= Locked 0 1
      let done = typed "!ab" (heldWith 0 [comet 0 (6, 0) "!ab"])
      (done.streak, done.runKills, done.correctKeys, done.wrongKeys) @?= (1, 1, 3, 0)

  , "each symbol fills the Charge like a letter, a wrong one does not" ~: do
      let st0 = heldWith 0 [comet 0 (6, 0) "!ab"]
          fill s = s.charge.chFill
      assertBool "grows" (fill (typed "!ab" st0) > fill (typed "!" st0) && fill (typed "!" st0) > 0)
      assertBool "a Typo adds nothing" (fill (typed "!%" st0) == fill (typed "!" st0))

  , "the Words per minute count the symbols" ~: do
      let st = step' (Tick 102) $ typed "ab" (step' (Tick 101) (typed "!" (step' (Tick 100) (heldWith 0 [comet 0 (10, 0) "!ab"]))))
      assertBool "wpm" (wpm st > 0)
      correctChars st @?= 3
  ]

-- What a Stage plans -----------------------------------------------------------------

-- | A Round that buys Shockwave in every Break and goes on, killing every Enemy at once, from Stage 11.
play :: Settings -> Int -> [GameState]
play = playWith (saveOf 0 True)

-- | The same Round, started with this Save.
playWith :: Save -> Settings -> Int -> [GameState]
playWith sv c seed = go (step c testWords (Start (fromIntegral seed) sv) initialState) (0 :: Int)
  where
    go st i =
      let s = step c testWords (Tick (100 + 0.1 * fromIntegral i)) st
          emptied = s { enemies = [] }
          buy = foldl' (flip (step c testWords . Key)) emptied { roundPoints = 1000 } ("shockwave" <> "next")
      in s : go (if s.stageStatus == InBreak then buy else emptied) (i + 1)

stageOfPlay :: Settings -> Int -> Int -> [Enemy]
stageOfPlay c seed stage = nubBy (\a b -> a.enemyId == b.enemyId) (concat [ st.enemies | st <- take 3000 (play c seed), st.currentStage == stage ])

planRows :: Test
planRows = TestLabel "the Comets of a Stage" $ TestList
  [ "none in the Round's first Stage, none in the next if no kind is bought, two in each Stage after a kind is" ~: do
      let c = cfg
      length (filter isComet (stageOfPlay c 3 11)) @?= 0
      length (filter isComet (stageOfPlay c 3 12)) @?= 2
      sequence_ [ length (filter isComet (stageOfPlay c seed 12)) @?= 2 | seed <- [1 .. 8] ]
      -- a Round that never buys one
      let sts = take 3000 (rounds c 3)
      length (filter isComet (spawnedIn' 12 sts)) @?= 0

  , "the number is the setting's" ~: do
      sequence_ [ length (filter isComet (stageOfPlay cfg { cometsPerStage = n } 5 12)) @?= n | n <- [0, 1, 5] ]

  , "a Comet is never a Power Enemy, a Bolt Enemy, an Extra Enemy or a Mini-boss, and those keep their number" ~: do
      let es = stageOfPlay cfg 4 12
          comets = filter isComet es
      assertBool "no marks" (all (\e -> not e.enemyBolt && e.enemyPower == Nothing && not (isMini e)) comets)
      length (filter (.enemyBolt) es) @?= 4
      length (filter (\e -> e.enemyPower /= Nothing) es) @?= 2

  , "with many Comets, Bolt and Power Enemies keep their moments and their number: a Comet waits for the next ordinary spawn" ~: do
      let c = cfg { cometsPerStage = 12, boltEnemies = 4, powerEnemies = 6 }
      sequence_
        [ do
            let es = stageOfPlay c seed 12
            length (filter isComet es) @?= 12
            length (filter (.enemyBolt) es) @?= 4
            length (filter (\e -> e.enemyPower /= Nothing) es) @?= 6
            assertBool "no marks" (all (\e -> not e.enemyBolt && e.enemyPower == Nothing) (filter isComet es))
        | seed <- [1 .. 6] ]

  , "the Word of each is 3 to 5 symbols and it takes a place in the paced spawns" ~: do
      let es = stageOfPlay cfg 6 12
      assertBool "symbols" (all (\e -> T.length e.enemyWord `elem` [3, 4, 5] && T.all (`elem` cometSymbols) e.enemyWord) (filter isComet es))
      assertBool "no comet Word among the others" (not (any (\e -> T.any (`elem` cometSymbols) e.enemyWord) (filter (not . isComet) es)))

  , "planning leaves the Round's generator alone, so a seed gives the same Words and places with or without Comets" ~: do
      let st = (play cfg 9 !! 5) { stageStatus = InBreak, cometsBought = Map.fromList [(Shockwave, 0)] }
      (planCometsFor st).rng @?= st.rng
      length (planCometsFor st).cometPlan @?= 2
      (planCometsFor st) { cometPlan = [], cometBag = [] } @?= st { cometPlan = [], cometBag = [] }

  , "the kinds are drawn evenly in shuffled sets that run on" ~: do
      let g = mkSMGen 11
          (ks, bag) = drawCometKinds [Shockwave, Freeze, Jackpot] 6 [] g
      sort (take 3 ks) @?= [Shockwave, Freeze, Jackpot]
      sort (drop 3 ks) @?= [Shockwave, Freeze, Jackpot]
      bag @?= []
      let (ks1, bag1) = drawCometKinds [Shockwave, Freeze, Jackpot] 2 [] g
      length bag1 @?= 1
      let (ks2, _) = drawCometKinds [Shockwave, Freeze, Jackpot] 1 bag1 g
      sort (ks1 <> ks2) @?= [Shockwave, Freeze, Jackpot]
      -- a kind no longer bought is dropped from the set in use; none bought, none drawn
      fst (drawCometKinds [Freeze] 2 [Shockwave, Jackpot] g) @?= [Freeze, Freeze]
      fst (drawCometKinds [] 2 [] g) @?= []
  ]

-- | The plan of the state's Stage, made as a Stage's start makes it.
planCometsFor :: GameState -> GameState
planCometsFor = planComets

-- Flight and Hit ---------------------------------------------------------------------

flightRows :: Test
flightRows = TestLabel "flight" $ TestList
  [ "it flies at twice the Stage's Enemy speed, an ordinary Enemy at the Stage's" ~: do
      let go c' e = (step c' testWords (Tick 101) (step c' testWords (Tick 100) (scoredRound c' emptySave [e]))).enemies
          c = hold { stageSpeeds = replicate 18 1.5 }
          x e = (top (go c e)).enemyPos.vx
      assertBool "comet" (near (x (comet 0 (20, 0) "!ab")) 17)
      assertBool "ordinary" (near (x (enemyAt 0 (20, 0) "abc")) 18.5)

  , "the setting is the multiple" ~: do
      let go c e = (step c testWords (Tick 101) (step c testWords (Tick 100) (scoredRound c emptySave [e]))).enemies
          x c = (top (go c (comet 0 (20, 0) "!ab"))).enemyPos.vx
      assertBool "3 times" (near (x hold { cometSpeed = 3 }) 17)

  , "slower-movement ranks apply to it" ~: do
      let st0 = (scoredRound hold emptySave [comet 0 (20, 0) "!ab"]) { slowRanks = 5 }
          st = step' (Tick 101) (step' (Tick 100) st0)
      -- 5 ranks of 4% leave 80%: 2 x 0.8 units in the second
      assertBool "slower" (near (top st.enemies).enemyPos.vx 18.4)
  ]

hitRows :: Test
hitRows = TestLabel "touching the Player" $ TestList
  [ "it is removed at the Hit distance and costs a Life, with no Points, Kill or Streak" ~: do
      let st = step' (Tick 100) (heldWith 0 [comet 0 (1.0, 0) "!ab"]) { streak = 4 }
      (st.enemies, st.lives, st.kills, st.roundPoints, st.streak) @?= ([], 2, 0, 0, 4)
      graceActive st @?= True

  , "in the Grace Period it is removed and costs nothing, while an ordinary Enemy stays" ~: do
      let st0 = (heldWith 0 [comet 0 (1.0, 0) "!ab", enemyAt 1 (1.0, 0) "dog"]) { graceStart = Just 0, graceLength = 2 }
          st = step' (Tick 100) st0
      (map (.enemyId) st.enemies, st.lives) @?= ([1], 3)

  , "outside it a Comet and another Enemy together are one Hit" ~: do
      let st = step' (Tick 100) (heldWith 0 [comet 0 (1.0, 0) "!ab", enemyAt 1 (1.0, 0) "dog"])
      (map (.enemyId) st.enemies, st.lives) @?= ([1], 2)

  , "a Comet that is not touching stays, and a frozen one never touches" ~: do
      let far = step' (Tick 100) (heldWith 0 [comet 0 (1.2, 0) "!ab"])
      (length far.enemies, far.lives) @?= (1, 3)
      let ice = step' (Tick 100) (heldWith 0 [(comet 0 (1.0, 0) "!ab") { enemyFrozen = 5 }])
      (length ice.enemies, ice.lives) @?= (1, 3)

  , "the Comet's own Focus ends with it" ~: do
      let st0 = typed "!" (heldWith 0 [comet 0 (3, 0) "!ab"])
          st = step' (Tick 100) st0 { enemies = [ e { enemyPos = Vec2 1 0 } | e <- st0.enemies ] }
      (st.enemies, st.focus) @?= ([], NoFocus)

  , "the last Life lost to a Comet ends the Round" ~: do
      let st = step' (Tick 100) (heldWith 0 [comet 0 (1.0, 0) "!ab"]) { lives = 1 }
      st.phase @?= Over

  , "a Comet removed by its Hit can empty the field for the Break" ~: do
      let st0 = (heldWith 0 [comet 0 (1.0, 0) "!ab"]) { bossSpawned = True }
          st = step' (Tick 100) st0
      st.stageStatus @?= Cleared 0
  ]

-- The Kill ------------------------------------------------------------------------------

-- | The Comet "!ab" at 10 on the x axis killed at Charge Step l under these settings
-- (the Player at the origin), with these ranks of Shockwave bought and ordinary Enemies at
-- these distances along the axis; the Round has had its first Tick (at 100).
killedAt :: Settings -> Int -> Int -> [Double] -> GameState
killedAt c l ranks ds = type' c "!ab" (readyAt c l ranks ds)

-- | The same, one letter before the Kill.
readyAt :: Settings -> Int -> Int -> [Double] -> GameState
readyAt c l ranks ds =
  (step c testWords (Tick 100) (heldUnder c ranks (comet 0 (10, 0) "!ab" : [ enemyAt i (d, 0) w | (i, d, w) <- zip3 [1 ..] ds ["dog", "dig", "dug", "dag", "dgg", "dhh"] ])))
    { charge = levelled l }

pushed :: GameState -> [Int]
pushed st = [ e.enemyId | e <- st.enemies, e.enemyPush /= Nothing ]

-- | The distances the Enemies are pushed by.
slides :: GameState -> [Double]
slides st = [ s.slTo - s.slFrom | e <- st.enemies, Just s <- [e.enemyPush] ]

-- | Settings under which an Enemy hardly moves, so a slide's end can be read.
still :: Settings
still = hold { stageSpeeds = replicate 18 1e-9 }

killRows :: Test
killRows = TestLabel "the Kill" $ TestList
  [ "it pushes every Enemy whose centre is in reach, the edge counting: 3 units round where it died at Step 1 to 7.5 at Step 20" ~: do
      sequence_
        ([ pushed (killedAt hold l 0 [10 - r + 0.01, 10 - r, 10 + r, 10 + r + 0.01]) @?= [1, 2, 3] | l <- [1, 20], let r = cometReachAt defaultSettings l ]
        <> [ pushed (killedAt hold l 0 [10 - r + 0.01, 10 + r - 0.01, 10 + r + 0.01]) @?= [1, 2] | l <- [7, 14], let r = cometReachAt defaultSettings l ])

  , "its own Kill is paid first, as any Word's: a Point, a Kill and the Streak up by one" ~: do
      let st = killedAt hold 1 0 [11]
      (st.kills, st.streak, st.roundPoints) @?= (1, 1, 1)
      map (.enemyId) st.enemies @?= [1]

  , "each is pushed 4 units away from the Player, and 2 more for each rank" ~: do
      sequence_ [ slides (killedAt hold 1 n [11]) @?= [4 + 2 * fromIntegral n] | n <- [0 .. 3 :: Int] ]

  , "the push is away from the Player, not from the blast: an Enemy between the two goes outward, through the place" ~: do
      let st = step still testWords (Tick 102) (killedAt still 14 0 [8])
      assertBool "at 12 on the axis" (near (top st.enemies).enemyPos.vx 12)
      (top st.enemies).enemyPush @?= Nothing

  , "an Enemy off the axis is pushed along its own line from the Player" ~: do
      let st0 = (step still testWords (Tick 100) (heldUnder still 0 [comet 0 (6, 7) "!ab", enemyAt 5 (6, 8) "dog"])) { charge = levelled 7 }
          st = step still testWords (Tick 102) (type' still "!ab" st0)
          e = top st.enemies
      -- 10 from the Player on the line through (6, 8), then 4 further along it
      assertBool "x" (abs (e.enemyPos.vx - 8.4) < 1e-6)
      assertBool "y" (abs (e.enemyPos.vy - 11.2) < 1e-6)

  , "the Charge Step is read at the Kill, the last symbol included" ~: do
      let c0 ch = (readyAt hold 1 0 [6]) { charge = ch }
      -- the Enemy is 4 from the Comet: Step 5 reaches 3.95, Step 6 reaches 4.18; the three letters lift 4.9 to Step 6
      pushed (type' hold "!ab" (c0 (Charge 4.9 4.9 0))) @?= [1]
      pushed (type' hold "!ab" (c0 (Charge 4.4 4.4 0))) @?= []

  , "it also pushes Power Enemies, Bolt Enemies and other Comets, which keep their marks, and a Mini-boss's own slide gives way" ~: do
      let power = (enemyAt 1 (11, 0) "dog") { enemyPower = Just P.PushBack }
          bolt = (enemyAt 2 (11.5, 0) "dig") { enemyBolt = True }
          other = comet 3 (12, 0) "%ab"
          st = type' hold "!ab" ((heldWith 0 [comet 0 (10, 0) "!ab", power, bolt, other]) { charge = levelled 1 })
      pushed st @?= [1, 2, 3]
      map (\e -> (e.enemyPower /= Nothing, e.enemyBolt, isComet e)) st.enemies @?= [(True, False, False), (False, True, False), (False, False, True)]

  , "an Enemy outside the reach is not pushed, and none that arrives later" ~: do
      let st = killedAt hold 1 0 [11, 30]
      pushed st @?= [1]

  , "a burst is made where it died, as far as it reaches, in its kind, and lasts 1.5 s" ~: do
      let st = killedAt hold 20 0 [11]
      length st.bursts @?= 1
      let b = top st.bursts
      (b.buKind, b.buRadius, b.buCentre, b.buStart) @?= (Shockwave, 7.5, Vec2 10 0, 100)
      length (step hold testWords (Tick 101.4) st).bursts @?= 1
      length (step hold testWords (Tick 101.6) st).bursts @?= 0
      burstTime @?= 1.5

  , "no range is drawn before the Kill: no burst, no circles" ~: do
      let st = type' hold "!a" (readyAt hold 4 0 [11])
      (null st.bursts, st.reachCircles.rcShown) @?= (True, 0 :: Double)

  , "a Typo removes the effect and the icon: the Kill still pays but pushes nothing and leaves no burst" ~: do
      let st = type' hold "!%" (readyAt hold 4 0 [11])
          -- the Comet is Locked on the Typo, which spoils it
      fmap cometSpoiled (top st.enemies).enemyComet @?= Just True
      let done = type' hold "!ab" (type' hold "!%" (readyAt hold 4 0 [11]))
      (done.kills, done.roundPoints, done.typos) @?= (1, 1, 1)
      (pushed done, done.bursts) @?= ([], [])

  , "Tab keeps the effect" ~: do
      let st = type' hold "!ab" (step hold testWords Tab (type' hold "!" (readyAt hold 1 0 [11])))
      (pushed st, length st.bursts) @?= ([1], 1)

  , "the reach, the push and the step are settings read at the Kill" ~: do
      pushed (killedAt hold { cometReachStep1 = 0.5 } 1 0 [11]) @?= []
      slides (killedAt hold { shockwavePush = 1, shockwaveStep = 10 } 1 2 [11]) @?= [21]
  ]

-- A bombed Comet --------------------------------------------------------------------

bombRows :: Test
bombRows = TestLabel "bombed" $ TestList
  [ "a bombed Comet gives Points and no effect: the Enemy next to it is not pushed, and it is not a Kill" ~: do
      let c = hold { bombWords = 1, bombLettersMin = 3, bombLettersMax = 3 }
          st0 = (step c testWords (Tick 100) (heldUnder c 0 [comet 0 (4.9, 0) "!ab", enemyAt 1 (6.2, 0) "dog"])) { bombs = 1, charge = levelled 4 }
          fired = step c testWords Enter st0
          wrongKey = case fired.challenge of
            Just ch | T.index (top (drop ch.bcDone ch.bcWords)) ch.bcTyped == 'q' -> 'w'
            _ -> 'q'
          st = step c testWords (Key wrongKey) fired
      -- a Typo sets it off at the lowest radius, 5: the Comet (4.9) goes, the Enemy (6.2) stays
      (map (.enemyId) st.enemies, st.kills) @?= ([1], 0)
      assertBool "paid" (st.roundPoints >= 1)
      (pushed st, st.bursts) @?= ([], [])
  ]

-- Looks -------------------------------------------------------------------------------

lookRows :: Test
lookRows = TestLabel "looks" $ TestList
  [ "the head and trail are violet, the icon is cut out of the head, and a Typo makes it grey with no icon" ~: do
      let world st = squares (buildScene defaultSettings frame st).sceneWorld
          background = hexColour defaultSettings.backgroundColour
          count (Colour r0 g0 b0 _) st = length [ () | (_, _, _, _, Colour r g b _) <- world st, abs (r - r0) < 1e-3, abs (g - g0) < 1e-3, abs (b - b0) < 1e-3 ]
          iconSquares st = length [ () | (_, _, w, _, col) <- world st, col == background, w < 0.5 ]
          fresh = heldWith 0 [comet 0 (6, 0) "!ab"]
          spoiled = type' hold "%" (type' hold "!" fresh)
      assertBool "violet head and trail" (count violet fresh > 10)
      assertBool "an icon" (iconSquares fresh >= iconSquares spoiled + 8)
      assertBool "grey, not violet, after a Typo" (count grey spoiled > 10 && count violet spoiled == 0)

  , "the trail shrinks and fades behind the head, away from the Player" ~: do
      let ns = squares (buildScene defaultSettings frame (heldWith 0 [comet 0 (6, 0) "!ab"])).sceneWorld
          trail = sortOn (\(x, _, _) -> x) [ (x, w, a) | (x, _, w, _, Colour r _ _ a) <- ns, abs (r - 0xb9 / 255) < 1e-4, w > 0.15, a < 0.99 ]
      assertBool "there is one" (length trail >= 5)
      assertBool "behind, further from the Player" (all (\(x, _, _) -> x > 6.4) trail)
      assertBool "shrinking" (and (zipWith (\(_, w1, _) (_, w2, _) -> w1 >= w2) trail (drop 1 trail)))
      assertBool "fading" (and (zipWith (\(_, _, a1) (_, _, a2) -> a1 >= a2) trail (drop 1 trail)))

  , "the burst is a ring in violet round the place of the Kill, drawn only after it" ~: do
      let at t st = [ (realToFrac x, realToFrac y) | (x, y, _, _, Colour r _ _ _) <- squares (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) t) st).sceneWorld, abs (r - 0xb9 / 255) < 1e-4 ] :: [(Double, Double)]
          dist (x, y) = sqrt ((x - 10) ** 2 + y ** 2)
          before = readyAt hold 14 0 []
          after = killedAt hold 14 0 []
      assertBool "before, only the head and the trail, near the Comet" (all ((<= 4.2) . dist) (at 100.5 before))
      let ring = at 100.5 after
      assertBool "ring squares" (length ring > 20)
      assertBool "round the place, within the reach (6.08)" (all ((<= 6.2) . dist) ring)
      assertBool "out at the reach by then" (maximum (map dist ring) > 5.5)
      assertBool "gone after the burst" (null (at 102 (step hold testWords (Tick 102) after)))
  ]

-- The Hangar's cards ----------------------------------------------------------------

-- | A card of the Hangar as drawn at an aspect, in HUD units.
placedHangar :: Double -> Rect -> Rect
placedHangar = placedRect HangarMenu

overlaps :: Rect -> Rect -> Bool
overlaps a b = abs (a.rectX - b.rectX) < (a.rectW + b.rectW) / 2 && abs (a.rectY - b.rectY) < (a.rectH + b.rectH) / 2

-- | The ship, which the HUD does not scale (the Hangar draws no Streak Meter or Lives).
shipOnly :: Rect
shipOnly = Rect 0 0 1.8 1.8

aspects :: [Double]
aspects = [16 / 9, 1.6, 1, 0.75, 0.5, 0.3, 21 / 9, 3]

hangarCardRows :: Test
hangarCardRows = TestLabel "the Hangar's cards" $ TestList
  [ "the Upgrade cards stand two down each side of the ship and the Comet cards in an arc over it, none touching another card or the ship, at every aspect" ~: do
      sequence_
        [ do
            let ups = [ placedHangar asp (hangarCardRect u) | u <- [minBound .. maxBound] ]
                coms = [ placedHangar asp (hangarCometRect k) | k <- builtComets ]
                everything = ups <> coms <> [shipOnly]
                halfW = asp * hudViewHeight / 2
            assertBool ("no overlap at " <> show asp) (and [ not (overlaps a b) | (i, a) <- zip [0 :: Int ..] everything, (j, b) <- zip [0 ..] everything, i < j ])
            assertBool ("inside the window at " <> show asp) (all (\r -> abs r.rectX + r.rectW / 2 <= halfW + 1e-9) (ups <> coms))
            assertBool ("above the bottom and under the top at " <> show asp) (all (\r -> abs r.rectY + r.rectH / 2 <= hudViewHeight / 2 + 1e-9) (ups <> coms))
            assertBool ("the Comet cards over the ship at " <> show asp) (all (\r -> r.rectY - r.rectH / 2 > 1.8) coms)
            assertBool ("two Upgrades each side at " <> show asp) (length (filter ((< 0) . (.rectX)) ups) == 2 && length (filter ((> 0) . (.rectX)) ups) == 2)
        | asp <- aspects ]

  , "what is under the ship (the title row: back, the Bolts and the hint) stays clear of the cards and in the window" ~: do
      sequence_
        [ do
            let rs = [ placedHangar asp (hangarCardRect u) | u <- [minBound .. maxBound] ] <> [ placedHangar asp (hangarCometRect k) | k <- builtComets ]
                back = placedHangar asp (Rect hangarBackX hangarTitleY 4 2)
                bolts = placedHangar asp (Rect hangarBoltsX hangarTitleY 8 1)
                hint = placedHangar asp (Rect 0 hangarHintY 36 1)
                halfW = asp * hudViewHeight / 2
            assertBool ("title row clear of the cards at " <> show asp) (not (any (overlaps back) rs || any (overlaps bolts) rs || any (overlaps hint) rs))
            assertBool ("hint under the title at " <> show asp) (hint.rectY + hint.rectH / 2 <= back.rectY - back.rectH / 2 + 1e-9)
            assertBool ("hint in the window at " <> show asp) (hint.rectY - hint.rectH / 2 >= -hudViewHeight / 2 - 1e-9 && abs hint.rectX + hint.rectW / 2 <= halfW + 1e-9)
        | asp <- aspects ]

  , "the words stand where the cards are: draw and click agree, at the default and a narrow window" ~: do
      sequence_
        [ do
            let st = (hangarOf (saveOf 100 False)) { viewAspect = asp }
                sc = buildScene defaultSettings (Frame (Viewport 1600 900 (realToFrac asp)) 20) st
                at = [ (map fst cs, p) | (cs, p) <- textNodes sc.sceneOverlay ]
                it = hangarUnlockItem Shockwave
                (ex, ey) = placeUnit HangarMenu asp (it.itemX, it.itemY)
            case [ p | ("shockwave", p) <- at ] of
              V2 x y : _ -> do
                assertBool ("x at " <> show asp) (abs (realToFrac x - ex) < 1e-3)
                assertBool ("y at " <> show asp) (abs (realToFrac y - ey) < 1e-3)
              [] -> assertFailure "no shockwave word"
            -- a press at the card's screen place unlocks it
            let r = placedHangar asp (hangarCometRect Shockwave)
                st' = step' (Press (0.5 + r.rectX / (hudViewHeight * asp)) (0.5 - r.rectY / hudViewHeight)) st
            (asp, Set.toList st'.savedProgress.unlockedComets) @?= (asp, [Shockwave])
        | asp <- aspects ]
  ]
  where
    textNodes = concatMap go
      where
        go (Group (Transform (V2 gx gy) _ (V2 sx sy)) ns) = [ (cs, V2 (gx + sx * px) (gy + sy * py)) | (cs, V2 px py) <- textNodes ns ]
        go (Text (Transform p _ _) _ _ cs) = [(cs, p)]
        go _ = []

-- Settings ---------------------------------------------------------------------------

settingRows :: Test
settingRows = TestLabel "settings" $ TestList
  [ "the defaults are those of the plan" ~: do
      let c = defaultSettings
      (c.cometsPerStage, c.cometSpeed, c.cometSymbolsMin, c.cometSymbolsMax) @?= (2, 2, 3, 5)
      (c.cometReachStep1, c.cometReachStep20) @?= (3, 7.5)
      map (cometReachAt c) [0, 1, 20, 21] @?= [3, 3, 7.5, 7.5]
      assertBool "even steps" (abs (cometReachAt c 2 - 3 - 4.5 / 19) < 1e-9)
      (c.shockwavePush, c.shockwaveStep, c.cometRanks) @?= (4, 2, 3)
      (c.cometKindPrice, c.cometRankPrice, c.cometRankStep, c.cometUnlockPrice) @?= (30, 20, 10, 40)

  , "each one has a field with a description, and the group Comets holds those not of Spawning or Prices" ~: do
      let keys = [ "cometsPerStage", "cometSpeed", "cometSymbolsMin", "cometSymbolsMax", "cometReachStep1", "cometReachStep20"
                 , "shockwavePush", "shockwaveStep", "freezeCometSeconds", "freezeCometStep", "jackpotSeconds", "jackpotStep", "cometRanks", "cometKindPrice", "cometRankPrice", "cometRankStep", "cometUnlockPrice" ]
          found = [ f | k <- keys, f <- fields, f.fieldKey == k ]
      length found @?= length keys
      assertBool "described" (all (not . T.null . T.strip . (.fieldDescription)) found)
      length [ () | f <- found, f.fieldGroup == Comets ] @?= 12

  , "the prices and ranks are read at the purchase" ~: do
      let c = defaultSettings { cometKindPrice = 5, cometRankPrice = 7, cometRankStep = 1, cometRanks = 1 }
      [ price c (stock 0 True b) ShockwaveItem | b <- ([Nothing, Just 0] :: [Maybe Int]) ] @?= [5, 7]
      verdict c (stock 100 True (Just 1)) ShockwaveItem @?= Just FullyRanked
      verdict c { cometRanks = 0 } (stock 100 True Nothing) ShockwaveItem @?= Nothing
      Hangar.unlockVerdict c { cometUnlockPrice = 3 } (saveOf 3 False) Shockwave @?= Nothing
  ]

-- | The first of a list that has one.
top :: [a] -> a
top (x : _) = x
top [] = error "top: empty"
