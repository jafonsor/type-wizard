-- | The Hangar (spec sections 8, 10, 16 and 18): how it opens and
-- closes, what a rank costs and when it cannot be bought, the switches, which
-- ranks count in a Round and how they add to the Trader Outpost's, the save
-- on every change, the cut of ranks above a lowered maximum, and what the
-- Round Summary and the cards show.
module HangarTests (hangarTests) where

import Data.List (isInfixOf, isPrefixOf)
import Data.Map.Strict qualified as Map
import Data.Set qualified as Set
import Data.Text qualified as T
import Renderer
import Test.HUnit hiding (Node)

import Game.Hangar qualified as H
import Game.Layout (hudViewHeight)
import Game.Menu
import Game.Outpost (Item (..), price, verdict, WhyNot (..))
import Game.Save (CometKind (..), Owned (..), Save (..), Upgrade (..), cometOn, emptySave, ownedRank, upgradeOn)
import Game.Scene
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import Game.Summary (upgradesActive)
import ScoringTests (scoredRound)
import StateTests (testWords, tinyCfg)
import TypingTests (enemyAt)

cfg :: Settings
cfg = tinyCfg { startingLives = 3 }

press :: Input -> GameState -> GameState
press = step cfg testWords

typeWord :: String -> GameState -> GameState
typeWord cs st = foldl' (flip press) st (map Key cs)

-- | A Save holding these Bolts and these (rank, switch) of each Upgrade.
saveWith :: Int -> [(Upgrade, Int, Bool)] -> Save
saveWith b us = emptySave { bolts = b, hangar = Map.fromList [ (u, Owned r on) | (u, r, on) <- us ] }

-- | The start page told this Save, with a Tick so the ship has a clock.
startPage :: Save -> GameState
startPage sv = press (Tick 10) (press (Saved sv) initialState)

-- | The Hangar opened from the start page.
hangarOf :: Save -> GameState
hangarOf = typeWord "hangar" . startPage

-- | A Round lost at once: the Round Summary, the Round having started with this Save.
summaryOf :: Save -> GameState
summaryOf sv = step cfg testWords (Tick 100) run { lives = 1, enemies = [plainEnemy 0 (Vec2 0.5 0) "cat" 4] }
  where run = step cfg testWords (Tick 50) (step cfg testWords (Start 7 sv) initialState)

-- | A press at a place of the Hangar's menu (its own units).
clickAt :: GameState -> (Double, Double) -> GameState
clickAt st p = press (Press (0.5 + px / (hudViewHeight * a)) (0.5 - py / hudViewHeight)) st
  where
    a = st.viewAspect
    (px, py) = placeUnit HangarMenu a p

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

hangarTests :: Test
hangarTests = TestLabel "hangar" $ TestList [opening, buying, switches, active, saving, cutting, summary, drawn, settings]

-- Opening and closing -------------------------------------------------------------

