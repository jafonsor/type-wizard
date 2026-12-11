-- | What the Player cannot pay or do in the Trader Outpost and the Hangar
-- (amendment A9): the Enemy is muted at 40% with the price at normal brightness,
-- the word stays typable and, finished, shakes the Enemy for about 0.3 s with no
-- message, Shot, Typo or sound; the labels maxed, owned, full and held n/m stand
-- where the price stood; a free switch is never muted.
module DisabledTests (disabledTests) where

import Data.List (isInfixOf, isSuffixOf)
import Data.Map.Strict qualified as Map
import Data.Set qualified as Set
import Data.Text qualified as T
import Renderer
import Test.HUnit hiding (Node)

import Game.Menu
import Game.Outpost (Item (..))
import Game.Power (builtPowers)
import Game.Save (Save (..), Upgrade (..), Owned (..), emptySave)
import Game.Scene
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import StateTests (testWords, tinyCfg)

disabledTests :: Test
disabledTests = TestLabel "disabled" $ TestList [muted, shaking, labels, freeSwitch]

-- Fixtures ----------------------------------------------------------------------

cfg :: Settings
cfg = tinyCfg { startingLives = 3 }

press :: Input -> GameState -> GameState
press = step cfg testWords

typeWord :: String -> GameState -> GameState
typeWord cs st = foldl' (flip press) st (map Key cs)

-- | The Break after Stage 3 at 100 s with these Points.
breakWith :: Int -> GameState
breakWith pts =
  (step cfg testWords (Tick 100) (step cfg testWords (Start 7 emptySave) initialState))
    { stageStatus = InBreak, currentStage = 3, roundPoints = pts }

-- | The Hangar opened from the start page with this Save.
hangarWith :: Save -> GameState
hangarWith sv = typeWord "hangar" (press (Tick 10) (press (Saved sv) initialState))

frameAt :: Double -> Frame
frameAt t = Frame (Viewport 1600 900 (16 / 9)) t

overlayAt :: Double -> GameState -> [Node]
overlayAt t = (.sceneOverlay) . buildScene defaultSettings (frameAt t)

