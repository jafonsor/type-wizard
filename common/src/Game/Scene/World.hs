-- | The world of the scene: everything the Camera moves over. In draw order:
-- the background, the stars (one layer, a 'Group'), the Player (a 'Group' of
-- its hull and engine) and Lives, all Enemy darts, then all Words (Draw
-- Order: farthest from the Player first, nearest on top, ties by Enemy id, each
-- over a see-through backing plate), then the Cursor (brackets around the
-- Focused Enemy), then the kill animations.
--
-- The stars are fixed in the world ('starNodes'), so they scroll with a pan;
-- the background square follows the Camera. The Player is a white ship with a
-- blue engine facing its 'headingAt'; an Enemy is a dart in its Stage's colour
-- pointing at the Player. Each is one 'Sprite': an image made at start-up for
-- 64 directions and tinted; nothing spins (a heading is eased, never turned
-- continuously) and the stars and the engine are still.
--
-- /Player side./ Right after the Player (before the Enemies) comes one
-- 'Group' at the Player: the Lives under the Player. The
-- Player's colour carries the Hit blink's alpha.
module Game.Scene.World
  ( worldNodes
  ) where

import Data.List (sortBy)
import Data.Bits (shiftR, xor)
import Data.Ord (Down (..), comparing)
import Data.Word (Word64)
import Data.Text qualified as T
import Renderer

import Game.Layout
import Game.Bomb (Blast (..), Challenge (..), blastShown, blastTime)
import Game.Comet (Burst (..), burstShown, burstTime)
import Game.Power (Power (..))
import Game.Reach (Reach (..), hueColour, otherWordsAlpha)
import Game.Scene.Hull (cometNodes, frozenHexagon, hexNut, hullNodes, jackpotDiamonds, powerIcon, powerRing)
import Game.Scene.Menu (goldColour)
import Game.Scene.Paint
import Game.Save (Save (..))
import Game.Settings (Settings (..))
import Game.State
  ( CursorAnim (..), Comet (..), Enemy (..), Focus (..), focusInfo, rangeShown, GameState (..), KillAnim (..), Phase (..), PlusSign (..), StageStatus (..), Vec2 (..)
  , Dying (..), Mini (..), cursorScaleAt, distanceKey, enemyWordOffset, enemyBodySize, hiddenWords, hullShape, isBoss, isMini, shownWords, focusedEnemy, headingAt, hudShown, playerAlphaAt, shotArrival, signEnd, signFlyStart, speedUp, wordVisible )

-- | The world's nodes at the frame time, back to front, under a Camera with
-- this centre and world height.
worldNodes :: Settings -> Frame -> V2 -> Float -> GameState -> [Node]
worldNodes cfg frame centre worldH st =
  [ Square (at centre (worldH * frame.viewport.aspect + 4) (worldH + 4)) (hexColour cfg.backgroundColour)
  , starNodes cfg (if rangeShown st then Just st.reachCircles.rcHue else Nothing) (frame.time, v2 st.playerPos) (speedUp st) centre worldH frame.viewport.aspect
  ]
    -- the lower Words of the lists are below everything but the background and the stars (polish round A4)
    <> concatMap (lowerWordNodes cfg st) (wordsFarthestFirst st)
    <> watermarkNodes cfg frame worldH st
    <> [ playerNodes cfg frame.time st ] <> speedUpRing frame.time st <> reachNodes st <> focusLineNodes st <> [ playerSideNodes frame.time st | hudShown st ]
    <> map (\e -> enemyBody cfg frame.time st.playerPos (restoreFocused st e) e) st.enemies
    <> concatMap (wordNodes cfg st.focus (rangeShown st)) (wordsFarthestFirst st)
    <> cursorNodes cfg frame.time st
    <> concatMap (killNodes cfg frame.time) st.killAnims
    <> challengeNodes' <> blastNodes frame.time st <> burstNodes frame.time st
  where
    -- the field under a Bomb Challenge is dimmed, with the range circle on top
    challengeNodes' = case st.challenge of
      Just ch ->
        Square (at centre (worldH * frame.viewport.aspect + 4) (worldH + 4)) (Colour 0.02 0.025 0.04 0.62)
          : [ rangeRing bombColour st.playerPos cfg.bombRadiusMin 0.4 0 1
            , rangeRing bombColour st.playerPos cfg.bombRadiusMax 0.4 0 1
            , rangeRing bombColour st.playerPos ch.bcDrawn 1 1 1 ]
      Nothing -> []

