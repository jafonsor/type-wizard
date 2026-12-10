-- | The Charge (spec section 11): one bar per Round that each correct letter
-- fills and the passing of time drains, and the four Charge Levels read from
-- its Sticky Fill. Pure; the Power Enemies of "Game.Power" read the Charge Level.
--
-- /Units./ The bar is kept in Levels, 0 to 4 (the four quarters are one Level
-- each), so a new Stage, whose pace changes what a Level is in letters, leaves
-- the bar equally full. With P the Stage's pace, a Level holds @size x P@
-- letters, so a letter adds @1 / (size x P)@ Levels and a drain of @m x P / 12@
-- letters a second is @m / (12 x size)@ Levels a second ('chargeRules').
--
-- /Draining/ is by the quarter the fill stands in (a fill on the line between
-- two quarters drains as the lower one), so it is worked out piece by piece:
-- 'chargeAdvance' is exact however long the step. /The Sticky Fill/ rises with
-- the fill ('chargeAdd'). Once the fill is below it, it holds for the hold time,
-- then slides down at the drain of the quarter the fill stands in plus a speed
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
  , chargeLevel
  , slideEase
  , levelCount
  ) where

import Game.Settings (Settings (..), stagePaceAt)

-- | The bar: the fill and the Sticky Fill, both in Levels (0 to 'levelCount'),
-- and the seconds since the fill first fell below the Sticky Fill (0 while it
-- has not: reset by a letter that lifts the fill to the Sticky Fill).
data Charge = Charge
  { chFill :: Double
  , chSticky :: Double
  , chBelow :: Double
  }
  deriving stock (Eq, Show)

-- | What the settings and the Stage's pace make of the rules, in Levels.
data ChargeRules = ChargeRules
  { crLetter :: Double -- ^ Levels one correct letter adds
  , crDrains :: [Double] -- ^ Levels a second drained in each quarter, lowest first (four of them)
  , crHold :: Double -- ^ seconds the Sticky Fill holds
  , crSlide :: Double -- ^ Levels a second faster than the drain it slides, at full speed
  }
  deriving stock (Eq, Show)

-- | The Charge Levels there are (the bar is four of them).
levelCount :: Int
levelCount = 4

-- | The seconds the Sticky Fill's slide takes to ease in (fixed, not a setting).
slideEase :: Double
slideEase = 0.3

-- | An empty bar.
emptyCharge :: Charge
emptyCharge = Charge 0 0 0

-- | The rules for a Stage, from the settings in force.
chargeRules :: Settings -> Int -> ChargeRules
chargeRules cfg stage = ChargeRules
  { crLetter = 1 / (size * pace)
  , crDrains = [ m / (12 * size) | m <- [cfg.chargeDrain1, cfg.chargeDrain2, cfg.chargeDrain3, cfg.chargeDrain4] ]
  , crHold = max 0 cfg.chargeHold
  , crSlide = max 0 cfg.chargeSlide
  }
  where
    size = max 0.001 cfg.chargeLevelSize
    pace = max 0.001 (stagePaceAt cfg stage)

-- | One correct letter: the fill rises by a letter (to at most the full bar),
-- and the Sticky Fill rises with it; a fill that reaches the Sticky Fill starts
-- the hold afresh.
chargeAdd :: ChargeRules -> Charge -> Charge
chargeAdd r c
  | fill' >= c.chSticky - eps = Charge fill' fill' 0
  | otherwise = c { chFill = fill' }
  where
    fill' = min (fromIntegral levelCount) (c.chFill + r.crLetter)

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
    fill' = max 0 (min (fromIntegral levelCount) f)

-- | The Charge Level: the quarter the Sticky Fill has reached, 1 to 4 (an empty
-- bar is Level 1).
chargeLevel :: Charge -> Int
chargeLevel c = min levelCount (floor (c.chSticky + eps) + 1)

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
              boundary = fromIntegral (quarterOf c.chFill - 1)
              toQuarter = if rate > 0 then (c.chFill - boundary) / rate else 1 / 0
              toSlide = if sliding then 1 / 0 else r.crHold - c.chBelow
              u0 = max 0 (c.chBelow - r.crHold)
              toEase = if sliding && u0 < slideEase - 1e-12 then slideEase - u0 else 1 / 0
              tau = minimum [dt, toQuarter, toSlide, toEase]
              fill' = if tau >= toQuarter then boundary else max 0 (c.chFill - rate * tau)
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

-- | The quarter a fill drains in, 1 to 4: the one it is in, or the one below
-- it when it is on the line between two.
quarterOf :: Double -> Int
quarterOf f = max 1 (min levelCount (ceiling (f - eps)))

drainAt :: ChargeRules -> Double -> Double
drainAt r f
  | f <= 0 = 0
  | otherwise = r.crDrains !! (quarterOf f - 1)

-- | How far the slide has gone, beyond the drain, @u@ seconds after the hold
-- ended: the speed rises evenly from 0 to the slide speed over 'slideEase'.
slideDistance :: Double -> Double -> Double
slideDistance v u
  | u <= 0 = 0
  | u < slideEase = v * u * u / (2 * slideEase)
  | otherwise = v * (u - slideEase / 2)
