-- | Power Enemies' Powers (spec section 12): which kinds there are, and what a
-- Charge Step makes of them. Pure.
--
-- All four kinds are built ('builtPowers'); the sets they are drawn in
-- ("Game.State.Stage.planPowers") are shuffled sets of whatever the list holds.
-- Freeze and push back act on the Enemies within a reach that the Charge Step
-- sets ('reachAt').
module Game.Power
  ( Power (..)
  , builtPowers
  , doubleSeconds
  , doubleLongest
  , reachAt
  , reachLongest
  ) where

import Game.Charge (stepCount, stepLerp)
import Game.Settings (Settings (..))

-- | What a Power Enemy gives when it is killed with its Word never mistyped.
data Power
  = Restore -- ^ fills one empty Life; wasted if none is empty
  | Freeze -- ^ stops every Enemy within reach for a time; a frozen Enemy cannot Hit
  | PushBack -- ^ slides every Enemy within reach away from the Player
  | DoublePoints -- ^ doubles every Point and Bolt award for a time that the Charge Step sets
  deriving stock (Eq, Ord, Show, Enum, Bounded)

-- | The kinds there are to draw from.
builtPowers :: [Power]
builtPowers = [minBound .. maxBound]

-- | How long double Points lasts, in seconds, at a Charge Step (1 to 20; others clamp).
doubleSeconds :: Settings -> Int -> Double
doubleSeconds cfg = max 0 . stepLerp cfg.doubleSecondsStep1 cfg.doubleSecondsStep20

-- | The longest of the 20: what the HUD's shrinking bar is measured against.
doubleLongest :: Settings -> Double
doubleLongest cfg = maximum [ doubleSeconds cfg l | l <- [1, stepCount] ]

-- | How far a Freeze or Push back Power reaches, in units, at a Charge Step (1 to 20; others clamp).
reachAt :: Settings -> Int -> Double
reachAt cfg = max 0 . stepLerp cfg.reachStep1 cfg.reachStep20

-- | The longest of the 20 reaches.
reachLongest :: Settings -> Double
reachLongest cfg = maximum [ reachAt cfg l | l <- [1, stepCount] ]
