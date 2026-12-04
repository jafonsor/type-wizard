module SceneTests (sceneTests, lifeMarks) where

import Data.List (partition)
import Data.Maybe (fromMaybe)
import Data.Text qualified as T
import Renderer
import Renderer.Internal (glyphAspect, spriteDirections, spritePixels)
import Test.HUnit hiding (Node)

import Game.Layout (dartScale, fieldPixel, glyphAdvance, hudTextHeight, hudViewHeight, menuGap, spriteSize, stageBlockWidth, starBigSize, starCell, starSize, wordPlatePadX, wordPlatePadY, wordTextSize)
import Game.Save (Save, emptySave)
import Game.Save qualified as Sv
import Game.Scene
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import ScoringTests (scoredRound)
import StateTests (runTicks, testWords, tinyCfg)
import TypingTests (enemyAt, keys, roundWith)

frame :: Frame
frame = Frame (Viewport 1600 900 (16 / 9)) 12.5

-- | A Round with Enemies of Stages 1 and 4, which have the first two colours.
stateWithTwoStages :: GameState
stateWithTwoStages = st { enemies = [ e { enemyStage = if even e.enemyId then 1 else 4 } | e <- st.enemies ] }
  where st = runTicks tinyCfg testWords 5 0.05 700

sceneOf :: Settings -> GameState -> Scene
sceneOf cfg = buildScene cfg frame

-- | The state after a Tick at this time.
ticked :: Double -> GameState -> GameState
ticked t = step tinyCfg testWords (Tick t)

-- | The direction (0 to 63) of the Player's hull at a frame time.
shipAt :: GameState -> Double -> Int
shipAt st t = case (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) t) st).sceneWorld of
  _ : _ : Group _ (hull : _) : _ | Just (_, _, _, d, _) <- spriteAt hull -> d
  _ -> error "no Player"

-- Query helpers ---------------------------------------------------------------

-- | The Enemy part of the world (Draw Order): after the background, the stars,
-- the Player and the meter group come all Enemy darts (as many as there are
-- Words), then each Word as a backing plate and its Text.
enemySquares :: Scene -> [Node]
enemySquares sc = take (length (wordTexts sc)) (drop 4 sc.sceneWorld)

-- | The Words' Text nodes, in draw order (farthest Enemy first).
wordTexts :: Scene -> [Node]
wordTexts sc = [ n | n@(Text {}) <- sc.sceneWorld ]

-- | The Words as (plate, Text) pairs, in draw order.
wordPairs :: Scene -> [(Node, Node)]
wordPairs sc = go (drop (4 + length (wordTexts sc)) sc.sceneWorld)
  where
    go (a@(Square {}) : b@(Text {}) : rest) = (a, b) : go rest
    go _ = []

-- | The Word's text of a Text node.
wordStr :: Node -> String
wordStr n = maybe "" (\(_, _, _, s, _) -> s) (textOf n)

-- | A Sprite's place, size, shape, direction and colour.
spriteAt :: Node -> Maybe (V2, V2, Shape, Int, Colour)
spriteAt (Sprite (Transform p _ sz) sh d c) = Just (p, sz, sh, d, c)
spriteAt _ = Nothing

squareAt :: Node -> Maybe (V2, V2, Colour)
squareAt (Square (Transform p _ sz) c) = Just (p, sz, c)
squareAt _ = Nothing

textOf :: Node -> Maybe (V2, Anchor, Float, String, [Colour])
textOf (Text (Transform p _ _) a h cs) = Just (p, a, h, map fst cs, map snd cs)
textOf _ = Nothing