opening :: Test
opening = TestLabel "opening and closing" $ TestList
  [ "hangar on the start page opens the Hangar, back returns to the start page" ~: do
      let open = hangarOf emptySave
      menuKind open @?= Just HangarMenu
      open.hangarFrom @?= Just StartMenu
      let closed = typeWord "back" open
      menuKind closed @?= Just StartMenu
      (closed.phase, closed.hangarFrom) @?= (Idle, Nothing)

  , "hangar on the Round Summary opens it, back returns to that Summary with its Round" ~: do
      let sm = summaryOf emptySave
          open = typeWord "hangar" sm
      menuKind sm @?= Just SummaryMenu
      (menuKind open, open.hangarFrom, open.phase) @?= (Just HangarMenu, Just SummaryMenu, Over)
      let closed = typeWord "back" open
      (menuKind closed, closed.roundResult == sm.roundResult, closed.phase) @?= (Just SummaryMenu, True, Over)

  , "Escape in the Hangar returns to where it was opened from, from either screen" ~: do
      let fromStart = press Escape (hangarOf emptySave)
          fromSummary = press Escape (typeWord "hangar" (summaryOf emptySave))
      (menuKind fromStart, fromStart.phase) @?= (Just StartMenu, Idle)
      (menuKind fromSummary, fromSummary.phase) @?= (Just SummaryMenu, Over)

  , "the hangar word can be clicked on both screens, and back too" ~: do
      let atStart st = pressAt StartMenu st (0, startHangarY)
          atSummary st = pressAt SummaryMenu st (0, summaryHangarY)
      menuKind (atStart (startPage emptySave)) @?= Just HangarMenu
      menuKind (atSummary (summaryOf emptySave)) @?= Just HangarMenu
      menuKind (clickAt (hangarOf emptySave) (hangarBackX, hangarTitleY)) @?= Just StartMenu

  , "the winning screen has no hangar word; the start page's words still start with different letters" ~: do
      map itemWord winningItems @?= ["summary"]
      assertBool "hangar on start" ("hangar" `elem` map itemWord (startItems False))
      assertBool "hangar on summary" ("hangar" `elem` map itemWord summaryItems)

  , "typing in the Hangar counts towards nothing and opening it changes no Round counter" ~: do
      let open = typeWord "hull" (hangarOf (saveWith 100 []))
      (open.correctKeys, open.wrongKeys, open.typos, open.streak) @?= (0, 0, 0, 0)
  ]
  where
    pressAt kind st p = press (Press (0.5 + px / (hudViewHeight * a)) (0.5 - py / hudViewHeight)) st
      where
        a = st.viewAspect
        (px, py) = placeUnit kind a p

-- Buying ranks --------------------------------------------------------------------

buying :: Test
buying = TestLabel "buying ranks" $ TestList
  [ "ranks cost 25, 60 and 150 Bolts, and hull stops at 2, the rest at 3" ~: do
      let boltsAfter word n = (iterate (typeWord word) (hangarOf (saveWith 1000 []))) !! n
          trail :: String -> [Int]
          trail word = [ (boltsAfter word n).savedProgress.bolts | n <- [0 .. 4] ]
      trail "hull" @?= [1000, 975, 915, 915, 915]
      trail "ward" @?= [1000, 975, 915, 765, 765]
      trail "drag" @?= [1000, 975, 915, 765, 765]
      trail "loot" @?= [1000, 975, 915, 765, 765]
      map (\u -> ownedRank u (boltsAfter (T.unpack (upgradeWord u)) 9).savedProgress) [minBound .. maxBound]
        @?= [2, 3, 3, 3]

  , "with too few Bolts the word does nothing: no Bolts spent, no rank, the ship does not turn" ~: do
      let st = hangarOf (saveWith 19 [])
          after = typeWord "hull" st
      after.savedProgress @?= st.savedProgress
      after.heading @?= st.heading
      after.hangarSeq @?= st.hangarSeq
      menuItems HangarMenu st `shouldNotContain` ["hull", "ward", "drag", "loot"]

  , "the whole Hangar of the four Upgrades costs 790 Bolts" ~: do
      let st = foldl' (flip typeWord) (hangarOf (saveWith 790 [])) (concat (zipWith replicate [2, 3, 3, 3] ["hull", "ward", "drag", "loot"]))
      st.savedProgress.bolts @?= 0

  , "a click anywhere on a card buys, like its word" ~: do
      let st = hangarOf (saveWith 100 [])
          r = hangarCardRect GracePeriod
          after = clickAt st (r.rectX - 3, r.rectY + 1)
      (ownedRank GracePeriod after.savedProgress, after.savedProgress.bolts) @?= (1, 75)

  , "no refunds: nothing gives Bolts back (a switch, back, or leaving)" ~: do
      let st = hangarOf (saveWith 100 [])
          bought = typeWord "hull" st
          later = typeWord "back" (typeWord "Hull" (typeWord "Hull" bought))
      later.savedProgress.bolts @?= 75

  , "the price the next rank has is the one of the rank owned, and the verdict says why not" ~: do
      let c = defaultSettings
      map (H.rankPrice c) [0, 1, 2] @?= [25, 60, 150]
      H.verdict c (saveWith 24 []) MaxLife @?= Just H.NotEnoughBolts
      H.verdict c (saveWith 1000 [(MaxLife, 2, True)]) MaxLife @?= Just H.FullyRanked
      H.verdict c (saveWith 1000 [(MaxLife, 1, True)]) MaxLife @?= Nothing
      H.verdict c (saveWith 25 [(MaxLife, 2, True)]) MaxLife @?= Just H.FullyRanked

  , "buying a rank of a switched-off Upgrade leaves it switched off" ~: do
      let sv = H.buyRank defaultSettings MaxLife (saveWith 100 [(MaxLife, 1, False)])
      (ownedRank MaxLife sv, upgradeOn MaxLife sv) @?= (2, False)

  , "the cards show the Bolts under the ship and the price or the reason" ~: do
      let ss = strings (hangarOf (saveWith 70 []))
      assertBool "Bolts" ("Bolts 70" `elem` ss)
      assertBool "price" ("25 Bolts" `elem` ss)
      let poor = strings (hangarOf (saveWith 10 []))
      assertBool "too few" ("Too few Bolts" `elem` poor)
      let full = strings (hangarOf (saveWith 10 [(MaxLife, 2, True)]))
      assertBool "all ranks" ("All ranks bought" `elem` full)

  , "the start page shows the Bolts under hangar" ~: do
      let ss = texts (overlay (startPage (saveWith 321 [])))
      case ([ p | ("[hangar]", p) <- ss ], [ p | ("Bolts 321", p) <- ss ]) of
        ([V2 hx hy], [V2 bx bY]) -> assertBool "under" (abs (hx - bx) < 0.01 && bY < hy)
        other -> assertFailure ("not drawn: " <> show other)
  ]
  where
    shouldNotContain items bad = assertBool ("offered: " <> show items) (not (any (`elem` bad) (map (T.unpack . itemWord) items)))