-- | The Watermark (polish round A5): the Points of the Trader Outpost or the Bolts
-- of the Hangar as a huge faint gold number centred on the ship, drawn right after
-- the stars so everything else, the ship included, is over it. Its size follows the
-- window width (32% of it, from 120 to 420 pixels, as the prototype did), cut down
-- when the digits would be wider than the window. It is a 'Text' of the world, so it
-- is never typed. Nothing outside the Outpost and the Hangar.
watermarkNodes :: Settings -> Frame -> Float -> GameState -> [Node]
watermarkNodes cfg frame worldH st = case amount of
  Nothing -> []
  Just n ->
    let digits = show (max 0 n)
        fontPx = max 120 (min 420 (0.32 * frame.viewport.width))
        tall = 0.8 * fontPx * worldH / max 1 frame.viewport.height
        -- a glyph is half as wide as it is tall
        wide = 0.9 * worldH * frame.viewport.aspect / (0.5 * fromIntegral (length digits))
        V2 px py = v2 st.playerPos
        Colour gr gg gb _ = goldColour
    in [ Text (Transform (V2 px py) 0 (V2 1 1)) AnchorCentre (min tall wide)
           [ (c, Colour gr gg gb (realToFrac cfg.counterOpacity / 100)) | c <- digits ] ]
  where
    amount
      | Just _ <- st.hangarFrom = Just st.savedProgress.bolts
      | st.stageStatus == InBreak, st.phase == Running = Just (st.roundPoints - st.pointsSpent)
      | otherwise = Nothing