sceneTests :: Test
sceneTests = TestLabel "scene" $ TestList
  [ "the background is the first world node, a square in the background colour covering the view" ~:
      case sceneOf defaultSettings stateWithTwoStages of
        Scene _ (bg : _) _ -> case squareAt bg of
          Just (V2 0 0, V2 w h, c) -> do
            c @?= hexColour defaultSettings.backgroundColour
            assertBool "covers the view width" (w >= 20 * 16 / 9)
            assertBool "covers the view height" (h >= 20)
          other -> assertFailure ("not a centred square: " <> show other)
        _ -> assertFailure "no world"

  , "the stars come second, one layer: a Group of small Squares in the star colour, 2 or 4 game pixels" ~:
      case (sceneOf defaultSettings stateWithTwoStages).sceneWorld of
        _ : Group _ stars : _ -> do
          assertBool "there are stars" (length stars > 20)
          sequence_
            [ do
                assertBool "small, square, 2 or 4 pixels" (w == h && w `elem` [realToFrac starSize, realToFrac starBigSize])
                (r, g, b) @?= (r0, g0, b0)
                assertBool "dimmer than full, never invisible" (a >= 0.45 && a <= 1)
            | Just (_, V2 w h, Colour r g b a) <- map squareAt stars
            , let Colour r0 g0 b0 _ = hexColour defaultSettings.starColour ]
          assertBool "all of them are Squares" (all (maybe False (const True) . squareAt) stars)
        other -> assertFailure ("second node is not the stars: " <> show (take 2 other))

  , "the stars are sparse and cover the whole view, whatever its size" ~: do
      let count :: Settings -> Double -> Int
          count cfg asp = case (buildScene cfg (Frame (Viewport 1600 (1600 / realToFrac asp) (realToFrac asp)) 12.5) stateWithTwoStages).sceneWorld of
            _ : Group _ stars : _ -> length stars
            _ -> 0
          area cfg asp = realToFrac cfg.worldHeight * realToFrac cfg.worldHeight * asp :: Double
          perUnit cfg asp = fromIntegral (count cfg asp) / area cfg asp
      -- one star per cell of starCell, a margin of a cell round the view
      assertBool "about one star per cell" (all (\(cfg, asp) -> perUnit cfg asp < 2 / (starCell * starCell) && perUnit cfg asp > 0.5 / (starCell * starCell))
        [(defaultSettings, 16 / 9), (defaultSettings { worldHeight = 70 }, 16 / 9), (defaultSettings, 1)])

  , "the stars are fixed in the world: the same star is at the same place whatever the Camera shows, and none moves with time" ~: do
      let starsAt t st = case (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) t) st).sceneWorld of
            _ : Group _ stars : _ -> [ p | Square (Transform p _ _) _ <- stars ]
            _ -> []
          shifted = stateWithTwoStages { camera = (stateWithTwoStages.camera) { caStart = 0, caFrom = Vec2 5 0, caTarget = Vec2 5 0 } }
          here = starsAt 12.5 stateWithTwoStages
          there = starsAt 12.5 shifted
      starsAt 12.5 stateWithTwoStages @?= starsAt 99 stateWithTwoStages
      assertBool "the views overlap" (length (filter (`elem` here) there) > length here `div` 2)
      assertBool "the Camera shows other stars at the edge" (here /= there)

  , "the Player is a white hull with a blue engine over it, each one image 2.25 units wide, at the centre, drawn third" ~:
      case (sceneOf defaultSettings stateWithTwoStages).sceneWorld of
        _ : _ : Group (Transform pos _ _) [hull, engine] : _ -> do
          pos @?= V2 0 0
          fmap (\(p, sz, sh, _, c) -> (p, sz, sh, c)) (spriteAt hull) @?= Just (V2 0 0, V2 2.25 2.25, ShipHull, hexColour "#f5f5f5")
          fmap (\(p, sz, sh, _, c) -> (p, sz, sh, c)) (spriteAt engine) @?= Just (V2 0 0, V2 2.25 2.25, ShipEngine, hexColour "#4aa3ff")
          fmap (\(_, _, _, d, _) -> d) (spriteAt hull) @?= fmap (\(_, _, _, d, _) -> d) (spriteAt engine)
        _ -> assertFailure "no Player"

  , "the ship eases round to face a newly Focused Enemy: quadratic ease-out over 0.3 s, in 64 directions" ~: do
      let focused = ticked 10 (keys "c" (ticked 10 (roundWith [enemyAt 0 (6, 0) "cats"])))
      map (shipAt focused) [10, 10.15, 10.3, 11] @?= [16, 4, 0, 0]
      -- eased: three quarters of the 90 degrees by half the time
      map (shipAt focused) [9] @?= [16]

  , "the ship turns the shorter way round" ~: do
      let below = ticked 10 (keys "c" (ticked 10 (roundWith [enemyAt 0 (6, -6) "cats"])))
          behind = ticked 10 (keys "c" (ticked 10 (roundWith [enemyAt 0 (-6, 1) "cats"])))
      map (shipAt below) [10, 10.15, 10.3] @?= [16, 62, 56]
      map (shipAt behind) [10, 10.15, 10.3] @?= [16, 27, 30]

  , "the ship keeps its heading when Focus ends, and does not turn without a Focus" ~: do
      let focused = ticked 10 (keys "c" (ticked 10 (roundWith [enemyAt 0 (6, 0) "cats"])))
          tabbed = ticked 12 (step tinyCfg testWords Tab focused)
      map (shipAt tabbed) [12, 12.3, 20] @?= [0, 0, 0]
      map (shipAt (ticked 12 (roundWith [enemyAt 0 (6, 0) "cats"]))) [12, 12.3, 20] @?= [16, 16, 16]

  , "a turn begun in the middle of another goes on from where the ship is" ~: do
      let first = ticked 10 (keys "c" (ticked 10 (roundWith [enemyAt 0 (6, 0) "cats", enemyAt 1 (0, 9) "dust"])))
          second = ticked 10.15 (keys "d" (step tinyCfg testWords Tab (ticked 10.15 first)))
      shipAt first 10.15 @?= 4
      shipAt second 10.15 @?= 4
      assertBool "then on toward the other Enemy, up" (shipAt second 10.3 > 4 && shipAt second 10.45 == 16)

  , "the images are 36 game pixels, the size the renderer's JS makes, in 64 directions" ~: do
      realToFrac spriteSize @?= fromIntegral spritePixels * (1 / 16 :: Float)
      spriteDirections @?= 64

  , "the Player faces up at the start of a Round" ~:
      case (sceneOf defaultSettings stateWithTwoStages).sceneWorld of
        _ : _ : Group _ [hull, _] : _ -> fmap (\(_, _, _, d, _) -> d) (spriteAt hull) @?= Just 16
        _ -> assertFailure "no Player"

  , "the Camera is fixed on the Player at the settings' world height" ~: do
      (sceneOf defaultSettings stateWithTwoStages).sceneCamera @?= Camera (V2 0 0) 35 26
      (sceneOf defaultSettings { worldHeight = 30 } stateWithTwoStages).sceneCamera @?= Camera (V2 0 0) 30 26

  , "there is one Square, one plate and one Text per Enemy" ~: do
      let sc = sceneOf defaultSettings stateWithTwoStages
      let n = length stateWithTwoStages.enemies
      length (enemySquares sc) @?= n
      length (wordTexts sc) @?= n
      length (wordPairs sc) @?= n
      length sc.sceneWorld @?= 4 + 3 * n
      assertBool "Enemies of two Stages" (length (filter ((== 4) . (.enemyStage)) stateWithTwoStages.enemies) > 0)

  , "an Enemy is a dart at its position in its Stage's colour, pointing at the Player in one of 64 directions" ~:
      sequence_
        [ do
            (p, sz, sh, d, c) <- maybe (assertFailure "not a sprite" >> undefined) pure (spriteAt sq)
            p @?= V2 (realToFrac e.enemyPos.vx) (realToFrac e.enemyPos.vy)
            sz @?= V2 2.25 2.25
            sh @?= Dart
            d @?= directionOf (atan2 (negate e.enemyPos.vy) (negate e.enemyPos.vx))
            c @?= hexColour (if e.enemyStage == 1 then defaultSettings.stage1Colour else defaultSettings.stage2Colour)
        | (e, sq) <- zip stateWithTwoStages.enemies (enemySquares (sceneOf defaultSettings stateWithTwoStages)) ]

  , "the Stage colours follow the settings" ~: do
      let cfg = defaultSettings { stage1Colour = "#010203", stage2Colour = "#a0b0c0" }
          st = stateWithTwoStages { liveSettings = cfg }
          colours = [ c | sq <- enemySquares (sceneOf cfg st), Just (_, _, _, _, c) <- [spriteAt sq] ]
      assertBool "Stage 1 colour present" (hexColour "#010203" `elem` colours)
      assertBool "Stage 2 colour present" (hexColour "#a0b0c0" `elem` colours)
      assertBool "default colours gone" (hexColour defaultSettings.stage1Colour `notElem` colours)

  , "the six Stage colours each cover three Stages, in order" ~: do
      let cfg = defaultSettings
          six = map hexColour [cfg.stage1Colour, cfg.stage2Colour, cfg.stage3Colour, cfg.stage4Colour, cfg.stage5Colour, cfg.stage6Colour]
      map (stageColour cfg) [1 .. 18] @?= concatMap (replicate 3) six
      assertBool "they differ" (length (foldr (\c acc -> if c `elem` acc then acc else c : acc) [] six) == 6)

  , "a number outside 1 to 18 takes the colour of the nearest Stage" ~:
      map (stageColour defaultSettings) [-3, 0, 19, 100] @?= map (stageColour defaultSettings) [1, 1, 18, 18]

  , "the Word is centred, 1.3 below the Enemy centre, 1 high (16 field pixels), in the default letter colour" ~: do
      let sc = sceneOf defaultSettings stateWithTwoStages
          expected = [ (T.unpack e.enemyWord, realToFrac e.enemyPos.vx, realToFrac e.enemyPos.vy - 1.3 :: Float) | e <- stateWithTwoStages.enemies ]
          got = [ (str, x, y) | tx <- wordTexts sc, Just (V2 x y, _, _, str, _) <- [textOf tx] ]
      sortOn' got @?= sortOn' expected
      sequence_
        [ do
            anchor @?= AnchorCentre
            h @?= 1
            cols @?= replicate (length str) (hexColour defaultSettings.letterDefaultColour)
        | tx <- wordTexts sc, Just (_, anchor, h, str, cols) <- [textOf tx] ]

  , "Enemy darts are drawn after the Player (on top of it) and in spawn order" ~:
      [ p | sq <- enemySquares (sceneOf defaultSettings stateWithTwoStages), Just (p, _, _, _, _) <- [spriteAt sq] ]
        @?= [ V2 (realToFrac e.enemyPos.vx) (realToFrac e.enemyPos.vy) | e <- stateWithTwoStages.enemies ]

  , "Draw Order: all Enemy darts, then all Words (plate then Text), in that order in the world" ~: do
      let st = roundWith [enemyAt 0 (6, 0) "cats", enemyAt 1 (0, 9) "dust", enemyAt 2 (3, 3) "ring"]
          kinds = kindsOf (drop 4 (sceneOf defaultSettings st).sceneWorld)
      kinds @?= replicate 3 'S' <> concat (replicate 3 "PT")

  , "Draw Order: Words go farthest from the Player first, nearest last" ~: do
      let st = roundWith [enemyAt 0 (6, 0) "cats", enemyAt 1 (0, 9) "dust", enemyAt 2 (3, 3) "ring", enemyAt 3 (-7, 0) "moon"]
      -- distances 6, 9, 4.24, 7
      map wordStr (wordTexts (sceneOf defaultSettings st)) @?= ["dust", "moon", "cats", "ring"]

  , "Draw Order: ties on the distance go to the lower Enemy id first (so the higher id is on top)" ~: do
      let st = roundWith [enemyAt 0 (5, 0) "cats", enemyAt 1 (0, 5) "dust", enemyAt 2 (-5, 0) "ring"]
      map wordStr (wordTexts (sceneOf defaultSettings st)) @?= ["cats", "dust", "ring"]
      let st' = roundWith [enemyAt 2 (5, 0) "cats", enemyAt 0 (0, 5) "dust", enemyAt 1 (-5, 0) "ring"]
      map wordStr (wordTexts (sceneOf defaultSettings st')) @?= ["dust", "ring", "cats"]

  , "Draw Order: the order is read from the Enemies' positions each frame, not from spawn order" ~: do
      let near = roundWith [enemyAt 0 (2, 0) "cats", enemyAt 1 (8, 0) "dust"]
          far = roundWith [enemyAt 0 (8, 0) "cats", enemyAt 1 (2, 0) "dust"]
      map wordStr (wordTexts (sceneOf defaultSettings near)) @?= ["dust", "cats"]
      map wordStr (wordTexts (sceneOf defaultSettings far)) @?= ["cats", "dust"]

  , "a backing plate precedes each Word: background colour at half opacity, sized to the text, centred on it" ~: do
      let st = roundWith [enemyAt 0 (6, 0) "cats", enemyAt 1 (0, 9) "ox"]
          sc = sceneOf defaultSettings st
          bgc = hexColour defaultSettings.backgroundColour
      length (wordPairs sc) @?= 2
      sequence_
        [ do
            Just (pp, V2 w h, c) <- pure (squareAt plate)
            Just (tp, _, _, str, _) <- pure (textOf tx)
            c @?= withAlpha 0.5 bgc
            pp @?= tp
            w @?= realToFrac (0.5 * fromIntegral (length str) + 2 * wordPlatePadX)
            h @?= realToFrac (1 + 2 * wordPlatePadY)
        | (plate, tx) <- wordPairs sc ]
      assertBool "the padding is small and positive"
        (all (\p -> p > 0 && p <= 0.3) [wordPlatePadX, wordPlatePadY])
      -- the plate is wider than the glyph run and as tall as the cap height
      case wordPairs sc of
        (plate, _) : _ | Just (_, V2 w _, _) <- squareAt plate -> assertBool "wider than 4 letters" (w > 0.5 * 2)
        _ -> assertFailure "no plate"

  , "a plate never covers its own Enemy's dart" ~: do
      let st = roundWith [enemyAt 0 (6, 0) "cats", enemyAt 1 (0, 9) "ox"]
          sc = sceneOf defaultSettings st
      sequence_
        [ do
            Just (V2 _ y, V2 _ h, _) <- pure (squareAt plate)
            let squareBottom = realToFrac e.enemyPos.vy - realToFrac dartScale
            assertBool ("the plate of " <> T.unpack e.enemyWord <> " reaches into its dart")
              (y + h / 2 <= squareBottom + 1e-5)
        | e <- st.enemies
        , (plate, tx) <- wordPairs sc
        , Just (_, _, _, str, _) <- [textOf tx]
        , str == T.unpack e.enemyWord ]
      length (wordPairs sc) @?= 2

  , "a field letter is 0.5 wide and 1 tall: the bitmap font's 8 by 16 field game pixels of 1/16 unit" ~: do
      realToFrac glyphAdvance @?= glyphAspect
      (glyphAdvance, fieldPixel) @?= (0.5, 1 / 16)
      (glyphAdvance / fieldPixel, 1 / fieldPixel) @?= (8, 16)

  , "the size Spawning, Visible Words and the Camera use is the drawn text's: advance times height times letters, by the height" ~:
      sequence_
        [ do
            let (tw, th) = wordTextSize (length str)
            realToFrac (glyphAspect * h * fromIntegral (length str)) @?= tw
            realToFrac h @?= th
        | tx <- wordTexts (sceneOf defaultSettings stateWithTwoStages), Just (_, _, h, str, _) <- [textOf tx] ]

  , "the HUD has the pixel of a 26-unit view whatever the view setting: 416 game pixels tall, text of 16" ~: do
      let overlayHeight s = (sceneOf s stateWithTwoStages).sceneCamera.cameraOverlayHeight
      map overlayHeight [defaultSettings, defaultSettings { worldHeight = 20 }, defaultSettings { worldHeight = 80 }] @?= [26, 26, 26]
      hudViewHeight / fieldPixel @?= 416
      hudTextHeight / fieldPixel @?= 16
      (sceneOf defaultSettings { worldHeight = 20 } stateWithTwoStages).sceneOverlay
        @?= (sceneOf defaultSettings { worldHeight = 80 } stateWithTwoStages).sceneOverlay

  , "the field shows 35 units from top to bottom by default" ~:
      (sceneOf defaultSettings stateWithTwoStages).sceneCamera.cameraWorldHeight @?= 35

  , "the plate's glyph advance is the renderer's" ~:
      realToFrac glyphAdvance @?= glyphAspect

  , "the plate follows the background colour setting" ~: do
      let cfg = defaultSettings { backgroundColour = "#102030" }
          st = (roundWith [enemyAt 0 (6, 0) "cats"]) { liveSettings = cfg }
      [ c | (plate, _) <- wordPairs (sceneOf cfg st), Just (_, _, c) <- [squareAt plate] ] @?= [withAlpha 0.5 (hexColour "#102030")]

  , "the plate's alpha is the wordPlateOpacity setting; its size, place and the Draw Order do not change" ~: do
      let st = keys "cax" fourLetters
          at' o = sceneOf defaultSettings { wordPlateOpacity = o } st
          plates sc = [ q | (plate, _) <- wordPairs sc, Just q <- [squareAt plate] ]
          shape sc = [ (p, sz) | (p, sz, _) <- plates sc ]
      sequence_
        [ do
            [ c | (_, _, c) <- plates (at' o) ] @?= replicate 2 (withAlpha (realToFrac o) (hexColour defaultSettings.backgroundColour))
            shape (at' o) @?= shape (at' 0.5)
            kindsOf (drop 4 (at' o).sceneWorld) @?= kindsOf (drop 4 (at' 0.5).sceneWorld)
        | o <- [0, 0.2, 1] ]

  , "the letters stay fully opaque whatever the plate opacity: default, typed and Lock colours" ~: do
      let st = keys "cax" fourLetters
      sequence_
        [ do
            let cfg = defaultSettings { wordPlateOpacity = o }
            focusColoursWith cfg st 0 @?= [typed, typed, lock, deflt]
            focusColoursWith cfg st 1 @?= replicate 4 deflt
            [ a | t <- wordTexts (sceneOf cfg st), Just (_, _, _, _, cs) <- [textOf t], Colour _ _ _ a <- cs ] @?= replicate 8 1
        | o <- [0, 0.5, 1] ]

  , "Draw Order: kill animations come after every Word, so a plate never hides a flying sign" ~: do
      let st = keys "cats" (roundWith [enemyAt 0 (6, 0) "cats", enemyAt 1 (0, 9) "dust"])
          sc = (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) (fromMaybe 0 st.lastTime)) st)
          kinds = kindsOf (drop 4 sc.sceneWorld)
      assertBool "a kill animation is on show" (not (null st.killAnims))
      -- one Enemy left: S, then PT, then the kill nodes (squares/triangle/groups)
      take 3 kinds @?= "SPT"
      assertBool "kill nodes follow" (length kinds > 3)

  , "an empty field draws only the background, stars, Player and the meter group" ~:
      length (sceneOf defaultSettings (roundWith [])).sceneWorld @?= 4

  , "the scene is a fresh value for each frame (same state, any frame)" ~:
      buildScene defaultSettings frame stateWithTwoStages
        @?= buildScene defaultSettings frame { time = 99 } stateWithTwoStages

  , "letters: the first k of the Focused Word are typed-coloured, the rest default" ~:
      assertEqual "colours" [typed, typed, deflt, deflt] (focusColours (keys "ca" fourLetters) 0)

  , "letters: when Locked the expected letter is Lock-coloured, earlier ones typed, later default" ~:
      assertEqual "colours" [typed, typed, lock, deflt] (focusColours (keys "cax" fourLetters) 0)

  , "letters: a Locked Word at k = 1 shows letter 2 in the Lock colour" ~:
      assertEqual "colours" [typed, lock, deflt, deflt] (focusColours (keys "cx" fourLetters) 0)

  , "letters: only the Focused Enemy shows typed or Lock colours; others stay default" ~:
      assertEqual "colours" [deflt, deflt, deflt, deflt] (focusColours (keys "cax" fourLetters) 1)

  , "letters: with no Focus every letter is default; after Tab they return to default" ~: do
      assertEqual "idle" [deflt, deflt, deflt, deflt] (focusColours fourLetters 0)
      assertEqual "tab" [deflt, deflt, deflt, deflt] (focusColours (step tinyCfg testWords Tab (keys "cax" fourLetters)) 0)

  , "letters: the three colours come from the settings and differ" ~: do
      let cfg = defaultSettings { letterDefaultColour = "#010101", letterTypedColour = "#020202", letterLockColour = "#030303" }
          st = (keys "cax" fourLetters) { liveSettings = cfg }
          cols = focusColoursWith cfg st 0
      cols @?= map hexColour ["#020202", "#020202", "#030303", "#010101"]
      assertBool "the defaults differ" (deflt /= typed && typed /= lock && deflt /= lock)

  , "a Killed Enemy is no longer drawn" ~: do
      let st = keys "cats" fourLetters
      length (wordTexts (sceneOf defaultSettings st)) @?= 1
      length (enemySquares (sceneOf defaultSettings st)) @?= 1

  , "the meter group follows the Player: ten dim 5-pixel squares, 2 pixels apart, centred 1.6 above its centre" ~:
      case meterOf (scoredRound tinyCfg emptySave []) of
        Just (Group (Transform p _ _) kids) -> do
          p @?= V2 0 0
          let tracks = take 10 [ (q, sz, c) | k <- kids, Just (q, sz, c) <- [squareAt k] ]
          assertBool "centred 0.4375 apart" (and (zipWith (\(V2 x y, _, _) i -> abs (x - (fromIntegral i - 4.5) * 0.4375) < 1e-5 && y == 1.6) tracks [0 :: Int ..]))
          assertBool "all 0.3125 and dim" (all (\(_, sz, c) -> sz == V2 0.3125 0.3125 && c == hexColour "#2a3140") tracks)
        other -> assertFailure ("no meter group: " <> show other)

  , "Streak 0: nothing lit, and no \"+N\" label" ~: do
      litCount (scoredRound tinyCfg emptySave []) @?= 0
      meterLabel (scoredRound tinyCfg emptySave []) @?= Nothing

  , "the squares lit are ten times (Streak mod group) / group, from the left" ~: do
      litCount (scoredRound tinyCfg (carried 4) []) @?= 4
      assertBool "the first four places" (and (zipWith (\(V2 x y, _) i -> abs (x - (fromIntegral i - 4.5) * 0.4375) < 1e-5 && y == 1.6) (litSquares (scoredRound tinyCfg (carried 4) [])) [0 :: Int ..]))
      litCount (scoredRound tinyCfg (carried 5) []) @?= 5
      litCount (scoredRound tinyCfg (carried 29) []) @?= 9

  , "whatever the group size, ten squares show the share filled" ~: do
      let cfg g = tinyCfg { streakGroupSize = g }
      litCount (scoredRound (cfg 4) (carried 3) []) @?= 8 -- 3/4 of ten squares: 7 whole and half of the eighth
      litCount (scoredRound (cfg 4) (carried 4) []) @?= 0
      litCount (scoredRound (cfg 20) (carried 10) []) @?= 5
      litCount (scoredRound (cfg 20) (carried 19) []) @?= 10
      length (meterTracks (scoredRound (cfg 4) emptySave [])) @?= 10
      length (meterTracks (scoredRound (cfg 20) emptySave [])) @?= 10

  , "a share that is not whole squares lights the last one part of the way from its left edge" ~: do
      case litSquares (scoredRound tinyCfg { streakGroupSize = 4 } (carried 3) []) of
        sqs@(_ : _) -> do
          length sqs @?= 8
          let (V2 x y, V2 w h) = last sqs
          (w, h) @?= (0.15625, 0.3125)
          assertBool "left aligned in the eighth square (its left edge is 0.9375)" (abs (x - 1.015625) < 1e-4)
          y @?= 1.6
        [] -> assertFailure "nothing lit"

  , "the lit squares are in the Shot colour of the Streak" ~: do
      meterFillColour (scoredRound tinyCfg (carried 5) []) @?= Just (hexColour "#4aa3ff")
      meterFillColour (scoredRound tinyCfg (carried 55) []) @?= Just (shotColour defaultSettings 55)
      meterFillColour (scoredRound tinyCfg (carried 55) []) /= meterFillColour (scoredRound tinyCfg (carried 5) []) @? "the colour moves along the ramp"

  , "the \"+N\" label is hidden at Bonus 0 and shown from Bonus 1, right of the squares" ~: do
      meterLabel (scoredRound tinyCfg (carried 9) []) @?= Nothing
      case meterLabel (scoredRound tinyCfg (carried 10) []) of
        Just (V2 x y, anchor, str) -> do
          assertBool "right of the ten squares (they end at 2.125)" (x > 2.125)
          y @?= 1.6
          anchor @?= AnchorLeft
          str @?= "+1"
        Nothing -> assertFailure "no label at Bonus 1"
      fmap (\(_, _, str) -> str) (meterLabel (scoredRound tinyCfg (carried 34) [])) @?= Just "+3"

  , "a Typo hides the label and empties the meter" ~: do
      let st = keys "cx" (scoredRound tinyCfg (carried 34) [enemyAt 0 (6, 0) "cat"])
      meterLabel st @?= Nothing
      litCount st @?= 0

  , "the HUD: top-left \"Points\" above a large number, top-centre the Stage line, bottom-centre \"Streak N\"" ~: do
      let st = (scoredRound tinyCfg emptySave { Sv.bolts = 321, Sv.streak = 12 } []) { roundPoints = 8 }
          sc = sceneOf defaultSettings st
          hud = [ (p, a, h, str) | n <- sc.sceneOverlay, Just (p, a, h, str, _) <- [textOf n] ]
      map (\(_, _, _, str) -> str) hud @?= ["Points", "8", "Stage 1", "Charge", "Streak 12", "321", "Menu"]
      case hud of
        [(V2 x1 y1, a1, h1, _), (V2 x2 y2, a2, h2, _), (V2 x3 y3, a3, _, _), _, (V2 x4 y4, a4, _, _), (V2 x5 y5, a5, h5, _), _] -> do
          (a1, a2, a3, a4) @?= (AnchorLeft, AnchorLeft, AnchorCentre, AnchorCentre)
          (x1, x2) @?= (-halfW + 0.6, -halfW + 0.6)
          assertBool "top-left, the label above the number" (y1 > y2 && y2 > 0 && y1 < halfH)
          h1 @?= 1
          h2 @?= 2
          (x3, x4) @?= (0, 0)
          assertBool "the Stage line is at the top, level with the label" (y3 == y1)
          assertBool "bottom-centre" (y4 < 0 && y4 > -halfH)
          -- the saved Bolts of the Round's start, under the Points, left-aligned with them
          (a5, h5, x5 > x2, y5 < y2 && y5 > 0) @?= (AnchorLeft, 1, True, True)
        _ -> assertFailure "seven HUD lines expected"

  , "the Points are large only while they fit: 7 digits are drawn at the HUD's height in the narrowest window" ~: do
      let pointsHeight asp n =
            [ h | nd <- (buildScene defaultSettings (Frame (Viewport 800 (800 / asp) asp) 12.5)
                          ((scoredRound tinyCfg emptySave []) { roundPoints = n })).sceneOverlay
                , Just (_, _, h, str, _) <- [textOf nd], str == show n ]
      pointsHeight (16 / 9) 1234567 @?= [2]
      pointsHeight 0.5 12 @?= [2]
      pointsHeight 0.5 1234567 @?= [1]

  , "the HUD text uses the letter default colour, the Stage line the Stage's colour" ~:
      sequence_ [ cs @?= replicate (length str) (if take 5 str == "Stage" then stageColour defaultSettings 1 else hexColour defaultSettings.letterDefaultColour)
                | n <- (sceneOf defaultSettings (scoredRound tinyCfg emptySave [])).sceneOverlay, Just (_, _, _, str, cs) <- [textOf n] ]

  , "the Stage line shows the Round's Stage in that Stage's colour" ~: do
      let st = (scoredRound tinyCfg emptySave []) { currentStage = 7 }
      case [ (str, cs) | n <- (sceneOf defaultSettings st).sceneOverlay, Just (_, _, _, str, cs) <- [textOf n], take 5 str == "Stage" ] of
        [(str, cs)] -> do
          str @?= "Stage 7"
          cs @?= replicate 7 (stageColour defaultSettings 7)
        other -> assertFailure ("one Stage line expected: " <> show other)

  , "Stage progress: three segments under the Stage line, lit up to the Wave reached" ~: do
      let atClock stage clock = (scoredRound tinyCfg emptySave []) { currentStage = stage, stageClock = clock }
          lens = 35 -- Stage 1's length at the defaults, with three Waves of 9 s and breathers of 4 s
          -- tinyCfg has days-long Stages, so the defaults give the clock
          cfg = defaultSettings
          lit stg clock = [ c == stageColour defaultSettings stg | (_, _, c) <- progressSegments cfg ((atClock stg clock) { liveSettings = cfg }) ]
      length (progressSegments cfg (atClock 1 0)) @?= 3
      lit 1 0 @?= [True, False, False]
      lit 1 (lens / 2) @?= [True, True, False]
      lit 1 (lens - 1) @?= [True, True, True]
      lit 1 (lens + 5) @?= [True, True, True]
      lit 12 0 @?= [True, False, False]
      -- the segments are the Stage line's width, centred, side by side
      case progressSegments cfg (atClock 1 0) of
        [(V2 x1 y1, V2 w1 h1, _), (V2 x2 y2, _, _), (V2 x3 y3, _, _)] -> do
          (x2, y1 == y2, y2 == y3) @?= (0, True, True)
          x1 @?= negate x3
          assertBool "the three together are as wide as \"Stage 18\"" (abs (x3 + w1 / 2 - 2) < 1e-4)
          h1 @?= 0.25
        other -> assertFailure ("three segments expected: " <> show other)

  , "a lit segment keeps the Stage's colour as the Stages change (Stage 4 is not Stage 1's)" ~: do
      let seg stg = [ c | (_, _, c) <- progressSegments defaultSettings ((scoredRound tinyCfg emptySave []) { currentStage = stg, stageClock = 0, liveSettings = defaultSettings }) ]
      seg 1 /= seg 4 @? "colours differ between Stage 1 and Stage 4"
      take 1 (seg 4) @?= [stageColour defaultSettings 4]

  , "waveReached: 1 to 3 through the Waves and breathers, 3 once the length is over" ~: do
      let w = waveReached defaultSettings 1 -- 35 s, breathers of 4 s: Waves 0-9 / 13-22 / 26-35
      map w [0, 8.9, 9.5, 12.9, 13, 21, 22.5, 25.9, 26, 34.9, 35, 50] @?= [1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3]

  , "the Esc hint is gone: no text mentions Esc or a menu, but the Menu control, which is just \"Menu\"" ~: do
      let texts = [ str | n <- (sceneOf defaultSettings (scoredRound tinyCfg emptySave [])).sceneOverlay, Just (_, _, _, str, _) <- [textOf n] ]
      assertBool "no text mentions Esc or the menu" (null [ () | str <- texts, any (`isInfixOf'` str) ["Esc", "menu"] ])
      length (filter (== "Menu") texts) @?= 1

  , "Lives: one 0.5 square per starting Life, centred under the Player, 1.3 below it, all white at full Lives" ~: do
      let st = scoredRound tinyCfg { startingLives = 3 } emptySave []
      map fst (livesRow st) @?= [V2 (-0.75) (-1.3), V2 0 (-1.3), V2 0.75 (-1.3)]
      livesCounts st @?= (3, 0)
      assertBool "the sizes are 0.5" (all ((== V2 0.5 0.5) . sizeOf) (livesWhite st))

  , "Lives: a lost Life is an outline of four 1/16 bars, the kept ones stay white and in place" ~: do
      let st = (scoredRound tinyCfg { startingLives = 3 } emptySave []) { lives = 1 }
      livesCounts st @?= (1, 2)
      length (livesOutlines st) @?= 8
      assertBool "the bars are a field pixel thick" (all (\(_, V2 w h, _) -> min w h == realToFrac fieldPixel) (livesOutlines st))
      assertBool "the outline is not the field's dark grey" (all (\(_, _, c) -> c /= hexColour "#2a3140") (livesOutlines st))
      map fst (livesRow st) @?= [V2 (-0.75) (-1.3)]
      -- the two outlines are centred where their squares would be
      let xs = [ x | (V2 x _, _, _) <- livesOutlines st ]
      assertBool "round the second and third places" (all (\x -> abs (x - 0) < 0.3 || abs (x - 0.75) < 0.3) xs)
      livesCounts ((scoredRound tinyCfg { startingLives = 3 } emptySave []) { lives = 0 }) @?= (0, 3)

  , "Lives: the row follows the Round's startingLives (5, 1 and 10 too)" ~: do
      livesCounts (scoredRound tinyCfg { startingLives = 5 } emptySave []) @?= (5, 0)
      livesCounts ((scoredRound tinyCfg { startingLives = 5 } emptySave []) { lives = 4 }) @?= (4, 1)
      livesCounts (scoredRound tinyCfg { startingLives = 1 } emptySave []) @?= (1, 0)
      livesCounts (scoredRound tinyCfg { startingLives = 10 } emptySave []) @?= (10, 0)

  , "the Lives and the Streak Meter draw in the world with the Player; the overlay has only the Stage segments and the Menu control's frame" ~: do
      let sc = sceneOf defaultSettings (scoredRound tinyCfg { startingLives = 3 } emptySave [])
      length [ () | Square {} <- sc.sceneOverlay ] @?= 3 + 4 + 40 -- the Charge adds its forty squares
      length (livesWhite' (scoredRound tinyCfg { startingLives = 3 } emptySave [])) @?= 3

  , "the Hit flash is the last overlay node, over every HUD node (nothing of the HUD is drawn over it)" ~: do
      let cfg = tinyCfg { startingLives = 3 }
          base = scoredRound cfg emptySave []
          hit = base { hitAt = Just (frame.time - 0.1) }
          nodes = (sceneOf defaultSettings hit).sceneOverlay
          isFlash n = case squareAt n of
            Just (_, _, Colour 1 0 0 _) -> True
            _ -> False
      length (filter isFlash nodes) @?= 1
      assertBool "the flash is last" (isFlash (last nodes))
      assertBool "the HUD is before it" (length nodes > 1)
      assertBool "no flash without a Hit" (not (any isFlash (sceneOf defaultSettings base).sceneOverlay))

  , "no overlap: every HUD item is inside the view, apart, and clear of the Menu control, from narrow to wide windows" ~:
      sequence_
        [ do
            let st = (scoredRound tinyCfg { startingLives = 3 } emptySave []) { roundPoints = pts, streak = 123456, currentStage = stg, stageClock = 9 }
                items = [ (lbl, r) | (lbl, Just r) <- map (\n -> (take 12 (show n), hudRect n)) (buildScene defaultSettings (Frame (Viewport 800 (800 / asp) asp) 12.5) st).sceneOverlay ]
                hw = halfH * asp
                menu = (realToFrac (stageBlockWidth / 2 + menuGap), realToFrac (stageBlockWidth / 2 + menuGap + 3.5), halfH - 2.4, halfH)
                inView (x0, x1, y0, y1) = x0 >= -hw && x1 <= hw && y0 >= -halfH && y1 <= halfH
                apart (x0, x1, y0, y1) (a0, a1, b0, b1) = x1 <= a0 + 1e-4 || a1 <= x0 + 1e-4 || y1 <= b0 + 1e-4 || b1 <= y0 + 1e-4
            assertBool ("everything in view at asp " <> show asp) (all (inView . snd) items)
            -- the control's own nodes (its frame and its word) are the ones inside its place
            let inside (x0, x1, y0, y1) = let (m0, m1, n0, n1) = menu in x0 >= m0 - 1e-4 && x1 <= m1 + 1e-4 && y0 >= n0 && y1 <= n1
                (control, others) = partition (inside . snd) items
            length control @?= 5
            assertBool ("clear of the Menu control at asp " <> show asp <> " with " <> show pts <> " Points") (all (apart menu . snd) others)
            sequence_ [ assertBool ("apart at asp " <> show asp <> ": " <> la <> " and " <> lb) (apart ra rb)
                      | (i, (la, ra)) <- zip [0 :: Int ..] others, (j, (lb, rb)) <- zip [0 ..] others, i < j ]
        | asp <- [0.5, 0.7, 1, 16 / 9, 2.4, 3.5 :: Float]
        , (pts, stg) <- [(0 :: Int, 1 :: Int), (8, 7), (99, 18), (1234567, 18)] ]

  , "shotColour: 11 stops from the ramp start at 0 to the ramp end at 100 and beyond" ~: do
      let c = shotColour defaultSettings
      c 0 @?= hexColour "#4aa3ff"
      c 9 @?= hexColour "#4aa3ff"
      c 100 @?= hexColour "#ff3b3b"
      c 200 @?= hexColour "#ff3b3b"
      c 100000 @?= hexColour "#ff3b3b"

  , "shotColour: the in-between stops step once per group and are linear between the colours" ~: do
      let c = shotColour defaultSettings
          Colour r0 g0 b0 _ = hexColour "#4aa3ff"
          Colour r1 g1 b1 _ = hexColour "#ff3b3b"
          mid = Colour ((r0 + r1) / 2) ((g0 + g1) / 2) ((b0 + b1) / 2) 1
      c 10 @?= shotColour defaultSettings 19
      assertBool "stops 1 and 2 differ" (c 10 /= c 20)
      assertBool "the halfway stop is the mean" (near4 (c 50) mid)
      assertEqual "11 distinct stops" 11 (length (nubOn [ c (10 * g) | g <- [0 .. 12 :: Int] ]))

  , "shotColour: the ramp spans 10 groups, so it follows the group size" ~: do
      let cfg = defaultSettings { streakGroupSize = 4 }
      shotColour cfg 40 @?= hexColour "#ff3b3b"
      shotColour cfg 39 /= hexColour "#ff3b3b" @? "39 is not yet at the end at group size 4"
      shotColour cfg 20 @?= shotColour defaultSettings 50

  , "shotColour: the ramp colours are settings" ~: do
      let cfg = defaultSettings { shotStartColour = "#000000", shotEndColour = "#ffffff" }
      shotColour cfg 0 @?= hexColour "#000000"
      shotColour cfg 100 @?= hexColour "#ffffff"

  , "hexColour reads #rrggbb and shows a bad value as magenta" ~: do
      hexColour "#ff8000" @?= Colour 1 (128 / 255) 0 1
      hexColour "nope" @?= Colour 1 0 1 1
  ]

-- Typing colours ------------------------------------------------------------

deflt, typed, lock :: Colour
deflt = hexColour "#e6e6e6"
typed = hexColour "#6fe08a"
lock = hexColour "#ff5c5c"

-- | Two Enemies (ids 0 and 1) with four-letter Words "cats" and "dust".
fourLetters :: GameState
fourLetters = roundWith [enemyAt 0 (6, 0) "cats", enemyAt 1 (0, 9) "dust"]

-- | The letter colours of the Word of Enemy number i (by spawn order).
focusColours :: GameState -> Int -> [Colour]
focusColours = focusColoursWith defaultSettings

-- | ... with the given Settings (Words are looked up by their Enemy's Word).
focusColoursWith :: Settings -> GameState -> Int -> [Colour]
focusColoursWith cfg st i = case drop i st.enemies of
  e : _ -> concat [ cs | t <- wordTexts (sceneOf cfg st), Just (_, _, _, str, cs) <- [textOf t], str == T.unpack e.enemyWord ]
  [] -> []

-- | S for a sprite, P for a plate (a square right before a Text), T for text, G for others.
kindsOf :: [Node] -> String
kindsOf (Square {} : Text {} : rest) = 'P' : 'T' : kindsOf rest
kindsOf (Sprite {} : rest) = 'S' : kindsOf rest
kindsOf (Text {} : rest) = 'T' : kindsOf rest
kindsOf (_ : rest) = 'G' : kindsOf rest
kindsOf [] = []

withAlpha :: Float -> Colour -> Colour
withAlpha a (Colour r g b _) = Colour r g b a

sortOn' :: Ord a => [a] -> [a]
sortOn' = foldr ins []
  where ins x [] = [x]
        ins x (y : ys) | x <= y = x : y : ys
                       | otherwise = y : ins x ys

-- Lives display ---------------------------------------------------------------

halfH :: Float
halfH = realToFrac hudViewHeight / 2

halfW :: Float
halfW = halfH * 16 / 9

sizeOf :: Node -> V2
sizeOf n = maybe (V2 0 0) (\(_, sz, _) -> sz) (squareAt n)

-- | How many Lives the scene draws under the Player: a white square for each
-- kept one, four bars for each lost one.
lifeMarks :: Scene -> Int
lifeMarks sc = case [ ks | Group _ ks <- take 1 (drop 3 sc.sceneWorld) ] of
  ks : _ ->
    let marks = [ c | Square (Transform (V2 _ y) _ _) c <- ks, y < 0 ]
    in length (filter (== Colour 1 1 1 1) marks) + length (filter (/= Colour 1 1 1 1) marks) `div` 4
  [] -> 0

-- | The squares of the Player's group under the Player (Lives), in row order.
lifeNodes :: GameState -> [(V2, V2, Colour)]
lifeNodes st = [ (p, sz, c) | k <- meterKids st, Just (p@(V2 _ y), sz, c) <- [squareAt k], y < 0 ]

-- | The white (kept) Life squares.
livesWhite' :: GameState -> [(V2, V2, Colour)]
livesWhite' st = [ q | q@(_, _, c) <- lifeNodes st, c == Colour 1 1 1 1 ]

livesWhite :: GameState -> [Node]
livesWhite st = [ k | k <- meterKids st, Just (V2 _ y, _, Colour 1 1 1 1) <- [squareAt k], y < 0 ]

-- | The bars of the lost Lives' outlines.
livesOutlines :: GameState -> [(V2, V2, Colour)]
livesOutlines st = [ q | q@(_, _, c) <- lifeNodes st, c /= Colour 1 1 1 1 ]

-- | The kept Lives' places and colours (the white squares).
livesRow :: GameState -> [(V2, Colour)]
livesRow st = [ (p, c) | (p, _, c) <- livesWhite' st ]

-- | (white squares, lost Lives): a lost Life is four outline bars.
livesCounts :: GameState -> (Int, Int)
livesCounts st = (length (livesWhite' st), length (livesOutlines st) `div` 4)

-- | The overlay's Stage progress segments: (centre, size, colour); the 0.3
-- diamonds under them, the Mini-boss marks, are left out.
progressSegments :: Settings -> GameState -> [(V2, V2, Colour)]
progressSegments cfg st = [ (p, sz, c) | n <- (sceneOf cfg st).sceneOverlay, Just (p, sz@(V2 _ h), c) <- [squareAt n], h == 0.25 ]

-- | The rectangle (x0, x1, y0, y1) an overlay node covers, for the HUD's Text and Square nodes.
hudRect :: Node -> Maybe (Float, Float, Float, Float)
hudRect n = case n of
  Text (Transform (V2 x y) _ _) a h cs ->
    let w = realToFrac glyphAdvance * h * fromIntegral (length cs)
        (x0, x1) = case a of
          AnchorLeft -> (x, x + w)
          AnchorRight -> (x - w, x)
          AnchorCentre -> (x - w / 2, x + w / 2)
    in Just (x0, x1, y - h / 2, y + h / 2)
  Square (Transform (V2 x y) _ (V2 w h)) _ -> Just (x - w / 2, x + w / 2, y - h / 2, y + h / 2)
  _ -> Nothing

isInfixOf' :: String -> String -> Bool
isInfixOf' needle hay = any (\i -> take (length needle) (drop i hay) == needle) [0 .. length hay]

-- Scoring display -------------------------------------------------------------

carried :: Int -> Save
carried n = emptySave { Sv.streak = n }

-- | The meter group: the node right after the Player.
meterOf :: GameState -> Maybe Node
meterOf st = case (sceneOf defaultSettings st).sceneWorld of
  _ : _ : _ : g@(Group {}) : _ -> Just g
  _ -> Nothing

-- | The squares and texts inside the meter group (track first).
meterKids :: GameState -> [Node]
meterKids st = case meterOf st of
  Just (Group _ kids) -> kids
  _ -> []

-- | The squares of the meter's row, tracks first (ten) and then the lit ones.
meterRow :: GameState -> [(V2, V2, Colour)]
meterRow st = [ (p, sz, c) | k <- meterKids st, Just (p@(V2 _ y), sz, c) <- [squareAt k], y == 1.6 ]

meterTracks :: GameState -> [(V2, V2, Colour)]
meterTracks = take 10 . meterRow

-- | The lit squares, as (centre, size); the last may be partly lit.
litSquares :: GameState -> [(V2, V2)]
litSquares st = [ (p, sz) | (p, sz, _) <- drop 10 (meterRow st) ]

litCount :: GameState -> Int
litCount = length . litSquares

meterFillColour :: GameState -> Maybe Colour
meterFillColour st = case drop 10 (meterRow st) of
  (_, _, c) : _ -> Just c
  [] -> Nothing

-- | The "+N" label: position, anchor, text.
meterLabel :: GameState -> Maybe (V2, Anchor, String)
meterLabel st = case [ (p, a, str) | n <- meterKids st, Just (p, a, _, str, _) <- [textOf n] ] of
  x : _ -> Just x
  [] -> Nothing

near4 :: Colour -> Colour -> Bool
near4 (Colour a b c d) (Colour a' b' c' d') = all (< (1e-5 :: Float)) [abs (a - a'), abs (b - b'), abs (c - c'), abs (d - d')]

nubOn :: Eq a => [a] -> [a]
nubOn = foldr (\x acc -> x : filter (/= x) acc) []
