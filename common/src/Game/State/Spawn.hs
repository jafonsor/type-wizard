-- | Spawning: when an Enemy appears, where, and with which Word.
--
-- /Spawn timing./ The first Enemy of the Round has no wait: it spawns on the
-- first Tick that can (Running, not paused, a Word to draw). The wait before
-- every other Enemy is measured from the previous spawn; before Enemy @k@ of a
-- Stage (counting from 1) it runs linearly from @intervalStart@ at @k = 1@ to
-- @intervalEnd@ at @k = enemiesPerStage@, and later Enemies of the last Stage
-- hold at @intervalEnd@. After @enemiesPerStage@ spawns the Stage advances (up to
-- @lastStage@) and the next Stage's ramp starts again at @intervalStart@, so the
-- first Enemy of a later Stage waits that long. Time that passed before the first
-- spawn does not shorten the second's wait. An Enemy's Word has its Stage's
-- letters ('stageLetters').
--
-- /Changed settings./ Every value is read at the spawn it concerns, so the
-- waits, the counts, the Last Stage and the spawn place follow the settings in
-- force from the next spawn. Nothing spawned or counted is redone: the Round
-- never goes back a Stage (above a lowered Last Stage it stays where it is), and
-- a Stage that a lower count has filled gives way to the next at the next spawn.
-- A wait that has become no longer than the time already waited makes one Enemy
-- due at once, and, as after an owed spawn, the next follows a full wait later:
-- 'waitedAfter' forgets the time beyond the new wait, so there is never a burst
-- of overdue Enemies.
--
-- A spawn that falls due when no Word can be drawn (the start letters rule of
-- "Game.Words", which reads every Enemy's Word, Visible or not, the closest
-- Enemy's first) is owed: @spawnOwed@ is set, the Stage counters stay, and every
-- Tick tries again. Only that one spawn is owed. It is made on the first Tick a
-- Word can be drawn, and the next one is a full interval after it; the time
-- spent waiting is dropped.
--
-- /Spawn place./ A spawn draws one random angle and puts the Enemy on that ray
-- from the Player, just outside what an ordinary Camera slide can show
-- ('spawnDistance', which reads the view aspect, never the Camera).
module Game.State.Spawn
  ( spawnDue
  , waitedAfter
  , spawnInterval
  , stageLetters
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
import Game.Settings (Settings (..))
import Game.State.Core
import Game.Words (Words, drawWord, fullBag)

-- | Spawns every Enemy that is due: several in one Tick when the intervals are
-- shorter than the Tick. It stops at the first spawn that cannot be made (no
-- Word available), which is then owed, so even an interval of 0 ends (at two
-- Words per start letter). The Round's
-- first Enemy (no id given out yet) is due at once. It, like an owed spawn, is
-- made alone and restarts the wait from zero; any other spawn keeps the time
-- beyond its wait (see /Spawn timing/).
spawnDue :: Words -> GameState -> GameState
spawnDue ws st
  | st.sinceSpawn < wait = st
  | otherwise = case spawnOne ws st of
      Nothing -> st { spawnOwed = True }
      Just st'
        | first || st.spawnOwed -> st' { sinceSpawn = 0, spawnOwed = False }
        | otherwise -> spawnDue ws st' { sinceSpawn = st.sinceSpawn - wait }
  where
    first = st.nextEnemyId == 0
    wait = nextWait st

-- | The time waited for the next spawn once a Tick has added @dt@ to it. If the
-- wait, as the settings in force give it, was over before this Tick, the answer
-- is the wait itself: the spawn is due and nothing is carried over to the one
-- after. With unchanged settings that happens only to the Round's first spawn
-- and to an owed one, which restart the wait from zero anyway, since any other
-- spawn is made as soon as its wait is over. It does happen after a change that
-- shortened the wait.
waitedAfter :: Double -> GameState -> Double
waitedAfter dt st
  | st.sinceSpawn >= wait = wait
  | otherwise = st.sinceSpawn + dt
  where
    wait = nextWait st

-- | The wait before the next spawn.
nextWait :: GameState -> Double
nextWait st
  | st.nextEnemyId == 0 = 0
  | otherwise = spawnInterval st.liveSettings (spawnedIn st (nextStage st) + 1)

-- | The Stage the next spawn belongs to: the current one, or the one after it
-- when the current one has had its Enemies and is not the last. Never an
-- earlier one.
nextStage :: GameState -> Int
nextStage st
  | spawnedIn st stage >= cfg.enemiesPerStage && stage < cfg.lastStage = stage + 1
  | otherwise = stage
  where
    cfg = st.liveSettings
    stage = st.currentStage

-- | The interval rule: the wait before Enemy @k@ (from 1) of a Stage. The
-- Round's first Enemy does not wait for it.
spawnInterval :: Settings -> Int -> Double
spawnInterval cfg k
  | n <= 1 = cfg.intervalStart
  | otherwise = cfg.intervalStart + (cfg.intervalEnd - cfg.intervalStart) * (fromIntegral (min k n - 1) / fromIntegral (n - 1))
  where
    n = cfg.enemiesPerStage

-- | The letters of a Stage's Words: two more than its number.
stageLetters :: Int -> Int
stageLetters stage = stage + 2

-- | How far from the Player an Enemy appears (spec section 1 of the calmer
-- view, ADR 0001), for a view aspect, the angle of its ray (radians,
-- counter-clockwise from +x) and the length of its Word: the smallest distance
-- on the ray at which both its square and its Word's text ('wordTextSize',
-- centred 'wordOffset' below it) are wholly outside the slide window, plus
-- @spawnRadius@. Touching the window's edge counts as outside.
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
    + cfg.spawnRadius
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

-- | Draws a Word and an angle, adds the Enemy and advances the Stage counters.
-- 'Nothing' when no Word can be drawn.
spawnOne :: Words -> GameState -> Maybe GameState
spawnOne ws st = do
  let cfg = st.liveSettings
      stage = nextStage st
      letters = stageLetters stage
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
      spawned = st
        { enemies = st.enemies <> [enemy]
        , spawnCounts = IntMap.insert stage (spawnedIn st stage + 1) st.spawnCounts
        , nextEnemyId = st.nextEnemyId + 1
        , currentStage = stage
        , bags = IntMap.insert letters bag' st.bags
        , rng = Rng g2
        }
  -- The Stage moves on with the spawn that fills it.
  pure spawned { currentStage = nextStage spawned }

-- | Enemies spawned so far in a Stage.
spawnedIn :: GameState -> Int -> Int
spawnedIn st stage = IntMap.findWithDefault 0 stage st.spawnCounts

totalSpawned :: GameState -> Int
totalSpawned = sum . IntMap.elems . (.spawnCounts)
