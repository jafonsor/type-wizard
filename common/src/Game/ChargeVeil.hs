-- | The Charge bar's fade over Enemies (polish round A3): the bar's rectangle on
-- the HUD, whether an Enemy body or Word is drawn behind it, and the easing of
-- the state's 'chargeVeil' toward that, so that the bar never flickers.
module Game.ChargeVeil
  ( chargeBarRect
  , chargeBehind
  , veilEase
  , chargeAlpha
  , chargeLabelGap
  , chargeCounterRoom
  , chargeFullWidth
  , chargeShrinkAt
  ) where

import Game.Enemy (Enemy (..), Vec2 (..), enemyBodySize, enemyWordOffset, shownWords)
import Game.Layout
import Game.Settings (Settings (..))
import Game.State.Core (GameState (..), cameraNow)
import Game.State.Typing (wordVisible)
import Data.Text qualified as T

-- | The gap between the label (or the Bonus counter) and the bar, and the room
-- the counter is given on the left (nine letters: "Bonus 999") so that the lens's
-- size does not change as the Bonus grows.
chargeLabelGap, chargeCounterRoom :: Double
chargeLabelGap = 0.5
chargeCounterRoom = 9 * glyphAdvance * hudTextHeight

-- | The bar's width at full size (the lens shows Steps up to 'chargeLensReach' either
-- side of its middle, and a Step is half a Step wide again past that; the strip is
-- as wide).
chargeFullWidth :: Double
chargeFullWidth = 2 * (chargeLensReach + 0.5) * chargeLensPitch

-- | How much a narrow window (this aspect) shrinks the Charge's lens and strip
-- (1 at full size, at least 0.1): the bar and the counter must fit.
chargeShrinkAt :: Double -> Double
chargeShrinkAt aspect = max 0.1 (min 1 (room / chargeFullWidth))
  where
    halfW = hudViewHeight / 2 * aspect
    room = 2 * (halfW - hudMargin - chargeCounterRoom - chargeLabelGap)

-- | What the Charge covers on the HUD at this aspect, in HUD units:
-- (left, right, bottom, top), from the Bonus counter's room to the bar's right
-- end and from the strip's bottom to the Streak line's top.
chargeBarRect :: Double -> (Double, Double, Double, Double)
chargeBarRect aspect = (negate (barW / 2 + chargeLabelGap + chargeCounterRoom), barW / 2, y0, y1)
  where
    barW = chargeFullWidth * chargeShrinkAt aspect
    base = negate hudViewHeight / 2 + hudMargin
    y0 = base + chargeStripOffset - chargeStripHeight / 2
    y1 = base + chargeStreakOffset + hudTextHeight / 2

-- | Is an Enemy's body or one of its shown Words drawn behind the Charge bar's
-- rectangle (as the Camera shows the field)?
chargeBehind :: GameState -> Bool
chargeBehind st = any behindBar st.enemies
  where
    (x0, x1, y0, y1) = chargeBarRect st.viewAspect
    cam = cameraNow st
    k = hudViewHeight / st.liveSettings.worldHeight
    -- a rectangle (centre and size in the world) over the bar's, as the screen shows both
    over (cx, cy, w, h) =
      abs ((cx - cam.vx) * k - (x0 + x1) / 2) < (w * k + (x1 - x0)) / 2
        && abs ((cy - cam.vy) * k - (y0 + y1) / 2) < (h * k + (y1 - y0)) / 2
    behindBar e = any over (body e : words' e)
    body e = let (w, h) = enemyBodySize e in (e.enemyPos.vx, e.enemyPos.vy, w, h)
    -- the plates of the shown Words, the top one 'enemyWordOffset' below the
    -- Enemy and each other one 'miniWordLine' lower
    -- (the Words below the top one are not drawn while the top one is not Visible)
    words' e =
      [ (e.enemyPos.vx, e.enemyPos.vy - enemyWordOffset e - fromIntegral i * miniWordLine, pw, ph)
      | (i, w) <- zip [0 :: Int ..] (shownWords e), i == 0 || wordVisible st e, let (pw, ph) = wordPlateSize (T.length w) ]

-- | The veil after @dt@ seconds: toward 1 while something is behind, toward 0
-- while not, by @dt@ over the 'chargeFade' setting (at once when that is 0).
veilEase :: Settings -> Double -> Bool -> Double -> Double
veilEase cfg dt behind v
  | cfg.chargeFade <= 0 = target
  | otherwise = max 0 (min 1 (if behind then v + step else v - step))
  where
    target = if behind then 1 else 0
    step = max 0 dt / cfg.chargeFade

-- | The opacity the Charge bar is drawn at for a veil (1 when clear).
chargeAlpha :: Settings -> Double -> Float
chargeAlpha cfg veil = realToFrac (1 - eased * (1 - cfg.chargeBehindOpacity / 100))
  where
    u = max 0 (min 1 veil)
    eased = u * u * (3 - 2 * u)
