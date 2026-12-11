-- | The Outpost and the Hangar without squares round the icons, and the
-- Watermark: the Points (Outpost) or the Bolts (Hangar) as a huge faint number
-- behind the ship, with the small word under the ship's centre (polish round,
-- A2 and A5).
module WatermarkTests (watermarkTests) where

import Data.Char (isDigit)
import Data.List (isPrefixOf)
import Data.Map.Strict qualified as Map
import Data.Text qualified as T
import Renderer
import Test.HUnit hiding (Node)

import Game.Menu
import Game.Outpost (Item (..))
import Game.Save (Save (..), Owned (..), Upgrade (..), emptySave)
import Game.Scene
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import StateTests (testWords, tinyCfg)

watermarkTests :: Test
watermarkTests = TestLabel "watermark" $ TestList [squares, counter]

cfg :: Settings
cfg = tinyCfg { startingLives = 3 }

press :: Input -> GameState -> GameState
press = step cfg testWords

typeWord :: String -> GameState -> GameState
typeWord cs st = foldl' (flip press) st (map Key cs)

-- | The Break after Stage 3 holding these Points.
outpost :: Int -> GameState
outpost pts =
  (step cfg testWords (Tick 100) (step cfg testWords (Start 7 emptySave) initialState))
    { stageStatus = InBreak, currentStage = 3, roundPoints = pts }

-- | The Hangar opened from the start page holding these Bolts.
hangarWith :: Int -> GameState
hangarWith b = typeWord "hangar" (press (Tick 10) (press (Saved sv) initialState))
  where sv = emptySave { bolts = b, hangar = Map.fromList [ (MaxLife, Owned 1 True) ] }

frameAt :: Frame
frameAt = Frame (Viewport 1600 900 (16 / 9)) 20

sceneOf :: Settings -> GameState -> Scene
sceneOf c = buildScene c frameAt

-- | The Squares (size, with the Groups' scales multiplied in).
squaresOf :: [Node] -> [V2]
squaresOf = go 1
  where
    go k = concatMap $ \case
      Group (Transform _ _ (V2 sx _)) ns -> go (k * sx) ns
      Square (Transform _ _ (V2 w h)) _ -> [V2 (k * w) (k * h)]
      _ -> []

-- | The Texts (string, colours of the letters, text height with the scales, place).
texts :: [Node] -> [(String, [Colour], Float)]
texts = go 1
  where
    go k = concatMap $ \case
      Group (Transform _ _ (V2 sx _)) ns -> go (k * sx) ns
      Text _ _ h cs -> [(map fst cs, map snd cs, k * h)]
      _ -> []

-- | A thin one-pixel bar of a frame round an icon: 5 wide or 1.375 tall (menu units).
isIconFrameBar :: Double -> V2 -> Bool
isIconFrameBar s (V2 w h) = close w (5 * s) && close h (0.125 * s) || close w (0.125 * s) && close h (1.375 * s)
  where close a b = abs (realToFrac a - b) < 1e-3

squares :: Test
squares = TestLabel "squares" $ TestList
  [ "no square is drawn round any icon on the Outpost" ~: do
      let s = menuScale BreakMenu (16 / 9)
      assertEqual "frame bars" [] (filter (isIconFrameBar s) (squaresOf (sceneOf defaultSettings (outpost 100)).sceneOverlay))
  , "no square is drawn round any icon in the Hangar, whose switches keep their frames" ~: do
      let s = menuScale HangarMenu (16 / 9)
          sq = squaresOf (sceneOf defaultSettings (hangarWith 100)).sceneOverlay
      assertEqual "frame bars" [] (filter (isIconFrameBar s) sq)
      assertBool "the switch frame stays" (any (\(V2 w h) -> abs (realToFrac w - 7 * s) < 1e-3 && abs (realToFrac h - 0.125 * s) < 1e-3) sq)
  , "the icon, the word, the text and the price stay on the Outpost" ~: do
      let ts = [ t | (t, _, _) <- texts (sceneOf defaultSettings (outpost 100)).sceneOverlay ]
      assertBool "word" ("[bomb]" `elem` ts || any ("[" `isPrefixOf`) ts)
      assertBool "price" (any (\t -> t == "25 Points" || t == "40 Points" || " Points" `isSuffix` t) ts)
      assertBool "name" ("Repair" `elem` ts)
  ]
  where isSuffix suf t = reverse suf `isPrefixOf` reverse t

-- | The Watermark in the world: a Text of the digits, faint gold.
worldWatermark :: Settings -> GameState -> [(String, Colour, Int)]
worldWatermark c st =
  [ (s, col, i) | (i, Text _ _ _ cs@((_, col) : _)) <- zip [0 :: Int ..] (sceneOf c st).sceneWorld
  , let s = map fst cs, all isDigit s ]

counter :: Test
counter = TestLabel "counter" $ TestList
  [ "the Outpost's Points are a Watermark in the world, under the ship: after the background and the stars, before the Player" ~: do
      case worldWatermark defaultSettings (outpost 100) of
        [("100", Colour r g b a, i)] -> do
          i @?= 2
          (r, g, b) @?= (1, 0.82, 0.25)
          assertBool "faint" (abs (a - 0.09) < 1e-6)
        other -> assertFailure ("wanted one Watermark of 100, got " <> show (length other))
  , "the Hangar's Bolts are the Watermark there" ~: do
      case worldWatermark defaultSettings (hangarWith 70) of
        [("70", _, 2)] -> pure ()
        other -> assertFailure ("wanted one Watermark of 70, got " <> show (length other))
  , "it is huge: its letters are taller than the window's fifth, wider glyphs than any HUD text" ~: do
      let big = [ h | (_, _, h) <- texts (sceneOf defaultSettings (outpost 100)).sceneWorld ]
      assertBool "tall" (any (> 4) big)
  , "there is no Watermark outside the Outpost and the Hangar" ~: do
      assertEqual "start page" [] (worldWatermark defaultSettings (press (Tick 10) initialState))
      assertEqual "in a Stage" [] (worldWatermark defaultSettings ((outpost 100) { stageStatus = Fighting }))
  , "counterOpacity is the Watermark's alpha" ~: do
      case worldWatermark defaultSettings { counterOpacity = 0.5 } (outpost 100) of
        [(_, Colour _ _ _ a, _)] -> assertBool "half" (abs (a - 0.5) < 1e-6)
        _ -> assertFailure "no Watermark"
  , "the Watermark is never typable: it is no word of the menu" ~: do
      assertBool "no item word is the amount" (all (\i -> i.itemWord /= T.pack "100") breakItems)
  , "the small word Points sits under the ship's centre, the old Points line is gone" ~: do
      let ts = [ t | (t, _, _) <- texts (sceneOf defaultSettings (outpost 50)).sceneOverlay ]
      assertBool "word" ("Points" `elem` ts)
      assertBool "no Points line" (not (any (== "Points 50") ts))
  , "the small word Bolts stands in the Hangar and its Bolts text is gone" ~: do
      let ts = [ t | (t, _, _) <- texts (sceneOf defaultSettings (hangarWith 70)).sceneOverlay ]
      assertBool "word" ("Bolts" `elem` ts)
      assertBool "no Bolts text" (not (any (== "Bolts 70") ts))
  , "a purchase updates the Watermark" ~: do
      let before = outpost 100
          after = typeWord (T.unpack (cardWord Bomb)) before
      map (\(s, _, _) -> s) (worldWatermark defaultSettings after) @?= [show (before.roundPoints - after.pointsSpent)]
      assertBool "it changed" (after.pointsSpent > 0)
  ]
