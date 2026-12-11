-- | The Charge (spec amendment A3): one bar per Round that each correct letter
-- fills and the passing of time drains, and the 20 Charge Steps read from its
-- Sticky Fill. Pure; the Power Enemies of "Game.Power" read the Charge Step.
--
-- /Units./ The bar is kept in Steps, 0 to 20. A Step holds 'stepLetters' (8)
-- letters in every Stage, so a letter adds @1 / 8@ Steps. Holding Step k needs a
-- steady speed @T_k = 20 + 9.47 (k - 1)@ wpm ('stepSpeed'), and the bar drains
-- all the time at @T_k / 12@ letters a second ('stepDrain') for the Step k the
-- fill stands in, which is @T_k / 96@ Steps a second ('chargeRules').
--
-- /Draining/ is by the Step the fill stands in (a fill on the line between
-- two Steps drains as the lower one), so it is worked out piece by piece:
-- 'chargeAdvance' is exact however long the step. /The Sticky Fill/ rises with
-- the fill ('chargeAdd'). Once the fill is below it, it holds for the hold time,
-- then slides down at the drain of the Step the fill stands in plus a speed
-- that eases in from 0 to the slide speed over 'slideEase' seconds, so the gap
-- closes at that speed; once the two meet, the Sticky Fill goes on with the
-- fill, with no second hold, until a letter lifts the fill to it again.
module Game.Charge
  ( Charge (..)
  , ChargeRules (..)
  , emptyCharge
  , chargeRules
  , chargeAdd
  , chargeSet
  , chargeAdvance
  , chargeStep
  , slideEase
  , stepCount
  , stepLetters
  , stepSpeed
  , stepDrain
  , stepQuarter
  , stepLerp
  , lensEase
  , lensTime
  ) where

import Game.Settings (Settings (..))

-- | The bar: the fill and the Sticky Fill, both in Steps (0 to 'stepCount'),
-- and the seconds since the fill first fell below the Sticky Fill (0 while it
-- has not: reset by a letter that lifts the fill to the Sticky Fill).
data Charge = Charge
  { chFill :: Double
  , chSticky :: Double
  , chBelow :: Double
  }
  deriving stock (Eq, Show)

-- | What the settings make of the rules, in Steps.
data ChargeRules = ChargeRules
  { crLetter :: Double -- ^ Steps one correct letter adds
  , crDrains :: [Double] -- ^ Steps a second drained in each Step, lowest first ('stepCount' of them)
  , crHold :: Double -- ^ seconds the Sticky Fill holds
  , crSlide :: Double -- ^ Steps a second faster than the drain it slides, at full speed
  }
  deriving stock (Eq, Show)

-- | The Charge Steps there are.
stepCount :: Int
stepCount = 20

-- | The letters a Step holds, in every Stage.
stepLetters :: Double
stepLetters = 8

-- | The steady speed, in words a minute, that holds Step k (1 to 'stepCount').
stepSpeed :: Int -> Double
stepSpeed k = 20 + 9.47 * fromIntegral (k - 1)

-- | The drain in Step k, in letters a second: @T_k / 12@.
stepDrain :: Int -> Double
stepDrain k = stepSpeed k / 12

-- | The quarter of the bar a Step is in, 1 to 4 (five Steps each): what the HUD's
-- colours and the reach circles' four rings still follow.
stepQuarter :: Int -> Int
stepQuarter k = (max 1 (min stepCount k) - 1) `div` 5 + 1

-- | The value at Charge Step k (1 to 20; others clamp) of 20 even steps from
-- the first Step's value to the last's.
stepLerp :: Double -> Double -> Int -> Double
stepLerp first lastV k = first + (lastV - first) * fromIntegral (max 1 (min stepCount k) - 1) / fromIntegral (stepCount - 1)

-- | The seconds the Sticky Fill's slide takes to ease in (fixed, not a setting).
slideEase :: Double
slideEase = 0.3

-- | An empty bar.
emptyCharge :: Charge
emptyCharge = Charge 0 0 0

-- | The rules, from the settings in force.
chargeRules :: Settings -> ChargeRules
chargeRules cfg = ChargeRules
  { crLetter = 1 / stepLetters
  , crDrains = [ stepDrain k / stepLetters | k <- [1 .. stepCount] ]
  , crHold = max 0 cfg.chargeHold
  , crSlide = max 0 cfg.chargeSlide
  }