-- Switches ------------------------------------------------------------------------

switches :: Test
switches = TestLabel "switches" $ TestList
  [ "the capitalised word switches an owned Upgrade off and on, free" ~: do
      let st = hangarOf (saveWith 50 [(MaxLife, 1, True), (GracePeriod, 2, True)])
          off = typeWord "Hull" st
          on = typeWord "Hull" off
      (upgradeOn MaxLife off.savedProgress, upgradeOn GracePeriod off.savedProgress) @?= (False, True)
      upgradeOn MaxLife on.savedProgress @?= True
      (off.savedProgress.bolts, ownedRank MaxLife off.savedProgress) @?= (50, 1)

  , "an Upgrade not owned has no switch: its capitalised word does nothing" ~: do
      let st = hangarOf (saveWith 50 [])
          after = typeWord "Hull" st
      after.savedProgress @?= st.savedProgress
      after.hangarSeq @?= st.hangarSeq
      assertBool "not offered" (T.pack "Hull" `notElem` map itemWord (menuItems HangarMenu st))

  , "clicking the switch does the same, and a click beside it on the card buys" ~: do
      let st = hangarOf (saveWith 500 [(MaxLife, 1, True)])
          r = hangarSwitchRect MaxLife
          card = hangarCardRect MaxLife
          off = clickAt st (r.rectX + 2, r.rectY)
      upgradeOn MaxLife off.savedProgress @?= False
      ownedRank MaxLife off.savedProgress @?= 1
      let bought = clickAt st (card.rectX, card.rectY + 1)
      (ownedRank MaxLife bought.savedProgress, upgradeOn MaxLife bought.savedProgress) @?= (2, True)

  , "the capitalised word of an unlocked Comet kind switches it off and on, free, and is saved" ~: do
      let sv = emptySave { bolts = 50, unlockedComets = Set.fromList [Shockwave, Freeze] }
          st = hangarOf sv
          off = typeWord "Freeze" st
          on = typeWord "Freeze" off
      (cometOn Freeze off.savedProgress, cometOn Shockwave off.savedProgress) @?= (False, True)
      cometOn Freeze on.savedProgress @?= True
      off.savedProgress.bolts @?= 50
      off.hangarSeq @?= st.hangarSeq + 1
      -- the page's save takes it
      (hangarSaveEdit off emptySave).cometsOff @?= Set.fromList [Freeze]

  , "a Comet kind not unlocked has no switch: its capitalised word does nothing" ~: do
      let st = hangarOf (emptySave { bolts = 500 })
          after = typeWord "Jackpot" st
      after.savedProgress @?= st.savedProgress
      -- the rule itself: no switch for a kind not unlocked, so nothing is recorded
      H.switchComet Jackpot (emptySave { bolts = 500 }) @?= emptySave { bolts = 500 }
      assertBool "not offered" (T.pack "Jackpot" `notElem` map itemWord (menuItems HangarMenu st))

  , "clicking a Comet kind's switch does the same, and a click above it on the card does not" ~: do
      let sv = emptySave { bolts = 500, unlockedComets = Set.fromList [Jackpot] }
          st = hangarOf sv
          r = hangarCometSwitchRect Jackpot
          card = hangarCometRect Jackpot
          off = clickAt st (r.rectX, r.rectY)
      cometOn Jackpot off.savedProgress @?= False
      let above = clickAt st (card.rectX, card.rectY + 1)
      cometOn Jackpot above.savedProgress @?= True

  , "an unlocked kind is drawn on (switch word) and a switched-off one still shows its word" ~: do
      let ss = strings (hangarOf emptySave { unlockedComets = Set.fromList [Shockwave, Freeze], cometsOff = Set.fromList [Freeze] })
      assertBool "switch words" (all (`elem` ss) ["[Shockwave]", "[Freeze]"])
      assertBool "locked kind has none" ("[Jackpot]" `notElem` ss)

  , "the switch word starts with a different character from every other word of the Hangar" ~: do
      -- (the Powers' words share a first letter with an Upgrade's and differ in the second)
      let firsts = map (T.take 2 . itemWord) hangarItems
      length firsts @?= 23
      length (foldr (\c acc -> if c `elem` acc then acc else c : acc) [] firsts) @?= 23

  , "a switched-off Upgrade is drawn off, an owned one on, an unowned one 'Not owned'" ~: do
      let ss = strings (hangarOf (saveWith 0 [(MaxLife, 1, False), (GracePeriod, 1, True)]))
      assertBool "switch words" (all (`elem` ss) ["[Hull]", "[Ward]"])
      assertBool "no switch words for the rest" (not (any (`elem` ss) ["[Drag]", "[Loot]"]))
      assertBool "the unowned ones show rank 0" (any ("Slower Enemies 0/" `isPrefixOf`) ss && any ("More Points 0/" `isPrefixOf`) ss)
  ]

