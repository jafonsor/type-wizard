-- | The HUD of the scene: the screen-fixed overlay, in the units of a
-- 'hudViewHeight' view whatever the world's height (its game pixel is fixed,
-- ADR 0008), which the Camera does not move.
--
-- Top-left the Points, large ("Points" above the Points Counter: this Round's
-- Points less the Plus Signs that have not reached the Player yet, see
-- 'pointsCounter'), under them the Bolt count with its hex nut, and under that
-- one Bomb place for each Bomb that can be held (a Bomb in each that is full) and
-- "Enter" while one is held. A Break draws its cards over that corner, so it
-- leaves the Points, the Bolts and the Bomb places out. Top-centre the Stage's line, "Stage N" in the Stage's
-- colour, and under it one segment per Wave, lit from the Wave reached
-- ('waveReached'), and under them a diamond mark for each Mini-boss of the Stage
-- at its place along the Waves, lit once it has spawned. The strip ends, right of the
-- last segment, in a hexagon that lights when the Boss has spawned. Bottom-centre the Charge ('chargeNodes': 40 squares, ten to a Level, in
-- the Level's colour, the Sticky Fill faded, "Charge" to its left), above it "Streak N", and above that, in red, the capitals line
-- ("CAPS LOCK IS ON" or "HOLD SHIFT FOR CAPITALS", 'capsLineAt'). The Lives and the Streak Meter are
-- drawn with the field ("Game.Scene.World").
--
-- The Menu control is drawn just right of the Stage's line ('menuGap' from its
-- end, "Game.Scene.Menu"), so nothing else is drawn there; in a Break the Break's
-- menu is drawn too. The Points keep to the left of the Stage's line: when a large
-- number would run into it, it is drawn at the HUD's text height instead (a
-- number of up to 7 digits fits even the narrowest window, 1 to 2).
module Game.Scene.Hud
  ( hudNodes
  ) where

import Renderer

import Game.Charge (Charge (..), chargeStep, stepCount, stepQuarter)
import Game.Layout
import Game.Comet (freezeCometLongest, jackpotLongest)
import Game.Power (Power (..), doubleLongest)
import Game.Scene.Hull (bombIcon, hexNut, hexagonMark, powerIcon)
import Game.Scene.Menu (breakNodes, menuControlNodes)
import Game.Scene.Paint
import Game.Settings (Settings (..), stageMinisAt)
import Game.State (Enemy (..), GameState (..), KillAnim (..), Phase (..), StageStatus (..), capsLineAt, signEnd, waveReached)

