-- | The game's state and its one pure step (spec sections 4 and 7). No
-- renderer, no Reflex, no IO: 'step' takes the 'Settings' in force, the word
-- list, an 'Input' and the state, and returns the next state. The random
-- generator is a field, seeded by 'Start', so a fixed seed gives a fixed game.
--
-- /Settings./ Those given with the latest input are in force (@liveSettings@),
-- so a change applies to the Round in play the next time a value is read
-- (spec section 17 of the fun-mechanics plan), and nothing already made is
-- rebuilt:
--
-- * read on every Tick or frame, so at once: the Enemy speed, the Hit distance,
--   the Stage's length and breather (they set the clock's Waves), the longest
--   tick, the view height and the colours;
-- * read at a spawn: the pace and the wave pace shares (the wait for the next
--   spawn), the Word letters and the spawn place (see "Game.State.Spawn" and
--   "Game.State.Stage");
-- * read when a record is made, which keeps it: the Shot and Plus Signs at a
--   Kill ("Game.KillAnim"), the Camera slide and the Cursor at a change of Focus
--   ("Game.Camera", "Game.Cursor"), the Grace Period at a Hit
--   ("Game.State.Hits");
-- * read when a Stage starts: the extra letters and the Extra Enemy letters
--   (the plan of the Extra Enemies, "Game.State.Stage");
-- * read at 'Start' only: Starting Lives and the Starting Stage.
--
-- This module is the whole interface of the rules: it holds the inputs, 'step'
-- and the order a step does things in, and passes on what the page, the scene
-- builder and the tests use. The rest is behind it:
--
-- * "Game.State.Core": the state, and the questions about it several rules ask;
-- * "Game.State.Spawn": when and where an Enemy appears, and its Word (paced
--   and Extra Enemies);
-- * "Game.State.Stage": a Stage's Waves, the pace in force and how a Stage ends;
-- * "Game.State.Typing": the typing table and which Words are Visible;
-- * "Game.State.Score": what a Kill and a Typo do, the Streak, the Bonus and the counters;
-- * "Game.State.Hits": Hits, Lives, the Grace Period and the Hit feedback;
-- * "Game.State.Round": how a Round starts and ends, and banking;
-- * "Game.Enemy": an Enemy and how it moves;
-- * the start-time records the scene builder animates: "Game.Camera",
--   "Game.Cursor" and "Game.KillAnim" (the Shot and the Plus Signs); the
--   Rhythm ("Game.Rhythm") is pure and read by "Game.State.Score".
--
-- /Blur./ 'Blur' sets 'paused' (Running only): Ticks then only move
-- 'lastTime' forward (dt 0, no spawn, no movement, no Grace progress). 'Focus'
-- marks the window focused again; the next 'Key', 'Tab' or 'Click' while paused
-- and focused resumes and is swallowed (it is not a Keystroke). Anything
-- before 'Focus' is ignored. The scene builder's own clock is not paused.
--
-- /Settings panel./ 'SettingsPanel' 'True' pauses a Running Round the same way
-- and, while the panel is open, no 'Key', 'Tab' or 'Click' resumes it (the
-- window's focus is still followed). 'SettingsPanel' 'False' leaves it paused:
-- the next 'Key', 'Tab' or 'Click' resumes and is swallowed, as above.
--
-- /Order inside a Tick./ Existing Enemies move first, then a Hit is judged, then
-- a Stage whose Boss and other Enemies are all gone starts its Break's second
-- ("Game.State.Stage"), then due Enemies spawn (unless the Round ended), so an
-- Enemy is exactly at its spawn place in the Tick it appears, and a Stage's
-- first Enemy appears in the Tick that starts it.
--
-- /Breaks./ With the Boss and every other Enemy gone the field is empty for
-- 'breakDelay' (@stageStatus@ is @Cleared@), keys ignored; then the Break opens
-- (@InBreak@: Focus and the Grace Period end), a menu on which typing the word
-- @next@ (or a press on it) starts the next Stage, and the Trader Outpost's
-- words buy ("Game.State.Menus", "Game.Outpost"). In both the Round's
-- and the Stage's clocks stand still, so words per minute leaves them out; the
-- animation records still run, and a pause holds the second as it holds the
-- rest. Killing the Stage 18 Boss wins the Round at once instead.
--
-- /Menus./ The start page ('Idle') and the Break are menus ("Game.Menu"): a
-- 'Key' there types a word of the menu, never a Keystroke, 'Tab' drops a
-- half-typed word, 'Enter' does nothing and a 'Press' on a word does what
-- typing it does. 'Escape' does nothing on the start page, opens the pause menu
-- in a Round (the Break included) and leaves for the start page from the Summary; a
-- 'Press' on the Menu control of the HUD leaves too. A finished word of the
-- start page is a request for the page (@menuRequest@, counted by @menuSeq@):
-- start a Round, open the Settings page, reset the progress.
--
-- /Expiry./ The animation records are dropped on a Tick, by comparing its raw
-- timestamp with the record's end, in every Phase: a blur (Ticks still arrive
-- and move 'lastTime'), the paused state and Round end ('Over') all keep
-- expiring records; 'Over' ignores everything else on a Tick. Records survive
-- the end of the Round and finish behind the Summary; only 'Start' (a new
-- Round) clears them.
module Game.State
  ( Phase (..)
  , Vec2 (..)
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
  , isSliding
  , isFrozen
  , edgeDistance
  , enemyWordOffset
  , enemyBodySize
  , GameState (..)
  , Rng (..)
  , Focus (..)
  , focusInfo
  , StageStatus (..)
  , OverScreen (..)
  , Input (..)
  , RoundResult (..)
  , Seed
  , initialState
  , step
  , stepBatch
    -- * Pieces the tests and the scene use
  , capsLineAt
  , hudShown
  , menuKind
  , menuItems
  , stockOf
  , hangarSaveEdit
  , soundSaveEdit
  , totalRanks
  , leaveToStart
  , planComets
  , waveTimeAt
  , waveReached
  , inBreather
  , paceInForce
  , spawnDistance
  , spawnClearance
  , miniMoment
  , distanceToPlayer
  , distanceKey
  , spawnedIn
  , totalSpawned
  , accuracy
  , wpm
  , correctChars
  , focusedEnemy
  , rangeShown
  , focusRange
  , wordVisible
  , speedUp
  , keyClickMuted
    -- * Kill animations
  , KillAnim (..)
  , Dying (..)
  , PlusSign (..)
  , killAnimEnd
  , shotArrival
  , signFlyStart
  , signEnd
  , activeShots
  , activePlusSigns
  , activeNuts
    -- * Camera
  , CameraAnim (..)
  , cameraTarget
  , cameraCentreAt
  , cameraNow
  , restingCamera
    -- * Heading
  , HeadingAnim (..)
  , headingAt
    -- * Cursor
  , CursorAnim (..)
  , cursorScaleAt
    -- * Hit feedback
  , playerAlphaAt
  , hitFlashAt
    -- * Scoring
  , progressSave
  , progressChanged
    -- * Hits and Round end
  , graceActive
  , graceRemaining
  ) where

