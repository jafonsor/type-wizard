-- | The ring menus (spec section 16): the Trader Outpost's and the Hangar's
-- cards in a ring round the ship at the sizes the plan names, and the Shot that
-- flies from the ship to a card when its word is completed.
module RingTests (ringTests) where

import Data.Map.Strict qualified as Map
import Data.Set qualified as Set
import Renderer
import Test.HUnit hiding (Node)

import Game.Comet (builtComets)
import Game.Layout (hudViewHeight)
import Game.Menu
import Game.Outpost (Item (..))
import Game.Save (CometKind (..), Owned (..), Save (..), Upgrade (..), emptySave)
import Game.Scene
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import StateTests (testWords, tinyCfg)
import TestSupport (placedRect)

ringTests :: Test
ringTests = TestLabel "ring" $ TestList [layout, shots]

-- Fixtures ----------------------------------------------------------------------

cfg :: Settings
cfg = tinyCfg { startingLives = 3 }

press :: Input -> GameState -> GameState
press = step cfg testWords

typeWord :: String -> GameState -> GameState
typeWord cs st = foldl' (flip press) st (map Key cs)

-- | A Break after Stage 3 at 100 s, with these Points and this window's aspect.
breakAt :: Double -> Int -> GameState
breakAt asp pts =
  (step cfg testWords (Tick 100) (step cfg testWords (Start 7 emptySave) initialState))
    { stageStatus = InBreak, currentStage = 3, roundPoints = pts, viewAspect = asp }

frameAt :: Double -> Double -> Frame
frameAt asp t = Frame (Viewport 1600 900 (realToFrac asp)) t

-- | The windows the plan names (width, height in pixels), as aspects.
sizes :: [(String, Double)]
sizes = [ ("1280x720", 1280 / 720), ("900x500", 900 / 500), ("600x400", 600 / 400), ("420x820", 420 / 820) ]

overlaps :: Rect -> Rect -> Bool
overlaps a b = abs (a.rectX - b.rectX) < (a.rectW + b.rectW) / 2 && abs (a.rectY - b.rectY) < (a.rectH + b.rectH) / 2

-- | What the HUD draws unscaled in a Break: the ship, its Streak Meter, the Bonus label and the Lives.
shipFootprint :: Rect
shipFootprint = Rect 0.75 (-0.25) 8.5 3.3

-- | The HUD's Charge bar and the Streak line over it, at the bottom, and the Stage line and Menu control at the top.
chargeBar, chargeLabel, streakLine, stageLine :: Rect
chargeBar = Rect 0 (-12.18) 23.3 0.44
chargeLabel = Rect (-13.7) (-12.17) 3.2 1
streakLine = Rect 0 (-11.1) 10 1
stageLine = Rect 0 11.9 12 2.4

-- | The ship of the Hangar.
shipOnly :: Rect
shipOnly = Rect 0 0 2.4 2.4

-- Layout ------------------------------------------------------------------------