-- | The HUD: Points, the Stage's line and its Waves, the Streak.
hudNodes :: Settings -> Frame -> GameState -> [Node]
hudNodes cfg frame st =
  pointsLines
  <> [ line AnchorCentre 0 (top - h / 2) h ("Stage " <> show st.currentStage) `withColour` stageColour cfg st.currentStage ]
  <> [ Square (at (V2 x (top - h - sg / 2 - 0.1)) (realToFrac waveSegmentSize) sg) (if i < waveReached st.liveSettings st.currentStage st.stageClock then stageCol else trackColour)
     | i <- [0 .. 2 :: Int]
     , let x = (fromIntegral i - 1) * realToFrac (waveSegmentSize + waveSegmentGap) ]
  <> [ Square (Transform (V2 (miniX i) (top - h - sg - 0.1 - markSize * 0.75)) (pi / 4) (V2 markSize markSize)) (if i < st.minisSpawned then stageCol else trackColour)
     | i <- [0 .. minis - 1] ]
  <> [ hexagonMark (V2 hexX (top - h - sg / 2 - 0.1)) hexSize (if st.bossSpawned then stageCol else trackColour) ]
  <> chargeNodes cfg frame st.charge
  <> timerNodes cfg frame st
  <> [ line AnchorCentre 0 streakY h ("Streak " <> show st.streak) ]
  <> boltsAndBombs
  <> menuControlNodes cfg
  <> (if st.stageStatus == InBreak && st.phase == Running then breakNodes cfg frame st else [])
  <> [ Text (Transform (V2 0 (streakY + realToFrac capitalsLineGap)) 0 (V2 1 1)) AnchorCentre h [ (ch, red) | ch <- msg ]
     | Just msg <- [capsLineAt st frame.time] ]
  where
    halfH = realToFrac hudViewHeight / 2
    halfW = halfH * frame.viewport.aspect
    m = realToFrac hudMargin
    h = realToFrac hudTextHeight
    sg = 0.25
    top = halfH - m
    left = negate halfW + m
    red = Colour 1 0.2 0.2 1
    -- the Streak line sits just above the Charge's squares
    streakY = negate halfH + m + realToFrac (chargeSquare + chargeStreakGap) + h / 2
    -- the Bolt count, under the Points Counter: the hex nut and the number
    nutW = realToFrac nutSize :: Float
    boltY = top - h - pointsH - 0.35 - h / 2
    stageCol = stageColour cfg st.currentStage
    -- a mark for each Mini-boss of the Stage, under the Wave segments at the place
    -- of its moment in the Wave time, lit once it has spawned
    minis = stageMinisAt st.liveSettings st.currentStage
    markSize = 0.3 :: Float
    -- the Boss's hexagon ends the strip, right of the last segment
    hexSize = 0.4 :: Float
    hexX = realToFrac (stageBlockWidth / 2) + 0.1 + hexSize / 2
    segW = realToFrac waveSegmentSize :: Float
    miniX i = (fromIntegral k - 1) * (segW + realToFrac waveSegmentGap) + (frac - 0.5) * segW
      where
        along = 3 * fromIntegral (i + 1) / fromIntegral (minis + 1) :: Float
        k = min 2 (floor along) :: Int
        frac = along - fromIntegral k
    points = show (pointsCounter frame.time st)
    -- Points, Bolts and the Bomb places, top left; a Break covers that corner
    -- with its cards (it says the Points and the Bombs held itself), so they leave it
    coveredByBreak = st.stageStatus == InBreak && st.phase == Running
    pointsLines
      | coveredByBreak = []
      | otherwise =
          [ line AnchorLeft left (top - h / 2) h "Points"
          , line AnchorLeft left (top - h - pointsH / 2) pointsH points ]
    boltsAndBombs
      | coveredByBreak = []
      | otherwise =
          [ hexNut (V2 (left + nutW / 2) boltY) nutW boltColour
          , line AnchorLeft (left + nutW + 0.4) boltY h (show (boltsCounter frame.time st)) ]
          <> bombPlaces
    -- the Bomb places under the Bolt count: one for each Bomb that can be held, a
    -- Bomb in the places that are full, "Enter" while one is held
    placeCount = max 0 (min 9 st.liveSettings.bombsHeld)
    bombY = boltY - 1.45
    placeX i = left + 0.55 + fromIntegral i * bombPitch
    bombPlaces =
      [ bombIcon (i < st.bombs) (V2 (placeX i) bombY) bombPixel (if i < st.bombs then bombColour else lifeOutlineColour)
      | i <- [0 .. placeCount - 1] ]
      <> [ line AnchorLeft (placeX placeCount - 0.2) bombY h "Enter" | st.bombs > 0 ]
    -- the room between the left margin and the Stage's line, less a margin
    room = halfW - realToFrac (stageBlockWidth / 2) - 2 * m
    pointsH
      | fromIntegral (length points) * realToFrac (glyphAdvance * hudBigTextHeight) <= room = realToFrac hudBigTextHeight
      | otherwise = h
    line anchor x y ht str = Text (Transform (V2 x y) 0 (V2 1 1)) anchor ht [ (ch, hexColour cfg.letterDefaultColour) | ch <- str ]
    withColour (Text tr a ht cs) col = Text tr a ht [ (ch, col) | (ch, _) <- cs ]
    withColour n _ = n

-- | The Bomb places' pixel and the distance between two places.
bombPixel, bombPitch :: Float
bombPixel = 0.125
bombPitch = 1.4

