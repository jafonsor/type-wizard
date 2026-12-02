-- | The sizes of the visual spec (section 9) that the rules also depend on,
-- in world units. The rules behind "Game.State" need them for contact (an
-- Enemy parks where it touches the Player) and the scene builder behind
-- "Game.Scene" for drawing; both import them from here so the picture and the
-- rule cannot disagree.
module Game.Layout
  ( playerSize
  , enemySize
  , contactDistance
  , fieldPixel
  , hudViewHeight
  , wordOffset
  , wordCapHeight
  , glyphAdvance
  , wordTextSize
  , wordPlatePadX
  , wordPlatePadY
  , wordPlateSize
  , dotSpacing
  , dotRadius
  , defaultAspect
  , meterSize
  , meterOffset
  , bonusLabelOffset
  , bonusLabelHeight
  , hudMargin
  , hudTextHeight
  , hintTextHeight
  , lifeSize
  , lifeGap
  , shotLength
  , shotWidth
  , plusSize
  , plusBarThickness
  , plusShrinkTime
  , plusShrinkScale
  , blinkPeriod
  , blinkDimAlpha
  , hitFlashAlpha
  , hitFlashTime
  , meterGrowTime
  , meterFlashTime
  , meterEmptyTime
  , labelPopTime
  , labelPopScale
  , typoFadeTime
  , cursorBarHeight
  , cursorRestHalfGap
  , cursorArmLength
  , cursorThickness
  ) where

-- | The Player is a square of this side.
playerSize :: Double
playerSize = 1.2

-- | An Enemy is a square of this side.
enemySize :: Double
enemySize = 1.0

-- | Centre to centre distance at which the two squares touch (half of each
-- side: 0.6 + 0.5).
contactDistance :: Double
contactDistance = (playerSize + enemySize) / 2

-- | A field game pixel, in world units: the bitmap font is 8 by 16 of them, so
-- a letter is 0.5 wide and 1 tall (spec section 15, ADR 0008). It may cover a
-- fractional number of screen pixels.
fieldPixel :: Double
fieldPixel = 1 / 16

-- | The height in units of the HUD's view, whatever the world's: 416 game
-- pixels from top to bottom, so the HUD's game pixel is the same fraction of
-- the screen as that of a 26-unit view (ADR 0008).
hudViewHeight :: Double
hudViewHeight = 26

-- | A Word is centred this far below its Enemy's centre: far enough that the
-- top of its text is below the lower ends of the Cursor's brackets
-- ('wordOffset' less half of 'wordCapHeight' is more than half of
-- 'cursorBarHeight').
wordOffset :: Double
wordOffset = 1.3

-- | The Word's text height argument: one unit, 16 field game pixels, the
-- bitmap font's height.
wordCapHeight :: Double
wordCapHeight = 1

-- | The renderer's glyph advance: a letter is this wide per unit of text
-- height, the bitmap font's 8 pixels over 16 (README, Renderer).
glyphAdvance :: Double
glyphAdvance = 0.5

-- | Width and height of the text of a Word of this many letters (the letters,
-- not the backing plate). It is centred 'wordOffset' below its Enemy's centre.
-- The Camera brings this rectangle into view, a spawn puts it outside the
-- slide window, and it is what must be partly on screen for a Word to be
-- Visible.
wordTextSize :: Int -> (Double, Double)
wordTextSize n = (glyphAdvance * wordCapHeight * fromIntegral n, wordCapHeight)

-- | The backing plate behind a Word extends this far past the text, left and
-- right, and above and below. Plates draw over the squares; at 'wordOffset' a
-- Word's plate stays clear of its own Enemy's square, its top level with the
-- lower ends of the Cursor's brackets.
wordPlatePadX, wordPlatePadY :: Double
wordPlatePadX = 0.1
wordPlatePadY = 0.05

-- | Width and height of the backing plate of a Word of this many letters.
wordPlateSize :: Int -> (Double, Double)
wordPlateSize n = (w + 2 * wordPlatePadX, h + 2 * wordPlatePadY)
  where (w, h) = wordTextSize n

