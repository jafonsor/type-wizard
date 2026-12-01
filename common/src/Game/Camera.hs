-- | The Camera: where the view is centred, and where it should go for a Focused
-- Enemy.
--
-- The Camera is a start-time record ('CameraAnim': start time, start centre,
-- target, time constant), in the same time base as the Kill records (the raw
-- rAF timestamp, the state's @lastTime@; see "Game.KillAnim"). The scene
-- builder evaluates
-- @centre(t) = target + (start - target) * exp (-(t - t0) / tau)@ at its
-- @Frame.time@, so the Camera is never mutated per Tick. 'Game.State.step'
-- creates a new record only when the /target/ changes, which happens only when
-- the Focused Enemy changes (Focus starts, a Kill, a Tab, Round end) and starts
-- the new record from the Camera's centre evaluated at @lastTime@
-- ('retargetCamera'), so a retarget in the middle of a pan is continuous with
-- the last frame drawn. The target of a Focus is computed once, at the moment of
-- Focus, from the Enemy's position then ('cameraTarget'), and /held/ while the
-- Word is typed. The target brings the Word's text into view, not the Enemy,
-- whose square may stay partly or wholly outside until it comes closer. The
-- Enemy moves straight toward the Player and its Word moves with it, so a Word
-- that is wholly inside the held view stays inside if it is also inside where
-- the Enemy parks (the view is a rectangle, hence convex). It is if the view's
-- half-width is at least 'Game.Layout.contactDistance' plus half the Word's
-- width, its half-height at least 'Game.Layout.contactDistance' plus
-- 'wordOffset' plus half the text height, and @playerMargin@ at least both half
-- the Word's width (2.16 for 8 letters) and 'wordOffset' plus half the text
-- height (1.7). The default margin of 3 is enough. With a smaller one, a large
-- shift can leave the Word cut at the opposite edge as its Enemy nears the
-- Player; no rule prevents that. An @Aspect@ while Focused does not retarget. A
-- Kill, a Tab or Round end ('Over' drops Focus) retarget to the Player and the
-- Camera eases back, behind the Summary too (Ticks in 'Over' still arrive at the
-- builder's clock). Like a Kill record, a retarget starts up to one frame early
-- (the key event is between two frames). @Start@ resets the Camera to rest on
-- the Player. Spawning does not read the Camera. A change of the Camera settings
-- or of the view height leaves the record as it is: the next retarget reads
-- them.
module Game.Camera
  ( CameraAnim (..)
  , restingCamera
  , cameraCentreAt
  , cameraTarget
  , retargetCamera
  ) where

import Data.Text qualified as T

import Game.Enemy (Enemy (..), Vec2 (..))
import Game.Layout (wordOffset, wordTextSize)
import Game.Settings (Settings (..))

-- | The Camera's easing record: from 'caFrom' at 'caStart' (the Tick clock)
-- toward 'caTarget' with time constant 'caTau' (the setting as it was when the
-- record was made).
data CameraAnim = CameraAnim
  { caStart :: Double
  , caFrom :: Vec2
  , caTarget :: Vec2
  , caTau :: Double
  }
  deriving stock (Eq, Show)

-- | A Camera at rest on a point.
restingCamera :: Double -> Vec2 -> CameraAnim
restingCamera tau p = CameraAnim { caStart = 0, caFrom = p, caTarget = p, caTau = tau }

-- | The Camera centre at time t: exponential smoothing,
-- @target + (from - target) * exp (-(t - start) / tau)@; before the start it is
-- the start centre, and with a time constant of 0 or less it is the target.
cameraCentreAt :: Double -> CameraAnim -> Vec2
cameraCentreAt t c
  | c.caTau <= 0 = c.caTarget
  | otherwise = Vec2 (mix c.caFrom.vx c.caTarget.vx) (mix c.caFrom.vy c.caTarget.vy)
  where
    k = exp (negate (max 0 (t - c.caStart)) / c.caTau)
    mix a b = b + (a - b) * k

-- | Where the Camera should rest for an Enemy (spec section 2 of the calmer
-- view). The default view is the Camera centred on the Player: half-height
-- @worldHeight / 2@, half-width that times the aspect. Per axis the shift is
-- the larger in magnitude of two:
--
-- * the follow shift, @cameraFollow * offset@ of the Enemy from the Player (so
--   a closer Enemy slides the Camera less, with no minimum), and
-- * the bring-into-view shift: the smallest shift from the default view that
--   puts the whole of the Word's text ('wordTextSize', centred 'wordOffset'
--   below the Enemy) at least @cameraInset@ inside the edge; zero if it already
--   is. It does not matter where the Enemy's centre is. On an axis where the
--   text does not fit between the two insets, the shift centres the text.
--
-- The two point the same way except at extreme settings (the Word hangs below
-- its Enemy, so with a large inset in a low view an Enemy a little above the
-- Player can need a shift down); the larger magnitude still wins. The shift is
-- then clamped per axis so the Player stays at least @playerMargin@ from every
-- edge (the margin wins over the inset when they conflict; the Word may then
-- stay partly or wholly off the screen).
cameraTarget :: Settings -> Double -> Vec2 -> Enemy -> Vec2
cameraTarget cfg aspect player e = Vec2 (player.vx + x) (player.vy + y)
  where
    hh = cfg.worldHeight / 2
    hw = hh * aspect
    dx = e.enemyPos.vx - player.vx
    dy = e.enemyPos.vy - player.vy
    (textWidth, textHeight) = wordTextSize (T.length e.enemyWord)
    x = axis hw dx dx (textWidth / 2)
    y = axis hh dy (dy - wordOffset) (textHeight / 2)
    -- One axis: the view's half-size, the Enemy's offset, and the offset of the
    -- text's centre with the text's half-size.
    axis half enemyOffset textOffset textHalf = max (negate lim) (min lim shift)
      where
        lim = max 0 (half - cfg.playerMargin)
        follow = cfg.cameraFollow * enemyOffset
        shift = if abs follow >= abs intoView then follow else intoView
        -- how far from the view's centre the text may reach
        room = half - cfg.cameraInset
        intoView
          | textHalf > room = textOffset
          | otherwise = max (textOffset + textHalf - room) (min (textOffset - textHalf + room) 0)

-- | The record for a (new) target at time @t@, with time constant @tau@: the one
-- given when it already goes there, else a new one that starts from where that
-- one has the centre at @t@.
retargetCamera :: Double -> Double -> Vec2 -> CameraAnim -> CameraAnim
retargetCamera t tau target old
  | target == old.caTarget = old
  | otherwise = CameraAnim
      { caStart = t
      , caFrom = cameraCentreAt t old
      , caTarget = target
      , caTau = tau
      }