-- | One correct letter: the fill rises by a letter (to at most the full bar),
-- and the Sticky Fill rises with it; a fill that reaches the Sticky Fill starts
-- the hold afresh.
chargeAdd :: ChargeRules -> Charge -> Charge
chargeAdd r c
  | fill' >= c.chSticky - eps = Charge fill' fill' 0
  | otherwise = c { chFill = fill' }
  where
    fill' = min (fromIntegral stepCount) (c.chFill + r.crLetter)

-- | The fill set to a value that is not the bar's own to move (the Bomb Challenge's
-- range circle, spec section 14, follows a speed this way): a value that reaches
-- the Sticky Fill takes it with it; one below it starts the hold afresh when the
-- Sticky Fill had met the fill, and otherwise leaves the hold running.
chargeSet :: Double -> Charge -> Charge
chargeSet f c
  | fill' >= c.chSticky - eps = Charge fill' fill' 0
  | c.chSticky <= c.chFill + eps = Charge fill' c.chSticky 0
  | otherwise = c { chFill = fill' }
  where
    fill' = max 0 (min (fromIntegral stepCount) f)

-- | The Charge Step: the Step the Sticky Fill has reached, 1 to 20 (an empty
-- bar is Step 1).
chargeStep :: Charge -> Int
chargeStep c = min stepCount (floor (c.chSticky + eps) + 1)

eps :: Double
eps = 1e-9

-- | The bar after this many seconds of time passing (the caller leaves out a
-- Break and the second before it).
chargeAdvance :: ChargeRules -> Double -> Charge -> Charge
chargeAdvance r = go
  where
    go dt c
      | dt <= 1e-12 = c
      | otherwise =
          let rate = drainAt r c.chFill
              counting = c.chBelow > 0 || c.chSticky > c.chFill + eps || rate > 0
              sliding = c.chBelow >= r.crHold - 1e-12
              boundary = fromIntegral (stepOf c.chFill - 1)
              toStep = if rate > 0 then (c.chFill - boundary) / rate else 1 / 0
              toSlide = if sliding then 1 / 0 else r.crHold - c.chBelow
              u0 = max 0 (c.chBelow - r.crHold)
              toEase = if sliding && u0 < slideEase - 1e-12 then slideEase - u0 else 1 / 0
              tau = minimum [dt, toStep, toSlide, toEase]
              fill' = if tau >= toStep then boundary else max 0 (c.chFill - rate * tau)
              sticky'
                | not counting = c.chSticky
                | sliding = max fill' (c.chSticky - rate * tau - (slideDistance r.crSlide (u0 + tau) - slideDistance r.crSlide u0))
                | otherwise = c.chSticky
              -- on the instant of an event the clock is set to it, so that the sum
              -- of floats cannot fall short of it and leave the step with no progress
              below'
                | tau >= toSlide = r.crHold
                | tau >= toEase = r.crHold + slideEase
                | otherwise = c.chBelow + tau
              c' = if counting then Charge fill' sticky' below' else c
          in go (dt - tau) c'

-- | The Step a fill drains in, 1 to 20: the one it is in, or the one below
-- it when it is on the line between two.
stepOf :: Double -> Int
stepOf f = max 1 (min stepCount (ceiling (f - eps)))

drainAt :: ChargeRules -> Double -> Double
drainAt r f
  | f <= 0 = 0
  | otherwise = r.crDrains !! (stepOf f - 1)

-- | How far the slide has gone, beyond the drain, @u@ seconds after the hold
-- ended: the speed rises evenly from 0 to the slide speed over 'slideEase'.
slideDistance :: Double -> Double -> Double
slideDistance v u
  | u <= 0 = 0
  | u < slideEase = v * u * u / (2 * slideEase)
  | otherwise = v * (u - slideEase / 2)

-- | The seconds the HUD's lens takes to close most of the way to the Sticky
-- Fill's top (fixed, not a setting).
lensTime :: Double
lensTime = 0.12

-- | The lens position (in Steps, where the HUD's lens is centred) after this many
-- seconds, easing exponentially toward the Sticky Fill's top: it never jumps
-- when a letter lifts the Sticky Fill, and it settles on it.
lensEase :: Double -> Double -> Double -> Double
lensEase dt target lens = target + (lens - target) * exp (negate (max 0 dt) / lensTime)