import Data.Char (isAsciiLower, isAsciiUpper)
import Data.List (maximumBy)
import Data.Maybe (catMaybes, fromMaybe, isNothing)
import Data.Ord (comparing)

import Game.Bomb (Blast (..), Challenge (..), blastShown, fuseTime, radiusStep)
import Game.Sound (SoundEvent (..), SoundKind (..), fuseTickCount, stepUp)
import Game.Comet (burstShown, isKeystroke, otherKey)
import Game.ChargeVeil (chargeBehind, veilEase)
import Game.Charge (Charge (..), chargeAdvance, chargeRules, chargeStep, lensEase)
import Game.Reach (reachAdvance)
import Game.Rhythm (Rhythm (..), emptyRhythm, payoutEnd)
import Game.Camera (CameraAnim (..), cameraCentreAt, cameraTarget, restingCamera, retargetCamera)
import Game.Cursor (CursorAnim (..), cursorScaleAt, followFocus)
import Game.Enemy (Comet (..), Enemy (..), HullShape (..), Mini (..), Slide (..), Vec2 (..), advanceBy, isComet, edgeDistance, enemyBodySize, enemyWordOffset, hiddenWords, hullShape, isBoss, isMini, plainEnemy, shownWords, isFrozen, isSliding)
import Game.Heading (HeadingAnim (..), headingAt, turnToward)
import Game.Layout (breakDelay, capitalsHintTime)
import Game.KillAnim (Dying (..), KillAnim (..), PlusSign (..), killAnimEnd, shotArrival, signEnd, signFlyStart)
import Game.Save (Save, Upgrade (..))
import Game.Outpost (slowFactor)
import Game.Settings (Settings (..))
import Game.State.Bombs (bombKey, bombTick, canFire, fireBomb)
import Game.State.Core
import Game.State.Hits (graceActive, graceRemaining, hitFlashAt, liveHit, playerAlphaAt, resolveHit)
import Game.Menu (blastEnd, menuShotEnd, shakeEnd)
import Game.State.Menus (closeHangar, closeSettings, controlPress, cutSavedRanks, dragBar, soundSaveEdit, hangarSaveEdit, hudShown, menuDrop, menuItems, menuKind, menuKey, menuPress, openPause, resumePause, stockOf)
import Game.State.Round (leaveToStart, startRound)
import Game.State.Score (accuracy, correctChars, progressChanged, progressSave, wpm)
import Game.State.Spawn (spawnClearance, spawnDistance, spawnDue, spawnedIn, totalSpawned)
import Game.State.Stage (clearField, inBreather, lengthAt, lengthOver, miniMoment, openBreak, paceInForce, planBolts, planComets, planExtras, planPowers, stageCleared, waveReached, waveTimeAt)
import Game.State.Typing (keystroke, wordVisible)
import Game.Words (Words)