layout :: Test
layout = TestLabel "layout" $ TestList
  [ "the Trader Outpost's cards stand in the ring at the four sizes: two down each side, five in an arc over the ship, none touching another card, the ship, the texts under it or the HUD" ~: do
      sequence_
        [ do
            let rs = [ (i, placedRect BreakMenu asp (cardRect i)) | i <- [minBound .. maxBound] ]
                cards = map snd rs
                halfW = asp * hudViewHeight / 2
                under =
                  [ placedRect BreakMenu asp (Rect 0 breakHintY 23 1.2)
                  , placedRect BreakMenu asp (Rect 0 breakMessageY 16 2.2)
                  , placedRect BreakMenu asp (Rect 0 breakNextY 4 2.2)
                  , placedRect BreakMenu asp (Rect 0 breakPointsY 12 1.2)
                  , placedRect BreakMenu asp (Rect 0 breakLivesY 12 1.2) ]
                arc = [ r | (i, r) <- rs, fromEnum i >= fromEnum Repair ]
                sides = [ r | (i, r) <- rs, fromEnum i <= fromEnum Loot ]
            (name, length arc, length sides) @?= (name, 5, 4)
            assertBool (name <> ": the arc is over the ship") (all (\r -> r.rectY - r.rectH / 2 > 1.8) arc)
            assertBool (name <> ": two on each side") (length (filter ((< 0) . (.rectX)) sides) == 2 && length (filter ((> 0) . (.rectX)) sides) == 2)
            assertBool (name <> ": the sides are under the arc") (all (\r -> all (\a -> r.rectY < a.rectY) arc) sides)
            assertBool (name <> ": no two cards touch") (and [ not (overlaps a b) | (i, a) <- zip [0 :: Int ..] cards, (j, b) <- zip [0 ..] cards, i < j ])
            assertBool (name <> ": no card touches the ship") (not (any (overlaps shipFootprint) cards))
            assertBool (name <> ": no card touches the texts under the ship") (not (or [ overlaps t c | t <- under, c <- cards ]))
            assertBool (name <> ": no card touches the Charge bar and its label, the Streak line or the Stage line") (not (or [ overlaps h c | h <- [chargeBar, chargeLabel, streakLine, stageLine], c <- cards ]))
            assertBool (name <> ": inside the window") (all (\r -> abs r.rectX + r.rectW / 2 <= halfW + 1e-9 && abs r.rectY + r.rectH / 2 <= hudViewHeight / 2 + 1e-9) (cards <> under))
        | (name, asp) <- sizes ]

  , "the Hangar's cards stand in the same ring at the four sizes: the Upgrades two down each side, the Comet kinds in the arc, none touching another card, the ship or the title row" ~: do
      sequence_
        [ do
            let ups = [ placedRect HangarMenu asp (hangarCardRect u) | u <- [minBound .. maxBound] ]
                coms = [ placedRect HangarMenu asp (hangarCometRect k) | k <- builtComets ]
                cards = ups <> coms
                halfW = asp * hudViewHeight / 2
                titleRow =
                  [ placedRect HangarMenu asp (Rect hangarBackX hangarTitleY 4 2)
                  , placedRect HangarMenu asp (Rect hangarBoltsX hangarTitleY 8 1)
                  , placedRect HangarMenu asp (Rect 0 hangarHintY 36 1) ]
            assertBool (name <> ": the arc is over the ship") (all (\r -> r.rectY - r.rectH / 2 > 1.8) coms)
            assertBool (name <> ": two on each side") (length (filter ((< 0) . (.rectX)) ups) == 2 && length (filter ((> 0) . (.rectX)) ups) == 2)
            assertBool (name <> ": the arc is between the sides") (all (\c -> all (\u -> abs c.rectX < abs u.rectX) ups) coms)
            assertBool (name <> ": no two cards touch") (and [ not (overlaps a b) | (i, a) <- zip [0 :: Int ..] cards, (j, b) <- zip [0 ..] cards, i < j ])
            assertBool (name <> ": no card touches the ship") (not (any (overlaps shipOnly) cards))
            assertBool (name <> ": no card touches the title row") (not (or [ overlaps t c | t <- titleRow, c <- cards ]))
            assertBool (name <> ": inside the window") (all (\r -> abs r.rectX + r.rectW / 2 <= halfW + 1e-9 && abs r.rectY + r.rectH / 2 <= hudViewHeight / 2 + 1e-9) (cards <> titleRow))
        | (name, asp) <- sizes ]

  , "a press on the screen place of each card finds the card, at the four sizes (the inverse of the places)" ~: do
      sequence_
        [ do
            let screen kind (x, y) = let (px, py) = placeUnit kind asp (x, y) in (0.5 + px / (hudViewHeight * asp), 0.5 - py / hudViewHeight)
                hit kind items i = clickedItem items (toMenuUnits kind asp (screen kind (let r = itemRect i in (r.rectX, r.rectY))))
            sequence_ [ (fmap itemWord (hit BreakMenu breakItems i)) @?= Just (itemWord i) | i <- breakItems ]
            sequence_ [ (fmap itemWord (hit HangarMenu hangarItems i)) @?= Just (itemWord i) | i <- hangarItems ]
        | (_, asp) <- sizes ]
  ]

-- Shots -------------------------------------------------------------------------

-- | Where the Shots drawn at a time stand (HUD units).
shotsAt :: Double -> Double -> GameState -> [(Float, Float)]
shotsAt asp t st = [ (x, y) | Sprite (Transform (V2 x y) _ _) ShotArrow _ _ <- (buildScene defaultSettings (frameAt asp t) st).sceneOverlay ]

