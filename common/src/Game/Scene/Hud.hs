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
-- last segment, in a hexagon that lights when the Boss has spawned. Bottom-centre the Charge ('chargeNodes': a thin strip of the 20 Steps with
-- "Charge" to its left, above it the scrolling lens centred on the Sticky Fill's
-- top with the Bonus counter to its left, and the Rhythm's glow and the flying
-- @+N@ on it), above it "Streak N", and above that, in red, the capitals line
-- ("CAPS LOCK IS ON" or "HOLD SHIFT FOR CAPITALS", 'capsLineAt'). The Lives are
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

import Game.ChargeVeil qualified as V
import Game.Charge (Charge (..), chargeStep, stepCount, stepQuarter)
import Game.Rhythm (Payout (..), Rhythm (..), payoutArrival, payoutEnd, payoutFlight, fullRhythm)
import Game.Layout
import Game.Comet (freezeCometLongest, jackpotLongest)
import Game.Power (Power (..), doubleLongest)
import Game.Scene.Hull (bombIcon, hexNut, hexagonMark, powerIcon)
import Game.Scene.Menu (breakNodes, menuControlNodes)
import Game.Scene.Paint
import Game.Settings (Settings (..), stageMinisAt)
import Game.State (Enemy (..), GameState (..), KillAnim (..), Phase (..), StageStatus (..), capsLineAt, signEnd, speedUp, waveReached)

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
  <> grayed (fadeNodes veilAlpha (chargeNodes cfg frame st))
  <> fadeNodes veilAlpha speedUpFrame
  <> timerNodes cfg frame st
  <> grayed (fadeNodes veilAlpha [ line AnchorCentre 0 streakY h ("Streak " <> show st.streak) ])
  <> boltsAndBombs
  <> controlsHint
  <> menuControlNodes cfg
  <> (if st.stageStatus == InBreak && st.phase == Running then breakNodes cfg frame st else [])
  <> [ Text (Transform (V2 0 (streakY + realToFrac capitalsLineGap)) 0 (V2 1 1)) AnchorCentre h [ (ch, red) | ch <- msg ]
     | Just msg <- [capsLineAt st frame.time] ]
  where
    halfH = realToFrac hudViewHeight / 2
    halfW = halfH * frame.viewport.aspect
    m = realToFrac hudMargin
    -- the controls hint, in gray under the Charge's strip, on the live field only
    -- (the pause menu draws its own, over the veil)
    controlsHint
      | st.phase == Running, st.challenge == Nothing, not st.pauseMenu, Just str <- hintFor st.stageStatus =
          [ Text (Transform (V2 0 (negate halfH + 0.42)) 0 (V2 1 1)) AnchorCentre 0.75 [ (ch, Colour 0.55 0.55 0.55 0.8) | ch <- str ] ]
      | otherwise = []
    hintFor Fighting = Just controlsHintText
    hintFor InBreak = Just menuHintText
    hintFor _ = Nothing
    h = realToFrac hudTextHeight
    veilAlpha = V.chargeAlpha cfg st.chargeVeil
    -- a Speed-up: the Charge is disabled, every colour of it a shade of gray, in a rectangle
    grayed = if speedUp st then mapColours grayOf else id
    speedUpFrame
      | speedUp st = [ Square (Transform (V2 cx cy) 0 (V2 w t)) rushGreen | (cx, cy, w, t) <- [(mx, y0, x1 - x0 + bar, bar), (mx, y1, x1 - x0 + bar, bar), (x0, my, bar, y1 - y0 + bar), (x1, my, bar, y1 - y0 + bar)] ]
      | otherwise = []
      where
        -- the lens and the strip only (not the "Charge" label, the Bonus counter or the Streak
        -- line): the strip's full width, from the strip's bottom to the lens's top
        halfBar = chargeBarWidth frame / 2
        stripBottom = negate halfH + m + realToFrac chargeStripOffset - realToFrac chargeStripHeight / 2
        lensTop = negate halfH + m + realToFrac chargeLensOffset + realToFrac chargeLensHeight / 2
        -- the frame's inner edge stands a small gap outside that rectangle
        (x0, x1, y0, y1) = (negate halfBar - gap - bar / 2, halfBar + gap + bar / 2, stripBottom - gap - bar / 2, lensTop + gap + bar / 2) :: (Float, Float, Float, Float)
        (mx, my) = ((x0 + x1) / 2, (y0 + y1) / 2)
        -- fixed look constants: the frame's thickness and its gap to the bar, in HUD units
        bar = 0.1 :: Float
        gap = 0.15 :: Float
    sg = 0.25
    top = halfH - m
    left = negate halfW + m
    red = Colour 1 0.2 0.2 1
    -- the Streak line sits just above the Charge's lens and its glow
    streakY = negate halfH + m + realToFrac chargeStreakOffset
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

