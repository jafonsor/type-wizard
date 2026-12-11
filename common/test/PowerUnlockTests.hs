-- | Powers in the Hangar (amendment A6): the four unlocks and switches, the
-- prices, the Power Enemies a Round plans only of owned, switched-on kinds,
-- and what the save holds of them.
module PowerUnlockTests (powerUnlockTests) where

import Data.Map.Strict qualified as Map
import Data.Set qualified as Set
import Data.Text qualified as T
import Renderer
import Test.HUnit hiding (Node)

import BoltTests (cfg, spawnedIn')
import Game.Comet (builtComets)
import Game.Hangar qualified as Hangar
import Game.Layout (hudViewHeight)
import Game.Menu
import Game.Power (Power, builtPowers)
import Game.Power qualified as P
import Game.Save
import Game.Scene (buildScene)
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import StateTests (testWords)
import TestSupport (typeNext)

powerUnlockTests :: Test
powerUnlockTests = TestLabel "powers in the Hangar" $ TestList [spawnRows, priceRows, hangarRows, saveRows]

step' :: Input -> GameState -> GameState
step' = step defaultSettings testWords

word :: String -> GameState -> GameState
word cs st = foldl' (flip step') st (map Key cs)

hangarOf :: Save -> GameState
hangarOf sv = word "hangar" (step' (Tick 10) (step' (Saved sv) initialState))

-- | A Round of the test settings started with this Save.
startWith :: Save -> Seed -> GameState
startWith sv seed = step cfg testWords (Start seed sv) initialState

owning :: [Power] -> Save
owning ps = emptySave { ownedPowers = Set.fromList ps }

carried :: GameState -> [Power]
carried st = map snd st.powerPlan

powersIn :: [Enemy] -> [Power]
powersIn es = [ p | e <- es, Just p <- [e.enemyPower] ]

texts :: [Node] -> [String]
texts = concatMap go
  where
    go (Group _ ns) = texts ns
    go (Text _ _ _ cs) = [map fst cs]
    go _ = []

spawnRows :: Test
spawnRows = TestLabel "which Power Enemies spawn" $ TestList
  [ "with no Power owned no Power Enemy is planned or spawns, in any Stage of the Round" ~: do
      sequence_ [ carried (startWith emptySave seed) @?= [] | seed <- [1 .. 6] ]
      sequence_ [ powersIn (spawnedIn' 11 (stageOf' emptySave seed)) @?= [] | seed <- [1 .. 4] ]

  , "a switched-off kind never spawns, and the other kinds still do 2 a Stage" ~: do
      sequence_
        [ do
            let sv = (owning builtPowers) { powersOff = Set.fromList [off] }
            assertBool "never the kind" (off `notElem` carried (startWith sv seed))
            length (carried (startWith sv seed)) @?= 2
            assertBool "none spawns" (off `notElem` powersIn (spawnedIn' 11 (stageOf' sv seed)))
        | off <- builtPowers, seed <- [1 .. 4] ]
      -- all of them off: none at all
      carried (startWith (owning builtPowers) { powersOff = Set.fromList builtPowers } 3) @?= []

  , "2 a Stage with 1, 2 or 4 kinds owned, drawn only from those" ~: do
      sequence_
        [ do
            let sv = owning kinds
            length (carried (startWith sv seed)) @?= 2
            assertBool "owned only" (all (`elem` kinds) (carried (startWith sv seed)))
            length (powersIn (spawnedIn' 11 (stageOf' sv seed))) @?= 2
        | kinds <- [[P.Freeze], [P.Restore, P.DoublePoints], builtPowers], seed <- [1 .. 4] ]

  , "two kinds owned: a Stage of two deals each once, across Stages the sets run on" ~: do
      let sv = owning [P.PushBack, P.Freeze]
      sequence_ [ Set.fromList (carried (startWith sv seed)) @?= Set.fromList [P.PushBack, P.Freeze] | seed <- [1 .. 6] ]

  , "a purchase affects the next Round only: the Round in play keeps its plan, the next one has it" ~: do
      let before = startWith emptySave 5
          bought = word "heal" (hangarOf emptySave { bolts = 100 })
      carried before @?= []
      Set.toList bought.savedProgress.ownedPowers @?= [P.Restore]
      -- the Round in play carries on without it, however many Ticks go by
      carried (step cfg testWords (Tick 100) before) @?= []
      carried (startWith bought.savedProgress 5) @?= [P.Restore, P.Restore]
  ]
  where
    stageOf' sv seed = takeWhile (\s -> s.currentStage == 11) (roundsWith sv seed)