-- | Dot grid spacing and dot radius.
dotSpacing, dotRadius :: Double
dotSpacing = 2
dotRadius = 0.08

-- | The aspect ratio (width over height) assumed until the page reports the
-- real one: 16:9.
defaultAspect :: Double
defaultAspect = 16 / 9

-- | The Streak Meter: a bar of this width and height ...
meterSize :: (Double, Double)
meterSize = (2, 0.25)

-- | ... centred this far above the Player's centre.
meterOffset :: Double
meterOffset = 1.6

-- | The "+N" label: its left edge sits this far to the right of the Player's
-- centre (past the bar's right end) at the bar's height; its text height.
bonusLabelOffset, bonusLabelHeight :: Double
bonusLabelOffset = 1.4
bonusLabelHeight = 1

-- | The HUD's distance from the screen edges and its text height, in the
-- overlay's units ('hudViewHeight' from top to bottom). The text height is the
-- bitmap font's 16 pixels, so that its pixels are the HUD's own.
hudMargin, hudTextHeight :: Double
hudMargin = 0.6
hudTextHeight = 1

-- | The "Esc: menu" hint's text height. The font has one size, so it is the
-- HUD lines' too; the hint stays apart by its muted colour.
hintTextHeight :: Double
hintTextHeight = 1

-- | A Life square's side (spec section 9) and the gap between two.
lifeSize, lifeGap :: Double
lifeSize = 0.4
lifeGap = 0.2

-- | The Shot is a triangle this long (spec section 9) and this wide.
shotLength, shotWidth :: Double
shotLength = 0.5
shotWidth = 0.3

-- | A Plus Sign is this big (both bars' length) and each bar is this thick,
-- as a fraction of that size.
plusSize, plusBarThickness :: Double
plusSize = 0.5
plusBarThickness = 0.2

-- | Over the last 'plusShrinkTime' seconds of its flight a Plus Sign shrinks
-- to 'plusShrinkScale' times its size and fades out.
plusShrinkTime, plusShrinkScale :: Double
plusShrinkTime = 0.15
plusShrinkScale = 0.3

-- | Hit feedback (spec section 9). The Player alternates full opacity and
-- 'blinkDimAlpha' every 'blinkPeriod' seconds for the whole Grace Period
-- (full first); a full-screen red overlay starts at 'hitFlashAlpha' and
-- decays linearly to 0 over 'hitFlashTime'. Fixed, not settings.
blinkPeriod, blinkDimAlpha, hitFlashAlpha, hitFlashTime :: Double
blinkPeriod = 0.1
blinkDimAlpha = 0.25
hitFlashAlpha = 0.3
hitFlashTime = 0.3

-- | Streak Meter animations (spec section 9), all linear: the fill grows over
-- 'meterGrowTime' per Kill; a group-completing Kill shows the bar full and
-- white for 'meterFlashTime', then empties it over 'meterEmptyTime', while the
-- "+N" label scales from 'labelPopScale' to 1 over 'labelPopTime'; a Typo
-- empties the bar and fades the label over 'typoFadeTime'.
meterGrowTime, meterFlashTime, meterEmptyTime, labelPopTime, labelPopScale, typoFadeTime :: Double
meterGrowTime = 0.1
meterFlashTime = 0.15
meterEmptyTime = 0.25
labelPopTime = 0.2
labelPopScale = 1.4
typoFadeTime = 0.2

-- | The Cursor (two square brackets around the Focused Enemy): each bar is
-- 'cursorBarHeight' tall; at rest its centre line is 'cursorRestHalfGap' from
-- the Enemy's centre (the animation scales only this gap); the two arms of a
-- bracket point towards the Enemy, 'cursorArmLength' long from the bar's outer
-- edge; every part is 'cursorThickness' thick.
cursorBarHeight, cursorRestHalfGap, cursorArmLength, cursorThickness :: Double
cursorBarHeight = enemySize + 0.5
cursorRestHalfGap = enemySize / 2 + 0.25
cursorArmLength = 0.25
cursorThickness = 0.1
