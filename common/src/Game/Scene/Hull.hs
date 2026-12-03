-- | The hull of a Mini-boss, drawn as field pixels (spec section 15): a diamond
-- outline in the Stage's colour, cut into one plate per Word of its list, with
-- a core inside. Each completed Word dims its plate, and the core shrinks as
-- Words go. Every part is a row of 'Square's one field pixel tall, so the hull
-- is made of the same pixels as the rest of the field and needs no image.
--
-- The plates start at the top and go round clockwise, one for each Word, a
-- pixel apart. The outline is about two pixels thick across (four along a row).
module Game.Scene.Hull
  ( hullNodes
  ) where

import Renderer

import Game.Layout (fieldPixel, miniHullHeight, miniHullWidth)

-- | The hull's nodes, centred on the origin: the Stage's colour, the number of
-- plates (Words at the start), how many are done, and the core's share left
-- (0 to 1; 'Nothing' draws no core, for the hull of a Mini-boss that is going).
hullNodes :: Colour -> Int -> Int -> Maybe Double -> [Node]
hullNodes (Colour r g b _) plates done core = ring <> maybe [] coreNodes core
  where
    px = realToFrac fieldPixel :: Float
    halfW = miniHullWidth / 2 / fieldPixel
    halfH = miniHullHeight / 2 / fieldPixel
    rows = [ fromIntegral j + 0.5 | j <- [floor (negate halfH) - 1 .. ceiling halfH :: Int] ] :: [Double]
    thick = 4 :: Int
    ring =
      [ Square (Transform (V2 (px * (fromIntegral (x0 + x1) / 2)) (px * realToFrac y)) 0 (V2 (px * fromIntegral (x1 - x0)) px))
          (Colour r g b (if plate < done then 0.16 else 1))
      | y <- rows, abs y <= halfH
      , let outer = max 1 (ceiling (halfW * (1 - abs y / halfH))) :: Int
      , (a, c) <- [(negate outer, min (negate outer + thick) 0), (max (outer - thick) 0, outer)]
      , (x0, x1, plate) <- merged [ (x, p) | x <- [a .. c - 1], Just p <- [hullPlateAt plates (fromIntegral x + 0.5) y] ] ]
    coreNodes left =
      [ Square (Transform (V2 0 (px * realToFrac y)) 0 (V2 (px * fromIntegral (2 * outer)) px)) (Colour (mixW r) (mixW g) (mixW b) 1)
      | y <- rows
      , let ch = halfH * k
            outer = ceiling (halfW * k * (1 - abs y / ch)) :: Int
      , abs y <= ch, outer > 0 ]
      where
        k = 0.18 + 0.26 * max 0 (min 1 left)
        mixW c = (c + 1) / 2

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
