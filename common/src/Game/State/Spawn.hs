-- | Spawning: when an Enemy appears, where, and with which Word.
--
-- /Spawn timing./ A Stage's first Enemy has no wait: it spawns on the first
-- Tick that can (Running, not paused, a Word to draw), which for Stage 1 is the
-- first Tick after @Start@ and for a later Stage the Tick that starts it. After
-- a spawn of an Enemy of @n@ characters the next paced spawn waits
-- @12 * n / pace@ seconds of Wave time, the pace being the one in force at the
-- spawn ("Game.State.Stage"); the wait is kept in @spawnWait@, so a changed
-- setting takes hold from the next spawn and never releases a burst of overdue
-- Enemies. Nothing spawns in a breather or after the Stage's length is over.
-- An Enemy's Word has its Stage's letters (a column of the Stage table).
--
-- A spawn that falls due when no Word can be drawn (the start letters rule of
-- "Game.Words", which reads every Enemy's Word, Visible or not, the closest
-- Enemy's first) is owed: @spawnOwed@ is set, the Stage's counter stays, and
-- every Tick tries again. Only that one spawn is owed. It is made on the first
-- Tick a Word can be drawn, and the next one is a full wait after it; the time
-- spent waiting is dropped.
--
-- /Spawn place./ A spawn draws one random angle and puts the Enemy on that ray
-- from the Player, just outside what an ordinary Camera slide can show
-- ('spawnDistance', which reads the view aspect, never the Camera).
module Game.State.Spawn
  ( spawnDue
  , spawnDistance
  , spawnedIn
  , totalSpawned
  ) where

import Data.IntMap.Strict qualified as IntMap
import Data.List (sortOn)
import Data.Text qualified as T
import System.Random.SplitMix (nextDouble)

import Game.Enemy (Enemy (..), Vec2 (..))
import Game.Layout (enemySize, wordOffset, wordTextSize)
import Game.Settings (Settings (..), stageLettersAt)
import Game.State.Core
import Game.State.Stage (canSpawn, lengthOver, waitAfter, waveTimeAt)
import Game.Words (Words, drawWord, fullBag)

-- | Spawns every Enemy that is due: several in one Tick when the waits are
-- shorter than the Tick. It stops at the first spawn that cannot be made (no
-- Word available), which is then owed, so even a wait of 0 ends (at two Words
-- per start letter). A Stage's first Enemy (no wait) and an owed one are made
-- alone and restart the wait from zero; any other spawn keeps the time beyond
-- its wait.
spawnDue :: Words -> GameState -> GameState
spawnDue ws st
  | st.phase /= Running = st
  | lengthOver st = st { spawnOwed = False } -- a spawn owed at the end of the Stage is dropped with it
  | not (canSpawn st) = st
  | st.sinceSpawn < st.spawnWait = st
  | otherwise = case spawnOne ws st of
      Nothing -> st { spawnOwed = True }
      Just st'
        | st.spawnOwed || st.spawnWait == 0 -> st' { sinceSpawn = 0, spawnOwed = False }
        | otherwise -> spawnDue ws st' { sinceSpawn = st.sinceSpawn - st.spawnWait }

-- | How far from the Player an Enemy appears (spec section 1 of the calmer
-- view, ADR 0001), for a view aspect, the angle of its ray (radians,
-- counter-clockwise from +x) and the length of its Word: the smallest distance
-- on the ray at which both its square and its Word's text ('wordTextSize',
-- centred 'wordOffset' below it) are wholly outside the slide window.
-- Touching the window's edge counts as outside.
--
-- The slide window is the default view (centred on the Player, @worldHeight@
-- high) widened on each side by @cameraFollow@ times its half-width and
-- heightened by @cameraFollow@ times its half-height.
--
-- Each rectangle, once outside, stays outside further along the ray, because
-- the window reaches further above and below the Player than 'wordOffset' (a
-- @worldHeight@ of at least 4, the setting's minimum, gives 2).
spawnDistance :: Settings -> Double -> Double -> Int -> Double
spawnDistance cfg aspect angle letters =
  max (clearOf 0 (enemySize, enemySize)) (clearOf (negate wordOffset) (wordTextSize letters))
  where
    halfH = (1 + cfg.cameraFollow) * cfg.worldHeight / 2
    halfW = halfH * aspect
    up = sin angle
    -- The distance from which a rectangle of this size, centred dy above the
    -- point on the ray, is outside: past a side, or past the top or bottom,
    -- whichever comes first. On an axis the ray runs along neither way the
    -- quotient is infinite, so the other one decides.
    clearOf dy (w, h) = min pastSide pastTopOrBottom
      where
        pastSide = (halfW + w / 2) / abs (cos angle)
        pastTopOrBottom = (halfH + h / 2 - (if up > 0 then dy else negate dy)) / abs up

-- | Draws a Word and an angle, adds the Enemy, counts it in its Stage and sets
-- the wait for the next.
-- 'Nothing' when no Word can be drawn.
spawnOne :: Words -> GameState -> Maybe GameState
spawnOne ws st = do
  let cfg = st.liveSettings
      stage = st.currentStage
      letters = stageLettersAt cfg stage
      carried = map (.enemyWord) (sortOn (closestKey st) st.enemies)
      bag = IntMap.findWithDefault fullBag letters st.bags
  (word, bag', g1) <- drawWord ws letters carried bag (unRng st.rng)
  let (u, g2) = nextDouble g1
      angle = 2 * pi * u
      r = spawnDistance cfg st.viewAspect angle (T.length word)
      enemy = Enemy
        { enemyId = st.nextEnemyId
        , enemyPos = Vec2 (st.playerPos.vx + r * cos angle) (st.playerPos.vy + r * sin angle)
        , enemyWord = word
        , enemyStage = stage
        }
  pure st
    { enemies = st.enemies <> [enemy]
    , spawnCounts = IntMap.insert stage (spawnedIn st stage + 1) st.spawnCounts
    , nextEnemyId = st.nextEnemyId + 1
    , spawnWait = waitAfter cfg stage (waveTimeAt cfg stage st.stageClock) (T.length word)
    , bags = IntMap.insert letters bag' st.bags
    , rng = Rng g2
    }

-- | Enemies spawned so far in a Stage.
spawnedIn :: GameState -> Int -> Int
spawnedIn st stage = IntMap.findWithDefault 0 stage st.spawnCounts

totalSpawned :: GameState -> Int
totalSpawned = sum . IntMap.elems . (.spawnCounts)
