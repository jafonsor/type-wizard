-- | The game clock: game time is real elapsed time times a speed. The render
-- pull converts each frame's time once; the game's own code sees ordinary time.
-- A frame that spans more than 'maxSlice' of game time is cut into equal
-- slices of at most 'maxSlice', one Tick each, so the rules are judged as at
-- speed 1; at most 'maxSlices' a frame, beyond which the game clock falls
-- behind the scaled clock instead of skipping rules.
module Game.Clock
  ( Clock
  , clockSpeed
  , maxSlice
  , maxSlices
  , newClock
  , setSpeed
  , speedFromSearch
  , speedFor
  , validSpeed
  , advance
  ) where

import Data.Text (Text)
import Data.Text qualified as T
import Text.Read (readMaybe)

-- | The speed, the real time and the game time of the last frame (none before
-- the first).
data Clock = Clock
  { clockSpeed :: Double
  , lastFrame :: Maybe (Double, Double)
  }
  deriving stock (Eq, Show)

-- | The longest span of game time one Tick judges.
maxSlice :: Double
maxSlice = 1 / 30

-- | The most Ticks one frame makes.
maxSlices :: Int
maxSlices = 200

-- | A speed in (0, 100] as it is; anything else (zero, negative, above 100, not
-- a number) is 1.
validSpeed :: Double -> Double
validSpeed s
  | s > 0 && s <= 100 = s
  | otherwise = 1

-- | A clock at this speed (made valid), before its first frame.
newClock :: Double -> Clock
newClock s = Clock (validSpeed s) Nothing

-- | Changes the speed from the next frame on; game time continues from where it
-- was, so nothing jumps.
setSpeed :: Double -> Clock -> Clock
setSpeed s c = c { clockSpeed = validSpeed s }

-- | The game times of the Ticks for a frame at this real time (seconds), and
-- the clock after it. The first frame has game time equal to its real time and
-- one Tick.
advance :: Double -> Clock -> ([Double], Clock)
advance real c = case c.lastFrame of
  Nothing -> ([real], c { lastFrame = Just (real, real) })
  Just (r0, g0) ->
    let span' = max 0 (real - r0) * c.clockSpeed
        n = max 1 (min maxSlices (ceiling (span' / maxSlice - 1e-9)))
        size = min maxSlice (span' / fromIntegral n)
        times = [ g0 + size * fromIntegral i | i <- [1 .. n] ]
    in (times, c { lastFrame = Just (real, last times) })

-- | The start speed of a page: the query string's where the build has a
-- Settings page (the local build), else 1 whatever the URL says.
speedFor :: Bool -> Text -> Double
speedFor hasSettings search = if hasSettings then speedFromSearch search else 1

-- | The start speed a page's query string (@?hook&speed=20@) names: the first
-- @speed=@ value, made valid; 1 if there is none or it is not a number.
speedFromSearch :: Text -> Double
speedFromSearch search = case [ v | p <- T.split (`elem` ['?', '&']) search, Just v <- [T.stripPrefix (T.pack "speed=") p] ] of
  v : _ -> maybe 1 validSpeed (readMaybe (T.unpack v))
  [] -> 1
