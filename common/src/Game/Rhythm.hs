-- | The Rhythm (spec amendment A2): a hidden progress that fills while the
-- Player keeps typing. Pure.
module Game.Rhythm
  ( Rhythm (..)
  , emptyRhythm
  , rhythmLetter
  , bonusAtStep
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

-- | A correct letter at this Round time, with the Charge Step after it: the
-- Rhythm after it and the Bonus it paid. The letter fills the Rhythm by the time
-- since the last correct letter when that is no more than 'rhythmGap'; a longer
-- gap leaves the fill as it is and only restarts the count from this letter. A
-- fill that reaches 'rhythmFill' pays 'bonusAtStep' and starts again from 0.
rhythmLetter :: Settings -> Double -> Int -> Rhythm -> (Rhythm, Int)
rhythmLetter cfg t k r
  | fill' >= max 0.1 cfg.rhythmFill = (Rhythm 0 (Just t), bonusAtStep cfg k)
  | otherwise = (Rhythm fill' (Just t), 0)
  where
    fill' = r.rhFill + case r.rhLast of
      Just l | t >= l, t - l <= cfg.rhythmGap -> t - l
      _ -> 0
