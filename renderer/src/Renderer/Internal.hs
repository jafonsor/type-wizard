{-# OPTIONS_GHC -Wno-partial-fields #-}

-- | The pure layer of the renderer: the scene types, the flatten from a node
-- tree to instances, the camera matrix and the packed buffer. It is exposed
-- for the tests (spec section 13) and for the "Renderer" module; the game
-- code imports "Renderer" only.
--
-- /Units./ The world is measured in world units; the Camera shows a fixed
-- 'cameraWorldHeight' of them from top to bottom and a width that follows the
-- aspect ratio; the overlay shows 'cameraOverlayHeight' of its own units, so
-- that the HUD keeps its own pixel size whatever the world's. +x is right and +y is up. Rotation is counter-clockwise, in
-- radians. A 'Triangle' of rotation 0 points along +x.
--
-- /Sprites./ A 'Sprite' is a pixel-art ship (or the Shot) that the JS side
-- makes once at start-up, as 'spriteDirections' images for each 'Shape', and
-- tints with the node's colour. The image is 'spritePixels' game pixels on a
-- side; the node's scale is that size in units (a field game pixel is 1/16
-- unit, so 2.25). The direction is whole: image @d@ points @d@ steps of a
-- full turn over 'spriteDirections' counter-clockwise from +x ('directionOf').
--
-- /Text./ A glyph cell is 'glyphAspect' wide and 1 tall in units of the
-- text's height argument (the bitmap font's 8 by 16 pixels). The cell is centred on the text's position
-- vertically; 'Anchor' places the line horizontally.
--
-- /Buffer layout./ One frame is a flat sequence of 'Float's: a header of
-- 'headerFloats' (the world matrix, then the overlay matrix, each a column
-- major 3x3), then 'instanceFloats' per instance, in draw order. See
-- 'instanceFields'.
module Renderer.Internal
  ( -- * Public types (re-exported by "Renderer")
    V2 (..)
  , Transform (..)
  , Colour (..)
  , Anchor (..)
  , Node (..)
  , Shape (..)
  , Camera (..)
  , Scene (..)
  , Viewport (..)
  , Frame (..)
    -- * Flatten
  , Affine (..)
  , identityAffine
  , fromTransform
  , composeAffine
  , applyAffine
  , Kind (..)
  , Space (..)
  , Instance (..)
  , flatten
  , glyphAspect
  , glyphIndex
  , spriteDirections
  , spritePixels
  , directionOf
  , spriteIndex
    -- * Camera
  , cameraMatrix
  , overlayMatrix
    -- * Packing
  , headerFloats
  , instanceFloats
  , instanceFields
  , packScene
  , packInstance
  ) where

import Data.Char (ord)

data V2 = V2 Float Float
  deriving stock (Eq, Show)

data Transform = Transform { position :: V2, rotation :: Float, scale :: V2 }
  deriving stock (Eq, Show)

-- | Straight RGBA, 0 to 1.
data Colour = Colour Float Float Float Float
  deriving stock (Eq, Show)

-- | The shapes the JS side makes images of: the Player's hull (white, with a
-- hole in the middle) and its engine, an Enemy's dart (with a fainter tail)
-- and the Shot. The order is the atlas's: JS makes them in it.
data Shape = ShipHull | ShipEngine | Dart | ShotArrow
  deriving stock (Eq, Show, Enum, Bounded)

data Anchor = AnchorLeft | AnchorCentre | AnchorRight
  deriving stock (Eq, Show)

data Node
  = Group Transform [Node]
  | Square Transform Colour
  | Triangle Transform Colour
  | Sprite Transform Shape Int Colour
    -- ^ the image of the 'Shape' for this direction (see 'directionOf'), tinted
  | Text Transform Anchor Float [(Char, Colour)]
  deriving stock (Eq, Show)

data Camera = Camera { cameraCentre :: V2, cameraWorldHeight :: Float, cameraOverlayHeight :: Float }
  deriving stock (Eq, Show)

