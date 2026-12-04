-- | Power Enemies' Powers (spec section 12): which kinds there are, and what a
-- Charge Level makes of them. Pure.
--
-- All four kinds are built ('builtPowers'); the sets they are drawn in
-- ("Game.State.Stage.planPowers") are shuffled sets of whatever the list holds.
-- Freeze and push back act on the Enemies within a reach that the Charge Level
-- sets ('reachAt').
module Game.Power
  ( Power (..)
  , builtPowers
  , doubleSeconds
  , doubleLongest
  , reachAt
  , reachLongest
  ) where

import Game.Settings (Settings (..))

-- | What a Power Enemy gives when it is killed with its Word never mistyped.
data Power
  = Restore -- ^ fills one empty Life; wasted if none is empty
  | Freeze -- ^ stops every Enemy within reach for a time; a frozen Enemy cannot Hit
  | PushBack -- ^ slides every Enemy within reach away from the Player
  | DoublePoints -- ^ doubles every Point and Bolt award for a time that the Charge Level sets
  deriving stock (Eq, Ord, Show, Enum, Bounded)

-- | The kinds there are to draw from.
builtPowers :: [Power]
builtPowers = [minBound .. maxBound]

-- | How long double Points lasts, in seconds, at a Charge Level (1 to 4; others clamp).
doubleSeconds :: Settings -> Int -> Double
doubleSeconds cfg level = max 0 $ case max 1 (min 4 level) of
  1 -> cfg.doubleSeconds1
  2 -> cfg.doubleSeconds2
  3 -> cfg.doubleSeconds3
  _ -> cfg.doubleSeconds4

-- | The longest of the four: what the HUD's shrinking bar is measured against.
doubleLongest :: Settings -> Double
doubleLongest cfg = maximum [ doubleSeconds cfg l | l <- [1 .. 4] ]

-- | How far a Freeze or Push back Power reaches, in units, at a Charge Level (1 to 4; others clamp).
reachAt :: Settings -> Int -> Double
reachAt cfg level = max 0 $ case max 1 (min 4 level) of
  1 -> cfg.reach1
  2 -> cfg.reach2
  3 -> cfg.reach3
  _ -> cfg.reach4

-- | The longest of the four reaches.
reachLongest :: Settings -> Double
reachLongest cfg = maximum [ reachAt cfg l | l <- [1 .. 4] ]