-- | The stars: one 'Group' of 'Square's. The world is cut into cells of
-- 'starCell'; each cell holds one star, its place in the cell, size (one in
-- seven is the big one) and brightness all made from the cell's two numbers,
-- so a star is where it was whenever it comes back into view, and no star moves
-- or twinkles. The cells drawn are those that can reach the view.
--
-- In a Speed-up (the frame time and the Player's place) each star is a green-tinted
-- streak of three fading steps along its idle drift's line, streaming away from the
-- Player 'rushStarFactor' times as fast; it is no memory, so the stars are as they
-- were the moment the Speed-up ends.
starNodes :: Settings -> Maybe Double -> (Double, V2) -> Bool -> V2 -> Float -> Float -> Node
starNodes cfg hue (clock, V2 px py) rushing (V2 cx cy) worldH asp = Group (at (V2 0 0) 1 1) (concatMap star cells)
  where
    cell = realToFrac starCell :: Float
    halfH = worldH / 2 + cell
    halfW = worldH * asp / 2 + cell
    cells = [ (i, j) | j <- [floor ((cy - halfH) / cell) .. ceiling ((cy + halfH) / cell)]
                     , i <- [floor ((cx - halfW) / cell) .. ceiling ((cx + halfW) / cell)] ]
    -- the stars' speed: 1 idle, 'rushStarFactor' in a Speed-up
    speed = if rushing then realToFrac (max 1 cfg.rushStarFactor) else 1 :: Float
    -- a streak's length (in cells at speed 1) and the alpha of its steps, head first, fading to about a tenth
    streakLength = 0.024 :: Float
    streakFades = [1, 0.5, 0.1] :: [Float]
    -- with the Focus circle's range shown the stars take the Charge Step's hue (cool blue to warm gold), dimmed to star strength
    Colour r g b _ = case hue of
      Nothing -> hexColour cfg.starColour
      Just h -> let Colour hr hg hb _ = hueColour h in Colour (hr * 0.55) (hg * 0.55) (hb * 0.55) 1
    star (i, j)
      | not rushing = [Square (at (V2 (sx + ux * travel) (sy + uy * travel)) size size) (Colour r g b (alpha * fade))]
      | otherwise =
          -- a Speed-up: the same drift along the same line, 'rushStarFactor' times as fast, drawn as
          -- three steps of a streak whose head is the star's place and whose tail trails towards
          -- the Player, each step fainter (the last about a tenth of the head); all as thin as a
          -- small star, as long as the factor says
          let Colour gr gg gb _ = rushGreen
              tint = Colour (0.4 * r + 0.6 * gr) (0.4 * g + 0.6 * gg) (0.4 * b + 0.6 * gb) 1
              step k fadeK =
                let back = travel - (fromIntegral (k :: Int) + 0.5) * piece
                    Colour tr tg tb _ = tint
                in Square (Transform (V2 (sx + ux * back) (sy + uy * back)) (atan2 dy dx) (V2 piece thin)) (Colour tr tg tb (min 1 (alpha + 0.2) * fade * fadeK))
          in zipWith step [0 ..] streakFades
      where
        V2 sx sy = spot
        dx = sx - px
        dy = sy - py
        dist = max 0.001 (sqrt (dx * dx + dy * dy))
        ux = dx / dist
        uy = dy / dist
        -- the drift: where along its line the star is (0 to 1, looping), how far it has gone, how bright
        u = let w = realToFrac clock * 0.08 * speed + unit 4 in w - fromIntegral (floor w :: Int)
        travel = u * 3 * cell
        fade = 0.35 + 0.65 * sin (pi * u)
        -- the whole streak is 'streakLength' of a cell per unit of speed, in 'length streakFades' pieces
        piece = streakLength * cell * speed / fromIntegral (length streakFades)
        spot = V2 ((fromIntegral i + unit 0) * cell) ((fromIntegral j + unit 1) * cell)
        alpha = 0.45 + 0.55 * unit 3
        unit :: Int -> Float
        unit k = cellHash i j k
        size = realToFrac (if unit 2 > 6 / 7 then starBigSize else starSize)
        thin = realToFrac starSize

-- | The ring that pulses round the Player during a Speed-up.
speedUpRing :: Double -> GameState -> [Node]
speedUpRing clock st
  | speedUp st = [ powerRing (v2 st.playerPos) (1.9 + 0.25 * sin (realToFrac clock * 12)) rushGreen (0.7 + 0.3 * sin (realToFrac clock * 12)) ]
  | otherwise = []

-- | A number in @[0, 1)@ fixed by a cell and a purpose (a mixing of the three
-- integers, the finalizer of MurmurHash3).
cellHash :: Int -> Int -> Int -> Float
cellHash i j k = fromIntegral (mix3 `shiftR` 40) / 16777216
  where
    mix :: Word64 -> Word64
    mix x0 = let x1 = (x0 `xor` (x0 `shiftR` 33)) * 0xff51afd7ed558ccd
                 x2 = (x1 `xor` (x1 `shiftR` 33)) * 0xc4ceb9fe1a85ec53
             in x2 `xor` (x2 `shiftR` 33)
    mix3 = mix (mix (mix (fromIntegral i) + fromIntegral j * 0x9e3779b97f4a7c15) + fromIntegral k * 0xbf58476d1ce4e5b9)

-- | The Focus circle (spec A5): one ring of squares with a faint tint inside, round
-- the Focused Power Enemy's Player or the Focused Comet, as strong as 'Reach' says
-- and in the star hue of the Charge Step. Only in a Stage in play.
reachNodes :: GameState -> [Node]
reachNodes st
  | st.phase /= Running || st.stageStatus /= Fighting || rc.rcShown <= 0.001 = []
  | otherwise = [rangeRing (hueColour rc.rcHue) rc.rcCentre rc.rcRadius (0.8 * rc.rcShown) rc.rcShown 1]
  where rc = st.reachCircles

-- | The thin line from the Focused Enemy to the Player, in the star hue (only
-- while the range displays show, 'rangeShown'; none in a Break).
focusLineNodes :: GameState -> [Node]
focusLineNodes st = case focusedEnemy st of
  Just _ | rangeShown st, st.phase == Running, st.stageStatus == Fighting, len > 0.01 ->
    [Square (Transform (V2 ((px + ex) / 2) ((py + ey) / 2)) (atan2 (ey - py) (ex - px)) (V2 len 0.08)) (withAlphaOf 0.35 (hueColour st.reachCircles.rcHue))]
  _ -> []
  where
    V2 px py = v2 st.playerPos
    V2 ex ey = case focusedEnemy st of { Just e' -> v2 e'.enemyPos; Nothing -> V2 px py }
    len = sqrt ((ex - px) ^ (2 :: Int) + (ey - py) ^ (2 :: Int))
    withAlphaOf a (Colour r g b _) = Colour r g b a

-- | A ring of squares round a place, @radius@ units out, at an opacity (0 to 1)
-- and with its area tinted by as much as the second share (0 to 1), its squares
-- the given times the field pixel pair wide: the Bomb Challenge's range circle
-- and, drawn growing and thicker, its blast.
rangeRing :: Colour -> Vec2 -> Double -> Double -> Double -> Float -> Node
rangeRing (Colour r g b _) centre radius alpha tint thick = Group (at (v2 centre) 1 1) (area <> ring)
  where
    side = realToFrac (2 * fieldPixel) * thick :: Float
    rad = realToFrac radius :: Float
    count = max 12 (ceiling (2 * pi * rad / (side * 3.2))) :: Int
    rowH = 0.5 :: Float
    ring = [ Square (at (V2 (rad * cos a) (rad * sin a)) side side) (Colour r g b (realToFrac alpha * 0.9))
           | k <- [0 .. count - 1], let a = 2 * pi * fromIntegral k / fromIntegral count ]
    area = [ Square (at (V2 0 y) (2 * w) rowH) (Colour r g b (realToFrac (0.07 * tint * alpha)))
           | tint > 0.01
           , n <- [0 .. floor (rad / rowH) :: Int], sy <- [1, -1], n > 0 || sy > 0
           , let y = sy * fromIntegral n * rowH
                 w = sqrt (max 0 (rad * rad - y * y)) ]

-- | The blast ring after a Bomb: it grows to the radius it reached in the first
-- third of 'blastTime' and fades as the time runs out.
blastNodes :: Double -> GameState -> [Node]
blastNodes t st = case st.blast of
  Just b | blastShown t b ->
    let p = max 0 (min 1 ((t - b.blStart) / blastTime))
        grow = 1 - (1 - min 1 (p * 3)) ^ (2 :: Int)
    in [ rangeRing bombColour st.playerPos (b.blFrom + (b.blRadius - b.blFrom) * grow) (1 - p * p) (1 - p) 2 ]
  _ -> []

-- | The bursts of the Comet effects fired lately (spec section 13: the reach is
-- shown only by a burst after the Kill): a ring in the Comet kind's colour round
-- where the Comet died, which grows to its reach in the first third of 'burstTime'
-- and fades as the time runs out.
burstNodes :: Double -> GameState -> [Node]
burstNodes t st =
  [ rangeRing (cometColour b.buKind) b.buCentre (b.buRadius * grow) (1 - p * p) (1 - p) 2
  | b <- st.bursts, burstShown t b, t >= b.buStart
  , let p = max 0 (min 1 ((t - b.buStart) / burstTime))
        grow = 1 - (1 - min 1 (p * 3)) ^ (2 :: Int) ]

-- | The Player: the hull (the Player colour, with the Hit blink's alpha) and the
-- blue engine over it, both facing the heading at time @t@.
playerNodes :: Settings -> Double -> GameState -> Node
playerNodes cfg t st = Group (at (v2 st.playerPos) 1 1)
  [ Sprite (at (V2 0 0) size size) ShipHull dir (withAlpha (hexColour cfg.playerColour))
  , Sprite (at (V2 0 0) size size) ShipEngine dir (withAlpha engineColour)
  ]
  where
    size = realToFrac spriteSize
    dir = directionOf (headingAt t st.heading)
    alpha = realToFrac (playerAlphaAt st t)
    withAlpha (Colour r g b _) = Colour r g b alpha

-- | The Cursor: two square brackets around the Focused Enemy's current
-- position (nothing without a Cursor record or a Focused Enemy). Each is a bar
-- plus two arms pointing at the Enemy, as 'Square's; the bars' centre lines are
-- 'cursorRestHalfGap' times 'cursorScaleAt' from the Enemy's centre, the bars'
-- size and the arms do not scale. Typed colour while Focused, Lock colour while
-- Locked.
cursorNodes :: Settings -> Double -> GameState -> [Node]
cursorNodes cfg t st = case (st.cursor, focusedEnemy st) of
  (Just c, Just e) | c.cuEnemy == e.enemyId -> concatMap (bracket c e) [-1, 1]
  _ -> []
  where
    col = hexColour $ case st.focus of
      Locked _ _ -> cfg.letterLockColour
      _ -> cfg.letterTypedColour
    bracket c e side = [bar, arm 1, arm (-1)]
      where
        gapScale = cursorScaleAt t c
        V2 ex ey = v2 e.enemyPos
        f = realToFrac :: Double -> Float
        th = f cursorThickness
        (barH, restGap)
          | isBoss e = (bossCursorBarHeight, bossCursorRestHalfGap)
          | isMini e = (miniCursorBarHeight, miniCursorRestHalfGap)
          | otherwise = (cursorBarHeight, cursorRestHalfGap)
        bx = ex + side * f (restGap * gapScale)
        bar = Square (at (V2 bx ey) th (f barH)) col
        -- the arm starts at the bar's outer edge and runs towards the Enemy
        arm up = Square (at (V2 (bx + side * (th / 2 - f cursorArmLength / 2)) (ey + up * (f barH / 2 - th / 2))) (f cursorArmLength) th) col

-- | The animations of one Kill at time @t@ (the frame time; the builder's
-- clock is the records' clock, see "Game.KillAnim"), in draw order: the dying
-- Enemy's dart (no Word) until the Shot arrives, then the pieces it breaks into
-- for 'piecesTime', the Shot, then the Plus Signs. Nothing before the record's
-- own parts begin or after they end.
--
-- The Shot is the 'ShotArrow' sprite, 'shotLength' long (its centre travels
-- from the Player to the Enemy's position with quadratic ease-out, pointing
-- along travel) in the 'shotColour' of the Streak after the Kill, by the group
-- size at the Kill. When it arrives the dart goes and breaks into 'pieceCount'
-- squares that fly out and fade (no spin), and the signs appear at the Enemy's
-- position plus their offset, hold, then fly to the Player with quadratic ease-in, each
-- after its own delay (so one after another), shrinking to 'plusShrinkScale'
-- and fading over the last 'plusShrinkTime' of the flight, and are gone on
-- reaching the Player.
killNodes :: Settings -> Double -> KillAnim -> [Node]
killNodes cfg t k = dying <> pieces <> shot <> concatMap sign k.kaSigns
  where
    shotCol = rampColour cfg k.kaGroup k.kaStreak
    arrival = shotArrival k
    from = v2 k.kaFrom
    to = v2 k.kaTo
    V2 fx fy = from
    V2 tx ty = to
    (dx, dy) = (tx - fx, ty - fy)
    dying = case k.kaDying of
      DyingDart -> [ withNut k.kaBolt to (dartAt (stageColour cfg k.kaStage) to (directionOf (realToFrac (atan2 (fy - ty) (fx - tx))))) | t < arrival ]
      DyingHull shape n -> [ Group (Transform to 0 (V2 1 1)) (hullNodes shape (stageColour cfg k.kaStage) n (n - 1) (Just (1 / fromIntegral n)) (pulseAt t)) | t < arrival ]
      Staying -> []
    pu = clamp01 ((t - arrival) / piecesTime)
    Colour sr sg sb _ = stageColour cfg k.kaStage
    pieces =
      [ Square (at (V2 (tx + d * cos a) (ty + d * sin a)) ps ps) (Colour sr sg sb (0.8 * realToFrac (1 - pu)))
      | k.kaDying /= Staying, t >= arrival, t < arrival + piecesTime
      , i <- [0 .. pieceCount - 1]
      , let a = fromIntegral i * 2 * pi / fromIntegral pieceCount + tx
            d = realToFrac (pieceStart + pieceTravel * pu)
            ps = realToFrac pieceSize ]
    shot =
      [ Sprite (at (lerpV from to (realToFrac (easeOut p))) size size) ShotArrow (directionOf (atan2 (realToFrac dy) (realToFrac dx))) shotCol
      | t < arrival
      , let p = clamp01 ((t - k.kaStart) / k.kaShotDur)
            size = realToFrac spriteSize ]
    sign p
      | t < arrival || t >= signEnd k p = []
      | k.kaBolt = [hexNut pos (1.6 * sz) (Colour br bg bb (realToFrac (1 - u)))]
      | otherwise = [Group (Transform pos 0 (V2 sz sz)) [bar 1 th, bar th 1]]
      where
        fly = clamp01 ((t - signFlyStart k p) / k.kaFly)
        start = v2 (Vec2 (k.kaTo.vx + p.psOffset.vx) (k.kaTo.vy + p.psOffset.vy))
        pos = lerpV start from (realToFrac (fly * fly))
        end = signEnd k p
        u = clamp01 ((t - (end - shrink)) / shrink)
        shrink = min plusShrinkTime k.kaFly
        sz = realToFrac (plusSize * (1 - (1 - plusShrinkScale) * u))
        th = realToFrac plusBarThickness
        Colour r g b _ = shotCol
        Colour br bg bb _ = boltColour
        bar w h = Square (Transform (V2 0 0) 0 (V2 w h)) (Colour r g b (realToFrac (1 - u)))

easeOut :: Double -> Double
easeOut p = 1 - (1 - p) * (1 - p)

clamp01 :: Double -> Double
clamp01 = max 0 . min 1

lerpV :: V2 -> V2 -> Float -> V2
lerpV (V2 ax ay) (V2 bx bY) f = V2 (ax + (bx - ax) * f) (ay + (bY - ay) * f)

-- | What the Player carries, one 'Group' at the Player: the Lives (one mark
-- each, under it, the lost ones outlined).
playerSideNodes :: Double -> GameState -> Node
playerSideNodes t st = Group (at (v2 st.playerPos) 1 1) (livesNodes t st)

-- | The Lives, centred under the Player: a white square for each kept Life and
-- an outline (four bars a field pixel thick) for each lost one. The row holds
-- the Lives the Round started with (a hand-made state with more shows them all).
livesNodes :: Double -> GameState -> [Node]
livesNodes t st = concatMap life [0 .. total - 1]
  where
    total = max st.lives st.maxLives
    sz = realToFrac lifeSize :: Float
    pitch = sz + realToFrac lifeGap
    th = realToFrac fieldPixel :: Float
    y = negate (realToFrac lifeOffset)
    -- while a Restore a Life Enemy is Focused its Life slot glows (the first empty one)
    glowing = any (restoreFocused st) st.enemies
    withAlphaOf a (Colour r g b _) = Colour r g b a
    life i
      | i < st.lives = [Square (at (V2 x y) sz sz) lifeColour]
      | otherwise =
          [ Square (at (V2 x y) (sz * 1.8) (sz * 1.8)) (withAlphaOf (realToFrac (0.12 + 0.2 * restorePulse t)) lifeColour) | glowing, i == st.lives ]
          <> [ Square (at (V2 x (y + sy * (sz - th) / 2)) sz th) (if glowing && i == st.lives then lifeColour else lifeOutlineColour) | sy <- [-1, 1] ]
          <> [ Square (at (V2 (x + sx * (sz - th) / 2) y) th (sz - 2 * th)) (if glowing && i == st.lives then lifeColour else lifeOutlineColour) | sx <- [-1, 1] ]
      where x = (fromIntegral i - (fromIntegral total - 1) / 2) * pitch

-- | An Enemy's body: a dart in its Stage's colour, pointing at the Player, or a
-- Mini-boss's or Boss's hull (see "Game.Scene.Hull"), whose plates for the Words
-- done are dimmed and whose core shrinks with the Words left. A Boss's core
-- pulses with the frame time. A frozen Enemy has a hexagon round it, and one under a
-- Jackpot four gold diamonds that fade in and out as a Power's ring does.
enemyBody :: Settings -> Double -> Vec2 -> Bool -> Enemy -> Node
enemyBody cfg t player pulse e
  | e.enemyFrozen > 0 || e.enemyJackpot > 0 = Group (Transform (V2 0 0) 0 (V2 1 1))
      ( [ bodyOf cfg t player pulse e ]
        <> [ frozenHexagon (v2 e.enemyPos) (realToFrac (fst (enemyBodySize e) / 2 + 0.6)) iceColour | e.enemyFrozen > 0 ]
        <> [ jackpotDiamonds (v2 e.enemyPos) (realToFrac (fst (enemyBodySize e) / 2 + 0.9)) 0.35 boltColour
               (realToFrac (0.45 + 0.55 * (0.5 - 0.5 * cos (2 * pi * t / powerPulsePeriod)))) | e.enemyJackpot > 0 ] )
  | otherwise = bodyOf cfg t player pulse e

bodyOf :: Settings -> Double -> Vec2 -> Bool -> Enemy -> Node
bodyOf cfg t _ _ e | Just m <- e.enemyMini =
  Group (Transform (v2 e.enemyPos) 0 (V2 1 1))
    (hullNodes (hullShape e) (stageColour cfg e.enemyStage) m.mbTotal m.mbDone (Just (fromIntegral (m.mbTotal - m.mbDone) / fromIntegral (max 1 m.mbTotal))) (pulseAt t))
bodyOf cfg _ player _ e | Just c <- e.enemyComet =
  cometNodes c.cometKind (v2 e.enemyPos) (realToFrac (atan2 (player.vy - e.enemyPos.vy) (player.vx - e.enemyPos.vx))) (if c.cometSpoiled then cometSpoiledColour else cometColour c.cometKind) (not c.cometSpoiled) (hexColour cfg.backgroundColour)
bodyOf cfg t player pulse e = withPower t pulse e.enemyPower (v2 e.enemyPos) $ withNut e.enemyBolt (v2 e.enemyPos) (dartAt (stageColour cfg e.enemyStage) (v2 e.enemyPos) (directionOf (atan2 (player.vy - e.enemyPos.vy) (player.vx - e.enemyPos.vx))))

-- | A dart in a ring of its Power's colour, with the Power's icon above, when it
-- is a Power Enemy's that still has its Power (spec section 15). The ring fades
-- in and out, 'powerPulsePeriod' seconds for the round.
withPower :: Double -> Bool -> Maybe Power -> V2 -> Node -> Node
withPower _ _ Nothing _ dart = dart
withPower t pulse (Just p) (V2 x y) dart = Group (Transform (V2 0 0) 0 (V2 1 1))
  [ dart
  , powerRing (V2 x y) (realToFrac powerRingRadius) (powerColour p) (realToFrac (0.45 + 0.55 * (0.5 - 0.5 * cos (2 * pi * t / powerPulsePeriod))))
  , powerIcon p (V2 x (y + realToFrac (powerRingRadius + 0.7))) (realToFrac (2 * fieldPixel * (if pulse then 1 + 0.7 * restorePulse t else 1))) (powerColour p) ]

-- | Is this the Focused Enemy and does it carry Restore a Life? Its Power has no
-- range, so instead of the Focus circle its icon pulses and the empty Life slot glows.
restoreFocused :: GameState -> Enemy -> Bool
restoreFocused st e = e.enemyPower == Just Restore && case st.focus of
  Focused i _ -> i == e.enemyId
  _ -> False

-- | The pulse of the Restore icon and Life slot at time @t@, 0 to 1 (fixed, 0.7 s a round).
restorePulse :: Double -> Double
restorePulse t = 0.5 - 0.5 * cos (2 * pi * t / 0.7)

-- | A dart with a hex nut above it when it is a Bolt Enemy's (spec section 15).
withNut :: Bool -> V2 -> Node -> Node
withNut False _ dart = dart
withNut True (V2 x y) dart = Group (Transform (V2 0 0) 0 (V2 1 1))
  [ dart, hexNut (V2 x (y + realToFrac (enemySize / 2 + nutSize / 2 + 0.1))) (realToFrac nutSize) boltColour ]

-- | How bright a Boss's core is at time @t@ (0 to 1): it fades in and out,
-- 'bossPulsePeriod' seconds for the round.
pulseAt :: Double -> Double
pulseAt t = 0.5 - 0.5 * cos (2 * pi * t / bossPulsePeriod)

dartAt :: Colour -> V2 -> Int -> Node
dartAt c p d = Sprite (at p size size) Dart d c
  where size = realToFrac spriteSize

-- | The Enemies in Word draw order (Draw Order): farthest from the Player
-- (Enemy centre to Player centre) first, nearest last so it is on top; ties
-- (equal to a millionth of a unit, like the Focus choice) go to the lower
-- Enemy id first. Evaluated each frame here, not in the state.
wordsFarthestFirst :: GameState -> [Enemy]
wordsFarthestFirst st = sortBy (comparing (Down . distanceKey st) <> comparing (.enemyId)) st.enemies

-- | An Enemy's Words: each a backing plate in the background colour at the
-- settings' 'wordPlateOpacity' (sized to the text plus 'wordPlatePadX' and
-- 'wordPlatePadY'), then the Word, fully opaque, centred 'enemyWordOffset'
-- below the Enemy's centre. Letters are default-coloured, except on the
-- Focused Enemy: its first k are typed-coloured and, when Locked, letter k (the
-- expected one) is Lock-coloured.
--
-- A Mini-boss shows up to 'miniShownWords' Words, the top one as that, the
-- others under it 'miniWordLine' apart at 'miniLowerAlpha' of the opacity and
-- never typed-coloured, and under the last a small square in the Stage's colour
-- for each Word still hidden.
--
-- Only the top Word and the squares are here; the others are 'lowerWordNodes'.
wordNodes :: Settings -> Focus -> Bool -> Enemy -> [Node]
wordNodes cfg foc dimOthers e = fst (wordLayers cfg foc dimOthers e)

-- | The Words of a list below its top one, drawn below everything else (polish
-- round A4) and not at all while the top Word is not Visible.
lowerWordNodes :: Settings -> GameState -> Enemy -> [Node]
lowerWordNodes cfg st e
  | wordVisible st e = snd (wordLayers cfg st.focus (rangeShown st) e)
  | otherwise = []

-- | The nodes of an Enemy's Words: the top Word with the squares for the hidden
-- ones, and the Words below the top one.
wordLayers :: Settings -> Focus -> Bool -> Enemy -> ([Node], [Node])
wordLayers cfg foc dimOthers e = (concat (take 1 ones) <> hidden, concat (drop 1 ones))
  where
    ones = zipWith one [0 :: Int ..] (shownWords e)
    V2 x y = v2 e.enemyPos
    Colour r g b _ = hexColour cfg.backgroundColour
    -- while the Player types (a Focus or a Lock) and the range displays show, the other Enemies' Words dim
    dimmed = dimOthers && maybe False ((/= e.enemyId) . fst) (focusInfo foc)
    lineY i = y - realToFrac (enemyWordOffset e + fromIntegral i * miniWordLine)
    one i w =
      [ Square (at (V2 x (lineY i)) (realToFrac pw) (realToFrac ph)) (Colour r g b (realToFrac cfg.wordPlateOpacity * fade))
      , Text (Transform (V2 x (lineY i)) 0 (V2 1 1)) AnchorCentre (realToFrac wordCapHeight)
          [ (c, dim (letterColour i' )) | (i', c) <- zip [0 ..] (T.unpack w) ]
      ]
      where
        (pw, ph) = wordPlateSize (T.length w)
        fade = (if i == 0 then 1 else realToFrac miniLowerAlpha) * (if dimmed then realToFrac (otherWordsAlpha cfg) else 1)
        dim (Colour cr cg cb ca) = Colour cr cg cb (ca * fade)
        letterColour j
          | i > 0 = hexColour cfg.letterDefaultColour
          | otherwise = hexColour $ case foc of
              Focused i' k | i' == e.enemyId, j < k -> cfg.letterTypedColour
              Locked i' k
                | i' == e.enemyId, j < k -> cfg.letterTypedColour
                | i' == e.enemyId, j == k -> cfg.letterLockColour
              _ -> cfg.letterDefaultColour
    sq = realToFrac miniSquareSize :: Float
    pitch = sq + realToFrac miniSquareGap
    n = hiddenWords e
    squaresY = lineY (length (shownWords e) - 1) - realToFrac (wordCapHeight / 2) - realToFrac miniSquareGap - sq / 2
    Colour sr sg sb _ = stageColour cfg e.enemyStage
    hidden = [ Square (at (V2 (x + (fromIntegral i - (fromIntegral n - 1) / 2) * pitch) squaresY) sq sq) (Colour sr sg sb 1) | isMini e, i <- [0 .. n - 1] ]