-- Which ranks count -----------------------------------------------------------------

active :: Test
active = TestLabel "ranks in a Round" $ TestList
  [ "active ranks are taken at Start: owned, switched on, up to the maximum" ~: do
      let sv = saveWith 0 [(MaxLife, 2, True), (GracePeriod, 3, False), (SlowerEnemies, 3, True), (MorePoints, 3, True)]
          st = step cfg { hangarSlowerRanks = 1 } testWords (Start 1 sv) initialState
      st.hangarRanks @?= Map.fromList [(MaxLife, 2), (SlowerEnemies, 1), (MorePoints, 3)]

  , "Hangar Lives start filled: maxLives and lives both rise by the ranks" ~: do
      let st = step cfg testWords (Start 1 (saveWith 0 [(MaxLife, 2, True)])) initialState
      (st.maxLives, st.lives) @?= (5, 5)
      let off = step cfg testWords (Start 1 (saveWith 0 [(MaxLife, 2, False)])) initialState
      (off.maxLives, off.lives) @?= (3, 3)
      let big = step cfg { lifePerRank = 4 } testWords (Start 1 (saveWith 0 [(MaxLife, 2, True)])) initialState
      (big.maxLives, big.lives) @?= (11, 11)

  , "a Life bought at the Trader Outpost still arrives empty, on top of the Hangar's" ~: do
      let st = (step cfg testWords (Start 1 (saveWith 0 [(MaxLife, 1, True)])) initialState) { stageStatus = InBreak, roundPoints = 100 }
          after = typeWord "hull" st
      (after.maxLives, after.lives) @?= (5, 4)

  , "Hangar ranks add to Trader Outpost ranks (percentages by addition)" ~: do
      let st = (step cfg testWords (Start 1 (saveWith 0 [(GracePeriod, 2, True), (SlowerEnemies, 1, True), (MorePoints, 3, True)])) initialState) { graceRanks = 1, slowRanks = 2, pointsRanks = 1 }
      map (`totalRanks` st) [MaxLife, GracePeriod, SlowerEnemies, MorePoints] @?= [0, 3, 3, 4]

  , "Grace Period: a Hit's Grace Period counts both kinds of rank" ~: do
      let c = cfg { gracePeriod = 2 }
          run = step c testWords (Start 1 (saveWith 0 [(GracePeriod, 2, True)])) initialState
          hit = step c testWords (Tick 200) run { graceRanks = 1, enemies = [plainEnemy 0 (Vec2 0.5 0) "cat" 3] }
      hit.graceLength @?= 2.75

  , "slower Enemies: 1 Hangar and 1 Outpost rank move an Enemy as 2 Outpost ranks do" ~: do
      let run = step cfg testWords (Start 1 (saveWith 0 [(SlowerEnemies, 1, True)])) initialState
          plain = step cfg testWords (Start 1 emptySave) initialState
          far st = st { enemies = [plainEnemy 0 (Vec2 20 0) "cat" 3] }
          moved st = (step cfg testWords (Tick 1) (step cfg testWords (Tick 0) st)).enemies
          mixed = moved (far run) { slowRanks = 1 }
          two = moved (far plain) { slowRanks = 2 }
      map (.enemyPos) mixed @?= map (.enemyPos) two
      assertBool "slower than none" (map (.enemyPos) two /= map (.enemyPos) (moved (far plain)))

  , "More Points: a Kill pays with both kinds of rank" ~: do
      let kill st = foldl' (flip (step cfg testWords . Key)) st ("cat" :: String)
          withRanks h o = kill ((scoredRound cfg emptySave [enemyAt 0 (6, 0) "cat"]) { hangarRanks = Map.fromList [(MorePoints, h)], pointsRanks = o })
      (withRanks 5 0).pointsRemainder @?= 0
      (withRanks 5 0).roundPoints @?= 2
      (withRanks 3 2).roundPoints @?= (withRanks 5 0).roundPoints
      (withRanks 0 0).roundPoints @?= 1

  , "Trader Outpost prices and limits ignore Hangar ranks" ~: do
      let st = (step cfg testWords (Start 1 (saveWith 0 [(MaxLife, 2, True), (GracePeriod, 3, True), (SlowerEnemies, 3, True), (MorePoints, 3, True)])) initialState)
                 { stageStatus = InBreak, roundPoints = 1000 }
      mapM_ (\item -> price defaultSettings (stockOf st) item @?= 20) [Hull, Ward, Drag, Loot]
      mapM_ (\item -> verdict defaultSettings (stockOf st) item @?= Nothing) [Hull, Ward, Drag, Loot]
      let five = foldl' (flip typeWord) st (replicate 5 "ward")
      verdict defaultSettings (stockOf five) Ward @?= Just FullyRanked

  , "a Hangar bought during a Round's Summary applies only from the next Round" ~: do
      let sm = summaryOf emptySave
          bought = typeWord "back" (typeWord "hull" (typeWord "hangar" sm { savedProgress = saveWith 100 [] }))
      bought.hangarRanks @?= Map.empty
      let next = step cfg testWords (Start 2 bought.savedProgress) bought
      next.hangarRanks @?= Map.fromList [(MaxLife, 1)]
      next.maxLives @?= 4
  ]

