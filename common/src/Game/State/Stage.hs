-- | A Stage's clock: its three Waves and two breathers, the pace in force, and
-- how a Stage ends (spec section 4, ADR 0006).
--
-- /Waves./ A Stage's length T (a column of the Stage table) covers three Waves
-- of equal length and two breathers of @breather@ seconds between them, so the
-- Wave time is W = T - 2 breathers. @stageClock@ counts the seconds since the
-- Stage began, breathers included; 'waveTimeAt' leaves the breathers out. The
-- spawn clock (@sinceSpawn@) runs only in Wave time, so nothing spawns in a
-- breather. Breathers that do not fit a Stage's length shrink to leave a second
-- of Wave time, so no combination of settings has a Stage without Waves.
--
-- /Pace./ With u the share of Wave time passed (0 to 1) and P the Stage's pace,
-- the pace in force is @P * T / W * (start + (end - start) * u)@ words a minute,
-- the two shares being @wavePaceStart@ and @wavePaceEnd@ (92% and 108%): the
-- Stage averages P over its whole length. Every value is read when the spawn it
-- concerns is made, so a changed setting takes hold from the next spawn.
--
-- /Extra Enemies./ From the Stage whose extra letters column is above 0 (Stage 11
-- at the defaults), 'planExtras' decides at the Stage's start how many Extra
-- Enemies come on top of the paced ones: Words of a random length from
-- @extraLettersMin@ to @extraLettersMax@ are drawn until their letters reach
-- the column's share of the letters the pace brings (@P * T / 12@), and each
-- gets a random moment in the Wave time. They spawn without touching the paced
-- spawn clock (see "Game.State.Spawn"). The plan is made once, from the
-- settings then in force.
--
-- /Bolt Enemies./ 'planBolts' decides at the Stage's start the moments in the
-- Wave time (random, soonest first, @boltEnemies@ of them) at which the Stage's
-- Bolt Enemies come due: the first /ordinary/ paced spawn made after each moment
-- is a Bolt Enemy ('boltDue', "Game.State.Spawn"), so it takes the place of an
-- ordinary spawn, and a Mini-boss that is due first goes first and leaves the
-- moment for the next ordinary one. The moments stop a few spawn gaps short of
-- the end of the Waves, so each finds an ordinary spawn after it. The plan reads
-- the settings in force at the Stage's start and, so a seed's Words and angles are
-- the same with or without it, draws from a split-off copy of the generator and
-- leaves the Round's own alone.
--
-- /Power Enemies./ 'planPowers' does the same for the Stage's Power Enemies
-- (@powerEnemies@ of them, each with a Power drawn from shuffled sets of the kinds
-- built, 'powerBag' running on across Stages): the first ordinary paced spawn
-- made after a moment is the Power Enemy ('powerDue'), unless a Bolt Enemy takes
-- that spawn, when the moment waits for the next ordinary one. So no Enemy is
-- both, and neither is a Mini-boss, a Boss or an Extra Enemy. The moments stop six
-- spawn gaps short of the end of the Waves, which leaves room for the Bolt
-- Enemies and a Mini-boss to go first. The plan draws from its own split-off
-- copy of the generator, apart from the Bolt Enemies', and leaves the Round's alone.
--
-- /Comets./ 'planComets' does the same for the Stage's Comets (@cometsPerStage@ of
-- them, from the Stage after the first, once a kind is bought): the first ordinary
-- paced spawn made after a moment is the Comet ('cometDue'), unless a Bolt Enemy
-- or a Power Enemy takes that spawn, when the moment waits for the next ordinary
-- one.
--
-- /Mini-bosses./ A Stage's Mini-bosses (a column of the table) are spread evenly
-- through the Wave time: the i-th of n is due at @i / (n + 1)@ of it
-- ('miniMoment'), and the first paced spawn made after that moment is the
-- Mini-boss instead of an ordinary Enemy ("Game.State.Spawn"). A late one takes
-- the next paced spawn, and so on. The wait after it counts all its characters.
--
-- /End./ Once the Wave time is over ('lengthOver') the next spawn that falls
-- due is the Boss, after any Mini-bosses not yet spawned, and nothing spawns
-- after it ('nextSpawn'). The spawn clock then runs on in plain time ("Game.State"
-- adds the time past the length to @sinceSpawn@), so each of those spawns waits
-- as the paced ones did. Once the Boss and every other Enemy are gone
-- ('stageCleared') the field stays empty for 'breakDelay'; then the Break opens
-- ('openBreak': Focus and the Grace Period end) and the typed word @next@ starts the next Stage
-- ('advanceStage'). Killing the Stage 18 Boss wins the Round at once
-- ("Game.State.Typing"), so there is no Break after Stage 18.
module Game.State.Stage
  ( waveTimeAt
  , waveReached
  , inBreather
  , NextSpawn (..)
  , nextSpawn
  , paceInForce
  , waitAfter
  , lengthOver
  , lengthAt
  , stageCleared
  , clearField
  , openBreak
  , miniMoment
  , miniDue
  , advanceStage
  , planExtras
  , planBolts
  , boltDue
  , planPowers
  , powerDue
  , planComets
  , cometDue
  ) where

