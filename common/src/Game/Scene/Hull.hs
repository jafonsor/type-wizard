-- | The hull of a Mini-boss or Boss, drawn as field pixels (spec section 15): an
-- outline in the Stage's colour, cut into one plate per Word of its list, with
-- inner shapes of the Stage colour mixed half with white. Each completed Word
-- dims its plate, and the core shrinks as Words go. Every part is a row of
-- 'Square's one field pixel tall, so the hull is made of the same pixels as the
-- rest of the field and needs no image.
--
-- A Mini-boss's hull is a diamond with a diamond core. A Boss's is a hexagon
-- (flat top and bottom, points left and right) with a ring inside it, which
-- fades as the Words go, and a core that shrinks and fades in and out.
--
-- The plates start at the top and go round clockwise, one for each Word, a
-- pixel apart. The diamond's outline is about two pixels thick across (four
-- along a row), the hexagon's about three (six along a row, five rows at the top
-- and bottom).
module Game.Scene.Hull
  ( hullNodes
  , hexagonMark
  , hexNut
  , powerRing
  , powerIcon
  , jackpotDiamonds
  , bombIcon
  , frozenHexagon
  , cometNodes
  ) where

import Renderer

import Game.Enemy (HullShape (..))
import Game.Power (Power (..))
import Game.Save (CometKind)
import Game.Save qualified as Save
import Game.Layout (bossHullHeight, bossHullWidth, fieldPixel, miniHullHeight, miniHullWidth)

-- | The hull's nodes, centred on the origin: its shape, the Stage's colour, the
-- number of plates (Words at the start), how many are done, the core's share
-- left (0 to 1; 'Nothing' draws no core, no ring), and the pulse (0 to 1: how
-- bright a Boss's core is just now; a diamond's core does not pulse).
hullNodes :: HullShape -> Colour -> Int -> Int -> Maybe Double -> Double -> [Node]
hullNodes shape (Colour r g b _) plates done core pulse = ring <> maybe [] inner core
  where
    px = realToFrac fieldPixel :: Float
    (hullW, hullH) = case shape of
      Diamond -> (miniHullWidth, miniHullHeight)
      Hexagon -> (bossHullWidth, bossHullHeight)
    halfW = hullW / 2 / fieldPixel
    halfH = hullH / 2 / fieldPixel
    -- how much narrower than its widest the shape is at its top and bottom
    taper = case shape of
      Diamond -> 1
      Hexagon -> 0.5
    rowsOf h = [ fromIntegral j + 0.5 | j <- [floor (negate h) - 1 .. ceiling h :: Int] ] :: [Double]
    rows = [ y | y <- rowsOf halfH, abs y <= halfH ]
    -- half the width of the shape scaled by k, at height y (pixels)
    extent k y = ceiling (halfW * k * (1 - taper * abs y / (halfH * k))) :: Int
    outerAt k y = max 1 (extent k y)
    (thick, flatRows) = case shape of
      Diamond -> (4, 0)
      Hexagon -> (6, 5) :: (Int, Double)
    ring =
      [ Square (Transform (V2 (px * (fromIntegral (x0 + x1) / 2)) (px * realToFrac y)) 0 (V2 (px * fromIntegral (x1 - x0)) px))
          (Colour r g b (if plate < done then 0.16 else 1))
      | y <- rows
      , let outer = outerAt 1 y
            flat = abs y > halfH - flatRows
            spans
              | flat = [(negate outer, outer)]
              | otherwise = [(negate outer, min (negate outer + thick) 0), (max (outer - thick) 0, outer)]
      , (a, c) <- spans
      , (x0, x1, plate) <- merged [ (x, p) | x <- [a .. c - 1], Just p <- [hullPlateAt plates (fromIntegral x + 0.5) y] ] ]
    mixW c = (c + 1) / 2
    light :: Double -> Colour
    light al = Colour (mixW r) (mixW g) (mixW b) (realToFrac al)
    filled k al = [ Square (Transform (V2 0 (px * realToFrac y)) 0 (V2 (px * fromIntegral (2 * extent k y)) px)) (light al)
                  | y <- rows, abs y <= halfH * k, extent k y > 0 ]
    inner left = case shape of
      Diamond -> filled (0.18 + 0.26 * clamp left) 1
      Hexagon -> ringNodes left <> filled (0.12 + 0.26 * clamp left) (0.65 + 0.35 * pulse)
    -- the ring: a hexagon at 0.61 of the hull, three pixels thick along a row,
    -- fading with the Words
    ringNodes left =
      [ Square (Transform (V2 (px * (fromIntegral (a + c) / 2)) (px * realToFrac y)) 0 (V2 (px * fromIntegral (c - a)) px)) (light (0.3 + 0.7 * clamp left))
      | y <- rows, abs y <= halfH * 0.61
      , let outer = outerAt 0.61 y
            spans
              | abs y > halfH * 0.61 - 2 = [(negate outer, outer)]
              | otherwise = [(negate outer, negate outer + 3), (outer - 3, outer)]
      , (a, c) <- spans ]
    clamp = max 0 . min 1

