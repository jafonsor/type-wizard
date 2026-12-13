-- | The typable-word look and the item circle (amendment A8): every typable word
-- in square brackets, its typed letters gold and the other text dimmed; the
-- Trader Outpost and the Hangar as a circle of Enemies round the ship, one for
-- each item with its word below it and a sprite that floats; buying explodes the
-- Enemy and it returns 0.7 s later; the rings keep clear of the ship and the HUD.
module LookTests (lookTests) where

import Data.List (isPrefixOf, nub)
import Data.Maybe (isNothing)
import Data.Set qualified as Set
import Data.Text qualified as T
import Renderer
import Test.HUnit hiding (Node)

import Game.Layout (hudViewHeight, menuHintText)
import Game.Menu
import Game.Outpost (Item (..))
import Game.Power (builtPowers)
import Game.Power qualified as P
import Game.Save (Save (..), emptySave)
import Game.Scene
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import StateTests (testWords, tinyCfg)

lookTests :: Test
lookTests = TestLabel "look" $ TestList [brackets, circle, clear, blasts, floating, words']

-- Fixtures ----------------------------------------------------------------------

cfg :: Settings
cfg = tinyCfg { startingLives = 3 }

press :: Input -> GameState -> GameState
press = step cfg testWords

typeWord :: String -> GameState -> GameState
typeWord cs st = foldl' (flip press) st (map Key cs)

-- | The Break after Stage 3 at 100 s with these Points, in a window of this aspect.
breakAt :: Double -> Int -> GameState
breakAt asp pts =
  (step cfg testWords (Tick 100) (step cfg testWords (Start 7 emptySave) initialState))
    { stageStatus = InBreak, currentStage = 3, roundPoints = pts, viewAspect = asp }

-- | The Hangar, opened from the start page, with a Save that owns and unlocks things.
hangarAt :: Double -> GameState
hangarAt asp = (typeWord "hangar" (press (Tick 10) (press (Saved sv) initialState))) { viewAspect = asp }
  where sv = emptySave { bolts = 500, ownedPowers = Set.fromList builtPowers }

frameAt :: Double -> Double -> Frame
frameAt asp t = Frame (Viewport (realToFrac asp * 900) 900 (realToFrac asp)) t

overlayAt :: Double -> Double -> GameState -> [Node]
overlayAt asp t = (.sceneOverlay) . buildScene defaultSettings (frameAt asp t)

sizes :: [(String, Double)]
sizes = [ ("1280x720", 1280 / 720), ("900x500", 900 / 500), ("600x400", 600 / 400), ("420x820", 420 / 820) ]

-- | A Text node flattened to the screen: the string, its letters' colours and its box.
data Flat = Flat { fString :: String, fColours :: [Colour], fBox :: Rect }

-- | The Text nodes of a list, their places and sizes accumulated through the Groups.
flatTexts :: [Node] -> [Flat]
flatTexts = go (0, 0, 1)
  where
    go (ox, oy, k) = concatMap $ \case
      Group (Transform (V2 x y) _ (V2 sx _)) ns -> go (ox + k * realToFrac x, oy + k * realToFrac y, k * realToFrac sx) ns
      Text (Transform (V2 x y) _ _) anchor h cs ->
        let w = fromIntegral (length cs) * 0.5 * realToFrac h * k
            cx = ox + k * realToFrac x
            mid = case anchor of
              AnchorLeft -> cx + w / 2
              AnchorRight -> cx - w / 2
              AnchorCentre -> cx
        in [Flat (map fst cs) (map snd cs) (Rect mid (oy + k * realToFrac y) w (realToFrac h * k))]
      _ -> []

-- | A Dart sprite flattened: its centre.
flatDarts :: [Node] -> [(Double, Double)]
flatDarts = go (0, 0, 1)
  where
    go (ox, oy, k) = concatMap $ \case
      Group (Transform (V2 x y) _ (V2 sx _)) ns -> go (ox + k * realToFrac x, oy + k * realToFrac y, k * realToFrac sx) ns
      Sprite (Transform (V2 x y) _ _) Dart _ _ -> [(ox + k * realToFrac x, oy + k * realToFrac y)]
      _ -> []

textNamed :: String -> [Node] -> Maybe Flat
textNamed s ns = case [ t | t <- flatTexts ns, t.fString == s ] of
  t : _ -> Just t
  [] -> Nothing

strings :: [Node] -> [String]
strings = map (.fString) . flatTexts

overlaps :: Rect -> Rect -> Bool
overlaps a b = abs (a.rectX - b.rectX) < (a.rectW + b.rectW) / 2 && abs (a.rectY - b.rectY) < (a.rectH + b.rectH) / 2

white :: Colour
white = hexColour "#ffffff"

-- Brackets ----------------------------------------------------------------------

brackets :: Test
brackets = TestLabel "brackets" $ TestList
  [ "every typable word of the Break, the Hangar, the start page and the Round Summary is drawn as [word]" ~: do
      let brk = strings (overlayAt (16 / 9) 100 (breakAt (16 / 9) 100))
          hgr = strings (overlayAt (16 / 9) 100 (hangarAt (16 / 9)))
          start = strings (overlayAt (16 / 9) 100 (press (Tick 10) initialState))
      mapM_ (\w -> assertBool (w <> " in the Break") (("[" <> w <> "]") `elem` brk)) ["hull", "ward", "drag", "loot", "repair", "bomb", "shockwave", "freeze", "jackpot", "next"]
      mapM_ (\w -> assertBool (w <> " in the Hangar") (("[" <> w <> "]") `elem` hgr)) ["hull", "ward", "drag", "loot", "shockwave", "freeze", "jackpot", "heal", "chill", "push", "double", "back"]
      mapM_ (\w -> assertBool (w <> " on the start page") (("[" <> w <> "]") `elem` start)) ["play", "hangar"]
      assertBool "no bare word is left" (not (any (`elem` ["hull", "next", "play", "back", "heal"]) (brk <> hgr <> start)))

  , "a word's typed letters are gold, the rest of it bright white, and the other text dimmed" ~: do
      let st = typeWord "hu" (breakAt (16 / 9) 100)
          ns = overlayAt (16 / 9) 100 st
      case textNamed "[hull]" ns of
        Nothing -> assertFailure "no [hull]"
        Just t -> do
          take 3 t.fColours @?= [white, goldColour, goldColour]
          drop 3 t.fColours @?= [white, white, white]
      case textNamed "[ward]" ns of
        Nothing -> assertFailure "no [ward]"
        Just t -> assertBool "an untouched word is white" (all (== white) t.fColours)
      assertBool "the Points line is gone, the word Points stands in gold" (isNothing (textNamed "Points 100" ns) && fmap (.fColours) (textNamed "Points" ns) == Just (replicate 6 goldColour))
  ]

-- Circle ------------------------------------------------------------------------

circle :: Test
circle = TestLabel "circle" $ TestList
  [ "the Trader Outpost has one Enemy for each item, in a circle round the ship: some over it, some under it, some either side" ~: do
      let rs = [ cardRect i | i <- [minBound .. maxBound] ]
      assertBool "one over the ship" (any (\r -> r.rectY > 3 && abs r.rectX < 1) rs)
      assertBool "some under the ship" (any (\r -> r.rectY < -3) rs)
      assertBool "some left and right" (any ((< -15) . (.rectX)) rs && any ((> 15) . (.rectX)) rs)
      assertBool "some under the ship, near its axis" (any (\r -> r.rectY < -5 && abs r.rectX < 12) rs)
      assertBool "no two the same place" (length (nub [ (r.rectX, r.rectY) | r <- rs ]) == length rs)

  , "a Power's Enemy has its word below its dart, and the Outpost's pod its word below it too" ~: do
      let ns = overlayAt (16 / 9) 100 (hangarAt (16 / 9))
          s = menuScale HangarMenu (16 / 9)
          (hx, _) = placeUnit HangarMenu (16 / 9) (let r = hangarPowerRect P.Restore in (r.rectX, r.rectY))
      case textNamed "[heal]" ns of
        Nothing -> assertFailure "no [heal]"
        Just t -> do
          let darts = [ y | (x, y) <- flatDarts ns, abs (x - t.fBox.rectX) < 2 * s ]
          assertBool "a dart over the word" (any (> t.fBox.rectY) darts)
          assertBool "its place is the slot's" (abs (t.fBox.rectX - hx) < 1e-6)
  ]

-- Clear -------------------------------------------------------------------------

-- | What the HUD draws unscaled: the ship, the Charge bar and its label, the Streak line over it, the Stage line.
shipFootprint, chargeBar, chargeLabel, streakLine, stageLine :: Rect
shipFootprint = Rect 0.75 (-0.25) 8.5 3.3
chargeBar = Rect 0 (-12.18) 23.3 0.44
chargeLabel = Rect (-13.7) (-12.17) 3.2 1
streakLine = Rect 0 (-11.1) 10 1
stageLine = Rect 0 11.9 12 2.4

-- | What the HUD itself writes in a Break (not the menu's).
isHud :: String -> Bool
isHud t = t `elem` ["Charge", "Menu", "Stage 3"] || any (`isPrefixOf` t) ["Streak", "Bonus"]

clear :: Test
clear = TestLabel "clear" $ TestList
  [ name ~: sequence_
      [ do
          let fs = filter (not . isHud . (.fString)) (flatTexts (overlayAt asp 100 st))
              hud = [ship, chargeBar, chargeLabel, streakLine, stageLine]
              halfW = asp * hudViewHeight / 2
              touching = [ (a.fString, a.fBox, b.fString, b.fBox) | (i, a) <- zip [0 :: Int ..] fs, (j, b) <- zip [0 ..] fs, i < j, overlaps a.fBox b.fBox ]
              onHud = [ (t.fString, h) | h <- hud, t <- fs, t.fString /= menuHintText, overlaps h t.fBox ]
              outside = [ t.fString | t <- fs, let r = t.fBox, abs r.rectX + r.rectW / 2 > halfW + 1e-6 || abs r.rectY + r.rectH / 2 > hudViewHeight / 2 + 1e-6 ]
          assertBool (n <> ": no two texts touch: " <> show touching) (null touching)
          assertBool (n <> ": no text touches the ship, the Charge bar, the Streak line or the Stage line: " <> show onHud) (null onHud)
          assertBool (n <> ": inside the window: " <> show outside) (null outside)
      | (n, asp) <- sizes, let st = mk asp ]
  | (name, ship, mk) <-
      [ ("the Trader Outpost's texts keep clear of each other, the ship, the HUD and the window's edge at the four sizes", shipFootprint, \a -> breakAt a 100)
      , ("the Hangar's texts keep clear of each other, the ship, the HUD and the window's edge at the four sizes", Rect 0 0 2.4 2.4, hangarAt) ] ]

-- Blasts ------------------------------------------------------------------------

blasts :: Test
blasts = TestLabel "blasts" $ TestList
  [ "buying an item blasts its Enemy when the Shot arrives, and it is back 0.7 s later" ~: do
      let st0 = breakAt (16 / 9) 100
          st = typeWord "hull" st0
          arrive = 100 + st0.liveSettings.shotDuration
      case st.menuBlasts of
        [b] -> do
          b.mbWord @?= T.pack "hull"
          b.mbStart @?= arrive
          assertBool "not gone before it arrives" (not (blastedAt defaultSettings (arrive - 0.01) st.menuBlasts (T.pack "hull")))
          assertBool "gone as it arrives" (blastedAt defaultSettings arrive st.menuBlasts (T.pack "hull"))
          assertBool "gone 0.6 s on" (blastedAt defaultSettings (arrive + 0.6) st.menuBlasts (T.pack "hull"))
          assertBool "back 0.7 s on" (not (blastedAt defaultSettings (arrive + 0.7) st.menuBlasts (T.pack "hull")))
          assertBool "another word's Enemy stays" (not (blastedAt defaultSettings (arrive + 0.3) st.menuBlasts (T.pack "ward")))
        _ -> assertFailure "one blast"
      defaultSettings.explodeReturnTime @?= 0.7
      let slow = defaultSettings { explodeReturnTime = 2 }
      assertBool "the setting explodeReturnTime: still gone 1.5 s on" (blastedAt slow (arrive + 1.5) st.menuBlasts (T.pack "hull"))
      assertBool "and back 2 s on" (not (blastedAt slow (arrive + 2) st.menuBlasts (T.pack "hull")))
      length (step cfg { explodeReturnTime = 2 } testWords (Tick (arrive + 1)) st).menuBlasts @?= 1
      length (press (Tick (arrive + 1)) st).menuBlasts @?= 0

  , "the blast shows while the Enemy is gone, and the Enemy is drawn again, in its new state, when it returns" ~: do
      let st = typeWord "hull" (breakAt (16 / 9) 100)
          arrive = 100 + st.liveSettings.shotDuration
          plain = st { menuBlasts = [] }
      assertBool "differs while it explodes" (overlayAt (16 / 9) (arrive + 0.2) st /= overlayAt (16 / 9) (arrive + 0.2) plain)
      assertBool "the same once it is back" (overlayAt (16 / 9) (arrive + 0.8) st == overlayAt (16 / 9) (arrive + 0.8) plain)
      assertBool "its rank is the new one" ("Maximum Life 1/3" `elem` strings (overlayAt (16 / 9) (arrive + 0.8) st))

  , "the blast is dropped from the state once it is over" ~: do
      let st = typeWord "hull" (breakAt (16 / 9) 100)
          arrive = 100 + st.liveSettings.shotDuration
      length (press (Tick (arrive + 0.3)) st).menuBlasts @?= 1
      length (press (Tick (arrive + 0.8)) st).menuBlasts @?= 0

  , "a click buys and blasts the same way" ~: do
      let st0 = breakAt (16 / 9) 100
          r = cardRect Hull
          (px, py) = placeUnit BreakMenu (16 / 9) (r.rectX, r.rectY)
          st = press (Press (0.5 + px / (hudViewHeight * 16 / 9)) (0.5 - py / hudViewHeight)) st0
      map (.mbWord) st.menuBlasts @?= [T.pack "hull"]

  , "a word that buys nothing (next) blasts nothing" ~: do
      null (typeWord "next" (breakAt (16 / 9) 100)).menuBlasts @?= True
  ]

-- Floating ----------------------------------------------------------------------

floating :: Test
floating = TestLabel "floating" $ TestList
  [ "a sprite floats up to 6 pixels, slowly, and the Enemies' offsets are out of step" ~: do
      let ts = [ fromIntegral k * 0.05 | k <- [0 .. 400 :: Int] ] :: [Double]
          offs i = [ floatOffset defaultSettings t i | t <- ts ]
      assertBool "never more than 6 pixels" (all (\o -> abs o <= defaultSettings.floatPixels / 16 + 1e-9) (offs 0))
      assertBool "reaches nearly 6 pixels either way" (maximum (offs 0) > 0.95 * defaultSettings.floatPixels / 16 && minimum (offs 0) < -0.95 * defaultSettings.floatPixels / 16)
      assertBool "slow: under a pixel in a tenth of a second" (and [ abs (floatOffset defaultSettings (t + 0.1) 0 - floatOffset defaultSettings t 0) < 1 / 16 | t <- ts ])
      assertBool "out of step" (floatOffset defaultSettings 1.3 0 /= floatOffset defaultSettings 1.3 1)
      defaultSettings.floatPixels @?= 6
      let wide = defaultSettings { floatPixels = 12 }
      assertBool "the setting floatPixels: twice the reach" (maximum [ floatOffset wide t 0 | t <- ts ] > 1.9 * maximum [ floatOffset defaultSettings t 0 | t <- ts ])

  , "the sprites move on the screen over time, along the line to the ship" ~: do
      let st = breakAt (16 / 9) 100
          dartsAt t = flatDarts (overlayAt (16 / 9) t st)
      assertBool "the darts of the Hangar move" (flatDarts (overlayAt (16 / 9) 100 (hangarAt (16 / 9))) /= flatDarts (overlayAt (16 / 9) 102.5 (hangarAt (16 / 9))))
      assertBool "the Break has the same number of items drawn" (length (dartsAt 100) == length (dartsAt 102.5))
  ]

-- Words -------------------------------------------------------------------------

words' :: Test
words' = TestLabel "words" $ TestList
  [ "the words on a screen start with different characters (case counted): the Break's, the start page's and the Summary's" ~: do
      let firsts ws = map (T.take 1 . (.itemWord)) ws
      mapM_ (\ws -> length (nub (firsts ws)) @?= length ws) ([startItems True, summaryItems] :: [[MenuItem]])
      -- the Break's extra Power Enemies (heals, doubles) are told apart from hull and drag by the second letter
      length (nub (map (T.take 2 . (.itemWord)) breakItems)) @?= length breakItems
      -- the Hangar's Powers share a first letter with an Upgrade and are told apart by the second (as before)
      length (nub (map (T.take 2 . (.itemWord)) hangarItems)) @?= length hangarItems
      assertBool "the words are bare letters, the brackets are drawn" (all (not . ("[" `isPrefixOf`) . T.unpack . (.itemWord)) (breakItems <> hangarItems))
  ]
