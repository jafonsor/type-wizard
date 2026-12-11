-- | The world of the scene: everything the Camera moves over. In draw order:
-- the background, the stars (one layer, a 'Group'), the Player (a 'Group' of
-- its hull and engine) and Streak Meter, all Enemy darts, then all Words (Draw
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
-- 'Group' at the Player: the Streak Meter (ten dim squares, @(Streak mod group)
-- / group@ of them lit in the 'shotColour' of the Streak, from the left; none
-- at 0), from Bonus 1 the "+N" label beside it, and the Lives under the
-- Player. These are animated from the state's records at @Frame.time@ (see
-- "Game.Meter"): the fill grows, flashes white and empties, the label pops or
-- fades. The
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
import Game.Bomb (Blast (..), blastShown, blastTime, shownRadius)
import Game.Comet (Burst (..), burstShown, burstTime)
import Game.Reach (Reach (..))
import Game.Scene.Hull (cometNodes, frozenHexagon, hexNut, hullNodes, jackpotDiamonds, powerIcon, powerRing)
import Game.Scene.Paint
import Game.Power (Power, reachAt)
import Game.Settings (Settings (..))
import Game.State
  ( CursorAnim (..), Comet (..), Enemy (..), Focus (..), GameState (..), KillAnim (..), LabelView (..), MeterView (..), Phase (..), PlusSign (..), StageStatus (..), Vec2 (..)
  , Dying (..), Mini (..), cursorScaleAt, distanceKey, enemyWordOffset, enemyBodySize, hiddenWords, hullShape, isBoss, isMini, shownWords, focusedEnemy, headingAt, hudShown, meterViewAt, playerAlphaAt, shotArrival, signEnd, signFlyStart )

-- | The world's nodes at the frame time, back to front, under a Camera with
-- this centre and world height.
worldNodes :: Settings -> Frame -> V2 -> Float -> GameState -> [Node]
worldNodes cfg frame centre worldH st =
  [ Square (at centre (worldH * frame.viewport.aspect + 4) (worldH + 4)) (hexColour cfg.backgroundColour)
  , starNodes cfg centre worldH frame.viewport.aspect
  , playerNodes cfg frame.time st
  ] <> reachNodes cfg st <> [ meterNodes cfg frame.time st | hudShown st ]
    <> map (enemyBody cfg frame.time st.playerPos) st.enemies
    <> concatMap (wordNodes cfg st.focus) (wordsFarthestFirst st)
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
            , rangeRing bombColour st.playerPos (shownRadius cfg ch) 1 1 1 ]
      Nothing -> []

-- | The stars: one 'Group' of 'Square's. The world is cut into cells of
-- 'starCell'; each cell holds one star, its place in the cell, size (one in
-- seven is the big one) and brightness all made from the cell's two numbers,
-- so a star is where it was whenever it comes back into view, and no star moves
-- or twinkles. The cells drawn are those that can reach the view.
starNodes :: Settings -> V2 -> Float -> Float -> Node
starNodes cfg (V2 cx cy) worldH asp = Group (at (V2 0 0) 1 1) (map star cells)
  where
    cell = realToFrac starCell :: Float
    halfH = worldH / 2 + cell
    halfW = worldH * asp / 2 + cell
    cells = [ (i, j) | j <- [floor ((cy - halfH) / cell) .. ceiling ((cy + halfH) / cell)]
                     , i <- [floor ((cx - halfW) / cell) .. ceiling ((cx + halfW) / cell)] ]
    Colour r g b _ = hexColour cfg.starColour
    star (i, j) = Square (at (V2 ((fromIntegral i + unit 0) * cell) ((fromIntegral j + unit 1) * cell)) size size) (Colour r g b (0.45 + 0.55 * unit 3))
      where
        unit :: Int -> Float
        unit k = cellHash i j k
        size = realToFrac (if unit 2 > 6 / 7 then starBigSize else starSize)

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