shots :: Test
shots = TestLabel "shots" $ TestList
  [ "completing a card's word fires a Shot from the ship to the card, the Shot duration long, from the Tick it was completed in" ~: do
      let st0 = breakAt (16 / 9) 100
          st = typeWord "hull" st0
          r = cardRect Hull
          (tx, ty) = placeUnit BreakMenu (16 / 9) (r.rectX, r.rectY)
      length st.menuShots @?= 1
      case st.menuShots of
        [s] -> do
          s.msStart @?= 100
          s.msDuration @?= st0.liveSettings.shotDuration
          assertBool "to the card's middle" (abs (fst s.msTo - tx) < 1e-9 && abs (snd s.msTo - ty) < 1e-9)
        _ -> assertFailure "one Shot"

  , "the Shot shows flying from the ship to the card while the Shot duration lasts, and is gone on arrival" ~: do
      let st = typeWord "hull" (breakAt (16 / 9) 100)
          r = cardRect Hull
          (tx, ty) = placeUnit BreakMenu (16 / 9) (r.rectX, r.rectY)
          dur = st.liveSettings.shotDuration
      assertBool "none before the word is done" (null (shotsAt (16 / 9) 100 (breakAt (16 / 9) 100)))
      case shotsAt (16 / 9) (100 + dur / 2) st of
        [(x, y)] -> do
          -- quadratic ease-out: three quarters of the way at half the time
          assertBool "x" (abs (x - realToFrac (0.75 * tx)) < 1e-3)
          assertBool "y" (abs (y - realToFrac (0.75 * ty)) < 1e-3)
        other -> assertFailure ("one Shot half way, got " <> show (length other))
      length (shotsAt (16 / 9) (100 + 0.001) st) @?= 1
      length (shotsAt (16 / 9) (100 + dur + 0.001) st) @?= 0

  , "a Tick after the arrival drops the Shot" ~: do
      let st = typeWord "hull" (breakAt (16 / 9) 100)
      length (press (Tick 100.1) st).menuShots @?= 1
      length (press (Tick 100.5) st).menuShots @?= 0

  , "the other words of the Trader Outpost fire a Shot too: every item, and next" ~: do
      let rich = (breakAt (16 / 9) 1000) { lives = 1, maxLives = 3 }
      sequence_
        [ do
            let st = typeWord w rich
            assertBool (w <> " fires") (not (null st.menuShots))
        | w <- ["hull", "ward", "drag", "loot", "repair", "bomb", "next"] ]

  , "a click on a card fires its Shot as typing does" ~: do
      let st0 = breakAt (16 / 9) 100
          r = cardRect Hull
          (px, py) = placeUnit BreakMenu (16 / 9) (r.rectX, r.rectY)
          st = press (Press (0.5 + px / (hudViewHeight * 16 / 9)) (0.5 - py / hudViewHeight)) st0
      length st.menuShots @?= 1

  , "no Shot while the word is half typed, for a word that cannot be done, or on a menu that is not a ring" ~: do
      length (typeWord "hul" (breakAt (16 / 9) 100)).menuShots @?= 0
      -- too few Points: the word does nothing
      length (typeWord "hull" (breakAt (16 / 9) 5)).menuShots @?= 0
      -- the start page's @hangar@ and @play@ words
      let startPage = press (Tick 10) (press (Saved emptySave) initialState)
      length (typeWord "hangar" startPage).menuShots @?= 0

  , "the Hangar's words fire a Shot: a rank, a switch, a Comet kind and back" ~: do
      let owned = emptySave { bolts = 1000, hangar = Map.fromList [(MaxLife, Owned 1 True)] }
          page = typeWord "hangar" (press (Tick 10) (press (Saved owned) initialState)) { viewAspect = 16 / 9 }
          sh w = (typeWord w page).menuShots
      sequence_ [ assertBool (w <> " fires") (length (sh w) == 1) | w <- ["ward", "Hull", "shockwave", "back"] ]
      case sh "shockwave" of
        [s] -> do
          let r = hangarCometRect Shockwave
              (tx, ty) = placeUnit HangarMenu (16 / 9) (r.rectX, r.rectY)
          assertBool "to the Comet card" (abs (fst s.msTo - tx) < 1e-9 && abs (snd s.msTo - ty) < 1e-9)
        _ -> assertFailure "one Shot"
      -- the Shot of back is still flying on the screen it returns to
      length (shotsAt (16 / 9) 10.1 (typeWord "back" page)) @?= 1

  , "a Shot fires no Keystroke: the counters stand" ~: do
      let st0 = breakAt (16 / 9) 100
          st = typeWord "hull" st0
      (st.correctKeys, st.wrongKeys, st.typos, st.streak) @?= (st0.correctKeys, st0.wrongKeys, st0.typos, st0.streak)
      Set.null st.savedProgress.unlockedComets @?= True
  ]