-- | A small filled hexagon, @size@ wide, centred on a place, in one colour: the
-- Boss's mark on the HUD's Stage progress strip.
hexagonMark :: V2 -> Float -> Colour -> Node
hexagonMark place size c = Group (Transform place 0 (V2 1 1))
  [ Square (Transform (V2 0 (fromIntegral k * h)) 0 (V2 (size * w) h)) c
  | (k, w) <- zip [2, 1, 0, -1, -2 :: Int] [0.5, 0.75, 1, 0.75, 0.5] ]
  where h = size * 0.17

-- | A hex nut, @size@ wide, centred on a place, in one colour: a hexagon of the
-- same make as 'hexagonMark' with a hole through its middle. It marks a Bolt
-- Enemy, and is the Bolt on the HUD and the hex nut that flies to the Player.
hexNut :: V2 -> Float -> Colour -> Node
hexNut place size c = Group (Transform place 0 (V2 1 1)) (concatMap row (zip [2, 1, 0, -1, -2 :: Int] [0.5, 0.75, 1, 0.75, 0.5]))
  where
    h = size * 0.17
    hole = size * 0.3
    row (k, w)
      | abs k == 2 = [ Square (Transform (V2 0 y) 0 (V2 (size * w) h)) c ]
      | otherwise =
          [ Square (Transform (V2 (sx * (size * w + hole) / 4) y) 0 (V2 ((size * w - hole) / 2) h)) c | sx <- [-1, 1] ]
      where y = fromIntegral k * h

-- | The ring round a Power Enemy, centred on a place: a ring of squares in the
-- Power's colour, @radius@ from the centre, at an opacity (0 to 1) that the
-- caller fades in and out.
powerRing :: V2 -> Float -> Colour -> Float -> Node
powerRing place radius (Colour r g b _) alpha = Group (Transform place 0 (V2 1 1))
  [ Square (Transform (V2 (radius * cos a) (radius * sin a)) 0 (V2 side side)) (Colour r g b alpha)
  | k <- [0 .. ringSquares - 1]
  , let a = 2 * pi * fromIntegral k / fromIntegral ringSquares :: Float ]
  where
    side = realToFrac (2 * fieldPixel) :: Float
    ringSquares = 28 :: Int

-- | The four diamonds round an Enemy under a Jackpot (spec section 15), centred on
-- a place, @radius@ from the centre above, below and to each side: squares turned
-- a quarter, @side@ wide, in the colour given at an opacity (0 to 1) that the
-- caller fades in and out.
jackpotDiamonds :: V2 -> Float -> Float -> Colour -> Float -> Node
jackpotDiamonds (V2 x y) radius side (Colour r g b _) alpha = Group (Transform (V2 0 0) 0 (V2 1 1))
  [ Square (Transform (V2 (x + dx) (y + dy)) (pi / 4) (V2 side side)) (Colour r g b alpha)
  | (dx, dy) <- [(radius, 0), (-radius, 0), (0, radius), (0, -radius)] ]

-- | A Power's icon, drawn in square pixels @px@ wide, centred on a place: a
-- heart for restoring a Life, "x2" for double Points (spec section 15).
powerIcon :: Power -> V2 -> Float -> Colour -> Node
powerIcon power (V2 cx cy) px c = Group (Transform (V2 0 0) 0 (V2 1 1))
  [ Square (Transform (V2 (cx + (fromIntegral x + 0.5 - w / 2) * px) (cy + (h / 2 - fromIntegral y - 0.5) * px)) 0 (V2 px px)) c
  | (y, row) <- zip [0 :: Int ..] rows, (x, '#') <- zip [0 :: Int ..] row ]
  where
    rows = case power of
      Restore ->
        [ ".##.##."
        , "#######"
        , "#######"
        , ".#####."
        , "..###.."
        , "...#..." ]
      Freeze ->
        [ "...#..."
        , ".#.#.#."
        , "..###.."
        , "#######"
        , "..###.."
        , ".#.#.#."
        , "...#..." ]
      PushBack ->
        [ "###.###"
        , "##...##"
        , "#.#.#.#"
        , "...#..."
        , "#.#.#.#"
        , "##...##"
        , "###.###" ]
      DoublePoints ->
        [ "#...#.###"
        , ".#.#....#"
        , "..#...###"
        , ".#.#..#.."
        , "#...#.###" ]
    w = fromIntegral (maximum (map length rows)) :: Float
    h = fromIntegral (length rows) :: Float