-- | The reach circles (spec section 12) round the Player: all four reaches as
-- faint rings of squares, each Charge Level's own brightening and its area
-- tinted by as much as 'Reach' says it is shown, in the colour of the nearer
-- Freeze or Push back Power. Only in a Stage in play, and nothing when none shows.
reachNodes :: Settings -> GameState -> [Node]
reachNodes cfg st
  | st.phase /= Running || st.stageStatus /= Fighting || st.reachCircles.rcShown <= 0.001 = []
  | otherwise = [Group (at (v2 st.playerPos) 1 1) (concatMap level (zip [1 ..] st.reachCircles.rcLevels))]
  where
    Colour r g b _ = powerColour st.reachCircles.rcPower
    shown = realToFrac st.reachCircles.rcShown :: Float
    side = realToFrac (2 * fieldPixel) :: Float
    level :: (Int, Double) -> [Node]
    level (i, glow) =
      [ Square (at (V2 0 y) (2 * w) rowH) (Colour r g b (0.1 * gl * shown)) | gl > 0.01, (y, w) <- rows ]
      <> [ Square (at (V2 (radius * cos a) (radius * sin a)) side side) (Colour r g b (shown * (0.14 + 0.7 * gl)))
         | k <- [0 .. count - 1], let a = 2 * pi * fromIntegral k / fromIntegral count ]
      where
        gl = realToFrac glow :: Float
        radius = realToFrac (reachAt cfg (5 * i)) :: Float
        count = max 12 (ceiling (2 * pi * radius / (side * 3.2))) :: Int
        rowH = 0.25 :: Float
        rows = [ (y, sqrt (radius * radius - y * y))
               | n <- [0 .. floor (radius / rowH) :: Int]
               , sy <- [1, -1], n > 0 || sy > 0
               , let y = sy * (fromIntegral n * rowH) ]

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
    in [ rangeRing bombColour st.playerPos (b.blRadius * grow) (1 - p * p) (1 - p) 2 ]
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