-- Saving --------------------------------------------------------------------------

saving :: Test
saving = TestLabel "saving" $ TestList
  [ "every change of the Hangar raises hangarSeq, and nothing else does" ~: do
      let st = hangarOf (saveWith 500 [])
          seqs = map (.hangarSeq) [st, typeWord "hull" st, typeWord "Hull" (typeWord "hull" st), typeWord "back" (typeWord "hull" st)]
      seqs @?= [0, 1, 2, 1]

  , "the page's edit takes the ranks, switches and Bolts from the state and keeps the rest" ~: do
      let st = typeWord "Hull" (typeWord "hull" (hangarOf (saveWith 500 [])))
          page = emptySave { bolts = 500, furthestStage = Just 4, won = True }
          edited = hangarSaveEdit st page
      (edited.bolts, edited.hangar) @?= (475, Map.fromList [(MaxLife, Owned 1 False)])
      (edited.furthestStage, edited.won) @?= (Just 4, True)

  , "the Bolts of a Round are in the Hangar's Bolts the moment the Round is over" ~: do
      let sm = (summaryOf emptySave) { savedProgress = saveWith 90 [] }
      (typeWord "hull" (typeWord "hangar" sm)).savedProgress.bolts @?= 65

  , "leaving to the start page keeps what the Hangar changed" ~: do
      let st = typeWord "hull" (typeWord "hangar" ((summaryOf emptySave) { savedProgress = saveWith 90 [] }))
          home = typeWord "start" (typeWord "back" st)
      (home.phase, ownedRank MaxLife home.savedProgress, home.hangarSeq) @?= (Idle, 1, 1)
  ]

