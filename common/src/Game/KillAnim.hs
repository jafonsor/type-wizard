-- | The animations of a Kill: the Shot and the Plus Signs.
--
-- A Kill appends one 'KillAnim' record (the Shot and the Plus Signs of that
-- Kill) to the state's @killAnims@. A record is a start time plus the
-- endpoints, durations, the group size that picks the colour's place on the Shot
-- ramp, and each sign's random place and delay, all fixed at the Kill
-- ('newKillAnim'), so a change of a setting leaves the Shots and Plus Signs
-- already out as they were; only the colours themselves follow the settings at
-- once. The scene builder evaluates and eases it at its own @Frame.time@. The step only creates records (at a Kill) and drops expired ones
-- (on a Tick). The signs leave their hold one by one, in creation order,
-- 'signGap' apart. @roundPoints@ rises at the Kill; the HUD's Points Counter
-- lags it until the signs end, which the builder also works out from these
-- records (see "Game.Scene.Hud"), so the state holds nothing for it.
--
-- /Time base./ The record's start is the state's @lastTime@, the previous Tick's
-- raw timestamp: the same clock as the builder's @Frame.time@ (both are the rAF
-- timestamp in seconds; @roundTime@ is a different, clamped clock and is not
-- used). A Kill comes from a key event between two frames, so it starts up to
-- one frame early (0 before any Tick). When a record expires is up to
-- "Game.State".
module Game.KillAnim
  ( KillAnim (..)
  , Dying (..)
  , PlusSign (..)
  , newKillAnim
  , killAnimEnd
  , shotArrival
  , signFlyStart
  , signEnd
  ) where

import System.Random.SplitMix (SMGen, nextDouble)

import Game.Enemy (Enemy (..), HullShape, Mini (..), Vec2 (..), hullShape)
import Game.Layout (piecesTime)
import Game.Settings (Settings (..))

-- | The animations of one Kill (spec sections 6 and 9): a Shot from the Player
-- to the Enemy's position, then, when it arrives, the Plus Signs. Everything
-- is fixed at the Kill; only the builder's clock moves.
data KillAnim = KillAnim
  { kaStart :: Double -- ^ the Tick clock (@Frame.time@ base) at the Kill
  , kaFrom :: Vec2 -- ^ the Player's centre
  , kaTo :: Vec2 -- ^ the Enemy's position at the Kill
  , kaStage :: Int -- ^ the Enemy's Stage (colour of the dying Enemy drawn until the Shot arrives)
  , kaDying :: Dying -- ^ what is drawn at the Enemy's place until the Shot arrives, and then breaks into pieces
  , kaStreak :: Int -- ^ the Streak /after/ the Kill: the Shot colour and the Plus Signs' colour
  , kaGroup :: Int -- ^ the Streak group size at the Kill, which places that Streak on the colour ramp
  , kaPoints :: Int -- ^ the whole Points paid (or Bolts, when 'kaBolt'), as many as there are signs
  , kaBolt :: Bool -- ^ the award is Bolts: the signs are hex nuts and are not Points for the Points Counter
  , kaShotDur :: Double
  , kaHold :: Double
  , kaFly :: Double -- ^ the three durations, as the settings had them at the Kill
  , kaSigns :: [PlusSign] -- ^ one per whole Point, or hex nut per whole Bolt
  }
  deriving stock (Eq, Show)

-- | What a Kill's Shot takes away: an ordinary Enemy's dart, a Mini-boss's or
-- Boss's hull (of this shape and many plates, all dimmed), or nothing when the Enemy stays (a
-- Mini-boss's Word that is not its last: the Shot and the Plus Signs still come).
data Dying = DyingDart | DyingHull HullShape Int | Staying
  deriving stock (Eq, Show)

-- | One Plus Sign: where it starts around the Enemy (random) and how long it
-- waits after its hold before flying (its turn: see 'signGap').
data PlusSign = PlusSign
  { psOffset :: Vec2
  , psDelay :: Double
  }
  deriving stock (Eq, Show)

-- | The record of a Kill at time @t@: the Shot from the Player's position to
-- the Enemy's, in the Streak's colour (the Streak after the Kill), and a Plus
-- Sign for each Point paid, with their places drawn from the generator.
newKillAnim :: Settings -> Double -> Vec2 -> Enemy -> Bool -> Int -> Int -> SMGen -> (KillAnim, SMGen)
newKillAnim cfg t player e removed streakAfter points g = (anim, g')
  where
    (signs, g') = drawSigns cfg.plusSpreadRadius (signGap cfg points) points g
    anim = KillAnim
      { kaStart = t
      , kaFrom = player
      , kaTo = e.enemyPos
      , kaStage = e.enemyStage
      , kaDying = case e.enemyMini of
          _ | not removed -> Staying
          Just m -> DyingHull (hullShape e) m.mbTotal
          Nothing -> DyingDart
      , kaStreak = streakAfter
      , kaGroup = max 1 cfg.streakGroupSize
      , kaPoints = points
      , kaBolt = e.enemyBolt
      , kaShotDur = cfg.shotDuration
      , kaHold = cfg.plusHold
      , kaFly = cfg.plusFlyDuration
      , kaSigns = signs
      }

-- | n signs in the order they leave: each with an offset uniform in the disc of
-- the spread radius (two draws) and a delay of one gap more than the sign
-- before it, from 0.
drawSigns :: Double -> Double -> Int -> SMGen -> ([PlusSign], SMGen)
drawSigns radius gap n = go 0
  where
    go i g
      | i >= n = ([], g)
      | otherwise =
          let (a, g1) = nextDouble g
              (b, g2) = nextDouble g1
              r = radius * sqrt b
              ang = 2 * pi * a
              (later, g') = go (i + 1) g2
          in (PlusSign (Vec2 (r * cos ang) (r * sin ang)) (fromIntegral i * gap) : later, g')

-- | The time between two of a Kill's @n@ Plus Signs leaving their hold:
-- @plusStagger@, or @plusStaggerMax / (n - 1)@ when that is less, so that the
-- last leaves at most @plusStaggerMax@ after the first. The i-th sign (from 0)
-- waits @i@ gaps, so a single sign leaves at once.
signGap :: Settings -> Int -> Double
signGap cfg n = min cfg.plusStagger (cfg.plusStaggerMax / fromIntegral (max 1 (n - 1)))

-- | When the Shot arrives: the Enemy square goes and the Plus Signs appear.
shotArrival :: KillAnim -> Double
shotArrival k = k.kaStart + k.kaShotDur

-- | When a sign leaves its hold and starts to fly.
signFlyStart :: KillAnim -> PlusSign -> Double
signFlyStart k p = shotArrival k + k.kaHold + p.psDelay

-- | When a sign reaches the Player and is removed.
signEnd :: KillAnim -> PlusSign -> Double
signEnd k p = signFlyStart k p + k.kaFly

-- | When the whole record is over: its last sign has reached the Player and
-- the pieces of the Enemy have faded (they last 'piecesTime' from the Shot's
-- arrival).
killAnimEnd :: KillAnim -> Double
killAnimEnd k = maximum (shotArrival k + piecesTime : map (signEnd k) k.kaSigns)