-- | What the Player carries, one 'Group' at the Player: the Streak Meter (ten
-- squares above it, as many lit as the share of the group the Streak has
-- filled), the Bonus label beside it and the Lives (one mark each, under it,
-- the lost ones outlined).
--
-- The meter is the 'MeterView' at the frame time ('meterViewAt'): the filled
-- share, white during a completion's flash, the label's scale (the Text
-- transform's scale, about its left anchor) and alpha (in its colours). A square
-- that is partly filled (the fill is growing or emptying) is lit that far from
-- its left edge.
meterNodes :: Settings -> Double -> GameState -> Node
meterNodes cfg t st = Group (at (v2 st.playerPos) 1 1) (tracks <> lit <> label <> livesNodes st)
  where
    view = meterViewAt st t
    sq = realToFrac meterSquareSize :: Float
    pitch = sq + realToFrac meterSquareGap
    n = fromIntegral meterSquares :: Float
    y = realToFrac meterOffset
    xAt i = (fromIntegral i - (n - 1) / 2) * pitch
    c = if view.mvWhite then Colour 1 1 1 1 else rampColour cfg view.mvGroup view.mvStreak
    tracks = [ Square (at (V2 (xAt i) y) sq sq) trackColour | i <- [0 .. meterSquares - 1] ]
    share i = max 0 (min 1 (realToFrac view.mvFill * n - fromIntegral i)) :: Float
    lit = [ Square (at (V2 (xAt i - sq / 2 + sq * share i / 2) y) (sq * share i) sq) c
          | i <- [0 .. meterSquares - 1], share i > 0 ]
    label =
      [ Text (Transform (V2 (realToFrac bonusLabelOffset) y) 0 (V2 s s)) AnchorLeft (realToFrac bonusLabelHeight)
          [ (ch, Colour lr lg lb (realToFrac l.lvAlpha)) | ch <- '+' : show l.lvBonus ]
      | Just l <- [view.mvLabel]
      , let s = realToFrac l.lvScale
            Colour lr lg lb _ = rampColour cfg view.mvGroup view.mvStreak ]

-- | The Lives, centred under the Player: a white square for each kept Life and
-- an outline (four bars a field pixel thick) for each lost one. The row holds
-- the Lives the Round started with (a hand-made state with more shows them all).
livesNodes :: GameState -> [Node]
livesNodes st = concatMap life [0 .. total - 1]
  where
    total = max st.lives st.maxLives
    sz = realToFrac lifeSize :: Float
    pitch = sz + realToFrac lifeGap
    th = realToFrac fieldPixel :: Float
    y = negate (realToFrac lifeOffset)
    life i
      | i < st.lives = [Square (at (V2 x y) sz sz) lifeColour]
      | otherwise =
          [ Square (at (V2 x (y + sy * (sz - th) / 2)) sz th) lifeOutlineColour | sy <- [-1, 1] ]
          <> [ Square (at (V2 (x + sx * (sz - th) / 2) y) th (sz - 2 * th)) lifeOutlineColour | sx <- [-1, 1] ]
      where x = (fromIntegral i - (fromIntegral total - 1) / 2) * pitch

-- | An Enemy's body: a dart in its Stage's colour, pointing at the Player, or a
-- Mini-boss's or Boss's hull (see "Game.Scene.Hull"), whose plates for the Words
-- done are dimmed and whose core shrinks with the Words left. A Boss's core
-- pulses with the frame time. A frozen Enemy has a hexagon round it, and one under a
-- Jackpot four gold diamonds that fade in and out as a Power's ring does.
enemyBody :: Settings -> Double -> Vec2 -> Enemy -> Node
enemyBody cfg t player e
  | e.enemyFrozen > 0 || e.enemyJackpot > 0 = Group (Transform (V2 0 0) 0 (V2 1 1))
      ( [ bodyOf cfg t player e ]
        <> [ frozenHexagon (v2 e.enemyPos) (realToFrac (fst (enemyBodySize e) / 2 + 0.6)) iceColour | e.enemyFrozen > 0 ]
        <> [ jackpotDiamonds (v2 e.enemyPos) (realToFrac (fst (enemyBodySize e) / 2 + 0.9)) 0.35 boltColour
               (realToFrac (0.45 + 0.55 * (0.5 - 0.5 * cos (2 * pi * t / powerPulsePeriod)))) | e.enemyJackpot > 0 ] )
  | otherwise = bodyOf cfg t player e

bodyOf :: Settings -> Double -> Vec2 -> Enemy -> Node
bodyOf cfg t _ e | Just m <- e.enemyMini =
  Group (Transform (v2 e.enemyPos) 0 (V2 1 1))
    (hullNodes (hullShape e) (stageColour cfg e.enemyStage) m.mbTotal m.mbDone (Just (fromIntegral (m.mbTotal - m.mbDone) / fromIntegral (max 1 m.mbTotal))) (pulseAt t))
bodyOf cfg _ player e | Just c <- e.enemyComet =
  cometNodes c.cometKind (v2 e.enemyPos) (realToFrac (atan2 (player.vy - e.enemyPos.vy) (player.vx - e.enemyPos.vx))) (if c.cometSpoiled then cometSpoiledColour else cometColour c.cometKind) (not c.cometSpoiled) (hexColour cfg.backgroundColour)
bodyOf cfg t player e = withPower t e.enemyPower (v2 e.enemyPos) $ withNut e.enemyBolt (v2 e.enemyPos) (dartAt (stageColour cfg e.enemyStage) (v2 e.enemyPos) (directionOf (atan2 (player.vy - e.enemyPos.vy) (player.vx - e.enemyPos.vx))))

-- | A dart in a ring of its Power's colour, with the Power's icon above, when it
-- is a Power Enemy's that still has its Power (spec section 15). The ring fades
-- in and out, 'powerPulsePeriod' seconds for the round.
withPower :: Double -> Maybe Power -> V2 -> Node -> Node
withPower _ Nothing _ dart = dart
withPower t (Just p) (V2 x y) dart = Group (Transform (V2 0 0) 0 (V2 1 1))
  [ dart
  , powerRing (V2 x y) (realToFrac powerRingRadius) (powerColour p) (realToFrac (0.45 + 0.55 * (0.5 - 0.5 * cos (2 * pi * t / powerPulsePeriod))))
  , powerIcon p (V2 x (y + realToFrac (powerRingRadius + 0.7))) (realToFrac (2 * fieldPixel)) (powerColour p) ]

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
wordNodes :: Settings -> Focus -> Enemy -> [Node]
wordNodes cfg foc e = concat (zipWith one [0 :: Int ..] (shownWords e)) <> hidden
  where
    V2 x y = v2 e.enemyPos
    Colour r g b _ = hexColour cfg.backgroundColour
    lineY i = y - realToFrac (enemyWordOffset e + fromIntegral i * miniWordLine)
    one i w =
      [ Square (at (V2 x (lineY i)) (realToFrac pw) (realToFrac ph)) (Colour r g b (realToFrac cfg.wordPlateOpacity * fade))
      , Text (Transform (V2 x (lineY i)) 0 (V2 1 1)) AnchorCentre (realToFrac wordCapHeight)
          [ (c, dim (letterColour i' )) | (i', c) <- zip [0 ..] (T.unpack w) ]
      ]
      where
        (pw, ph) = wordPlateSize (T.length w)
        fade = if i == 0 then 1 else realToFrac miniLowerAlpha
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
