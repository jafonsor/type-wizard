-- | An Enemy: what is true of one on its own, and how it moves. Pure, and
-- below the state ("Game.State.Core" holds the list of them).
--
-- A Mini-boss or Boss is an Enemy with a list of Words (spec section 6): 'enemyWord' is
-- its top Word, the only one that can take Focus, and the 'Mini' record holds
-- the Words shown under it, those not yet shown, how many are done, the speed
-- it approaches at and the slide a Hit set going.
module Game.Enemy
  ( Vec2 (..)
  , Enemy (..)
  , Mini (..)
  , Slide (..)
  , Comet (..)
  , plainEnemy
  , isComet
  , isMini
  , isBoss
  , HullShape (..)
  , hullShape
  , shownWords
  , hiddenWords
  , enemyHitDistance
  , enemyWordOffset
  , enemyBodySize
  , isSliding
  , isFrozen
  , advance
  , advanceBy
  , edgeDistance
  ) where

import Data.Text (Text)

import Game.Layout (bossHullHeight, bossHullWidth, bossWordOffset, enemySize, miniHullHeight, miniHullWidth, miniWordOffset, pushTime, wordOffset)
import Game.Power (Power)
import Game.Save (CometKind)
import Game.Settings (Settings (..), stageSpeedAt)

data Vec2 = Vec2 { vx :: Double, vy :: Double }
  deriving stock (Eq, Show)

-- | An Enemy. @enemyId@ is its place in the spawn order (0, 1, 2, ... over the
-- Round), which is also the tie-break for Focus later.
data Enemy = Enemy
  { enemyId :: Int
  , enemyPos :: Vec2
  , enemyWord :: Text -- ^ its Word; a Mini-boss's top one
  , enemyStage :: Int -- ^ the Stage it spawned in
  , enemyMini :: Maybe Mini -- ^ the rest of a Mini-boss; 'Nothing' for an ordinary Enemy
  , enemyBolt :: Bool -- ^ a Bolt Enemy (spec section 4): it awards Bolts instead of Points; only an ordinary paced Enemy is one
  , enemyPower :: Maybe Power -- ^ a Power Enemy (spec section 12) that still has its Power: only an ordinary paced Enemy, never a Bolt Enemy; a Typo clears it
  , enemyFrozen :: Double -- ^ seconds it is still frozen for (spec section 12): it neither moves nor Hits while above 0
  , enemyPush :: Maybe Slide -- ^ the slide a Push back Power set going, from where it is, away from the Player
  , enemyComet :: Maybe Comet -- ^ a Comet (spec section 13): an ordinary Enemy whose Word is symbols and that flies faster; never a Power or Bolt Enemy
  , enemyJackpot :: Double -- ^ seconds it is still under a Jackpot Comet's effect for (spec section 13): what it awards is doubled while above 0
  }
  deriving stock (Eq, Show)

-- | What a Comet is beyond an Enemy: its kind, and whether a Typo has spoiled it
-- (spec section 13: a spoiled Comet has no effect and no icon, and is drawn grey).
data Comet = Comet
  { cometKind :: CometKind
  , cometSpoiled :: Bool
  }
  deriving stock (Eq, Show)

-- | What a Mini-boss has beyond its top Word.
data Mini = Mini
  { mbLater :: [Text] -- ^ the Words shown under the top one, in order (at most two)
  , mbToShow :: [Int] -- ^ the letters of the Words not shown yet, in order; each is chosen when it first shows
  , mbDone :: Int -- ^ the Words completed
  , mbTotal :: Int -- ^ the Words it had at the start
  , mbSpeed :: Double -- ^ the speed it approaches at, units per second, fixed at its spawn
  , mbSlide :: Maybe Slide -- ^ the slide a Hit set going
  , mbBoss :: Bool -- ^ a Boss (a hexagon hull, a longer Hit distance) and not a Mini-boss
  }
  deriving stock (Eq, Show)

-- | A slide away from the Player along the line from it: the 'Game.State'
-- round time it began at, and the distances it goes from and to.
data Slide = Slide
  { slStart :: Double
  , slFrom :: Double
  , slTo :: Double
  }
  deriving stock (Eq, Show)

-- | An ordinary Enemy (not a Bolt Enemy).
plainEnemy :: Int -> Vec2 -> Text -> Int -> Enemy
plainEnemy i p w stage = Enemy i p w stage Nothing False Nothing 0 Nothing Nothing 0

-- | A Comet (a flying Enemy whose Word is symbols).
isComet :: Enemy -> Bool
isComet = maybe False (const True) . (.enemyComet)

-- | A Mini-boss or a Boss: an Enemy with a list of Words.
isMini :: Enemy -> Bool
isMini = maybe False (const True) . (.enemyMini)