data Scene = Scene { sceneCamera :: Camera, sceneWorld :: [Node], sceneOverlay :: [Node] }
  deriving stock (Eq, Show)

-- | The canvas size in CSS pixels, and width over height.
data Viewport = Viewport { width :: Float, height :: Float, aspect :: Float }
  deriving stock (Eq, Show)

-- | What the pull function gets each frame: the viewport and the rAF
-- timestamp in seconds.
data Frame = Frame { viewport :: Viewport, time :: Double }
  deriving stock (Eq, Show)

-- | A 2D affine map: @(x, y) -> (a x + c y + tx, b x + d y + ty)@.
data Affine = Affine !Float !Float !Float !Float !Float !Float
  deriving stock (Eq, Show)

identityAffine :: Affine
identityAffine = Affine 1 0 0 1 0 0

-- | Translate by the position after rotating and scaling: @T * R * S@.
fromTransform :: Transform -> Affine
fromTransform (Transform (V2 px py) r (V2 sx sy)) =
  Affine (c * sx) (s * sx) (negate s * sy) (c * sy) px py
  where
    c = cos r
    s = sin r

-- | @composeAffine parent child@ applies the child first, then the parent.
composeAffine :: Affine -> Affine -> Affine
composeAffine (Affine pa pb pc pd px py) (Affine qa qb qc qd qx qy) =
  Affine
    (pa * qa + pc * qb)
    (pb * qa + pd * qb)
    (pa * qc + pc * qd)
    (pb * qc + pd * qd)
    (pa * qx + pc * qy + px)
    (pb * qx + pd * qy + py)

applyAffine :: Affine -> V2 -> V2
applyAffine (Affine a b c d tx ty) (V2 x y) = V2 (a * x + c * y + tx) (b * x + d * y + ty)

-- | What one instance is. The shape is drawn in the unit square centred on
-- the origin: a 'Square' fills it, a 'Triangle' has its base on the left
-- edge and its apex at the middle of the right edge, a 'Glyph' is the font
-- atlas cell for the given index, and a 'Sprite' the sprite atlas cell for the
-- given index ('spriteIndex').
data Kind = KSquare | KTriangle | KGlyph Int | KSprite Int
  deriving stock (Eq, Show)

-- | World instances use the Camera, overlay instances do not.
data Space = World | Overlay
  deriving stock (Eq, Show)

data Instance = Instance
  { kind :: Kind
  , space :: Space
  , affine :: Affine
  , colour :: Colour
  }
  deriving stock (Eq, Show)

-- | The width of a glyph over its height: the bitmap font's 8 pixels over 16.
-- At a text height of 1 a letter is 0.5 wide and 1 tall, which a field game
-- pixel (0.0625) makes 8 by 16 pixels. The JS atlas holds glyphs of this shape.
glyphAspect :: Float
glyphAspect = 0.5

-- | The atlas index of a character: printable ASCII from @!@ (0) to @~@ (93).
-- A space has no instance. Anything else draws as @?@.
glyphIndex :: Char -> Maybe Int
glyphIndex ' ' = Nothing
glyphIndex ch
  | o > 32 && o < 127 = Just (o - 33)
  | otherwise = Just (ord '?' - 33)
  where
    o = ord ch

-- | The images made for each 'Shape': one per direction.
spriteDirections :: Int
spriteDirections = 64

-- | An image is this many game pixels on a side (the JS side makes them so).
spritePixels :: Int
spritePixels = 36

-- | The direction (0 up to 'spriteDirections' less 1) nearest an angle, in
-- radians counter-clockwise from +x.
directionOf :: Double -> Int
directionOf a = round (a / (2 * pi) * fromIntegral spriteDirections) `mod` spriteDirections

-- | The sprite atlas cell of a shape's image for a direction (taken modulo
-- 'spriteDirections').
spriteIndex :: Shape -> Int -> Int
spriteIndex sh d = fromEnum sh * spriteDirections + d `mod` spriteDirections

