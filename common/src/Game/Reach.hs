-- | The Focus circle and the star hue (spec amendment A5): while a Power Enemy
-- with a range or a Comet is Focused with a letter typed, one circle shows its
-- reach (round the Player for a Power, round the Comet for a Comet), its radius
-- following the Charge Step through the Sticky Fill; the stars shift hue with the
-- same Step. Pure; the state keeps one 'Reach' and moves it on each Tick
-- ('reachAdvance'), the scene draws it.
module Game.Reach
  ( Reach (..)
  , emptyReach
  , reachAdvance
  , reachFadeIn
  , reachFadeOut
  , reachResize
  , hueTime
  , hueAtStep
  , hueColour
  , otherWordsAlpha
  ) where

import Game.Charge (stepCount)
import Game.Enemy (Vec2 (..))
import Renderer (Colour (..))

-- | What the circle and the hue are just now.
data Reach = Reach
  { rcShown :: Double -- ^ how much of the circle shows, 0 to 1
  , rcRadius :: Double -- ^ its radius, in units (eased toward the reach of the Charge Step)
  , rcCentre :: Vec2 -- ^ where it is (the Player, or the Comet while it flies)
  , rcHue :: Double -- ^ the star hue, 0 (cool, Step 1) to 1 (warm, Step 20), eased
  }
  deriving stock (Eq, Show)

-- | Nothing shown, the hue of Step 1.
emptyReach :: Reach
emptyReach = Reach 0 0 (Vec2 0 0) 0

-- | Seconds to fade in fully, and to fade out fully on a Typo or a Tab (fixed, not settings).
reachFadeIn, reachFadeOut :: Double
reachFadeIn = 0.15
reachFadeOut = 0.3

-- | Seconds the radius takes to close most of the way to a new reach (fixed).
reachResize :: Double
reachResize = 0.1

-- | Seconds in which the star hue closes most of the way to the Step's (about 2 s to settle; fixed).
hueTime :: Double
hueTime = 0.65

-- | The share of its brightness that the other Words keep while the Player types (spec: about 70%; fixed).
otherWordsAlpha :: Double
otherWordsAlpha = 0.7

-- | The hue of a Charge Step, 0 to 1 evenly from Step 1 to 20.
hueAtStep :: Int -> Double
hueAtStep k = fromIntegral (max 1 (min stepCount k) - 1) / fromIntegral (stepCount - 1)

-- | A hue as a colour: cool blue at 0 to warm gold at 1, straight between.
hueColour :: Double -> Colour
hueColour h = Colour (mix 0.45 1.0) (mix 0.68 0.85) (mix 1.0 0.5) 1
  where
    t = realToFrac (max 0 (min 1 h)) :: Float
    mix a b = a + (b - a) * t

-- | The reach after a step of @dt@ seconds. @target@ is the Focused Enemy's
-- circle (its centre and the reach at the Charge Step now) or 'Nothing' when
-- none shows; @step@ is the Charge Step (the hue follows it with or without a
-- circle). A circle that was not showing starts at its radius; one that is
-- resizes smoothly.
reachAdvance :: Double -> Maybe (Vec2, Double) -> Int -> Reach -> Reach
reachAdvance dt target step r = case target of
  Just (c, rad) -> r
    { rcShown = min 1 (r.rcShown + dt / reachFadeIn)
    , rcRadius = if r.rcShown <= 0 then rad else rad + (r.rcRadius - rad) * exp (negate dt / reachResize)
    , rcCentre = c
    , rcHue = hue
    }
  Nothing -> r { rcShown = max 0 (r.rcShown - dt / reachFadeOut), rcHue = hue }
  where
    goal = hueAtStep step
    hue = goal + (r.rcHue - goal) * exp (negate dt / hueTime)