-- The cut ---------------------------------------------------------------------------

cutting :: Test
cutting = TestLabel "ranks above a lowered maximum" $ TestList
  [ "a lowered maximum cuts the saved ranks at the next input, with no refund, and tells the page" ~: do
      let sv = saveWith 40 [(MaxLife, 2, True), (GracePeriod, 3, False), (MorePoints, 1, True)]
          st = startPage sv
          cut = step cfg { hangarLifeRanks = 1, hangarGraceRanks = 0 } testWords (Tick 11) st
      cut.savedProgress.hangar @?= Map.fromList [(MaxLife, Owned 1 True), (MorePoints, Owned 1 True)]
      cut.savedProgress.bolts @?= 40
      cut.hangarSeq @?= st.hangarSeq + 1
      (hangarSaveEdit cut sv).hangar @?= cut.savedProgress.hangar

  , "nothing is cut when the ranks are within the maximum, and a cut is done once" ~: do
      let st = startPage (saveWith 0 [(MaxLife, 2, True)])
      st.hangarSeq @?= 0
      let lowered = step cfg { hangarLifeRanks = 1 } testWords (Tick 11) st
          again = step cfg { hangarLifeRanks = 1 } testWords (Tick 12) lowered
      again.hangarSeq @?= lowered.hangarSeq

  , "raising the maximum again does not give the cut ranks back" ~: do
      let st = startPage (saveWith 0 [(MaxLife, 2, True)])
          lowered = step cfg { hangarLifeRanks = 1 } testWords (Tick 11) st
          raised = step cfg testWords (Tick 12) lowered
      ownedRank MaxLife raised.savedProgress @?= 1

  , "the cut also holds while a Save arrives from the page" ~: do
      let st = step cfg { hangarLifeRanks = 0 } testWords (Saved (saveWith 5 [(MaxLife, 2, False)])) initialState
      st.savedProgress.hangar @?= Map.empty
      st.hangarSeq @?= 1

  , "H.cutRanks drops an Upgrade left with no rank, its switch with it" ~: do
      (H.cutRanks defaultSettings { hangarLifeRanks = 0 } (saveWith 0 [(MaxLife, 2, False)])).hangar @?= Map.empty
  ]

-- The Round Summary ----------------------------------------------------------------------

