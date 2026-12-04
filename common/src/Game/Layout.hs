-- | The sizes of the visual spec (section 9) that the rules also depend on,
-- in world units. The rules behind "Game.State" need them for where an Enemy
-- spawns and the scene builder behind
-- "Game.Scene" for drawing; both import them from here so the picture and the
-- rule cannot disagree.
module Game.Layout
  ( playerSize
  , enemySize
  , fieldPixel
  , hudViewHeight
  , wordOffset
  , miniHullWidth
  , miniHullHeight
  , miniWordOffset
  , miniWordLine
  , miniLowerAlpha
  , miniShownWords
  , miniSquareSize
  , miniSquareGap
  , miniCursorBarHeight
  , miniCursorRestHalfGap
  , bossHullWidth
  , bossHullHeight
  , bossWordOffset
  , bossCursorBarHeight
  , bossCursorRestHalfGap
  , bossPulsePeriod
  , powerRingRadius
  , powerPulsePeriod
  , breakDelay
  , pushTime
  , capitalsHintTime
  , capitalsLineGap
  , chargeSquares
  , chargePitch
  , chargeSquare
  , chargeLevelGap
  , chargeStreakGap
  , wordCapHeight
  , glyphAdvance
  , wordTextSize
  , wordPlatePadX
  , wordPlatePadY
  , wordPlateSize
  , spriteSize
  , playerHullScale
  , dartScale
  , headingTurnTime
  , starCell
  , starSize
  , starBigSize
  , piecesTime
  , pieceCount
  , pieceSize
  , pieceStart
  , pieceTravel
  , defaultAspect
  , meterSquares
  , meterSquareSize
  , meterSquareGap
  , meterWidth
  , meterOffset
  , bonusLabelOffset
  , bonusLabelHeight
  , hudMargin
  , hudTextHeight
  , hudBigTextHeight
  , stageBlockWidth
  , menuGap
  , menuControlWidth
  , menuControlHeight
  , waveSegmentSize
  , waveSegmentGap
  , lifeSize
  , lifeGap
  , lifeOffset
  , shotLength
  , shotWidth
  , plusSize
  , nutSize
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

-- | A Mini-boss's hull is a diamond this wide and tall (spec section 6). Its
-- Words stack under it: the top one centred 'miniWordOffset' below its centre
-- (0.72 below the hull's lower edge), the others 'miniWordLine' lower each, and
-- up to 'miniShownWords' show, the two under the top at 'miniLowerAlpha'. A
-- small square of 'miniSquareSize' for each hidden Word sits under the last
-- shown one, 'miniSquareGap' apart.
miniHullWidth, miniHullHeight, miniWordOffset, miniWordLine, miniLowerAlpha :: Double
miniHullWidth = 2.3
miniHullHeight = 1.6
miniWordOffset = miniHullHeight / 2 + 0.72
miniWordLine = 1.1
miniLowerAlpha = 0.45

miniShownWords :: Int
miniShownWords = 3

miniSquareSize, miniSquareGap :: Double
miniSquareSize = 0.25
miniSquareGap = 0.15

-- | The Cursor around a Mini-boss grows with its hull: its brackets are the
-- hull's height and 0.4 tall (so that their lower ends stay above the top Word,
-- as with the ordinary Cursor) and rest 0.25 outside its sides.
miniCursorBarHeight, miniCursorRestHalfGap :: Double
miniCursorBarHeight = miniHullHeight + 0.4
miniCursorRestHalfGap = miniHullWidth / 2 + 0.25

-- | A Boss's hull is a hexagon this wide and tall (spec section 6). Its Words
-- stack under it as a Mini-boss's do, the top one 'bossWordOffset' below its
-- centre (0.72 below the hull's lower edge); the Cursor around it is its height
-- and 0.4 tall and rests 0.25 outside its sides. The core's pulse (it fades in
-- and out) takes 'bossPulsePeriod' seconds.
bossHullWidth, bossHullHeight, bossWordOffset, bossCursorBarHeight, bossCursorRestHalfGap, bossPulsePeriod :: Double
bossHullWidth = 3.9
bossHullHeight = 3.4
bossWordOffset = bossHullHeight / 2 + 0.72
bossCursorBarHeight = bossHullHeight + 0.4
bossCursorRestHalfGap = bossHullWidth / 2 + 0.25
bossPulsePeriod = 2.4

-- | How long the field stays empty after a Stage's Boss and everything else is
-- gone before the Break opens (fixed, spec section 17).
breakDelay :: Double
breakDelay = 1

-- | How long a Hit's slide of a Mini-boss takes (spec section 15; fixed).
pushTime :: Double
pushTime = 0.3

-- | How long the "HOLD SHIFT FOR CAPITALS" line shows after a press (fixed,
-- spec section 17), and how far above the Streak line (its centre to the
-- Streak line's) the capitals line sits, above the Streak line, which is above
-- the Charge.
capitalsHintTime, capitalsLineGap :: Double
capitalsHintTime = 2
capitalsLineGap = 1.4

-- | The Charge bar of the HUD (spec section 16): this many squares, ten to each
-- of the four Levels, each square 'chargeSquare' units wide and tall at a pitch
-- of 'chargePitch' (the HUD's own pixel is 1/16), a gap of 'chargeLevelGap' more
-- between two Levels, and 'chargeStreakGap' between the squares and the Streak
-- line above them.
chargeSquares :: Int
chargeSquares = 40

chargePitch, chargeSquare, chargeLevelGap, chargeStreakGap :: Double
chargePitch = 0.5625
chargeSquare = 0.4375
chargeLevelGap = 0.25
chargeStreakGap = 0.3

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

-- | A ship's or the Shot's image is this many units on a side: 36 game pixels
-- (@Renderer.spritePixels@; a test pins the two together). The images are
-- drawn at the position of what they show, centred.
spriteSize :: Double
spriteSize = 36 * fieldPixel

-- | How big the pixel art is against the squares the rules were made for, as
-- the scale of the shapes the renderer makes (look D of the Space theme
-- prototype): the Player's hull reaches about 0.95 from its centre, an Enemy's
-- dart 0.7, which keeps the dart inside the Cursor's brackets and clear of the
-- Word under it. Documentation only: the shapes live in the renderer's JS, in
-- these units.
playerHullScale, dartScale :: Double
playerHullScale = 0.9
dartScale = 0.7

-- | The Player's ship eases round to face a newly Focused Enemy over this long
-- (quadratic ease-out).
headingTurnTime :: Double
headingTurnTime = 0.3

-- | The stars: the world is cut into square cells of this side, each holding
-- one star at a place and with a brightness fixed by the cell, so the stars
-- stay where they are in the world. A star is 'starSize' (2 game pixels) on a
-- side, a few 'starBigSize' (4).
starCell, starSize, starBigSize :: Double
starCell = 3.5
starSize = 2 * fieldPixel
starBigSize = 4 * fieldPixel

-- | The pieces of a destroyed Enemy: 'pieceCount' squares of 'pieceSize' fly
-- out from where it was, evenly spread round it, from 'pieceStart' to
-- 'pieceStart' plus 'pieceTravel' away, and fade, over 'piecesTime' (spec
-- section 15).
piecesTime, pieceSize, pieceStart, pieceTravel :: Double
piecesTime = 0.7
pieceSize = 3 * fieldPixel
pieceStart = 0.3
pieceTravel = 0.9

pieceCount :: Int
pieceCount = 6

-- | The aspect ratio (width over height) assumed until the page reports the
-- real one: 16:9.
defaultAspect :: Double
defaultAspect = 16 / 9

-- | The Streak Meter: 'meterSquares' squares (whatever the group size), each
-- 'meterSquareSize' wide and tall with 'meterSquareGap' between two, centred
-- 'meterOffset' above the Player's centre. The filled share of the group lights
-- that share of the squares.
meterSquares :: Int
meterSquares = 10

meterSquareSize, meterSquareGap, meterOffset :: Double
meterSquareSize = 5 * fieldPixel
meterSquareGap = 2 * fieldPixel
meterOffset = 1.6

-- | The Streak Meter's width.
meterWidth :: Double
meterWidth = fromIntegral meterSquares * meterSquareSize + fromIntegral (meterSquares - 1) * meterSquareGap

-- | The "+N" label: its left edge sits this far to the right of the Player's
-- centre (past the squares' right end) at the squares' height; its text height.
bonusLabelOffset, bonusLabelHeight :: Double
bonusLabelOffset = meterWidth / 2 + 0.4
bonusLabelHeight = 1

-- | The HUD's distance from the screen edges and its text height, in the
-- overlay's units ('hudViewHeight' from top to bottom). The text height is the
-- bitmap font's 16 pixels, so that its pixels are the HUD's own.
hudMargin, hudTextHeight :: Double
hudMargin = 0.6
hudTextHeight = 1

-- | The text height of the Points, which are large: two of the font's heights,
-- each font pixel drawn twice as big.
hudBigTextHeight :: Double
hudBigTextHeight = 2

-- | The top centre of the HUD: the Stage's line ("Stage 18", 8 letters of the
-- font) is this wide and centred, the Menu control starts 'menuGap' to its
-- right, and the Points on the left keep clear of it (the page's CSS places the
-- control from the same two numbers).
stageBlockWidth, menuGap :: Double
stageBlockWidth = 8 * glyphAdvance * hudTextHeight
menuGap = 0.6

-- | The Menu control of the HUD, drawn on the canvas: a framed "Menu" this
-- wide and tall, 'menuGap' right of the Stage's line, at the top.
menuControlWidth, menuControlHeight :: Double
menuControlWidth = 3.5
menuControlHeight = 1.4

-- | The Stage progress under the Stage's line: one segment per Wave, each of
-- this width and 0.25 tall, this far apart; together they are as wide as the
-- Stage's line.
waveSegmentSize, waveSegmentGap :: Double
waveSegmentSize = (stageBlockWidth - 2 * waveSegmentGap) / 3
waveSegmentGap = 0.2

-- | A Life square's side and the gap between two. The Lives row is centred
-- under the Player, 'lifeOffset' below its centre.
lifeSize, lifeGap, lifeOffset :: Double
lifeSize = 0.5
lifeGap = 0.25
lifeOffset = 1.3

-- | The Shot is a triangle this long (spec section 9) and this wide.
shotLength, shotWidth :: Double
shotLength = 0.5
shotWidth = 0.3

-- | A hex nut (a Bolt Enemy's mark, the HUD's Bolt count, a Bolt on its way to
-- the Player) is this wide, in world units; the one flying is a Bolt's Plus Sign
-- and scales with it.
nutSize :: Double
nutSize = 0.9

-- | A Power Enemy's ring is this far from its centre; it fades in and out in
-- 'powerPulsePeriod' seconds for the round (spec section 15: about every 3 s).
powerRingRadius, powerPulsePeriod :: Double
powerRingRadius = 0.85
powerPulsePeriod = 3

-- | A Plus Sign is this big (both bars' length) and each bar is this thick,
-- as a fraction of that size.
plusSize, plusBarThickness :: Double
plusSize = 0.5
plusBarThickness = 0.25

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
cursorThickness = 2 * fieldPixel
