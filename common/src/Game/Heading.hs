-- | Which way the Player's ship faces: a start-time record, like the Cursor's.
--
-- The ship eases round to face the Focused Enemy. 'Game.State.step' makes a
-- record when a different Enemy gets Focus ('turnToward'): from where the ship
-- is facing at that moment (the old record evaluated, so a turn begun in the
-- middle of another is continuous) to the direction of the Enemy from the
-- Player, by the shorter way round, over 'headingTurnTime' with a quadratic
-- ease-out. When Focus ends the ship keeps its heading. The scene builder
-- evaluates the record at @Frame.time@ ('headingAt'). The ship starts facing up.
module Game.Heading
  ( HeadingAnim (..)
  , restingHeading
  , headingAt
  , turnToward
  ) where

import Game.Layout (headingTurnTime)

-- | The ship's heading in radians, counter-clockwise from +x: it is 'haFrom' at
-- 'haStart' (the Tick clock) and has eased round to 'haTo' by 'haStart' plus
-- 'headingTurnTime'. 'haTo' is 'haFrom' plus the shorter turn, so it may lie
-- outside a half turn either side of 0.
data HeadingAnim = HeadingAnim
  { haFrom :: Double
  , haTo :: Double
  , haStart :: Double
  }
  deriving stock (Eq, Show)

-- | A ship at rest, facing up.
restingHeading :: HeadingAnim
restingHeading = HeadingAnim (pi / 2) (pi / 2) 0

-- | The heading at time @t@.
headingAt :: Double -> HeadingAnim -> Double
headingAt t h
  | p >= 1 = h.haTo
  | otherwise = h.haFrom + (h.haTo - h.haFrom) * (1 - (1 - p) * (1 - p))
  where
    p = max 0 (t - h.haStart) / headingTurnTime

-- | A turn begun at time @t@ toward this direction, from the heading the old
-- record has then.
turnToward :: Double -> Double -> HeadingAnim -> HeadingAnim
turnToward t target old = HeadingAnim now (now + shorter) t
  where
    now = headingAt t old
    d = target - now
    shorter = d - 2 * pi * fromIntegral (round (d / (2 * pi)) :: Int)
