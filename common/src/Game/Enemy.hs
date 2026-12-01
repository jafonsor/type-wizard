-- | An Enemy: what is true of one on its own, and how it moves. Pure, and
-- below the state ("Game.State.Core" holds the list of them).
module Game.Enemy
  ( Vec2 (..)
  , Enemy (..)
  , advance
  ) where

import Data.Text (Text)

import Game.Layout (contactDistance)
import Game.Settings (Settings (..))

data Vec2 = Vec2 { vx :: Double, vy :: Double }
  deriving stock (Eq, Show)

-- | An Enemy. @enemyId@ is its place in the spawn order (0, 1, 2, ... over the
-- Round), which is also the tie-break for Focus later.
data Enemy = Enemy
  { enemyId :: Int
  , enemyPos :: Vec2
  , enemyWord :: Text
  , enemyStage :: Int -- ^ the Stage it spawned in
  }
  deriving stock (Eq, Show)

-- | Moves an Enemy toward the Player by @enemySpeed * dt@, stopping at
-- 'contactDistance' (an Enemy at or inside it stays put).
advance :: Settings -> Double -> Vec2 -> Enemy -> Enemy
advance cfg dt player e
  | d <= contactDistance = e
  | otherwise = e { enemyPos = Vec2 (player.vx + dx * k) (player.vy + dy * k) }
  where
    dx = e.enemyPos.vx - player.vx
    dy = e.enemyPos.vy - player.vy
    d = sqrt (dx * dx + dy * dy)
    d' = max contactDistance (d - cfg.enemySpeed * dt)
    k = d' / d