-- | The states of a Round started with this Save, the Enemies cleared as they spawn.
roundsWith :: Save -> Seed -> [GameState]
roundsWith sv seed = go (startWith sv seed) (0 :: Int)
  where
    go st i =
      let s = step cfg testWords (Tick (100 + 0.1 * fromIntegral i)) st
          emptied = s { enemies = [] }
      in s : go (if s.stageStatus == InBreak then typeNext cfg testWords emptied else emptied) (i + 1)

priceRows :: Test
priceRows = TestLabel "prices" $ TestList
  [ "Restore a Life 20, Freeze 30, Push back 40, Double Points 50 Bolts, 140 together" ~: do
      map (Hangar.powerPrice defaultSettings) builtPowers @?= [20, 30, 40, 50]
      sum (map (Hangar.powerPrice defaultSettings) builtPowers) @?= 140
      map (Hangar.powerPrice defaultSettings { restoreUnlockPrice = 1, freezeUnlockPrice = 2, pushUnlockPrice = 3, doubleUnlockPrice = 4 }) builtPowers @?= [1, 2, 3, 4]
  , "the whole Hangar costs 1050 Bolts: the Upgrades, the Comet kinds and the Powers" ~: do
      let c = defaultSettings
          ranks = sum [ sum (take (Hangar.maxRank c u) [c.hangarPrice1, c.hangarPrice2, c.hangarPrice3]) | u <- [minBound .. maxBound] ]
      ranks + 3 * c.cometUnlockPrice + sum (map (Hangar.powerPrice c) builtPowers) @?= 1050
  , "each Power: one Bolt short cannot, the price can, once; no refund by switching" ~: do
      sequence_
        [ do
            let p = Hangar.powerPrice defaultSettings pw
                sv n = emptySave { bolts = n }
            Hangar.unlockPowerVerdict defaultSettings (sv (p - 1)) pw @?= Just Hangar.NotEnoughBolts
            Hangar.unlockPowerVerdict defaultSettings (sv p) pw @?= Nothing
            let got = Hangar.unlockPower defaultSettings (sv (p + 5)) pw
            (got.bolts, Set.toList got.ownedPowers) @?= (5, [pw])
            Hangar.unlockPowerVerdict defaultSettings got pw @?= Just Hangar.AlreadyUnlocked
            Hangar.unlockPower defaultSettings got pw @?= got
            Hangar.unlockPower defaultSettings (sv (p - 1)) pw @?= sv (p - 1)
        | pw <- builtPowers ]
  ]