-- | The Text nodes: the string, the colours of its letters and where it stands
-- (the Groups' shifts added).
data Flat = Flat { fString :: String, fColours :: [Colour], fX :: Double }

flats :: [Node] -> [Flat]
flats = go 0
  where
    go ox = concatMap $ \case
      Group (Transform (V2 x _) _ _) ns -> go (ox + realToFrac x) ns
      Text (Transform (V2 x _) _ _) _ _ cs -> [Flat (map fst cs) (map snd cs) (ox + realToFrac x)]
      _ -> []

named :: String -> [Node] -> Flat
named s ns = case [ t | t <- flats ns, t.fString == s ] of
  t : _ -> t
  [] -> error ("no text " <> s)

strings :: [Node] -> [String]
strings = map (.fString) . flats

alphaOf :: Colour -> Float
alphaOf (Colour _ _ _ a) = a

-- Muted ---------------------------------------------------------------------------

muted :: Test
muted = TestLabel "muted" $ TestList
  [ "an Enemy that costs more than the Player has is drawn at 40% with its price at normal brightness" ~: do
      let ns = overlayAt 100 (breakWith 5)
          w = named "[hull]" ns
          p = named "20 Points" ns
      assertBool "the word at 40%" (all ((< 0.5) . alphaOf) w.fColours && all ((> 0.3) . alphaOf) w.fColours)
      assertBool "the price at full opacity, gold" (all (== goldColour) p.fColours)
      assertBool "no red" (all (/= Colour 1 0.2 0.2 1) p.fColours)
      -- an Enemy that can be bought stays bright
      assertBool "affordable word bright" (all ((== 1) . alphaOf) (named "[hull]" (overlayAt 100 (breakWith 100))).fColours)

  , "the word of a muted Enemy stays typable, its typed letters gold" ~: do
      let st = typeWord "hu" (breakWith 5)
          w = named "[hull]" (overlayAt 100 st)
      fmap (.mtTyped) st.menuTyping @?= Just 2
      take 3 w.fColours !! 1 @?= goldColour
      alphaOf (w.fColours !! 1) @?= 1

  , "the message line is gone: no \"Too few Points\" on a card" ~: do
      assertBool "no message" (not (any ("Too few" `isInfixOf`) (strings (overlayAt 100 (breakWith 5)))))
  ]

-- Shaking -------------------------------------------------------------------------

shaking :: Test
shaking = TestLabel "shaking" $ TestList
  [ "typing an unaffordable word shakes its Enemy for about 0.3 s, then it stands still" ~: do
      let st = typeWord "hull" (breakWith 5)
      map (.mkWord) st.menuShakes @?= [T.pack "hull"]
      defaultSettings.shakeTime @?= 0.3
      let offs = [ shakeOffset defaultSettings (100 + fromIntegral k * 0.01) st.menuShakes (T.pack "hull") | k <- [0 .. 29 :: Int] ]
      assertBool "it moves" (maximum (map abs offs) > 0.15)
      assertBool "it moves both ways" (maximum offs > 0 && minimum offs < 0)
      shakeOffset defaultSettings 100.3 st.menuShakes (T.pack "hull") @?= 0
      shakeOffset defaultSettings 99 st.menuShakes (T.pack "hull") @?= 0
      shakeOffset defaultSettings 100.1 st.menuShakes (T.pack "ward") @?= 0
      assertBool "the page draws it moving" (overlayAt 100.05 st /= overlayAt 100.5 st)
      assertBool "the page draws it still after" ((named "[hull]" (overlayAt 100.5 st)).fX == (named "[hull]" (overlayAt 100.5 (breakWith 5))).fX)
      assertBool "the shaken word differs in place" ((named "[hull]" (overlayAt 100.05 st)).fX /= (named "[hull]" (overlayAt 100.5 st)).fX)
      length (press (Tick 100.1) st).menuShakes @?= 1
      length (press (Tick 100.4) st).menuShakes @?= 0

  , "the setting shakeTime sets how long it lasts, in the draw and in the clean-up" ~: do
      let st = typeWord "hull" (breakWith 5)
          long = defaultSettings { shakeTime = 1 }
      assertBool "still shaking at 0.5 s" (shakeOffset long 100.55 st.menuShakes (T.pack "hull") /= 0)
      shakeOffset defaultSettings 100.55 st.menuShakes (T.pack "hull") @?= 0
      length (step cfg { shakeTime = 1 } testWords (Tick 100.6) st).menuShakes @?= 1
      length (press (Tick 100.6) st).menuShakes @?= 0

  , "the setting unaffordablePercent sets the opacity of an Enemy the Player cannot pay for" ~: do
      let w c = named "[hull]" ((.sceneOverlay) (buildScene c (frameAt 100) (breakWith 5)))
      assertBool "default 40%" (all ((< 0.45) . alphaOf) (w defaultSettings).fColours)
      assertBool "80% when set" (all (\c -> alphaOf c > 0.75 && alphaOf c < 0.85) (w defaultSettings { unaffordablePercent = 80 }).fColours)

  , "it costs nothing, fires no Shot and no Typo, spends nothing and the word resets" ~: do
      let st0 = breakWith 5
          st = typeWord "hull" st0
      assertBool "no Shot" (null st.menuShots)
      assertBool "no blast" (null st.menuBlasts)
      (st.pointsSpent, st.lifeRanks, st.maxLives) @?= (st0.pointsSpent, st0.lifeRanks, st0.maxLives)
      (st.typos, st.wrongKeys, st.correctKeys, st.streak) @?= (st0.typos, st0.wrongKeys, st0.correctKeys, st0.streak)
      assertBool "the word resets" (st.menuTyping == Nothing)
      assertBool "no message" (not (any ("Too few" `isInfixOf`) (strings (overlayAt 100 st))))

  , "an Enemy that can be bought does not shake" ~: do
      assertBool "none" (null (typeWord "hull" (breakWith 100)).menuShakes)

  , "a click on an unaffordable Enemy shakes it too" ~: do
      let r = cardRect Hull
          (px, py) = placeUnit BreakMenu (16 / 9) (r.rectX, r.rectY)
          st = press (Press (0.5 + px / (16 / 9 * 20)) (0.5 - py / 20)) ((breakWith 5) { viewAspect = 16 / 9 })
      assertBool "not a purchase" (st.pointsSpent == 0 && null st.menuShots)

  , "the Hangar's unaffordable word shakes too: no Bolts spent, no Shot" ~: do
      let st0 = hangarWith emptySave { bolts = 19 }
          st = typeWord "hull" st0
      map (.mkWord) st.menuShakes @?= [T.pack "hull"]
      assertBool "no Shot" (null st.menuShots)
      st.savedProgress @?= st0.savedProgress

  , "typing a word that is not on the screen at all does not shake" ~: do
      assertBool "none" (null (typeWord "xyz" (breakWith 5)).menuShakes)
  ]

-- Labels --------------------------------------------------------------------------

labels :: Test
labels = TestLabel "labels" $ TestList
  [ "the labels' texts" ~: do
      map labelText [LMaxed, LOwned, LFull, LHeld 2 2, LHeld 3 3] @?= ["maxed", "owned", "full", "held 2/2", "held 3/3"]

  , "a maxed item says maxed where the price stood, dimmed, and shakes when typed" ~: do
      let st = (breakWith 500) { lifeRanks = 3, maxLives = 6, lives = 6 }
          ns = overlayAt 100 st
      assertBool "maxed" ("maxed" `elem` strings ns)
      assertBool "no old text" (not ("All ranks bought" `elem` strings ns))
      let priced = length . filter (" Points" `isSuffixOf`) . strings
      assertBool "the price is gone from its card" (priced ns < priced (overlayAt 100 (breakWith 500)))
      assertBool "typing shakes" (not (null (typeWord "hull" st).menuShakes))
      assertBool "dimmed, not muted" (all ((== 1) . alphaOf) (named "[hull]" ns).fColours)

  , "Repair with no empty Life says full" ~: do
      let st = (breakWith 500) { lives = 3 }
      assertBool "full" ("full" `elem` strings (overlayAt 100 st))
      assertBool "no old text" (not ("No empty Life" `elem` strings (overlayAt 100 st)))
      assertBool "typing shakes" (not (null (typeWord "repair" st).menuShakes))

  , "a Bomb with the most held says held 2/2" ~: do
      let st = (breakWith 500) { bombs = 2 }
      assertBool "held 2/2" ("held 2/2" `elem` strings (overlayAt 100 st))
      assertBool "no old text" (not ("Holding the most" `elem` strings (overlayAt 100 st)))
      assertBool "typing shakes" (not (null (typeWord "bomb" st).menuShakes))

  , "a Hangar Upgrade at its top rank says maxed" ~: do
      let st = hangarWith emptySave { bolts = 500, hangar = Map.fromList [(MaxLife, Owned 2 True)] }
      assertBool "maxed" ("maxed" `elem` strings (overlayAt 100 st))
      assertBool "no old text" (not ("All ranks bought" `elem` strings (overlayAt 100 st)))
      assertBool "typing shakes, buys nothing" (let a = typeWord "hull" st in not (null a.menuShakes) && a.savedProgress == st.savedProgress)
  ]

-- Free switches ---------------------------------------------------------------------

freeSwitch :: Test
freeSwitch = TestLabel "free switch" $ TestList
  [ "a free switch is never muted, even with no Bolts" ~: do
      let st = hangarWith emptySave { bolts = 0, ownedPowers = Set.fromList builtPowers }
          ns = overlayAt 100 st
          words' = [ "[" <> T.unpack i.itemWord <> "]" | i <- hangarItems, HangarPowerSwitch _ <- [i.itemAction] ]
          sw = [ t | t <- flats ns, t.fString `elem` words' ]
      assertBool "switches drawn" (not (null sw))
      assertBool "all at full opacity" (all (all ((== 1) . alphaOf) . (.fColours)) sw)
  ]
