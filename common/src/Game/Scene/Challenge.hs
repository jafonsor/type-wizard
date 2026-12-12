-- | The Bomb Challenge's screen (spec section 16): the HUD gives way to the
-- paused, dimmed field. Over it, the title, the Words in two rows above the
-- Player (the current one marked, its typed letters in the typed colour, the
-- done ones dim), the words per minute so far and the radius it earns under the
-- Player, and at the bottom the line saying what a Typo does. The dimming and
-- the range circle are the world's ("Game.Scene.World"), because the circle is
-- in the field's units round the Player.
--
-- The nodes sit in two groups scaled about their own edges (the Break's ring is
-- moved outward as it shrinks, "Game.Menu.placeUnit"), so a window too narrow for the Words shrinks them
-- without moving them onto the Player, which stays unscaled.
module Game.Scene.Challenge
  ( challengeNodes
  , challengeWidth
  , challengeRows
  , wordPlace
  , wordsAnchor
  , statsAnchor
  , challengeScale
  ) where

import Data.Text qualified as T
import Renderer

import Game.Bomb (Challenge (..), Typo (..), challengeSpeed, fuseLeft, typoTime)
import Game.Charge (Charge (..), stepCount)
import Game.Layout (glyphAdvance, hudTextHeight, hudViewHeight)
import Game.Scene.Paint
import Game.Settings (Settings (..))
import Game.State (GameState (..), capsLineAt)

-- | Where a Word of the Challenge stands, in the screen's units at full size: the
-- Words are in two rows, the first five (or half) on top, each in a column
-- 'columnPitch' apart, the rows 'rowPitch' apart, the lower row's centre at
-- 'lowRowY'.
columnPitch, rowPitch, lowRowY, wordHeight :: Double
columnPitch = 9.2
rowPitch = 2.8
lowRowY = 4.2
wordHeight = 2

-- | The columns of the two rows for this many Words.
challengeRows :: Int -> Int
challengeRows n = max 1 ((n + 1) `div` 2)

-- | How wide the Words are, at full size: the screen must be this wide, in
-- units, to draw them at full size.
challengeWidth :: Int -> Double
challengeWidth n = fromIntegral (challengeRows n) * columnPitch

-- | The scale the Challenge's texts are drawn at in a window of this aspect.
challengeScale :: Int -> Double -> Double
challengeScale n asp = max 0.01 (min 1 (asp * hudViewHeight / challengeWidth n))

-- | The Word with this index (from 0): its centre, at full size.
wordPlace :: Int -> Int -> (Double, Double)
wordPlace n i = ((fromIntegral col - (fromIntegral cols - 1) / 2) * columnPitch, lowRowY + fromIntegral (1 - row) * rowPitch)
  where
    cols = challengeRows n
    (row, col) = i `divMod` cols

-- | The bottom edge of the lower row of Words, and the top of the statistics
-- under the Player: the edges the two groups keep from the Player's middle.
wordsAnchor, statsAnchor :: Double
wordsAnchor = lowRowY - wordHeight / 2
statsAnchor = statsY + 1

-- | The red of a Typo, and how long the wrong key stays shown (seconds into the beat).
typoRed :: Colour
typoRed = Colour 1 0.2 0.2 1

wrongKeyTime :: Double
wrongKeyTime = 0.3

-- | The Word's sideways swing @t@ seconds into the Typo beat: five waves dying
-- away over 'typoTime', at most 0.4 units.
typoShake :: Double -> Double
typoShake t = 0.4 * (1 - u) * sin (2 * pi * 5 * u) where u = max 0 (min 1 (t / typoTime))

-- | Is the Word flashing red @t@ seconds into the beat: red for 0.1 s, plain for
-- 0.1 s, three times.
typoFlash :: Double -> Bool
typoFlash t = t < typoTime && even (floor (t / 0.1) :: Int)

-- | The range bar: its row, the pitch of its 20 cells and their height.
barY, cellPitch, barHeight :: Double
barY = statsY - 2.2
cellPitch = 0.9
barHeight = 0.5

statsY, hintY, capsY, titleY :: Double
statsY = -4
hintY = -11.4
capsY = -9.6
titleY = 10.4

-- | The row of the fuse, between the title and the Words.
fuseY :: Double
fuseY = 8.7