hangarRows :: Test
hangarRows = TestLabel "the Hangar's cards and words" $ TestList
  [ "the words heal, chill, push and double unlock their Power and tell the page to save it" ~: do
      sequence_
        [ do
            let st0 = hangarOf emptySave { bolts = 100 }
                st = word w st0
            Set.toList st.savedProgress.ownedPowers @?= [pw]
            st.savedProgress.bolts @?= 100 - Hangar.powerPrice defaultSettings pw
            st.hangarSeq @?= st0.hangarSeq + 1
            (hangarSaveEdit st emptySave).ownedPowers @?= Set.fromList [pw]
        | (w, pw) <- zip ["heal", "chill", "push", "double"] builtPowers ]

  , "a capitalised word switches an owned Power off and on; a Power not owned has no switch" ~: do
      let st = hangarOf (owning [P.Freeze]) { bolts = 5 }
          off = word "Chill" st
          on = word "Chill" off
      (powerOn P.Freeze off.savedProgress, powerOn P.Freeze on.savedProgress) @?= (False, True)
      (hangarSaveEdit off emptySave).powersOff @?= Set.fromList [P.Freeze]
      (word "Heal" st).savedProgress @?= st.savedProgress

  , "typing h then e reaches heal, h then u still reaches hull, and d,o reaches double, d,r drag" ~: do
      let st = hangarOf emptySave { bolts = 100 }
      Set.toList (word "heal" st).savedProgress.ownedPowers @?= [P.Restore]
      ownedRank MaxLife (word "hull" st).savedProgress @?= 1
      Set.toList (word "double" st).savedProgress.ownedPowers @?= [P.DoublePoints]
      ownedRank SlowerEnemies (word "drag" st).savedProgress @?= 1

  , "a click on each Power's card unlocks that Power and no other" ~: do
      sequence_
        [ do
            let r = hangarPowerRect pw
                st = hangarOf emptySave { bolts = 200 }
                (px, py) = placeUnit HangarMenu st.viewAspect (r.rectX, r.rectY)
                st' = step' (Press (0.5 + px / (hudViewHeight * st.viewAspect)) (0.5 - py / hudViewHeight)) st
            Set.toList st'.savedProgress.ownedPowers @?= [pw]
        | pw <- builtPowers ]

  , "the ring holds 11 Enemies, three Comet kinds, four Upgrades and four Powers, all on the ellipse and not overlapping" ~: do
      let rs = [ hangarCometRect k | k <- builtComets ] <> [ hangarCardRect u | u <- [minBound .. maxBound] ] <> [ hangarPowerRect p | p <- builtPowers ]
          overlap a b = abs (a.rectX - b.rectX) < (a.rectW + b.rectW) / 2 && abs (a.rectY - b.rectY) < (a.rectH + b.rectH) / 2
      length rs @?= 11
      assertBool "on the ellipse" (all (\r -> abs ((r.rectX / ringRx) ^ (2 :: Int) + (r.rectY / ringRy) ^ (2 :: Int) - 1) < 1e-2) rs)
      assertBool "none touching" (and [ not (overlap a b) | (i, a) <- zip [0 :: Int ..] rs, (j, b) <- zip [0 ..] rs, i < j ])

  , "the Hangar shows the four Powers' cards" ~: do
      let st = hangarOf emptySave { bolts = 100 }
          ts = texts (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) 20) st).sceneOverlay
      assertBool "cards" (all (`elem` ts) ["[heal]", "[chill]", "[push]", "[double]"])
      assertBool "a switch once owned" ("[Heal]" `elem` texts (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) 20) (word "heal" st)).sceneOverlay)

  , "every word the Hangar lists is typable: none is the start of another" ~: do
      let ws = map (.itemWord) hangarItems
      length ws @?= length (Set.fromList ws)
      assertBool "no word is a prefix of another" (null [ () | a <- ws, b <- ws, a /= b, a `T.isPrefixOf` b ])
  ]

saveRows :: Test
saveRows = TestLabel "the save" $ TestList
  [ "owned Powers and their switches survive a store and a read; a switch of a Power not owned is dropped" ~: do
      let s = emptySave { ownedPowers = Set.fromList [P.Restore, P.PushBack], powersOff = Set.fromList [P.PushBack, P.Freeze] }
      case decodeSave (encodeSave s) of
        Loaded r -> (r.ownedPowers, r.powersOff) @?= (Set.fromList [P.Restore, P.PushBack], Set.fromList [P.PushBack])
        FromNewerBuild -> assertFailure "newer"

  , "each Power has its key" ~: map powerKey builtPowers @?= ["heal", "chill", "push", "double"]

  , "an old save (no Powers in it) reads with none owned and keeps Bolts and Comet unlocks" ~: do
      case decodeSave "{\"version\":2,\"bolts\":321,\"hangar\":{\"maxLife\":{\"rank\":2,\"on\":true}},\"comets\":[\"freeze\",\"jackpot\"],\"cometsOff\":[\"jackpot\"],\"furthestStage\":5,\"won\":true}" of
        Loaded r -> do
          (r.ownedPowers, r.powersOff) @?= (Set.empty, Set.empty)
          (r.bolts, r.unlockedComets, r.cometsOff) @?= (321, Set.fromList [Freeze, Jackpot], Set.fromList [Jackpot])
          Map.keys r.hangar @?= [MaxLife]
        FromNewerBuild -> assertFailure "newer"
  ]