-- | A Boss (the Stage's last Enemy).
isBoss :: Enemy -> Bool
isBoss = maybe False (.mbBoss) . (.enemyMini)

-- | The shape of a hull: a Mini-boss's diamond or a Boss's hexagon.
data HullShape = Diamond | Hexagon
  deriving stock (Eq, Show)

-- | The hull a list-carrying Enemy has.
hullShape :: Enemy -> HullShape
hullShape e = if isBoss e then Hexagon else Diamond

-- | The Words on show, top first (all that count for the start letters).
shownWords :: Enemy -> [Text]
shownWords e = e.enemyWord : maybe [] (.mbLater) e.enemyMini

-- | How many Words of a list are still hidden.
hiddenWords :: Enemy -> Int
hiddenWords e = maybe 0 (length . (.mbToShow)) e.enemyMini

-- | How close an Enemy comes before it is touching (a Hit): 1.1 for an
-- ordinary one, 1.6 for a Mini-boss, 2.4 for a Boss, as the settings have them.
enemyHitDistance :: Settings -> Enemy -> Double
enemyHitDistance cfg e
  | isBoss e = cfg.bossHitDistance
  | isMini e = cfg.miniHitDistance
  | otherwise = cfg.hitDistance

-- | How far below its centre the top Word is centred.
enemyWordOffset :: Enemy -> Double
enemyWordOffset e
  | isBoss e = bossWordOffset
  | isMini e = miniWordOffset
  | otherwise = wordOffset

-- | The width and height of the body (the square, or the diamond or hexagon hull).
enemyBodySize :: Enemy -> (Double, Double)
enemyBodySize e
  | isBoss e = (bossHullWidth, bossHullHeight)
  | isMini e = (miniHullWidth, miniHullHeight)
  | otherwise = (enemySize, enemySize)

-- | Is the Enemy in the middle of a slide (a Hit's push of a Mini-boss or Boss, or
-- a Push back Power's)? It cannot Hit then.
isSliding :: Enemy -> Bool
isSliding e = maybe False (const True) e.enemyPush || maybe False (\m -> maybe False (const True) m.mbSlide) e.enemyMini

-- | Is the Enemy frozen? It neither moves nor Hits.
isFrozen :: Enemy -> Bool
isFrozen e = e.enemyFrozen > 0

-- | Moves an Enemy toward the Player by the speed of the Stage it is moved in
-- (a column of the Stage table; a Mini-boss has its own) times @slow@ (what the
-- ranks of slower movement leave of it, 1 with none) times @dt@, stopping
-- at its Hit distance (an Enemy at or inside it stays put). A Mini-boss in a
-- slide does that instead, for 'pushTime' from where the slide began, the
-- @now@ being the Round time at the end of the step; so does an Enemy that a
-- Push back Power or a Comet set sliding ('enemyPush'), whatever its kind. A Comet
-- approaches at 'cometSpeed' times the Stage's speed. A frozen Enemy
-- ('enemyFrozen') does not approach (a slide still goes on), and its time runs
-- down by @dt@, as does the time it is under a Jackpot ('enemyJackpot').
advance :: Settings -> Int -> Double -> Double -> Double -> Vec2 -> Enemy -> Enemy
advance cfg stage slow = advanceBy cfg stage slow 1

-- | 'advance' with the Enemy's approach (its change of place, not its timers or a
-- slide) made @rush@ times as fast: a Speed-up.
advanceBy :: Settings -> Int -> Double -> Double -> Double -> Double -> Vec2 -> Enemy -> Enemy
advanceBy cfg stage slow rush now dt player e = thaw $ case (e.enemyPush, e.enemyMini) of
  (Just sl, _) -> slide sl (\x -> x { enemyPush = Nothing })
  (_, Just m) | Just sl <- m.mbSlide -> slide sl (\x -> x { enemyMini = Just m { mbSlide = Nothing } })
  (_, Just m) -> approach (m.mbSpeed * slow)
  _ | isComet e -> approach (stageSpeedAt cfg stage * cfg.cometSpeed * slow)
  _ -> approach (stageSpeedAt cfg stage * slow)
  where
    dx = e.enemyPos.vx - player.vx
    dy = e.enemyPos.vy - player.vy
    d = sqrt (dx * dx + dy * dy)
    at' dist = if d <= 0 then e.enemyPos else Vec2 (player.vx + dx * dist / d) (player.vy + dy * dist / d)
    hitD = enemyHitDistance cfg e
    -- a frozen Enemy stays put (a slide still goes on)
    approach speed
      | isFrozen e = e
      | d <= hitD = e
      | otherwise = e { enemyPos = at' (max hitD (d - speed * rush * dt)) }
    slide sl done
      | p >= 1 = done e { enemyPos = at' sl.slTo }
      | otherwise = e { enemyPos = at' (sl.slFrom + (sl.slTo - sl.slFrom) * (1 - (1 - p) * (1 - p))) }
      where p = max 0 (min 1 ((now - sl.slStart) / pushTime))
    thaw x = x { enemyFrozen = max 0 (x.enemyFrozen - dt), enemyJackpot = max 0 (x.enemyJackpot - dt) }

-- | How far from the Player the edge of the default view lies along a
-- direction (the view centred on the Player, this high, this aspect): where a
-- ray from the Player leaves it.
edgeDistance :: Double -> Double -> Vec2 -> Double
edgeDistance height aspect (Vec2 dx dy)
  | d <= 0 = 0
  | otherwise = minimum ([ hw * d / abs dx | dx /= 0 ] <> [ hh * d / abs dy | dy /= 0 ])
  where
    d = sqrt (dx * dx + dy * dy)
    hh = height / 2
    hw = hh * aspect
