-- | What the world and the HUD of the scene builder share: the colours that
-- come from the settings or are fixed, and the placing of a node.
module Game.Scene.Paint
  ( hexColour
  , rushGreen
  , stageColour
  , shotColour
  , rampColour
  , trackColour
  , engineColour
  , lifeColour
  , lifeOutlineColour
  , boltColour
  , powerColour
  , cometColour
  , cometSpoiledColour
  , iceColour
  , bombColour
  , v2
  , at
  ) where

import Data.Text (Text)
import Data.Text qualified as T
import Numeric (readHex)
import Renderer

import Game.Power (Power (..))
import Game.Save (CometKind)
import Game.Save qualified as Save
import Game.Settings (Settings (..))
import Game.State (Vec2 (..))

-- | The engine of the Player's ship: blue (spec section 15; fixed, not a setting).
engineColour :: Colour
engineColour = hexColour "#4aa3ff"

-- | The dim colour of the meter's track (spec section 9).
trackColour :: Colour
trackColour = hexColour "#2a3140"

-- | A kept Life: white.
lifeColour :: Colour
lifeColour = Colour 1 1 1 1

-- | The outline of a lost Life: a muted grey, clear of the dark field.
lifeOutlineColour :: Colour
lifeOutlineColour = hexColour "#7d8590"

-- | Bolts: gold, the hex nut of a Bolt Enemy, of the HUD's Bolt count and of the
-- nuts that fly to the Player (fixed, not a setting).
boltColour :: Colour
boltColour = Colour 1 0.82 0.25 1

-- | A Power's colour: the ring of its Enemy and its icon, on the HUD too (fixed,
-- not a setting). Restore is red, double Points a light green, clear of the
-- Bolts' gold, freeze the ice blue of a frozen Enemy and push back a violet.
powerColour :: Power -> Colour
powerColour = \case
  Restore -> hexColour "#ff5c7a"
  Freeze -> iceColour
  PushBack -> hexColour "#b98cff"
  DoublePoints -> hexColour "#8cf060"

-- | A Comet kind's colour: its head, trail, icon and burst (spec section 15;
-- fixed, not a setting). Shockwave is violet (the Push back Power's), Freeze ice
-- blue and Jackpot gold.
cometColour :: CometKind -> Colour
cometColour = \case
  Save.Shockwave -> powerColour PushBack
  Save.Freeze -> iceColour
  Save.Jackpot -> boltColour

-- | A Comet after a Typo: grey, with no icon.
cometSpoiledColour :: Colour
cometSpoiledColour = hexColour "#7d8590"

-- | A Bomb: orange, the Bomb places of the HUD, the Trader Outpost's card, the
-- range circle and the blast (fixed, not a setting).
bombColour :: Colour
bombColour = hexColour "#ff9a3c"

-- | Ice blue: the frozen Enemy's hexagon, the Freeze Power's ring, icon and
-- reach circles (fixed, not a setting).
iceColour :: Colour
iceColour = hexColour "#7fd4ff"

-- | The Shot colour for a Streak (spec section 9): the ramp has 11 stops, one
-- per completed group of the Streak, from the settings' start colour at 0 to
-- the end colour at 10 groups (100 by default) and beyond. It spans 10 groups
-- whatever the group size, so it follows it. Each channel is interpolated
-- linearly between the two colours' @#rrggbb@ values (not in linear light).
shotColour :: Settings -> Int -> Colour
shotColour cfg = rampColour cfg cfg.streakGroupSize

-- | 'shotColour' with a group size other than the settings' own: that of a
-- record made earlier, which keeps its place on the ramp while the ramp's two
-- colours are those in force.
rampColour :: Settings -> Int -> Int -> Colour
rampColour cfg group strk = Colour (lerp r0 r1) (lerp g0 g1) (lerp b0 b1) 1
  where
    Colour r0 g0 b0 _ = hexColour cfg.shotStartColour
    Colour r1 g1 b1 _ = hexColour cfg.shotEndColour
    stop = max 0 (min 10 (strk `div` max 1 group))
    t = fromIntegral stop / 10 :: Float
    lerp a b = a * (1 - t) + b * t

v2 :: Vec2 -> V2
v2 p = V2 (realToFrac p.vx) (realToFrac p.vy)

-- | A node's place and size, unrotated.
at :: V2 -> Float -> Float -> Transform
at p w h = Transform p 0 (V2 w h)

-- | The settings colour of a Stage: each of the six covers three Stages in
-- order (1 to 18; others clamp to the nearest).
stageColour :: Settings -> Int -> Colour
stageColour cfg s = hexColour $ case (max 1 (min 18 s) - 1) `div` 3 + 1 of
  1 -> cfg.stage1Colour
  2 -> cfg.stage2Colour
  3 -> cfg.stage3Colour
  4 -> cfg.stage4Colour
  5 -> cfg.stage5Colour
  _ -> cfg.stage6Colour

-- | @#rrggbb@ to opaque 'Colour'. Settings keep colours valid; anything else
-- reads as magenta so a bad value is visible.
hexColour :: Text -> Colour
hexColour t = case T.unpack t of
  ['#', a, b, c, d, e, f] | Just r <- byte a b, Just g <- byte c d, Just bl <- byte e f -> Colour r g bl 1
  _ -> Colour 1 0 1 1
  where
    byte h l = case readHex [h, l] of
      [(n :: Int, "")] -> Just (fromIntegral n / 255)
      _ -> Nothing

-- | The green of a Speed-up: the stars' tint, the ring round the Player and the Charge's frame.
rushGreen :: Colour
rushGreen = Colour 0.35 1 0.55 1