import Data.List (sort, sortOn)
import Data.Map.Strict qualified as Map
import Data.Set qualified as Set
import System.Random.SplitMix (SMGen, nextDouble, splitSMGen)

import Game.Comet (builtComets, drawCometKinds)
import Game.Power (Power, builtPowers)
import Game.Save (CometKind, Save (..), powerOn)
import Game.Reach (Reach (..))
import Game.Settings (Settings (..), stageCount, stageExtraAt, stageLengthAt, stageLettersAt, stageMinisAt, stagePaceAt)
import Game.State.Core
import Game.State.Round (winRound)

-- | The Stage's length, its breather, and the length of one Wave.
shape :: Settings -> Int -> (Double, Double, Double)
shape cfg stage = (len, b, (len - 2 * b) / 3)
  where
    len = max 1 (stageLengthAt cfg stage)
    b = max 0 (min ((len - 1) / 2) cfg.breather)

-- | Which Wave a clock reading is in (0 to 2) and how far into its Wave and
-- breather period it is.
position :: Settings -> Int -> Double -> (Int, Double)
position cfg stage clock = (k, c - fromIntegral k * (wl + b))
  where
    (_, b, wl) = shape cfg stage
    c = max 0 clock
    k = min 2 (floor (c / (wl + b)))

-- | The Wave time that has passed at this reading of the Stage's clock.
waveTimeAt :: Settings -> Int -> Double -> Double
waveTimeAt cfg stage clock
  | max 0 clock >= len = 3 * wl
  | otherwise = fromIntegral k * wl + min wl into
  where
    (len, _, wl) = shape cfg stage
    (k, into) = position cfg stage clock

-- | The Waves reached at this reading of the Stage's clock: 1 to 3, the Wave in
-- progress (or the one just over, in a breather); 3 once the length is over.
-- The HUD lights a segment for each.
waveReached :: Settings -> Int -> Double -> Int
waveReached cfg stage clock
  | max 0 clock >= len = 3
  | otherwise = fst (position cfg stage clock) + 1
  where
    (len, _, _) = shape cfg stage

-- | Is the clock reading in one of the two breathers?
inBreather :: Settings -> Int -> Double -> Bool
inBreather cfg stage clock = max 0 clock < len && into > wl
  where
    (len, _, wl) = shape cfg stage
    (_, into) = position cfg stage clock

-- | The pace in force, in words a minute, once this much Wave time has passed.
paceInForce :: Settings -> Int -> Double -> Double
paceInForce cfg stage waveTime =
  stagePaceAt cfg stage * len / (3 * wl) * (lo + (hi - lo) * u) / 100
  where
    (len, _, wl) = shape cfg stage
    u = max 0 (min 1 (waveTime / (3 * wl)))
    lo = cfg.wavePaceStart
    hi = cfg.wavePaceEnd