-- | The Charge at the bottom centre of the HUD: 'chargeSquares' squares, ten to
-- each of the four Levels (a gap 'chargeLevelGap' between Levels), the fill in
-- the colour of the Charge Level and the Sticky Fill, where it is above the
-- fill, in the same colour faded; the rest dark. "Charge" is to its left. A
-- narrow window shrinks the squares (the label keeps its size) so that both fit.
chargeNodes :: Settings -> Frame -> Charge -> [Node]
chargeNodes cfg frame c =
  [ Text (Transform (V2 (negate barW / 2 - labelGap - labelW / 2) y) 0 (V2 1 1)) AnchorCentre h [ (ch, hexColour cfg.letterDefaultColour) | ch <- "Charge" ] ]
  <> [ Square (at (V2 (x i) y) side side) (shade i) | i <- [0 .. chargeSquares - 1] ]
  where
    halfH = realToFrac hudViewHeight / 2
    m = realToFrac hudMargin
    h = realToFrac hudTextHeight
    labelW = chargeLabelWidth
    labelGap = chargeLabelGap
    pitch0 = realToFrac chargePitch :: Float
    lvGap = realToFrac chargeLevelGap :: Float
    perLevel = chargeSquares `div` quarters
    k = chargeShrink frame
    pitch = pitch0 * k
    side = realToFrac chargeSquare * k
    barW = chargeBarWidth frame
    y = negate halfH + m + realToFrac chargeSquare / 2
    x i = negate barW / 2 + side / 2 + fromIntegral i * pitch + fromIntegral (i `div` perLevel) * lvGap * k
    colour = chargeColour (stepQuarter (chargeStep c))
    -- a square is lit when the middle of it is under the fill, in quarters of the bar
    centre i = (fromIntegral i + 0.5) / fromIntegral perLevel :: Double
    shade i
      | centre i < c.chFill / stepsPerQuarter = colour
      | centre i < c.chSticky / stepsPerQuarter = fade colour
      | otherwise = trackColour
    fade (Colour r g b _) = Colour r g b 0.35

-- | The width of the "Charge" label and the gap between it and the squares.
chargeLabelWidth, chargeLabelGap :: Float
chargeLabelWidth = 6 * realToFrac (glyphAdvance * hudTextHeight)
chargeLabelGap = 0.5

-- | How much a narrow window shrinks the Charge's squares (1 at full size, at
-- least 0.2): the bar and its label must fit.
chargeShrink :: Frame -> Float
chargeShrink frame = max 0.2 (min 1 (room / fullW))
  where
    halfW = realToFrac hudViewHeight / 2 * frame.viewport.aspect
    room = 2 * (halfW - realToFrac hudMargin - chargeLabelWidth - chargeLabelGap)
    fullW = chargeFullWidth

-- | The bar's width at full size, and as the window leaves it.
chargeFullWidth :: Float
chargeFullWidth = fromIntegral chargeSquares * realToFrac chargePitch + fromIntegral (quarters - 1) * realToFrac chargeLevelGap

chargeBarWidth :: Frame -> Float
chargeBarWidth frame = chargeFullWidth * chargeShrink frame

-- | The running timers at the bottom right (spec section 16): an icon and a bar
-- that shrinks as the time runs out, one row each. Row 0, level with the Charge,
-- is the x2 with the longer of the double Points left and the longest Jackpot left
-- of any Enemy; row 1, above it, is the snowflake with the longest freeze
-- left of any Enemy (a Power's or a Comet's). Each row keeps its place whether or not the other runs. A
-- bar is the time left over the longest time that row can show (double Points:
-- the longest of the four Charge Level times and of the Jackpot's with all its
-- ranks; freeze: the longer of the Power's and the Comet's with all its ranks), at most
-- full and at most 2.2 units long, and a narrow window shortens it so that it
-- keeps clear of what is to its left: the Charge for row 0, the Streak line for
-- row 1.
timerNodes :: Settings -> Frame -> GameState -> [Node]
timerNodes cfg frame st =
  timerRow frame DoublePoints 0 (chargeBarWidth frame / 2) (max st.doubleLeft (maximum (0 : map (.enemyJackpot) st.enemies))) (max (doubleLongest cfg) (jackpotLongest cfg))
  <> timerRow frame Freeze 1 streakHalf (maximum (0 : map (.enemyFrozen) st.enemies)) (max cfg.freezeSeconds (freezeCometLongest cfg))
  where
    -- half the width of the Streak line, which is centred
    streakHalf = fromIntegral (length ("Streak " <> show st.streak)) * realToFrac (glyphAdvance * hudTextHeight) / 2

