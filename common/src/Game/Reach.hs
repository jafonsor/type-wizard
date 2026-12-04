-- | The reach circles (spec section 12): while a Freeze or Push back Power Enemy
-- lives and still has its Power, circles round the Player show all four reaches
-- faintly and the current Charge Level's bright, its area tinted. They
-- cross-fade between Levels, quickly in and slowly out. Pure; the state keeps
-- one 'Reach' and moves it on each Tick ('reachAdvance'), the scene draws it.
module Game.Reach
  ( Reach (..)
  , emptyReach
  , reachAdvance
  , reachFadeIn
  , reachFadeOut
  ) where

import Game.Power (Power (..))

-- | How much of each is shown just now, 0 to 1.
data Reach = Reach
  { rcShown :: Double -- ^ the circles as a whole (the faint rings)
  , rcLevels :: [Double] -- ^ the bright ring and tinted area of each Charge Level, lowest first
  , rcPower :: Power -- ^ the Power whose colour they have: the nearer Power Enemy's, and the last one while they fade out
  }
  deriving stock (Eq, Show)

-- | Nothing shown.
emptyReach :: Reach
emptyReach = Reach 0 [0, 0, 0, 0] Freeze

-- | Seconds to fade in fully, and to fade out fully (fixed, not settings).
reachFadeIn, reachFadeOut :: Double
reachFadeIn = 0.15
reachFadeOut = 0.8

-- | The reach after a step of @dt@ seconds: the nearer Freeze or Push back Power
-- Enemy that lives ('Nothing' when none does), and the Charge Level (1 to 4).
reachAdvance :: Double -> Maybe Power -> Int -> Reach -> Reach
reachAdvance dt alive level r = Reach
  { rcShown = toward (if alive == Nothing then 0 else 1) r.rcShown
  , rcLevels = [ toward (if alive /= Nothing && i == level then 1 else 0) v | (i, v) <- zip [1 ..] r.rcLevels ]
  , rcPower = maybe r.rcPower id alive
  }
  where
    toward goal v
      | goal > v = min goal (v + dt / reachFadeIn)
      | otherwise = max goal (v - dt / reachFadeOut)