-- | The screen's overlay while a Challenge is on.
challengeNodes :: Settings -> Frame -> GameState -> Challenge -> [Node]
challengeNodes cfg frame st ch =
  [ Group (Transform (V2 0 (realToFrac (wordsAnchor * (1 - sd)))) 0 (V2 s s)) upper
  , Group (Transform (V2 0 (realToFrac (statsAnchor * (1 - sd)))) 0 (V2 s s)) lower ]
  where
    n = length ch.bcWords
    sd = challengeScale n (realToFrac frame.viewport.aspect)
    s = realToFrac sd
    plain = hexColour cfg.letterDefaultColour
    upper =
      [ line AnchorCentre 0 titleY 2 bombColour "Bomb Challenge" ]
      <> fuseNodes
      <> concat (zipWith wordNodes [0 ..] ch.bcWords)
    -- the fuse burns from the right end of the first row towards the first Word
    -- (its left end): the part left is bright, with a spark at the burning end
    fuseLeftX = fst (wordPlace n 0) - 4.6
    fuseRightX = negate fuseLeftX
    sparkX = fuseLeftX + (fuseRightX - fuseLeftX) * fuseLeft cfg st.currentStage ch
    fuseNodes
      | n <= 0 = []
      | otherwise =
          [ Square (at (V2 (f ((fuseLeftX + fuseRightX) / 2)) (f fuseY)) (f (fuseRightX - fuseLeftX)) 0.2) trackColour
          , Square (at (V2 (f ((fuseLeftX + sparkX) / 2)) (f fuseY)) (f (sparkX - fuseLeftX)) 0.2) (hexColour "#a8aeb8")
          , Square (at (V2 (f sparkX) (f fuseY)) 0.7 0.7) (Colour 1 0.7 0.2 1) ]
    wordNodes i w
      | i < ch.bcDone = [ line AnchorCentre x y wordHeight (hexColour "#4a5260") (T.unpack w) ]
      | i == ch.bcDone =
          [ Text (Transform (V2 (f (x + dx)) (f y)) 0 (V2 1 1)) AnchorCentre (f wordHeight)
              [ (c, letterColour k) | (k, c) <- zip [0 :: Int ..] (T.unpack w) ]
          , Square (at (V2 (f (x + dx)) (f (y - wordHeight / 2 - 0.35))) (f (fromIntegral (T.length w) * glyphAdvance * wordHeight)) 0.2) (if flashing then typoRed else bombColour) ]
          <> [ line AnchorCentre (x + dx - fromIntegral (T.length w) * glyphAdvance * wordHeight / 2 + (fromIntegral ch.bcTyped + 0.5) * glyphAdvance * wordHeight) (y + wordHeight / 2 + 0.5) 0.9 typoRed [k]
             | Just (Typo k t) <- [ch.bcTypo], t < wrongKeyTime ]
      | otherwise = [ line AnchorCentre x y wordHeight (hexColour "#a8aeb8") (T.unpack w) ]
      where
        (x, y) = wordPlace n i
        -- a Typo: the Word shakes, flashes red and its expected letter is red
        dx = maybe 0 (\(Typo _ t) -> typoShake t) ch.bcTypo
        flashing = maybe False (\(Typo _ t) -> typoFlash t) ch.bcTypo
        letterColour k
          | flashing = typoRed
          | Just _ <- ch.bcTypo, k == ch.bcTyped = typoRed
          | k < ch.bcTyped = hexColour cfg.letterTypedColour
          | otherwise = plain
    speed = challengeSpeed ch
    lower =
      [ line AnchorCentre 0 statsY 2 plain (show (round speed :: Int) <> " wpm") ]
      <> concatMap (cell ch) [0 .. stepCount - 1]
      <> [ line AnchorCentre 0 capsY hudTextHeight (Colour 1 0.2 0.2 1) msg | Just msg <- [capsLineAt st frame.time] ]
      <> [ line AnchorCentre 0 hintY hudTextHeight (hexColour "#a8aeb8") "Type before the fuse arrives: a Typo sets it off at the lowest range" ]

-- | The range bar under the speed: 20 Steps like the Charge's, the live range lit
-- (the fill) and the lagged range paler (the Sticky Fill), the rest dark.
cell :: Challenge -> Int -> [Node]
cell ch i = [ Square (at (V2 (f x) (f barY)) (f (cellPitch * 0.8)) (f barHeight)) col ]
  where
    x = (fromIntegral i - fromIntegral (stepCount - 1) / 2) * cellPitch
    col
      | mid < fillOf = bombColour
      | mid < stickyOf = let Colour r g b _ = bombColour in Colour r g b 0.4
      | otherwise = trackColour
    mid = fromIntegral i + 0.5 :: Double
    fillOf = ch.bcShown.chFill
    stickyOf = max fillOf ch.bcShown.chSticky

f :: Double -> Float
f = realToFrac

line :: Anchor -> Double -> Double -> Double -> Colour -> String -> Node
line anchor x y h col str = Text (Transform (V2 (f x) (f y)) 0 (V2 1 1)) anchor (f h) [ (c, col) | c <- str ]