-- | A Bomb, drawn in square pixels @px@ wide, centred on a place: a round body
-- with a fuse and a spark (spec section 16: the Bomb places of the HUD and the
-- Trader Outpost's card). With @lit@ False only the outline of the body is drawn
-- (an empty place), without the fuse's spark.
bombIcon :: Bool -> V2 -> Float -> Colour -> Node
bombIcon lit (V2 cx cy) px c = Group (Transform (V2 0 0) 0 (V2 1 1))
  [ Square (Transform (V2 (cx + (fromIntegral x + 0.5 - w / 2) * px) (cy + (h / 2 - fromIntegral y - 0.5) * px)) 0 (V2 px px)) c
  | (y, row) <- zip [0 :: Int ..] rows, (x, ch) <- zip [0 :: Int ..] row, ch == '#' || (lit && ch == '*') ]
  where
    rows = if lit
      then
        [ "......*."
        , ".....#.*"
        , "..####.."
        , ".######."
        , "########"
        , "########"
        , "########"
        , ".######."
        , "..####.." ]
      else
        [ "......*."
        , ".....#.*"
        , "..####.."
        , ".#....#."
        , "#......#"
        , "#......#"
        , "#......#"
        , ".#....#."
        , "..####.." ]
    w = 8 :: Float
    h = fromIntegral (length rows) :: Float

-- | The ice-blue hexagon round a frozen Enemy (spec section 15), centred on a
-- place: an outline of squares, flat top and bottom and points left and right
-- like a Boss's hull, @radius@ from the centre to a point.
frozenHexagon :: V2 -> Float -> Colour -> Node
frozenHexagon place radius c = Group (Transform place 0 (V2 1 1))
  [ Square (Transform (V2 (ax + (bx - ax) * f) (ay + (bz - ay) * f)) 0 (V2 side side)) c
  | k <- [0 .. 5 :: Int]
  , let (ax, ay) = vertex k
        (bx, bz) = vertex (k + 1)
  , j <- [0 .. steps - 1]
  , let f = fromIntegral j / fromIntegral steps ]
  where
    side = realToFrac (2 * fieldPixel) :: Float
    vertex k = let a = pi / 3 * fromIntegral k :: Float in (radius * cos a, radius * sin a)
    -- one square about every 0.7 of its width along the edge, which is as long as the radius
    steps = max 2 (ceiling (radius / (side * 0.7))) :: Int

-- | Runs of equal plates among consecutive cells, as @(start, end, plate)@.
merged :: [(Int, Int)] -> [(Int, Int, Int)]
merged = foldr step []
  where
    step (x, p) ((x0, x1, q) : rest) | q == p && x + 1 == x0 = (x, x1, q) : rest
    step (x, p) rest = (x, x + 1, p) : rest

-- | The plate of the pixel with this centre, in field pixels from the hull's
-- centre: which Word's slice of the outline it lies in, going round clockwise
-- from the top; 'Nothing' on the gap between two plates (never with one).
hullPlateAt :: Int -> Double -> Double -> Maybe Int
hullPlateAt plates x y
  | plates <= 1 = Just 0
  | gap = Nothing
  | otherwise = Just (floor f `mod` plates)
  where
    turn = atan2 x y
    f = (if turn < 0 then turn + 2 * pi else turn) / (2 * pi) * fromIntegral plates
    radius = sqrt (x * x + y * y)
    gap = abs (f - fromIntegral (round f :: Int)) * (2 * pi / fromIntegral plates) * radius < 0.6

-- | A Comet (spec section 15): a round head in its kind's colour (a disc of
-- rows of squares a field pixel tall) with the kind's icon on it in the colour
-- given (the field's own, so it reads as cut out), and behind it, away from where
-- it flies, a trail of squares that shrink and fade. @dir@ is the angle it flies
-- along, in radians. A spoiled Comet (no icon) is the same in grey. Still: nothing
-- moves or spins but the Comet itself.
cometNodes :: CometKind -> V2 -> Float -> Colour -> Bool -> Colour -> Node
cometNodes kind (V2 cx cy) dir (Colour r g b _) withIcon cut = Group (Transform (V2 0 0) 0 (V2 1 1)) (trail <> disc <> icon)
  where
    px = realToFrac fieldPixel :: Float
    radius = 0.65 :: Float
    rows = [ fromIntegral j + 0.5 | j <- [negate (ceiling (radius / px)) .. ceiling (radius / px) - 1 :: Int] ] :: [Float]
    disc =
      [ Square (Transform (V2 cx (cy + y * px)) 0 (V2 (2 * w) px)) (Colour r g b 1)
      | y <- rows
      , let h = abs y * px
      , h < radius
      , let w = sqrt (radius * radius - h * h) ]
    steps = 8 :: Int
    trail =
      [ Square (Transform (V2 (cx - cos dir * d) (cy - sin dir * d)) 0 (V2 side side)) (Colour r g b (0.6 * (1 - k)))
      | i <- [1 .. steps]
      , let k = fromIntegral i / fromIntegral (steps + 1) :: Float
            d = 0.5 + fromIntegral i * 0.42
            side = radius * 1.6 * (1 - k) ]
    -- the icons Powers and Comets share (spec section 15)
    icon = [ powerIcon (case kind of { Save.Shockwave -> PushBack; Save.Freeze -> Freeze; Save.Jackpot -> DoublePoints }) (V2 cx cy) (1.5 * px) cut | withIcon ]
