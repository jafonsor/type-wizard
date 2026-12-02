-- | The world of the scene: everything the Camera moves over. In draw order:
-- the background, the dot grid, the Player and Streak Meter, all Enemy squares,
-- then all Words (Draw Order: farthest from the Player first, nearest on top,
-- ties by Enemy id, each over a see-through backing plate), then the Cursor
-- (brackets around the Focused Enemy), then the kill animations.
--
-- The dot grid is anchored to the world: the renderer takes its extent and
-- offset from the Camera centre, so it scrolls with a pan. The background
-- square follows the Camera.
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
import Data.Ord (Down (..), comparing)
import Data.Text qualified as T
import Renderer

import Game.Layout
import Game.Scene.Paint
import Game.Settings (Settings (..))
import Game.State
  ( CursorAnim (..), Enemy (..), Focus (..), GameState (..), KillAnim (..), LabelView (..), MeterView (..), PlusSign (..), Vec2 (..)
  , cursorScaleAt, distanceKey, focusedEnemy, meterViewAt, playerAlphaAt, shotArrival, signEnd, signFlyStart )

-- | The world's nodes at the frame time, back to front, under a Camera with
-- this centre and world height.
worldNodes :: Settings -> Frame -> V2 -> Float -> GameState -> [Node]
worldNodes cfg frame centre worldH st =
  [ Square (at centre (worldH * frame.viewport.aspect + 4) (worldH + 4)) (hexColour cfg.backgroundColour)
  , DotGrid (realToFrac dotSpacing) (realToFrac dotRadius) (hexColour cfg.dotGridColour)
  , Square (at (v2 st.playerPos) (realToFrac playerSize) (realToFrac playerSize)) playerCol
  , meterNodes cfg frame.time st
  ] <> map (enemySquare cfg) st.enemies
    <> concatMap (wordNodes cfg st.focus) (wordsFarthestFirst st)
    <> cursorNodes cfg frame.time st
    <> concatMap (killNodes cfg frame.time) st.killAnims
  where
    Colour pr pg pb _ = hexColour cfg.playerColour
    playerCol = Colour pr pg pb (realToFrac (playerAlphaAt st frame.time))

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
        bx = ex + side * f (cursorRestHalfGap * gapScale)
        bar = Square (at (V2 bx ey) th (f cursorBarHeight)) col
        -- the arm starts at the bar's outer edge and runs towards the Enemy
        arm up = Square (at (V2 (bx + side * (th / 2 - f cursorArmLength / 2)) (ey + up * (f cursorBarHeight / 2 - th / 2))) (f cursorArmLength) th) col

-- | The animations of one Kill at time @t@ (the frame time; the builder's
-- clock is the records' clock, see "Game.KillAnim"), in draw order: the dying
-- Enemy's square (no Word) until the Shot arrives, the Shot, then the Plus
-- Signs. Nothing before the record's own parts begin or after they end.
--
-- The Shot is a triangle 'shotLength' long (its centre travels from the
-- Player to the Enemy's position with quadratic ease-out, pointing along
-- travel) in the 'shotColour' of the Streak after the Kill, by the group size at
-- the Kill. When it arrives
-- the Enemy square goes and the signs appear at the Enemy's position plus
-- their offset, hold, then fly to the Player with quadratic ease-in, each
-- after its own delay (so one after another), shrinking to 'plusShrinkScale'
-- and fading over the last 'plusShrinkTime' of the flight, and are gone on
-- reaching the Player.
killNodes :: Settings -> Double -> KillAnim -> [Node]
killNodes cfg t k = dying <> shot <> concatMap sign k.kaSigns
  where
    shotCol = rampColour cfg k.kaGroup k.kaStreak
    arrival = shotArrival k
    from = v2 k.kaFrom
    to = v2 k.kaTo
    V2 fx fy = from
    V2 tx ty = to
    (dx, dy) = (tx - fx, ty - fy)
    dying =
      [ Square (at to (realToFrac enemySize) (realToFrac enemySize)) (stageColour cfg k.kaStage) | t < arrival ]
    shot =
      [ Triangle (Transform (lerpV from to (realToFrac (easeOut p))) (atan2 dy dx) (V2 (realToFrac shotLength) (realToFrac shotWidth))) shotCol
      | t < arrival
      , let p = clamp01 ((t - k.kaStart) / k.kaShotDur) ]
    sign p
      | t < arrival || t >= signEnd k p = []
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

-- | An Enemy square in its Stage's colour.
enemySquare :: Settings -> Enemy -> Node
enemySquare cfg e = Square (at (v2 e.enemyPos) (realToFrac enemySize) (realToFrac enemySize)) (stageColour cfg e.enemyStage)

-- | The Enemies in Word draw order (Draw Order): farthest from the Player
-- (Enemy centre to Player centre) first, nearest last so it is on top; ties
-- (equal to a millionth of a unit, like the Focus choice) go to the lower
-- Enemy id first. Evaluated each frame here, not in the state.
wordsFarthestFirst :: GameState -> [Enemy]
wordsFarthestFirst st = sortBy (comparing (Down . distanceKey st) <> comparing (.enemyId)) st.enemies

-- | A Word: a backing plate in the background colour at the settings'
-- 'wordPlateOpacity' (sized to the text plus 'wordPlatePadX' and
-- 'wordPlatePadY'), then the Word, fully opaque, centred 'wordOffset' below the
-- Enemy's centre. Letters are default-coloured, except on the Focused Enemy:
-- its first k are typed-coloured and, when Locked, letter k (the expected
-- one) is Lock-coloured.
wordNodes :: Settings -> Focus -> Enemy -> [Node]
wordNodes cfg foc e =
  [ Square (at (V2 x wy) (realToFrac pw) (realToFrac ph)) (Colour r g b (realToFrac cfg.wordPlateOpacity))
  , Text (Transform (V2 x wy) 0 (V2 1 1)) AnchorCentre (realToFrac wordCapHeight)
      [ (c, letterColour i) | (i, c) <- zip [0 ..] (T.unpack e.enemyWord) ]
  ]
  where
    V2 x y = v2 e.enemyPos
    wy = y - realToFrac wordOffset
    (pw, ph) = wordPlateSize (T.length e.enemyWord)
    Colour r g b _ = hexColour cfg.backgroundColour
    letterColour :: Int -> Colour
    letterColour i = hexColour $ case foc of
      Focused i' k | i' == e.enemyId, i < k -> cfg.letterTypedColour
      Locked i' k
        | i' == e.enemyId, i < k -> cfg.letterTypedColour
        | i' == e.enemyId, i == k -> cfg.letterLockColour
      _ -> cfg.letterDefaultColour