-- | The draw order: 'sceneWorld' in tree order, then 'sceneOverlay'.
flatten :: Scene -> [Instance]
flatten (Scene _ world overlay) =
  concatMap (node World identityAffine) world
    <> concatMap (node Overlay identityAffine) overlay
  where
    node :: Space -> Affine -> Node -> [Instance]
    node sp parent = \case
      Group t kids -> concatMap (node sp (composeAffine parent (fromTransform t))) kids
      Square t c -> [Instance KSquare sp (composeAffine parent (fromTransform t)) c]
      Triangle t c -> [Instance KTriangle sp (composeAffine parent (fromTransform t)) c]
      Sprite t sh d c -> [Instance (KSprite (spriteIndex sh d)) sp (composeAffine parent (fromTransform t)) c]
      Text t anchor h chars ->
        let base = composeAffine parent (fromTransform t)
            adv = glyphAspect * h
            total = adv * fromIntegral (length chars)
            start = case anchor of
              AnchorLeft -> 0
              AnchorCentre -> negate total / 2
              AnchorRight -> negate total
        in [ Instance (KGlyph g) sp (composeAffine base (Affine adv 0 0 h gx 0)) c
           | (i, (ch, c)) <- zip [0 :: Int ..] chars
           , Just g <- [glyphIndex ch]
           , let gx = start + (fromIntegral i + 0.5) * adv
           ]

-- | World to clip space, column-major 3x3: the Camera centre goes to the
-- middle of the screen, 'cameraWorldHeight' spans the height, and the width
-- follows the aspect ratio.
cameraMatrix :: Float -> Camera -> [Float]
cameraMatrix asp (Camera (V2 cx cy) worldHeight _) =
  [ sx, 0, 0
  , 0, sy, 0
  , negate cx * sx, negate cy * sy, 1
  ]
  where
    h = max 1e-6 worldHeight
    sy = 2 / h
    sx = sy / max 1e-6 asp

-- | The same for the overlay: the origin is the middle of the screen, the
-- Camera's centre and world height are ignored, 'cameraOverlayHeight' spans the
-- height.
overlayMatrix :: Float -> Camera -> [Float]
overlayMatrix asp (Camera _ _ overlayHeight) = cameraMatrix asp (Camera (V2 0 0) overlayHeight overlayHeight)

-- | Floats before the first instance: two 3x3 matrices.
headerFloats :: Int
headerFloats = 18

-- | Floats per instance.
instanceFloats :: Int
instanceFloats = 13

-- | The instance layout, in order: kind (0 square, 1 triangle, 2 glyph, 3
-- sprite), glyph or sprite index (0 for the others), space (0 world, 1 overlay), the
-- affine @a b c d tx ty@, and the colour @r g b a@. @instanceFields@ names
-- them for the JS side to read the same layout.
instanceFields :: [String]
instanceFields = ["kind", "glyph", "space", "a", "b", "c", "d", "tx", "ty", "r", "g", "b", "a"]

packInstance :: Instance -> [Float]
packInstance (Instance k sp (Affine a b c d tx ty) (Colour r g bl al)) =
  [kindCode, glyph, spaceCode, a, b, c, d, tx, ty, r, g, bl, al]
  where
    (kindCode, glyph) = case k of
      KSquare -> (0, 0)
      KTriangle -> (1, 0)
      KGlyph i -> (2, fromIntegral i)
      KSprite i -> (3, fromIntegral i)
    spaceCode = case sp of
      World -> 0
      Overlay -> 1

-- | The whole frame: the header, then every instance. The first component is
-- the instance count.
packScene :: Float -> Scene -> (Int, [Float])
packScene asp scene = (length insts, header <> concatMap packInstance insts)
  where
    insts = flatten scene
    header = cameraMatrix asp (sceneCamera scene) <> overlayMatrix asp (sceneCamera scene)
