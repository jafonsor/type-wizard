-- | Spawning: when an Enemy appears, where, and with which Word.
--
-- /Spawn timing./ A Stage's first Enemy has no wait: it spawns on the first
-- Tick that can (Running, not paused, a Word to draw), which for Stage 1 is the
-- first Tick after @Start@ and for a later Stage the Tick that starts it. After
-- a spawn of an Enemy of @n@ characters the next paced spawn waits
-- @12 * n / pace@ seconds of Wave time, the pace being the one in force at the
-- spawn ("Game.State.Stage"); the wait is kept in @spawnWait@, so a changed
-- setting takes hold from the next spawn and never releases a burst of overdue
-- Enemies. Nothing spawns in a breather. Once the Stage's length is over the
-- next spawn due is a Mini-boss not yet spawned, if any, and then the Boss
-- ("Game.State.Stage.nextSpawn"), after which nothing spawns.
-- An Enemy's Word has its Stage's letters (a column of the Stage table).
-- Extra Enemies (Stages with extra letters) spawn beside this clock: see
-- 'spawnExtras'. A Bolt Enemy is an ordinary paced Enemy that is marked: the
-- first ordinary spawn made once a moment of the Stage's @boltPlan@ has passed
-- ("Game.State.Stage.boltDue"); a Mini-boss, a Boss or an Extra Enemy never is.
-- A Power Enemy is the same with the Stage's @powerPlan@ ('powerDue'), on an
-- ordinary spawn that is not a Bolt Enemy, and a Comet with the @cometPlan@
-- ('cometDue'), on one that is neither: its Word is symbols, drawn by the start-letter
-- rules of "Game.Comet" and not from the bags.
--
-- A spawn that falls due when no Word can be drawn (the start letters rule of
-- "Game.Words", which reads every Enemy's Word, Visible or not, the closest
-- Enemy's first) is owed: @spawnOwed@ is set, the Stage's counter stays, and
-- every Tick tries again. Only that one spawn is owed. It is made on the first
-- Tick a Word can be drawn, and the next one is a full wait after it; the time
-- spent waiting is dropped. (One owed when the length ends is made as the next
-- Mini-boss or Boss.)
--
-- /Spawn place./ A spawn draws one random angle and puts the Enemy on that ray
-- from the Player, just outside what an ordinary Camera slide can show
-- ('spawnDistance', which reads the view aspect, never the Camera).
module Game.State.Spawn
  ( spawnDue
  , spawnDistance
  , spawnClearance
  , spawnedIn
  , totalSpawned
  ) where

import Data.IntMap.Strict qualified as IntMap
import Data.Map.Strict qualified as Map
import Data.Maybe (listToMaybe)
import Data.Text qualified as T
import System.Random.SplitMix (SMGen, nextDouble)

import Game.Comet (drawCometWord)
import Game.Enemy (Comet (..), Enemy (..), Mini (..), Vec2 (..), plainEnemy)
import Game.Layout (bossHullHeight, bossHullWidth, bossWordOffset, enemySize, miniHullHeight, miniHullWidth, miniShownWords, miniWordOffset, wordOffset, wordTextSize)
import Game.Settings (Settings (..), stageBossWordsAt, stageLettersAt, stagePaceAt, stageSpeedAt)
import Game.State.Core
import Game.State.Stage (NextSpawn (..), boltDue, cometDue, lengthOver, nextSpawn, powerDue, waitAfter, waveTimeAt)
import Game.Power (Power)
import Game.Save (CometKind)
import Game.Words (Words, drawWord, fullBag)

-- | Spawns every Enemy that is due: several in one Tick when the waits are
-- shorter than the Tick. It stops at the first spawn that cannot be made (no
-- Word available), which is then owed, so even a wait of 0 ends (at two Words
-- per start letter). A Stage's first Enemy (no wait) and an owed one are made
-- alone and restart the wait from zero; any other spawn keeps the time beyond
-- its wait.
spawnDue :: Words -> GameState -> GameState
spawnDue ws = spawnExtras ws . spawnPaced ws

spawnPaced :: Words -> GameState -> GameState
spawnPaced ws st
  | st.phase /= Running || st.stageStatus /= Fighting = st
  | otherwise = case nextSpawn st of
      NoSpawn -> st { spawnOwed = False }
      kind
        | st.sinceSpawn < st.spawnWait -> st
        | otherwise -> case spawnOne ws kind st of
            Nothing -> st { spawnOwed = True }
            Just st'
              | st.spawnOwed || st.spawnWait == 0 -> st' { sinceSpawn = 0, spawnOwed = False }
              | otherwise -> spawnPaced ws st' { sinceSpawn = st.sinceSpawn - st.spawnWait }

-- | Spawns the Extra Enemies that have come due (see "Game.State.Stage"): at
-- their Wave time, in a Wave and not in a breather, each with a Word of the
-- letters planned for it. They touch neither the spawn clock nor the wait, so
-- they never delay a paced spawn. One that finds no Word stays in the plan and
-- is tried again on the next Tick; what is left when the Stage's length is over
-- is dropped.
spawnExtras :: Words -> GameState -> GameState
spawnExtras ws st
  | st.phase /= Running || st.stageStatus /= Fighting = st
  | lengthOver st = st { extraPlan = [] }
  | nextSpawn st == NoSpawn = st
  | otherwise = settled { extraPlan = reverse failed <> notDue }
  where
    waveTime = waveTimeAt st.liveSettings st.currentStage st.stageClock
    (due, notDue) = span ((<= waveTime) . fst) st.extraPlan
    (settled, failed) = foldl' try (st, []) due
    try (s, left) item@(_, letters) = case place ws s False Nothing letters of
      Nothing -> (s, item : left)
      Just s' -> (s' { extrasSpawned = IntMap.insertWith (+) st.currentStage 1 s'.extrasSpawned }, left)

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
spawnDistance cfg aspect angle = spawnClearance cfg aspect angle (enemySize, enemySize) wordOffset

-- | The same for a body of any size (an ordinary Enemy's square, a Mini-boss's
-- hull) and the distance of its top Word below its centre.
spawnClearance :: Settings -> Double -> Double -> (Double, Double) -> Double -> Int -> Double
spawnClearance cfg aspect angle body offset letters =
  max (clearOf 0 body) (clearOf (negate offset) (wordTextSize letters))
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

-- | Draws a Word of this many letters and an angle and adds the Enemy (a Bolt
-- Enemy or a Power Enemy when asked), with the Word bag and the generator moved on; 'Nothing'
-- when no Word can be drawn.
place :: Words -> GameState -> Bool -> Maybe Power -> Int -> Maybe GameState
place ws st bolt power letters = do
  let cfg = st.liveSettings
      carried = carriedWords st
      bag = IntMap.findWithDefault fullBag letters st.bags
  (word, bag', g1) <- drawWord ws letters carried bag (unRng st.rng)
  let (u, g2) = nextDouble g1
      angle = 2 * pi * u
      r = spawnDistance cfg st.viewAspect angle (T.length word)
      enemy = Enemy
        { enemyId = st.nextEnemyId
        , enemyPos = Vec2 (st.playerPos.vx + r * cos angle) (st.playerPos.vy + r * sin angle)
        , enemyWord = word
        , enemyStage = st.currentStage
        , enemyMini = Nothing
        , enemyBolt = bolt
        , enemyPower = power
        , enemyFrozen = 0
        , enemyPush = Nothing
        , enemyComet = Nothing
        , enemyJackpot = 0
        }
  pure st
    { enemies = st.enemies <> [enemy]
    , nextEnemyId = st.nextEnemyId + 1
    , bags = IntMap.insert letters bag' st.bags
    , rng = Rng g2
    }

-- | A Comet of this kind in place of the paced spawn: a Word of symbols and an
-- angle, drawn from the generator; 'Nothing' when no symbol can start a Word.
placeComet :: GameState -> CometKind -> Maybe GameState
placeComet st kind = do
  let cfg = st.liveSettings
  (word, g1) <- drawCometWord (1 + Map.findWithDefault 0 kind st.cometsBought) (carriedWords st) (unRng st.rng)
  let (u, g2) = nextDouble g1
      angle = 2 * pi * u
      r = spawnDistance cfg st.viewAspect angle (T.length word)
      enemy = (plainEnemy st.nextEnemyId (Vec2 (st.playerPos.vx + r * cos angle) (st.playerPos.vy + r * sin angle)) word st.currentStage)
        { enemyComet = Just (Comet kind False) }
  pure st { enemies = st.enemies <> [enemy], nextEnemyId = st.nextEnemyId + 1, rng = Rng g2 }

-- | A paced spawn of this kind: 'place' with the Stage's letters, or a
-- Mini-boss or Boss, counted in its Stage, and the wait for the next set.
spawnOne :: Words -> NextSpawn -> GameState -> Maybe GameState
spawnOne ws kind st = do
  let cfg = st.liveSettings
      stage = st.currentStage
  (placed, characters) <- case kind of
    NextMini -> placeBig ws False st
    NextBoss -> placeBig ws True st
    _ -> do
      let bolt = boltDue st
          power = if bolt then Nothing else powerDue st
          comet = if bolt || power /= Nothing then Nothing else cometDue st
      p <- maybe (place ws st bolt power (stageLettersAt cfg stage)) (placeComet st) comet
      pure (spent bolt power (comet /= Nothing) p, maybe 0 (T.length . (.enemyWord)) (listToMaybe (reverse p.enemies)))
  pure placed
    { spawnCounts = IntMap.insert stage (spawnedIn st stage + 1) st.spawnCounts
    , spawnWait = waitAfter cfg stage (waveTimeAt cfg stage st.stageClock) characters
    }

-- | The plans after an ordinary spawn: the moment a Bolt Enemy, a Power Enemy or
-- a Comet took is dropped.
spent :: Bool -> Maybe Power -> Bool -> GameState -> GameState
spent bolt power comet st = st
  { boltPlan = if bolt then drop 1 st.boltPlan else st.boltPlan
  , powerPlan = maybe st.powerPlan (const (drop 1 st.powerPlan)) power
  , cometPlan = if comet then drop 1 st.cometPlan else st.cometPlan
  }

-- | Enemies spawned so far in a Stage.
spawnedIn :: GameState -> Int -> Int
spawnedIn st stage = IntMap.findWithDefault 0 stage st.spawnCounts

totalSpawned :: GameState -> Int
totalSpawned = sum . IntMap.elems . (.spawnCounts)

-- | A Mini-boss in place of the paced spawn, or the Stage's Boss (@True@): the letters of each of its Words
-- are fixed now (a Word is the Stage's letters, or with the chance of
-- @miniLongerChance@ longer by 1 to @miniLongerMax@, evenly, up to 14), the
-- first 'miniShownWords' are drawn (each counts for the start letters of the
-- Words after it) and the rest wait until they show. It approaches at the speed
-- that makes the way take @miniApproach@ times as long as typing all its
-- characters at the Stage's pace, and at most the Stage's speed. Returns the
-- state and the characters of all its Words, which the next wait is made of. A
-- Boss is the same with the Stage's column of Words, a hexagon hull and its own
-- Hit distance.
placeBig :: Words -> Bool -> GameState -> Maybe (GameState, Int)
placeBig ws boss st = do
  let cfg = st.liveSettings
      stage = st.currentStage
      wordCount = if boss then stageBossWordsAt cfg stage else cfg.miniBossWords
      body = if boss then (bossHullWidth, bossHullHeight) else (miniHullWidth, miniHullHeight)
      offset = if boss then bossWordOffset else miniWordOffset
      hitDistance' = if boss then cfg.bossHitDistance else cfg.miniHitDistance
      (lengths, g1) = drawLengths cfg (stageLettersAt cfg stage) (max 1 wordCount) (unRng st.rng)
      (shownLengths, toShow) = splitAt miniShownWords lengths
  (drawn, st1) <- drawAll st { rng = Rng g1 } (carriedWords st) shownLengths
  top <- listToMaybe drawn
  let (u, g2) = nextDouble (unRng st1.rng)
      angle = 2 * pi * u
      r = spawnClearance cfg st.viewAspect angle body offset (T.length top)
      characters = sum lengths
      seconds = cfg.miniApproach * 12 * fromIntegral characters / stagePaceAt cfg stage
      approach = (r - hitDistance') / seconds
      speed = if seconds > 0 then min (stageSpeedAt cfg stage) approach else stageSpeedAt cfg stage
      enemy = Enemy
        { enemyId = st1.nextEnemyId
        , enemyPos = Vec2 (st.playerPos.vx + r * cos angle) (st.playerPos.vy + r * sin angle)
        , enemyWord = top
        , enemyStage = stage
        , enemyBolt = False
        , enemyPower = Nothing
        , enemyFrozen = 0
        , enemyPush = Nothing
        , enemyComet = Nothing
        , enemyJackpot = 0
        , enemyMini = Just Mini
            { mbLater = drop 1 drawn, mbToShow = toShow, mbDone = 0, mbTotal = length lengths
            , mbSpeed = speed, mbSlide = Nothing, mbBoss = boss }
        }
  pure ( st1 { enemies = st1.enemies <> [enemy], nextEnemyId = st1.nextEnemyId + 1, rng = Rng g2
             , minisSpawned = if boss then st.minisSpawned else st.minisSpawned + 1
             , bossSpawned = st.bossSpawned || boss }
       , characters )
  where
    drawAll s _ [] = Just ([], s)
    drawAll s carried (n : ns) = do
      (w, s') <- drawListWord ws n carried s
      (more, s'') <- drawAll s' (carried <> [w]) ns
      pure (w : more, s'')

-- | The letters of each of a Mini-boss's n Words, and the generator after them.
drawLengths :: Settings -> Int -> Int -> SMGen -> ([Int], SMGen)
drawLengths cfg base n g0 = go n g0
  where
    longer = [base + 1 .. min 14 (base + max 0 cfg.miniLongerMax)]
    go 0 g = ([], g)
    go k g = (len : more, g'')
      where
        (a, g1) = nextDouble g
        (b, g2) = nextDouble g1
        len | a * 100 < cfg.miniLongerChance, not (null longer) = longer !! min (length longer - 1) (floor (b * fromIntegral (length longer)))
            | otherwise = base
        (more, g'') = go (k - 1 :: Int) g2