-- | One timer row: the Power's icon at the right edge, the track and the fill
-- left of it, @row@ rows above the Charge's. The bar stops @gap@ short of
-- @obstacle@, the distance from the centre of what is to its left.
timerRow :: Frame -> Power -> Int -> Float -> Double -> Double -> [Node]
timerRow frame power row obstacle left total
  | left <= 0 || barMax <= 0 = []
  | otherwise =
  [ powerIcon power (V2 (right - iconW / 2) y) px (powerColour power)
  , Square (Transform (V2 (right - iconW - gap - barMax / 2) y) 0 (V2 barMax thickness)) trackColour
  , Square (Transform (V2 (right - iconW - gap - barMax + fill / 2) y) 0 (V2 fill thickness)) (powerColour power) ]
  where
    halfH = realToFrac hudViewHeight / 2
    halfW = halfH * frame.viewport.aspect
    right = halfW - realToFrac hudMargin
    y = negate halfH + realToFrac hudMargin + realToFrac chargeSquare / 2 + fromIntegral row * rowPitch
    rowPitch = 1.0
    px = realToFrac (2 * fieldPixel) :: Float
    iconW = 9 * px
    gap = 0.3 :: Float
    thickness = 0.25 :: Float
    -- from the end of what is to its left (and its gap) to the icon
    free = right - iconW - gap - (obstacle + gap)
    barMax = max 0 (min 2.2 free)
    share = max 0 (min 1 (left / max 0.001 total))
    fill = barMax * realToFrac share

-- | The colour of a Charge Level, 1 to 4.
chargeColour :: Int -> Colour
chargeColour n = hexColour $ case n of
  1 -> "#4aa3ff"
  2 -> "#6fd68a"
  3 -> "#f2b45a"
  _ -> "#ff5c9d"

-- | The Points Counter at time @t@ (the frame time), the number on the HUD's
-- "Points" line: 'roundPoints' less the Points spent at the Trader Outpost and
-- less the Plus Signs, over every Kill record,
-- that have not ended. A sign is pending from its Kill (while the Shot is still
-- flying too) until 'signEnd', so the line rises by one as each sign reaches
-- the Player. In 'Over' it is 'roundPoints' at once, however many signs still
-- fly.
pointsCounter :: Double -> GameState -> Int
pointsCounter t st
  | st.phase == Over = st.roundPoints - st.pointsSpent
  | otherwise = st.roundPoints - st.pointsSpent - flying False t st

-- | The Bolt count at time @t@: the saved Bolts the Round started with and the
-- Bolts earned, less the hex nuts that have not reached the Player yet (a nut is
-- pending from its Kill until 'signEnd', as a Plus Sign is). In 'Over' it is
-- the whole at once.
boltsCounter :: Double -> GameState -> Int
boltsCounter t st
  | st.phase == Over = st.boltsAtStart + st.roundBolts
  | otherwise = st.boltsAtStart + st.roundBolts - flying True t st

-- | The signs (Plus Signs, or hex nuts when asked) that are still on their way
-- at time @t@.
flying :: Bool -> Double -> GameState -> Int
flying bolts t st = length [ () | k <- st.killAnims, k.kaBolt == bolts, p <- k.kaSigns, t < signEnd k p ]

-- | The four quarters the bar is drawn in (ticket "Charge HUD" changes the look),
-- and the Charge Steps in each.
quarters :: Int
quarters = 4

stepsPerQuarter :: Double
stepsPerQuarter = fromIntegral stepCount / fromIntegral quarters
