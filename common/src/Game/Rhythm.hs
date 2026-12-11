-- | The Rhythm (spec amendment A2): a hidden progress that fills while the
-- Player keeps typing. Pure.
module Game.Rhythm
  ( Rhythm (..)
  , emptyRhythm
  , rhythmLetter
  , fullRhythm
  , bonusAtStep
  , Payout (..)
  , payoutFlight
  , payoutSettle
  , payoutEnd
  , payoutArrival
  ) where

import Game.Charge (stepCount)
import Game.Settings (Settings (..))

-- | The seconds of steady typing in the fill, and the time of the last correct letter.
data Rhythm = Rhythm
  { rhFill :: Double
  , rhLast :: Maybe Double
  }
  deriving stock (Eq, Show)

emptyRhythm :: Rhythm
emptyRhythm = Rhythm 0 Nothing

-- | The Bonus a full Rhythm pays at Charge Step k (1 to 20; others clamp): the
-- 20 Steps are five even groups of four, the first group paying 'bonusFirst'
-- and the last 'bonusLast', the groups between evenly spaced (+1 to +5 by
-- default).
bonusAtStep :: Settings -> Int -> Int
bonusAtStep cfg k = cfg.bonusFirst + ((cfg.bonusLast - cfg.bonusFirst) * group) `div` (groups - 1)
  where
    groups = 5
    group = (max 1 (min stepCount k) - 1) `div` (stepCount `div` groups)

-- | The fill that pays: the setting, held to its own minimum of 0.5 s.
fullRhythm :: Settings -> Double
fullRhythm cfg = max 0.5 cfg.rhythmFill

-- | A correct letter at this Round time, with the Charge Step after it: the
-- Rhythm after it and the Bonus it paid. The letter fills the Rhythm by the time
-- since the last correct letter when that is no more than 'rhythmGap'; a longer
-- gap leaves the fill as it is and only restarts the count from this letter. A
-- fill that reaches 'rhythmFill' pays 'bonusAtStep' and starts again from 0.
rhythmLetter :: Settings -> Double -> Int -> Rhythm -> (Rhythm, Int)
rhythmLetter cfg t k r
  | fill' >= fullRhythm cfg = (Rhythm 0 (Just t), bonusAtStep cfg k)
  | otherwise = (Rhythm fill' (Just t), 0)
  where
    fill' = r.rhFill + case r.rhLast of
      Just l | t >= l, t - l <= cfg.rhythmGap -> t - l
      _ -> 0

-- | A full Rhythm's payout as the HUD shows it (spec amendment A11): the Tick
-- clock it was paid at, the Bonus it paid and the Charge Step it was paid at. The
-- Bonus counter shows the Bonus less the payouts whose @+N@ has not reached it.
data Payout = Payout
  { poStart :: Double
  , poAmount :: Int
  , poStep :: Int
  }
  deriving stock (Eq, Show)

-- | The seconds a @+N@ takes to fly from the current Step to the Bonus counter,
-- and those the counter keeps its arrival mark after it (fixed, not settings).
payoutFlight, payoutSettle :: Double
payoutFlight = 0.6
payoutSettle = 0.3

-- | When the @+N@ reaches the Bonus counter, and when the payout is over.
payoutArrival, payoutEnd :: Payout -> Double
payoutArrival p = p.poStart + payoutFlight
payoutEnd p = payoutArrival p + payoutSettle