data Input
  = Key Char -- ^ a letter as typed, a-z or A-Z (the JS shim filters; anything else is ignored)
  | Tab -- ^ clears Focus and Lock
  | Tick Double -- ^ the frame time in seconds (the rAF clock)
  | Start Seed Save
    -- ^ the seed, and the saved progress carried in (Bolts, the Hangar; no Streak
    -- or Bonus). The page reads it from the app's @Dynamic Save@ when it fires this.
  | Aspect Double
    -- ^ the view's width over height; where an Enemy spawns, the Camera's
    -- target and which Words are Visible depend on it. It is an input (not
    -- carried by 'Tick') so 'Tick' keeps the spec's shape, and it survives
    -- 'Start'. Until one arrives the state assumes 16:9; the page sends one
    -- before its first 'Tick', which can already spawn.
  | Enter -- ^ the Enter key: does nothing on a menu; paused, it resumes like any key
  | Escape
    -- ^ the Escape key: nothing on the start page; in a Round (a Break too) it
    -- opens the pause menu ('pauseMenu': @resume@ or @quit@, which leaves for the
    -- start page and abandons the Round), and again it resumes; on the Round
    -- Summary it leaves for the start page; with the settings panel open it only
    -- closes the panel, as its button does
  | Press Double Double
    -- ^ a pointer press at these fractions of the window, from its left and
    -- from its top: it resumes a paused Round like 'Click', else it is a click
    -- on the menu on show or on the Menu control
  | BarDrag Double Double
    -- ^ the pointer moved, button held, to these fractions of the window: it
    -- moves the Settings menu's effects bar while a press on it is held
  | Release -- ^ the pointer button went up: the bar is let go
  | Saved Save -- ^ the saved progress changed (the page sends it at the start and at each change): the start page shows it
  | SaveNewer Bool -- ^ the saved progress is a newer build's record and is not saved (the page sends it at the start and when it changes): the start page says so
  | TuningWord Bool -- ^ the start page offers the word @tuning@ (the page sends it once)
  | Blur -- ^ the window lost focus: freeze the Round
  | Focus -- ^ the window has focus again (it does not resume by itself)
  | Click -- ^ a pointer press; resumes a paused Round that has its focus back
  | Space Bool -- ^ Space went down (True) or up (False), as the key shim reports it (a hold key: Speed-up on the live field)
  | CapsLock Bool -- ^ the key shim's report of the Caps Lock state, whenever it changes
  | SettingsPanel Bool -- ^ the settings panel was opened ('True') or closed
  deriving stock (Eq, Show)