summary :: Test
summary = TestLabel "Round Summary" $ TestList
  [ "it lists the active Upgrades with Hangar and Trader Outpost ranks" ~: do
      let sv = saveWith 0 [(MaxLife, 2, True), (GracePeriod, 3, False), (MorePoints, 1, True)]
          run = step cfg testWords (Start 7 sv) initialState
          bought = run { graceRanks = 2, lifeRanks = 1 }
          lost = step cfg testWords (Tick 100) (step cfg testWords (Tick 50) bought) { lives = 1, enemies = [plainEnemy 0 (Vec2 0.5 0) "cat" 4] }
      r <- maybe (assertFailure "no result" >> pure (error "none")) pure lost.roundResult
      upgradesActive lost.hangarRanks r @?= ["Maximum Life: 2 + 1", "Grace Period: 0 + 2", "More Points: 1 + 0"]
      mapM_ (\l -> assertBool l (l `elem` strings lost)) ["Maximum Life: 2 + 1", "Grace Period: 0 + 2", "More Points: 1 + 0"]
      assertBool "slower is not active" (not (any ("Slower" `isInfixOf`) (strings lost)))

  , "a Round with no Upgrade lists none" ~: do
      let ss = strings (summaryOf emptySave)
      assertBool "no line" (not (any ("Active Upgrades" `isInfixOf`) ss))
  ]

-- What is drawn ------------------------------------------------------------------------------

drawn :: Test
drawn = TestLabel "drawn" $ TestList
  [ "the Hangar draws a card word for each Upgrade, back, the title and the hint" ~: do
      let ss = strings (hangarOf (saveWith 1000 []))
      mapM_ (\w -> assertBool w (w `elem` ss)) ["[hull]", "[ward]", "[drag]", "[loot]", "[back]", "Hangar", "Bolts 1000"]

  , "a word being typed shows its letters in the typed colour" ~: do
      let st = typeWord "wa" (hangarOf (saveWith 1000 []))
          typedWord = [ cs | Text _ _ _ cs <- flatten (overlay st), map fst cs == "[ward]" ]
      case typedWord of
        [cs@((_, c0) : _)] -> length (filter ((== c0) . snd) cs) @?= 4
        other -> assertFailure ("word nodes: " <> show (length other))

  , "the Hangar fits the window at a wide and a tall aspect" ~: do
      let wide = buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) 20) (hangarOf (saveWith 1000 [(MaxLife, 1, True)]))
          tall = buildScene defaultSettings (Frame (Viewport 400 900 (4 / 9)) 20) (hangarOf (saveWith 1000 [(MaxLife, 1, True)]))
      assertBool "scaled down when tall" (menuScale HangarMenu (4 / 9) < 1)
      assertBool "wide near full size" (menuScale HangarMenu (16 / 9) > 0.5 && menuScale HangarMenu 4 == 1)
      assertBool "something drawn" (not (null wide.sceneOverlay) && not (null tall.sceneOverlay))
  ]
  where
    flatten = concatMap go
      where
        go (Group _ ns) = flatten ns
        go n = [n]

-- Settings ---------------------------------------------------------------------------------

settings :: Test
settings = TestLabel "settings" $ TestList
  [ "the maximums and prices have the defaults of the spec" ~: do
      (map (H.maxRank defaultSettings) [minBound .. maxBound]) @?= [2, 3, 3, 3]
      (defaultSettings.hangarPrice1, defaultSettings.hangarPrice2, defaultSettings.hangarPrice3) @?= (25, 60, 150)

  , "the maximum and the price are read at the purchase: a changed setting applies to the next buy" ~: do
      let st = hangarOf (saveWith 1000 [])
          c = cfg { hangarLifeRanks = 3, hangarPrice1 = 7 }
          bought = foldl' (flip (step c testWords . Key)) st (concat (replicate 3 "hull"))
      (ownedRank MaxLife bought.savedProgress, bought.savedProgress.bolts) @?= (3, 1000 - 7 - 60 - 150)
      let none = foldl' (flip (step cfg { hangarLifeRanks = 0 } testWords . Key)) st "hull"
      ownedRank MaxLife none.savedProgress @?= 0
  ]