-- | The Wave time the next paced spawn waits after one of this many characters
-- (every Word of a list counted): @12 * characters / pace@ seconds.
waitAfter :: Settings -> Int -> Double -> Int -> Double
waitAfter cfg stage waveTime characters =
  12 * fromIntegral characters / paceInForce cfg stage waveTime

-- | What the next paced spawn is, when it falls due.
data NextSpawn
  = NoSpawn -- ^ nothing now: in a breather, or the Boss has spawned
  | Ordinary
  | NextMini
  | NextBoss
  deriving stock (Eq, Show)

-- | The next paced spawn: in the Waves, a Mini-boss once its moment has passed
-- and an ordinary Enemy otherwise (nothing in a breather); once the length is
-- over, any Mini-boss not yet spawned, then the Boss, then nothing.
nextSpawn :: GameState -> NextSpawn
nextSpawn st
  | lengthOver st
  = if st.minisSpawned < stageMinisAt cfg stage then NextMini
    else if not st.bossSpawned then NextBoss
    else NoSpawn
  | inBreather cfg stage st.stageClock = NoSpawn
  | miniDue st = NextMini
  | otherwise = Ordinary
  where
    cfg = st.liveSettings
    stage = st.currentStage

-- | The Stage's length has passed: no ordinary Enemy spawns any more.
lengthOver :: GameState -> Bool
lengthOver st = st.stageClock >= lengthAt st

-- | The current Stage's length, in seconds.
lengthAt :: GameState -> Double
lengthAt st = len
  where
    (len, _, _) = shape st.liveSettings st.currentStage

-- | The Stage's Boss has spawned and no Enemy is left.
stageCleared :: GameState -> Bool
stageCleared st = st.bossSpawned && null st.enemies

-- | The field is empty after the Boss: the Round is won in the last Stage, and
-- otherwise the second before the Break begins.
clearField :: GameState -> GameState
clearField st
  | st.currentStage >= stageCount = winRound st
  | otherwise = st { stageStatus = Cleared 0 }

-- | The Break opens: Focus, the Grace Period, the reach circles and what is left of
-- double Points end (Lives, Points and the Streak carry over).
openBreak :: GameState -> GameState
openBreak st = st { stageStatus = InBreak, doubleLeft = 0, reachCircles = st.reachCircles { rcShown = 0 }, focus = NoFocus, graceStart = Nothing, cursor = Nothing, menuTyping = Nothing }

-- | The Wave time the i-th Mini-boss (from 0) of a Stage comes due at: the i-th
-- of n spread evenly, at @(i + 1) / (n + 1)@ of the Wave time (spec section 4).
miniMoment :: Settings -> Int -> Int -> Double
miniMoment cfg stage i = fromIntegral (i + 1) / fromIntegral (stageMinisAt cfg stage + 1) * 3 * wl
  where (_, _, wl) = shape cfg stage

-- | Is a Mini-boss due: one of the Stage's is still to come and its moment in
-- the Wave time has passed? The next paced spawn is then that Mini-boss. Any
-- not spawned by the end of the Wave time come before the Boss ('nextSpawn').
miniDue :: GameState -> Bool
miniDue st = st.minisSpawned < stageMinisAt cfg stage
  && waveTimeAt cfg stage st.stageClock >= miniMoment cfg stage st.minisSpawned
  where
    cfg = st.liveSettings
    stage = st.currentStage