-- | One input, under the settings in force. They are taken into the state (see
-- /Settings/), the rules are 'stepRules', and afterwards the Camera is
-- retargeted if the Focused Enemy changed ('retarget') and the Cursor record is
-- created, replaced or cleared to match the Focus ('followCursor'). The start
-- page takes them too (the Hangar reads its maxima and prices), and after every
-- input the saved ranks above the maximum in force are cut ('cutSavedRanks').
step :: Settings -> Words -> Input -> GameState -> GameState
step settings ws input st
  | st.phase == Running && st.paused = result { soundOut = [] } -- a paused Round makes no game sound (spec "Sound" section 5)
  | otherwise = result
  where
    result = cutSavedRanks (followCursor (turnShip st (retarget st new))) `withInputSounds` input
    withInputSounds r i = emitSounds (inputSounds i st r) r
    current = st { liveSettings = settings, soundOut = [] }
    new = easeVeil input current (easeLens input current (stepRules settings ws input current))

-- | The sounds an input made that are read off what changed (spec "Sound"
-- section 6) rather than reported by one rule: the Typo (and a further wrong
-- letter while Locked, at half gain) with Bonus lost when the Bonus was above 0,
-- the Charge Step up (or the Bomb Challenge's range Step) on a rise only, the
-- Player Hit (the Life restored comes with the Power's note, 'Game.State.Score'). Only a Round in play makes them.
inputSounds :: Input -> GameState -> GameState -> [SoundEvent]
inputSounds input old new
  | old.phase /= Running = []
  | otherwise = typo <> stepSound <> lifeSounds <> bombSounds <> flowSounds <> speedSound
  where
    typo
      | new.typos > old.typos = SoundEvent Typo 0 0 : [ SoundEvent BonusLost 0 0 | old.bonus > 0 ]
      | new.wrongKeys > old.wrongKeys = [SoundEvent Typo 1 0]
      | otherwise = []
    -- the Charge's Step and the Bomb Challenge's range Step (once it runs): the
    -- highest rise sounds
    stepSound = case catMaybes [stepUp (chargeStep old.charge) (chargeStep new.charge), bombRise] of
      [] -> []
      es -> [maximumBy (comparing (.soundParam)) es]
    bombRise = case (old.challenge, new.challenge) of
      (Just a, Just b) -> stepUp (chargeStep a.bcShown) (chargeStep b.bcShown)
      _ -> Nothing
    isTick = case input of Tick _ -> True; _ -> False
    -- the Bomb: fired (its Bomb spent), the fuse's ticks while it burns, the blast
    -- with the range Step it used
    bombSounds = [ SoundEvent BombFired 0 0 | input == Enter, new.bombs < old.bombs ] <> fuseTicks <> blastSound
    fuseTicks = case (old.challenge, new.challenge) of
      (Just a, Just b) | isNothing a.bcTypo, isNothing b.bcTypo ->
        let total = fuseTime new.liveSettings new.currentStage b
            count = fuseTickCount total
        in [ SoundEvent BombFuseTick 0 0 | count b.bcFuse > count a.bcFuse ]
      _ -> []
    blastSound = case new.blast of
      Just b | new.blast /= old.blast -> [SoundEvent BombExplosion (fromIntegral (radiusStep new.liveSettings b.blRadius)) 0]
      _ -> []
    -- the Round's flow: the Break opening, the Round ending
    flowSounds = [ SoundEvent k 0 0 | old.stageStatus /= InBreak, new.stageStatus == InBreak, k <- [StageCleared, BreakStart] ]
      <> [ SoundEvent (if r.resWon then RoundWon else RoundLost) 0 0 | old.phase == Running, new.phase == Over, Just r <- [new.roundResult] ]
    -- Space engaging a Speed-up (the release is silent)
    speedSound = [ SoundEvent SpeedUpEngage 0 0 | input == Space True, not (speedUp old), speedUp new ]
    lifeSounds
      | not (new.phase == Running || isTick) = [] -- leaving the Round resets the Lives
      | new.lives < old.lives = [SoundEvent PlayerHit 0 0]
      | otherwise = []

-- | A Tick of a Round in play moves the HUD's lens on toward the Sticky Fill's
-- top by the clamped step ('lensEase'); nothing else moves it.
easeLens :: Input -> GameState -> GameState -> GameState
easeLens (Tick now) old new
  | old.phase == Running, not old.paused, Just prev <- old.lastTime =
      new { lensAt = lensEase (max 0 (min old.liveSettings.maxTickDt (now - prev))) new.charge.chSticky old.lensAt }
easeLens _ _ new = new

-- | A Tick of a Round in play moves the Charge bar's fade toward whether an Enemy
-- body or Word is behind it ('veilEase'); nothing else moves it.
easeVeil :: Input -> GameState -> GameState -> GameState
easeVeil (Tick now) old new
  | old.phase == Running, not old.paused, Just prev <- old.lastTime =
      new { chargeVeil = veilEase old.liveSettings (max 0 (min old.liveSettings.maxTickDt (now - prev))) (chargeBehind new) old.chargeVeil }
easeVeil _ _ new = new

-- | Several inputs that reach the page in one propagation, one after the other.
-- Each 'step' empties @soundOut@, so the batch's sounds are gathered here: the
-- result holds those of all its inputs, in order, and the next batch's first
-- input empties them.
stepBatch :: Settings -> Words -> [Input] -> GameState -> GameState
stepBatch settings ws inputs st = foldl' stepKeeping st { soundOut = [] } inputs
  where
    stepKeeping acc i = let new = step settings ws i acc in emitSounds new.soundOut new { soundOut = acc.soundOut }

stepRules :: Settings -> Words -> Input -> GameState -> GameState
stepRules settings ws input st = case input of
  Start seed carried -> planPowers (planBolts (planExtras (startRound settings seed carried st)))
  SettingsPanel open -> st { panelOpen = open, paused = st.paused || (open && st.phase == Running), spaceHeld = st.spaceHeld && not open }
  Tick now | st.phase == Running, st.paused -> expire now st { lastTime = Just now }
  Tick now | st.phase == Running, st.challenge /= Nothing -> expire now (bombTick ws now st)
  Tick now | st.phase == Running -> expire now (tick ws now st)
  Tick now | st.phase == Idle -> expire now st { lastTime = Just now } -- the start page: time for the ship's turns
  Tick now | st.phase == Over -> expire now (overTick now st) -- finish the animations behind the screens, time the Summary of a won Round
  Escape | st.phase == Running, st.pauseMenu -> resumePause st
  Escape | st.phase == Running, not st.panelOpen -> openPause st
  Key c | st.pauseMenu, st.phase == Running -> menuKey c st
  Tab | st.pauseMenu, st.phase == Running -> menuDrop st
  Press fx fy | st.pauseMenu, st.phase == Running -> menuPress (fx, fy) st
  Enter | st.pauseMenu, st.phase == Running -> st
  Click | st.pauseMenu, st.phase == Running -> st
  Space True | st.pauseMenu, st.phase == Running -> st
  Space True | st.phase == Running, st.paused -> (wake st) { spaceHeld = True } -- the first press wakes the Round and starts the Speed-up at once
  Key _ | st.phase == Running, st.paused -> wake st
  Enter | st.phase == Running, st.paused -> wake st
  Tab | st.phase == Running, st.paused -> wake st
  Click | st.phase == Running, st.paused -> wake st
  Press _ _ | st.phase == Running, st.paused -> wake st
  Key c | st.phase == Running, st.challenge /= Nothing -> if isAsciiLower c || isAsciiUpper c || isKeystroke c || c == otherKey then bombKey ws c st else st
  Tab | st.phase == Running, st.challenge /= Nothing -> st
  Enter | st.phase == Running, st.challenge /= Nothing -> st
  Press _ _ | st.phase == Running, st.challenge /= Nothing -> st
  Enter | canFire st -> fireBomb ws st
  Saved sv -> st { savedProgress = sv }
  SaveNewer b -> st { saveNewer = b }
  TuningWord b -> st { tuningWord = b }
  Space b -> st { spaceHeld = b }
  CapsLock on -> st { capsLock = on }
  Escape | st.panelOpen -> st { panelOpen = False }
  Escape | Just _ <- st.hangarFrom -> closeHangar st
  Escape | st.settingsOpen -> closeSettings st
  BarDrag fx fy | st.barHeld -> dragBar (fx, fy) st
  Release -> st { barHeld = False }
  Escape | st.phase == Idle -> st
  Escape -> leaveToStart st
  Press fx fy | st.phase == Idle -> menuPress (fx, fy) st
  Press fx fy | hudShown st, controlPress (fx, fy) st -> leaveToStart st
  Press fx fy | st.phase /= Idle -> menuPress (fx, fy) st
  Key c | st.phase == Idle || st.phase == Over -> menuKey c st
  Tab | st.phase == Idle || st.phase == Over -> menuDrop st
  Key c | st.phase == Running, st.stageStatus == InBreak -> menuKey c st
  Tab | st.phase == Running, st.stageStatus == InBreak -> menuDrop st
  Key _ | speedUp st -> st -- a Speed-up: typing is ignored, no Keystroke, no Typo, the Focus untouched
  Key c | st.phase == Running, st.stageStatus == Fighting, isKeystroke c -> keystroke ws c st
  Tab | st.phase == Running, st.stageStatus == Fighting -> st { focus = NoFocus }
  Blur | st.phase == Running -> st { paused = True, windowFocused = False, spaceHeld = False }
  Focus -> st { windowFocused = True }
  Aspect a | a > 0 && not (isInfinite a) -> st { viewAspect = a }
  _ -> st

-- | A Tick of an ended Round: the time moves on (the ship turns on the menus),
-- and a won Round's field has stood for 'breakDelay' seconds, the Round
-- Summary opens.
overTick :: Double -> GameState -> GameState
overTick now st = case st.overScreen of
  WinWait since | now >= since + breakDelay -> st' { overScreen = SummaryScreen }
  _ -> st'
  where st' = st { lastTime = Just now }

-- | A 'Key', 'Tab' or 'Click' while paused: resumes if the window has its focus
-- back and the settings panel is closed; either way the input is swallowed
-- (never a Keystroke).
wake :: GameState -> GameState
wake st = if st.windowFocused && not st.panelOpen then st { paused = False } else st

-- | A Tick of a Round in play (see /Order inside a Tick/ and /Breaks/). The
-- Stage's clock advances by the clamped step, and the spawn clock by the Wave
-- time of it, and by the time past the Stage's length (the Boss and the
-- Mini-bosses before it come after waits as the paced spawns do).
tick :: Words -> Double -> GameState -> GameState
tick ws now st = case st.stageStatus of
  InBreak -> st { lastTime = Just now }
  Cleared t
    | t + dt >= breakDelay -> openBreak st { lastTime = Just now }
    | otherwise -> st { lastTime = Just now, stageStatus = Cleared (t + dt) }
  Fighting -> case resolveHit st' of
    hit | hit.phase /= Running -> hit
        | stageCleared hit -> clearField hit
        | otherwise -> spawnDue ws hit
  where
    cfg = st.liveSettings
    dt = case st.lastTime of
      Nothing -> 0
      Just prev -> max 0 (min cfg.maxTickDt (now - prev))
    clock = st.stageClock + dt
    waved = waveTimeAt cfg st.currentStage clock - waveTimeAt cfg st.currentStage st.stageClock
    pastLength = if lengthOver st { stageClock = clock } then clock - max st.stageClock (lengthAt st) else 0
    up = speedUp st
    rush = if up then max 1 cfg.spaceSpeedFactor else 1
    -- a Speed-up freezes the Charge, and the Rhythm's clock stops with it: its last
    -- letter moves on with the Round's time, so the gap does not grow and nothing fills
    charge' = if up then st.charge else chargeAdvance (chargeRules cfg) dt st.charge
    st' = st
      { lastTime = Just now
      , roundTime = st.roundTime + dt
      , stageClock = clock
      , charge = charge'
      , rhythm = if chargeStep charge' < chargeStep st.charge then emptyRhythm else if up then st.rhythm { rhLast = (+ dt) <$> st.rhythm.rhLast } else st.rhythm
      , doubleLeft = max 0 (st.doubleLeft - dt)
      , reachCircles = reachAdvance cfg dt (focusRange st) (chargeStep st.charge) st.reachCircles
      , sinceSpawn = st.sinceSpawn + waved + pastLength
      , enemies = map (advanceBy cfg st.currentStage (slowFactor cfg (totalRanks SlowerEnemies st)) rush (st.roundTime + dt) dt st.playerPos) st.enemies
      }

-- | Drops the records that are over at this Tick's timestamp.
expire :: Double -> GameState -> GameState
expire now st = st
  { killAnims = filter ((> now) . killAnimEnd) st.killAnims
  , bonusPayouts = filter ((> now) . payoutEnd) st.bonusPayouts
  , menuShots = filter ((> now) . menuShotEnd) st.menuShots
  , menuBlasts = filter ((> now) . blastEnd st.liveSettings) st.menuBlasts
  , menuShakes = filter ((> now) . shakeEnd st.liveSettings) st.menuShakes
  , hitAt = liveHit now st
  , capsHintAt = case st.capsHintAt of
      Just h | now < h + capitalsHintTime -> Just h
      _ -> Nothing
  , blast = case st.blast of
      Just b | blastShown now b -> Just b
      _ -> Nothing
  , bursts = filter (burstShown now) st.bursts
  }

-- | The red line to show at a time, if any: "CAPS LOCK IS ON" while Caps Lock
-- is on, else "HOLD SHIFT FOR CAPITALS" for 'capitalsHintTime' after a press
-- that needed Shift and while nothing is Focused (spec section 5). Not on the
-- Round Summary; on the menus only the first of the two can show.
capsLineAt :: GameState -> Double -> Maybe String
capsLineAt st t
  | st.phase == Over = Nothing
  | st.capsLock = Just "CAPS LOCK IS ON"
  | Just h <- st.capsHintAt, t >= h, t < h + capitalsHintTime, st.focus == NoFocus = Just "HOLD SHIFT FOR CAPITALS"
  | otherwise = Nothing

-- | After an input: when the Focused Enemy (its id, not the typed count)
-- differs from the one before, point the Camera at the new target, starting
-- from where it is now. No change of Focus, no new record.
retarget :: GameState -> GameState -> GameState
retarget old new
  | focusId old /= focusId new = new { camera = retargetCamera t0 cfg.cameraTimeConstant target new.camera }
  | otherwise = new
  where
    focusId = fmap fst . focusInfo . (.focus)
    cfg = new.liveSettings
    target = case focusedEnemy new of
      Just e -> cameraTarget cfg new.viewAspect new.playerPos e
      Nothing -> new.playerPos
    -- a Start has just reset the record, so evaluating the old one is moot there
    t0 = fromMaybe 0 new.lastTime

-- | After an input: when a different Enemy has Focus than before, the ship
-- starts to turn to face it ('turnToward'). Focus ending leaves the heading as
-- it is.
turnShip :: GameState -> GameState -> GameState
turnShip old new = case focusedEnemy new of
  Just e | fmap fst (focusInfo old.focus) /= Just e.enemyId ->
    new { heading = turnToward (fromMaybe 0 new.lastTime) (atan2 (e.enemyPos.vy - new.playerPos.vy) (e.enemyPos.vx - new.playerPos.vx)) new.heading }
  _ -> new

-- | After an input, keep the Cursor record in step with the Focus
-- ('followFocus').
followCursor :: GameState -> GameState
followCursor new = new
  { cursor = followFocus new.liveSettings (fromMaybe 0 new.lastTime) (fst <$> focusInfo new.focus) new.cursor }