-- | The nodes at this share of their opacity (as they are when it is 1).
fadeNodes :: Float -> [Node] -> [Node]
fadeNodes a ns
  | a >= 1 = ns
  | otherwise = mapColours (\(Colour r g b al) -> Colour r g b (al * a)) ns

-- | The nodes with every colour changed.
mapColours :: (Colour -> Colour) -> [Node] -> [Node]
mapColours f = map go
  where
    go n = case n of
      Group t cs -> Group t (map go cs)
      Square t c -> Square t (f c)
      Triangle t c -> Triangle t (f c)
      Sprite t s d c -> Sprite t s d (f c)
      Text t an ht cs -> Text t an ht [ (ch, f c) | (ch, c) <- cs ]

-- | A colour as the shade of gray of its brightness (its opacity kept).
grayOf :: Colour -> Colour
grayOf (Colour r g b al) = Colour y y y al
  where y = 0.3 * r + 0.59 * g + 0.11 * b

-- | The Bomb places' pixel and the distance between two places.
bombPixel, bombPitch :: Float
bombPixel = 0.125
bombPitch = 1.4

-- | The Charge at the bottom centre of the HUD (spec amendment A11), two rows:
-- the strip, 20 thin squares for the 20 Steps (lit up to the fill, dimmed up to
-- the Sticky Fill, dark beyond, each in its Step's colour) with "Charge" to its
-- left; and above it the scrolling lens, a few Steps drawn large, centred on the
-- lens position ('lensAt', which eases toward the Sticky Fill's top) at a mark in
-- the middle, so the Steps slide under it and never jump. A Step of the lens is
-- lit up to the fill, dimmed from there to the Sticky Fill (the gap), dark beyond;
-- the Steps fade out toward the edges. Behind the middle the Rhythm's glow, which
-- grows with the Rhythm and flashes when it is full and pays; a payout's @+N@
-- flies from the middle to the Bonus counter, left of the lens, which reads the
-- Bonus less the @+N@ still flying. A narrow window shrinks the lens and the strip
-- (the label and the counter keep their size) so that all fit.
chargeNodes :: Settings -> Frame -> GameState -> [Node]
chargeNodes cfg frame st =
  [ Text (Transform (V2 (negate barW / 2 - labelGap) stripY) 0 (V2 1 1)) AnchorRight h [ (ch, textCol) | ch <- "Charge" ] ]
  <> concatMap cellNodes [0 .. stepCount - 1]
  <> glow
  <> [ Square (at (V2 0 lensY) 0.08 (lensH + 0.3)) (Colour 1 1 1 0.9) ]
  <> concatMap stripNode [0 .. stepCount - 1]
  <> [ Text (Transform (V2 (negate barW / 2 - labelGap) lensY) 0 (V2 1 1)) AnchorRight h [ (ch, counterCol) | ch <- counterText ] ]
  <> concatMap flight st.bonusPayouts
  where
    t = frame.time
    halfH = realToFrac hudViewHeight / 2
    m = realToFrac hudMargin
    h = realToFrac hudTextHeight
    textCol = hexColour cfg.letterDefaultColour
    labelGap = chargeLabelGap
    k = chargeShrink frame
    p = realToFrac chargeLensPitch * k :: Float
    gap = 0.1 * k
    lensH = realToFrac chargeLensHeight :: Float
    barW = chargeBarWidth frame
    stripY = negate halfH + m + realToFrac chargeStripOffset
    lensY = negate halfH + m + realToFrac chargeLensOffset
    fill = st.charge.chFill
    sticky = st.charge.chSticky
    centre = st.lensAt
    xOf u = realToFrac (u - centre) * p
    stepColour n = chargeColour (stepQuarter n)
    dimmed (Colour r gr b a) = Colour r gr b (a * 0.35)
    -- one Step of the lens: pieces lit, dimmed (the gap) and dark, the one that
    -- ends at the Step's end shortened by the gap between Steps
    cellNodes i
      | alpha <= 0 = []
      | otherwise =
          [ Square (at (V2 ((x0 + x1) / 2) lensY) (x1 - x0) lensH) (fadeBy alpha col)
          | (f0, f1, col) <- parts
          , f1 - f0 > 1e-6
          , let x0 = xOf (fromIntegral i + f0)
                x1 = xOf (fromIntegral i + f1) - (if f1 >= 1 then gap else 0)
          , x1 - x0 > 1e-3 ]
      where
        d = abs (fromIntegral i + 0.5 - centre)
        alpha = realToFrac (max 0 (min 1 ((chargeLensReach - d) / 1.5))) :: Float
        c = stepColour (i + 1)
        f = max 0 (min 1 (fill - fromIntegral i))
        s = max f (max 0 (min 1 (sticky - fromIntegral i)))
        parts = [(0, f, c), (f, s, dimmed c), (s, 1, trackColour)]
    fadeBy a (Colour r gr b al) = Colour r gr b (al * a)
    -- the strip: a thin square for each Step, the current Step's a little taller
    stripW = barW
    sp = stripW / fromIntegral stepCount
    stripNode i =
      [ Square (at (V2 (negate stripW / 2 + (fromIntegral i + 0.5) * sp) stripY) (sp * 0.8) (if i + 1 == chargeStep st.charge then realToFrac chargeStripHeight else 0.6 * realToFrac chargeStripHeight))
          (if mid < fill then stepColour (i + 1) else if mid < sticky then dimmed (stepColour (i + 1)) else trackColour) ]
      where mid = fromIntegral i + 0.5
    -- the Rhythm's glow, a border round the current Step's cell that throbs: by
    -- the fill, halved while the Player has stopped typing for longer than the
    -- gap, on a wave of 'chargeThrobPeriod' between a dim third and 'chargeThrobPeak'.
    -- The border is also the Rhythm's progress: it is drawn along the perimeter,
    -- clockwise from the top-left corner, for the fraction the Rhythm has filled
    -- (nothing at an empty one, the whole ring at a full one), at a fixed
    -- thickness. A payout flashes it white, whole, for the length of the +N's
    -- flight. The halo is a few frames outside the cell, fainter the further
    -- out, drawn on the same part.
    fullFill = fullRhythm cfg
    stalled = maybe False (\l -> st.roundTime - l > cfg.rhythmGap) st.rhythm.rhLast
    fillFrac = realToFrac (max 0 (min 1 (st.rhythm.rhFill / fullFill))) :: Float
    peak = max 0.3 (realToFrac cfg.chargeThrobPeak) :: Float
    wave = 0.5 + 0.5 * cos (2 * pi * realToFrac (t / max 0.01 cfg.chargeThrobPeriod)) :: Float
    byFill = fillFrac * (0.3 + (peak - 0.3) * wave) * (if stalled then 0.5 else 1)
    flash = maximum (0 : [ realToFrac (1 - (t - po.poStart) / payoutFlight) | po <- st.bonusPayouts, t >= po.poStart, t < po.poStart + payoutFlight ]) :: Float
    g = max byFill flash
    glowCol
      | flash > byFill = Colour 1 1 1 1
      | otherwise = let Colour r gr b _ = stepColour (chargeStep st.charge) in Colour (0.5 + r / 2) (0.5 + gr / 2) (0.5 + b / 2) 1
    -- the current Step's cell on the lens: as 'cellNodes' draws it
    cellL = xOf (fromIntegral (chargeStep st.charge - 1))
    cellR = xOf (fromIntegral (chargeStep st.charge)) - gap
    borderTh = realToFrac cfg.chargeBorderThickness * k :: Float
    haloReach = realToFrac cfg.chargeHaloReach * k :: Float
    -- the part of the border that is drawn: all of it for a payout's flash, else the
    -- Rhythm's fill over a full one, from the top-left corner clockwise
    shownFrac = if flash > byFill then 1 else fillFrac
    glow
      | g <= 0.003 || cellR - cellL < 1e-3 = []
      | otherwise = frameNodes 0 borderTh g
          <> concat [ frameNodes (negate (haloReach * i / 3)) (haloReach / 3) (g * a) | (i, a) <- haloLayers ]
    haloLayers :: [(Float, Float)]
    haloLayers = [(1, 0.5), (2, 0.25), (3, 0.12)]
    -- the first @shownFrac@ of a frame of the current Step's cell, @th@ thick and @off@
    -- in from its edge (outside it when negative), along its perimeter: the top
    -- side left to right, the right side down, the bottom side right to left, the
    -- left side up
    frameNodes :: Float -> Float -> Float -> [Node]
    frameNodes off th a =
      let w = cellR - cellL
          cx = (cellL + cellR) / 2
          fw = w - 2 * off
          vh = lensH - 2 * off - 2 * th
          hw = w / 2 - off - th / 2
          hh = lensH / 2 - off - th / 2
          col = withAlpha a glowCol
          covered = max 0 (min 1 shownFrac) * (2 * fw + 2 * vh)
          part i len = max 0 (min len (covered - i))
          top = part 0 fw
          right = part fw vh
          bottom = part (fw + vh) fw
          left = part (2 * fw + vh) vh
          piece x y pw ph = [ Square (at (V2 x y) pw ph) col | pw > 1e-4, ph > 1e-4 ]
      in if th <= 1e-4 || hw <= 0 || hh <= 0 then [] else
          piece (cx - fw / 2 + top / 2) (lensY + hh) top th
          <> piece (cx + hw) (lensY + vh / 2 - right / 2) th right
          <> piece (cx + fw / 2 - bottom / 2) (lensY - hh) bottom th
          <> piece (cx - hw) (lensY - vh / 2 + left / 2) th left
    withAlpha a (Colour r gg b _) = Colour r gg b a
    -- the Bonus counter: the Bonus less the payouts that have not landed, in gold
    -- for a moment after one lands
    shown = st.bonus - sum [ po.poAmount | po <- st.bonusPayouts, t < payoutArrival po ]
    counterText = "Bonus " <> show (max 0 shown)
    landed = any (\po -> t >= payoutArrival po && t < payoutEnd po) st.bonusPayouts
    counterCol = if landed then hexColour "#f2c14a" else textCol
    -- a payout's +N: from the middle to the counter, easing
    counterX = negate barW / 2 - labelGap - 0.25
    flight po
      | age < 0 || age >= payoutFlight = []
      | otherwise = [ Text (Transform (V2 (counterX * ease) (lensY + 0.25 * sin (pi * u))) 0 (V2 1 1)) AnchorCentre h [ (ch, stepColour po.poStep) | ch <- "+" <> show po.poAmount ] ]
      where
        age = t - po.poStart
        u = realToFrac (age / payoutFlight) :: Float
        ease = u * u * (3 - 2 * u)

-- | The gap between the label (or the Bonus counter) and the bar, and the bar's
-- width at full size ("Game.ChargeVeil" has the sums).
chargeLabelGap, chargeFullWidth :: Float
chargeLabelGap = realToFrac V.chargeLabelGap
chargeFullWidth = realToFrac V.chargeFullWidth

-- | How much a narrow window shrinks the Charge's lens and strip (1 at full size,
-- at least 0.1): the bar and the counter must fit.
chargeShrink :: Frame -> Float
chargeShrink frame = realToFrac (V.chargeShrinkAt (realToFrac frame.viewport.aspect))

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
  timerRow frame DoublePoints 0 (chargeBarWidth frame / 2 + chargeLabelGap) (max st.doubleLeft (maximum (0 : map (.enemyJackpot) st.enemies))) (max (doubleLongest cfg) (jackpotLongest cfg))
  <> timerRow frame Freeze 1 (chargeBarWidth frame / 2 + chargeLabelGap) (maximum (0 : map (.enemyFrozen) st.enemies)) (max cfg.freezeSeconds (freezeCometLongest cfg))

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
    y = negate halfH + realToFrac hudMargin + realToFrac chargeStripOffset + fromIntegral row * rowPitch
    rowPitch = realToFrac chargeRowPitch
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