-- | The next Stage starts (the word @next@ in a Break), with its clock at 0 and its first
-- Enemy due at once. There is none after Stage 18, which ends in a win.
advanceStage :: GameState -> GameState
advanceStage st = (\s -> s { extraPowers = [] }) $ planComets $ planPowers $ planBolts $ planExtras st
  { currentStage = min stageCount (st.currentStage + 1)
  , stageClock = 0
  , sinceSpawn = 0
  , spawnWait = 0
  , spawnOwed = False
  , minisSpawned = 0
  , bossSpawned = False
  , stageStatus = Fighting
  , menuTyping = Nothing
  }

-- | The most Extra Enemies one Stage plans, so that a setting asking for
-- millions of letters cannot make the plan itself the problem.
maxExtras :: Int
maxExtras = 2000

-- | Plans the Stage's Extra Enemies (see /Extra Enemies/): their letters, drawn
-- until they reach the Stage's share, and their moments in the Wave time. A
-- Stage whose share is 0 draws nothing, so the generator is left alone.
planExtras :: GameState -> GameState
planExtras st
  | target <= 0 = st { extraPlan = [] }
  | otherwise = st { extraPlan = sortOn fst (zip times lengths), rng = Rng g2 }
  where
    cfg = st.liveSettings
    stage = st.currentStage
    (len, _, wl) = shape cfg stage
    target = stageExtraAt cfg stage / 100 * stagePaceAt cfg stage * len / 12
    (a, b) = (cfg.extraLettersMin, cfg.extraLettersMax)
    (lo, hi) = (max 3 (min a b), max lo (max a b))
    (lengths, g1) = drawLengths (unRng st.rng) 0 []
    (times, g2) = drawTimes g1 (length lengths) []
    drawLengths :: SMGen -> Double -> [Int] -> ([Int], SMGen)
    drawLengths g total acc
      | total >= target || length acc >= maxExtras = (reverse acc, g)
      | otherwise = drawLengths g' (total + fromIntegral l) (l : acc)
      where
        (u, g') = nextDouble g
        l = lo + min (hi - lo) (floor (u * fromIntegral (hi - lo + 1)))
    drawTimes :: SMGen -> Int -> [Double] -> ([Double], SMGen)
    drawTimes g 0 acc = (reverse acc, g)
    drawTimes g n acc = drawTimes g' (n - 1) (3 * wl * u : acc)
      where (u, g') = nextDouble g

-- | Plans the Stage's Bolt Enemies (see /Bolt Enemies/): @boltEnemies@ moments,
-- uniform in the Wave time less three spawn gaps (the gap at the end of the
-- Waves, for the Stage's Word letters), soonest first. The Round's generator is
-- not moved.
planBolts :: GameState -> GameState
planBolts st = st { boltPlan = sort (take n (draws (momentLimit st 3) (snd (splitSMGen (unRng st.rng))))) }
  where n = max 0 (min 1000 st.liveSettings.boltEnemies)

-- | The latest Wave time a planned moment can have: the Waves' length less this
-- many spawn gaps (the gap at the end of the Waves, for the Stage's Word letters).
momentLimit :: GameState -> Double -> Double
momentLimit st gaps = max 0 (3 * wl - gaps * gap)
  where
    cfg = st.liveSettings
    stage = st.currentStage
    (_, _, wl) = shape cfg stage
    gap = 12 * fromIntegral (stageLettersAt cfg stage) / paceInForce cfg stage (3 * wl)

-- | Moments uniform from 0 to the limit, without end.
draws :: Double -> SMGen -> [Double]
draws limit g = let (u, g') = nextDouble g in limit * u : draws limit g'

-- | Plans the Stage's Power Enemies (see /Power Enemies/): @powerEnemies@
-- moments, soonest first, each with the next Power of the shuffled sets, and
-- the extra ones bought at the Trader Outpost's Break before it ('extraPowers').
planPowers :: GameState -> GameState
planPowers st = st { powerPlan = sortOn fst (zip moments kinds <> zip extraMoments bought), powerBag = bag }
  where
    -- only the Powers owned in the Hangar and switched on are drawn; none, none spawn
    owned = [ p | p <- builtPowers, powerOn p st.savedProgress ]
    n = if null owned then 0 else max 0 (min 1000 st.liveSettings.powerEnemies)
    (gMoments, gKinds) = splitSMGen (fst (splitSMGen (unRng st.rng)))
    -- the extra Power Enemies bought in the Break go on top, each at a moment of
    -- its own drawn after the regular ones (so nothing bought moves the regular two)
    -- and of a kind still owned and on
    bought = [ p | p <- st.extraPowers, p `elem` owned ]
    allMoments = draws (momentLimit st 6) gMoments
    moments = sort (take n allMoments)
    extraMoments = take (length bought) (drop n allMoments)
    (kinds, bag) = drawKinds owned n (filter (`elem` owned) st.powerBag) gKinds

-- | The next Powers of the shuffled sets of the owned kinds, and what is left of the set in use.
drawKinds :: [Power] -> Int -> [Power] -> SMGen -> ([Power], [Power])
drawKinds owned k bag g
  | k <= 0 = ([], bag)
  | otherwise = case bag of
      [] -> let (set, g') = shuffle owned g in drawKinds owned k set g'
      p : rest -> let (more, bag') = drawKinds owned (k - 1) rest g in (p : more, bag')

-- | The items in a random order.
shuffle :: [a] -> SMGen -> ([a], SMGen)
shuffle xs g0 = (map snd (sortOn fst keyed), g')
  where
    (keys, g') = foldr (\_ (acc, g) -> let (u, g1) = nextDouble g in (u : acc, g1)) ([], g0) xs
    keyed = zip keys xs

-- | Plans the Stage's Comets (see /Comets/): from the Stage after the Round's
-- first, and only once a kind is bought, @cometsPerStage@ moments, soonest first,
-- each with the next kind of the bought ones in shuffled sets ('cometBag' runs on
-- across Stages). They stop nine spawn gaps short of the end of the Waves, which
-- leaves room for the Bolt and Power Enemies to go first. The plan draws from its
-- own split-off copy of the generator, apart from theirs, and leaves the Round's alone.
planComets :: GameState -> GameState
planComets st = st { cometPlan = zip moments kinds, cometBag = bag }
  where
    bought = [ k | k <- builtComets, Map.member k st.cometsBought, k `Set.notMember` st.savedProgress.cometsOff ]
    n = if null bought then 0 else max 0 (min 1000 st.liveSettings.cometsPerStage)
    (gMoments, gKinds) = splitSMGen (fst (splitSMGen (fst (splitSMGen (fst (splitSMGen (unRng st.rng)))))))
    moments = sort (take n (draws (momentLimit st 9) gMoments))
    (kinds, bag) = drawCometKinds bought n st.cometBag gKinds

-- | Is the paced spawn about to be made a Bolt Enemy: a moment of the plan has
-- passed in the Stage's Wave time? (Asked only of an ordinary spawn.)
boltDue :: GameState -> Bool
boltDue st = case st.boltPlan of
  t : _ -> waveTimeAt st.liveSettings st.currentStage st.stageClock >= t
  [] -> False

-- | The kind of the Comet the paced spawn about to be made is: a moment of the
-- plan has passed in the Stage's Wave time. (Asked only of an ordinary spawn that
-- is neither a Bolt Enemy nor a Power Enemy.)
cometDue :: GameState -> Maybe CometKind
cometDue st = case st.cometPlan of
  (t, k) : _ | waveTimeAt st.liveSettings st.currentStage st.stageClock >= t -> Just k
  _ -> Nothing

-- | The Power the paced spawn about to be made carries: a moment of the plan
-- has passed in the Stage's Wave time. (Asked only of an ordinary spawn that is
-- not a Bolt Enemy.)
powerDue :: GameState -> Maybe Power
powerDue st = case st.powerPlan of
  (t, p) : _ | waveTimeAt st.liveSettings st.currentStage st.stageClock >= t -> Just p
  _ -> Nothing
