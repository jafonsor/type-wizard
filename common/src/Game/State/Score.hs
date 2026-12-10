-- | Scoring and the Round's counters: what a Kill and a Typo do ('onKill' and
-- 'onTypo'), and the figures that follow from them.
--
-- /Scoring./ A Kill increments the Streak first, then pays @1 + floor
-- (Streak / group size)@ Points (group size is the @streakGroupSize@ setting in
-- force at that Kill; no cap). A Typo clears the Streak at once; Tab
-- and wrong letters while Locked do not touch it. 'streakBonus' and 'meterFill'
-- are derived from the Streak, so a Typo clears them with it. @longestStreak@
-- counts only this Round's consecutive Kills (from 0 at @Start@, whatever
-- Streak was carried in). How the saved progress is carried into a Round and the
-- Points are banked out of it is "Game.State.Round".
--
-- /Counters./ @correctKeys@ and @wrongKeys@ feed 'accuracy'; the correct
-- characters of 'wpm' are the correct Keystrokes (every correct Keystroke
-- types one character of a Word). @roundTime@ is the sum of the clamped Tick
-- steps, so a blur never counts as typing time.
module Game.State.Score
  ( onKill
  , onListWord
  , onTypo
  , bombWord
  , bombTypo
  , payBombed
  , correct
  , correctBomb
  , wrong
    -- * The Streak and what follows from it
  , streakBonus
  , meterFill
  , meterViewAt
  , progressSave
  , progressChanged
    -- * Counters
  , accuracy
  , correctChars
  , wpm
  , reachCue
  ) where

import Control.Applicative ((<|>))
import Data.Maybe (fromMaybe)

import Game.Charge (chargeAdd, chargeLevel, chargeRules)
import Data.List (minimumBy)
import Data.Ord (comparing)
import Game.Comet (Burst (..), cometReachAt, freezeCometAt, jackpotAt, shockwavePushAt)
import Game.Enemy (Comet (..), Enemy (..), Mini (..), Slide (..), Vec2 (..))
import Data.Map.Strict qualified as Map
import Game.KillAnim (newKillAnim)
import Game.Meter (LabelView (..), MeterView (..), meterAfterKill, meterAfterTypo, meterShownAt)
import Game.Outpost (pointsFactor)
import Game.Power (Power (..), doubleSeconds, reachAt)
import Game.Save (Save (..), Upgrade (..))
import Game.Save qualified as Save
import Game.Settings (Settings (..))
import Game.State.Core

-- | The Kill: the Enemy goes, the Kill count goes up and its Word is paid for
-- ('payWord'); then a Power Enemy that still has its Power gives it
-- ('givePower'), so a double Points it fires never doubles its own Kill, and a
-- Comet that no Typo has spoiled fires its effect ('fireComet').
onKill :: Enemy -> GameState -> GameState
onKill e st = fireComet e $ givePower e.enemyPower (payWord True e st)
  { enemies = filter ((/= e.enemyId) . (.enemyId)) st.enemies
  , kills = st.kills + 1
  }

-- | A Power Enemy's Power, given at its Kill (spec section 12): restoring fills
-- one empty Life, or is wasted when none is empty; double Points adds the time
-- of the Charge Level read now, its last letter included ('correct' came
-- first), to what is left.
givePower :: Maybe Power -> GameState -> GameState
givePower Nothing st = st
givePower (Just Restore) st = st { lives = if st.lives < st.maxLives then st.lives + 1 else st.lives }
givePower (Just DoublePoints) st = st { doubleLeft = st.doubleLeft + doubleSeconds st.liveSettings (chargeLevel st.charge) }
givePower (Just Freeze) st = st { enemies = map freeze st.enemies }
  where
    freeze e
      | inReach st e = e { enemyFrozen = e.enemyFrozen + max 0 st.liveSettings.freezeSeconds }
      | otherwise = e
givePower (Just PushBack) st = st { enemies = map push st.enemies }
  where
    push e
      | inReach st e = pushAway st (max 0 st.liveSettings.pushDistance) e
      | otherwise = e

-- | Sets an Enemy sliding this many units further from the Player, from where it
-- is (a Mini-boss's own slide gives way to it): the push of a Push back Power and
-- of a Shockwave Comet.
pushAway :: GameState -> Double -> Enemy -> Enemy
pushAway st units e = e
  { enemyPush = Just (Slide st.roundTime d (d + units))
  , enemyMini = fmap (\m -> m { mbSlide = Nothing }) e.enemyMini
  }
  where d = distanceToPlayer st e

-- | A Comet's effect, fired at its Kill after its Word is paid (spec section 13):
-- every Enemy whose centre is within the reach the Charge Level sets, round where
-- the Comet died (the edge counts), is acted on; a burst there shows the reach. A
-- Shockwave pushes each away from the Player (not from the blast) by its push and
-- a push for each rank bought this Round; a Freeze stops each for its time (3 s and 1 s a
-- rank) and a Jackpot doubles what each awards for its time (4 s and 2 s a rank), the
-- time added to what the Enemy has left. The Comet itself is gone by now, so its own pay is
-- never doubled by its effect. A Comet that a Typo spoiled does nothing.
fireComet :: Enemy -> GameState -> GameState
fireComet e st = case e.enemyComet of
  Just (Comet kind False) -> burst kind (act kind)
  _ -> st
  where
    cfg = st.liveSettings
    radius = cometReachAt cfg (chargeLevel st.charge)
    near x = let dx = x.enemyPos.vx - e.enemyPos.vx; dy = x.enemyPos.vy - e.enemyPos.vy in sqrt (dx * dx + dy * dy) <= radius
    ranksOfKind k = Map.findWithDefault 0 k st.cometsBought
    -- Freezing and the Jackpot add their time to what an Enemy has left
    act = \case
      Save.Shockwave -> st { enemies = [ if near x then pushAway st (shockwavePushAt cfg (ranksOfKind Save.Shockwave)) x else x | x <- st.enemies ] }
      Save.Freeze -> st { enemies = [ if near x then x { enemyFrozen = x.enemyFrozen + freezeCometAt cfg (ranksOfKind Save.Freeze) } else x | x <- st.enemies ] }
      Save.Jackpot -> st { enemies = [ if near x then x { enemyJackpot = x.enemyJackpot + jackpotAt cfg (ranksOfKind Save.Jackpot) } else x | x <- st.enemies ] }
    burst kind s = s { bursts = s.bursts <> [Burst (fromMaybe 0 st.lastTime) e.enemyPos radius kind] }

-- | Is the Enemy's centre within the reach of the Charge Level now, round the
-- Player? (The edge counts.) Whoever is there at the moment of the Kill is
-- reached; Enemies that arrive later are not.
inReach :: GameState -> Enemy -> Bool
inReach st e = distanceToPlayer st e <= reachAt st.liveSettings (chargeLevel st.charge)

-- | The Power of the Freeze or Push back Power Enemy nearest the Player that
-- lives and still has its Power: the reach circles show while there is one and
-- take its colour ('Game.Reach').
reachCue :: GameState -> Maybe Power
reachCue st = case [ (distanceToPlayer st e, p) | e <- st.enemies, Just p <- [e.enemyPower], p == Freeze || p == PushBack ] of
  [] -> Nothing
  ps -> Just (snd (minimumBy (comparing fst) ps))

-- | A Word of a Mini-boss's list that is not its last: it is paid for like a
-- Kill's ('payWord'), the Kill count stays and the Mini-boss stays, replaced
-- by the given Enemy (the same, with its next Word on top). The state is the
-- one after the draw of the Word that now shows.
onListWord :: Enemy -> Enemy -> GameState -> GameState
onListWord next old st = (payWord False old st)
  { enemies = [ if e.enemyId == old.enemyId then next else e | e <- st.enemies ] }

-- | What a completed Word does, whether it removes its Enemy or not: the Focus
-- drops, the Streak goes up by one and /then/ the Word awards @(1 + floor (new
-- Streak / group size)) x (1 + 0.2 x ranks of More Points)@ Points, or, from a
-- Bolt Enemy ('enemyBolt'), that many Bolts instead, and twice that while double
-- Points runs ('doubleLeft', spec section 7), a Typo having left its mark
-- as it was. The Round pays the whole part of the award plus what it carried and
-- carries the rest ('pointsRemainder', or 'boltsRemainder' for Bolts, exact), so
-- there is one Plus Sign per whole Point (one hex nut per whole Bolt). The
-- Shot and the Plus Signs and the meter animations start. @removed@ says
-- whether the Enemy goes.
payWord :: Bool -> Enemy -> GameState -> GameState
payWord removed e st = st
  { focus = NoFocus
  , streak = streak'
  , roundPoints = st.roundPoints + (if e.enemyBolt then 0 else paid)
  , pointsRemainder = if e.enemyBolt then st.pointsRemainder else remainder
  , roundBolts = st.roundBolts + (if e.enemyBolt then paid else 0)
  , boltsRemainder = if e.enemyBolt then remainder else st.boltsRemainder
  , runKills = run
  , longestStreak = max st.longestStreak run
  , groupCompletedAt = if streak' `mod` size == 0 then Just st.roundTime else st.groupCompletedAt
  , killAnims = st.killAnims <> [anim]
  , animRng = Rng g'
  , meterAnim = Just (meterAfterKill t0 size (meterViewAt st t0) streak')
  }
  where
    t0 = fromMaybe 0 st.lastTime
    size = groupSize st
    streak' = st.streak + 1
    award = fromIntegral (1 + streak' `div` size) * pointsFactor st.liveSettings (totalRanks MorePoints st)
      * doubling st e
    -- a Bolt Enemy's award goes to Bolts, with the Round's other remainder
    owed = (if e.enemyBolt then st.boltsRemainder else st.pointsRemainder) + award
    paid = floor owed :: Int
    remainder = owed - fromIntegral paid
    run = st.runKills + 1
    (anim, g') = newKillAnim st.liveSettings t0 st.playerPos e removed streak' paid (unRng st.animRng)

-- | A Typo at letter k of Enemy i: the Word locks, expecting the same letter,
-- and the Streak (so the Bonus and the meter) clears at once, and the Enemy
-- loses its Power, if it had one (a Bolt Enemy keeps its mark). @longestStreak@
-- keeps the best run so far.
onTypo :: Int -> Int -> GameState -> GameState
onTypo i k st = (clearStreak st)
  { enemies = [ if e.enemyId == i then e { enemyPower = Nothing, enemyComet = fmap (\c -> c { cometSpoiled = True }) e.enemyComet } else e | e <- st.enemies ]
  , focus = Locked i k
  , typos = st.typos + 1
  }

-- | The Streak (so the Bonus and the meter) clears at once, and its animation starts.
clearStreak :: GameState -> GameState
clearStreak st = st
  { streak = 0
  , runKills = 0
  , groupCompletedAt = Nothing
  , meterAnim = meterAfterTypo t0 (groupSize st) (meterViewAt st t0)
  }
  where
    t0 = fromMaybe 0 st.lastTime

-- | A wrong key in a Bomb Challenge (spec section 14): a Typo like any other
-- (it counts for Accuracy and clears the Streak) with no Enemy to lock. The
-- state's Bomb rules then set the Bomb off.
bombTypo :: GameState -> GameState
bombTypo st = (clearStreak (wrong st)) { typos = st.typos + 1 }

-- | A completed Word of a Bomb Challenge: the Streak, the Longest Streak and the
-- meter go up by one, as for any completed Word, but nothing is paid, no Shot
-- flies and there is no Kill ("Game.State.Bombs").
bombWord :: GameState -> GameState
bombWord st = st
  { streak = streak'
  , runKills = run
  , longestStreak = max st.longestStreak run
  , groupCompletedAt = if streak' `mod` size == 0 then Just st.roundTime else st.groupCompletedAt
  , meterAnim = Just (meterAfterKill t0 size (meterViewAt st t0) streak')
  }
  where
    t0 = fromMaybe 0 st.lastTime
    size = groupSize st
    streak' = st.streak + 1
    run = st.runKills + 1

-- | A bombed Enemy (spec sections 7 and 14): it goes and pays @(1 + Bonus) x
-- (1 + 0.2 x ranks of More Points)@ Points, twice that while double Points runs,
-- with the Round's remainder, as a Kill would, but it is not a Kill, adds
-- nothing to the Streak, drops no Focus and gives no Power. A Bolt Enemy
-- gives nothing. The Bonus is that of the Streak as it stands, which the
-- Challenge's Words have already raised. The Shot and the Plus Signs fly as
-- for a Kill.
payBombed :: Enemy -> GameState -> GameState
payBombed e st = st
  { enemies = filter ((/= e.enemyId) . (.enemyId)) st.enemies
  , roundPoints = st.roundPoints + paid
  , pointsRemainder = remainder
  , killAnims = st.killAnims <> [anim]
  , animRng = Rng g'
  }
  where
    t0 = fromMaybe 0 st.lastTime
    award
      | e.enemyBolt = 0
      | otherwise = fromIntegral (1 + st.streak `div` groupSize st) * pointsFactor st.liveSettings (totalRanks MorePoints st)
          * doubling st e
    owed = st.pointsRemainder + award
    paid = floor owed :: Int
    remainder = owed - fromIntegral paid
    (anim, g') = newKillAnim st.liveSettings t0 st.playerPos e True st.streak paid (unRng st.animRng)

-- | What an Enemy's award is multiplied by (spec section 7): 2 while double Points
-- runs, and 2 again while the Enemy is under a Jackpot, so both make 4.
doubling :: GameState -> Enemy -> Rational
doubling st e = (if st.doubleLeft > 0 then 2 else 1) * (if e.enemyJackpot > 0 then 2 else 1)

-- | The group size in force (at least 1, so a hand-made state cannot divide by 0).
groupSize :: GameState -> Int
groupSize st = max 1 st.liveSettings.streakGroupSize

-- | Bonus: the completed groups of the Streak, @floor (Streak / group size)@.
streakBonus :: GameState -> Int
streakBonus st = st.streak `div` groupSize st

-- | The Streak Meter's fill, 0 up to (not including) 1: progress through the
-- current group, @(Streak mod group size) / group size@. A Kill that completes
-- a group leaves 0 (see @groupCompletedAt@ for the full-then-clears moment).
meterFill :: GameState -> Double
meterFill st = fromIntegral (st.streak `mod` groupSize st) / fromIntegral (groupSize st)

-- | The meter at rest: the static view of the state's Streak.
restView :: GameState -> MeterView
restView st = MeterView
  { mvFill = meterFill st
  , mvWhite = False
  , mvStreak = st.streak
  , mvGroup = groupSize st
  , mvLabel = if streakBonus st >= 1 then Just (LabelView (streakBonus st) 1 1) else Nothing
  }

-- | The meter evaluated at time t (the builder's clock, @lastTime@ base): the
-- record's animation, or the rest view when there is none or it is over.
meterViewAt :: GameState -> Double -> MeterView
meterViewAt st = meterShownAt (restView st) st.meterAnim

-- | The saved progress after the state's latest change: the Streak and its
-- Bonus (derived with the group size in force, so the stored pair is
-- consistent), the Furthest Stage (the Stage the Round is in, once a Round has
-- started, if it is further than the saved one) and whether a Round was won
-- (once it has been, always) and the Bolts: those the Round started with and
-- those it has earned, unless the saved ones are more (they only go up here); the
-- rest of the save is left as it was.
progressSave :: GameState -> Save -> Save
progressSave st sv = sv
  { Save.streak = st.streak
  , Save.bonus = streakBonus st
  , Save.furthestStage = case st.phase of
      Idle -> sv.furthestStage
      _ | raises -> Just (maybe id max sv.furthestStage (max 1 st.currentStage))
        | otherwise -> sv.furthestStage
  , Save.won = sv.won || maybe False (.resWon) st.roundResult
  , Save.bolts = max sv.bolts (st.boltsAtStart + st.roundBolts)
  }
  where
    -- The Starting Stage testing shortcut never raises the Furthest Stage: a
    -- Round started in a later Stage counts only the Stages it reaches after
    -- it (or its win).
    start = st.liveSettings.startingStage
    raises = start <= 1 || st.currentStage > start || maybe False (.resWon) st.roundResult

-- | Did something change that the saved progress holds: a Kill or a Typo (the
-- Streak, or Bolts), a Stage reached (a Round's start, or the next Stage) or a Round's
-- end (a win)? Leaving for the start page (the state is Idle again) changes none of it. The page stores 'progressSave' the moment this is true.
progressChanged :: GameState -> GameState -> Bool
progressChanged old new =
  new.phase /= Idle && (new.kills > old.kills || new.typos > old.typos || new.streak /= old.streak || new.roundBolts > old.roundBolts
    || new.currentStage /= old.currentStage || new.phase /= old.phase)

-- | Counts a correct, or a wrong, Keystroke. A correct one also fills the
-- Charge by a letter (spec section 11); a wrong one costs it nothing.
correct, wrong :: GameState -> GameState
correct st = (stamp st)
  { correctKeys = st.correctKeys + 1
  , charge = chargeAdd (chargeRules st.liveSettings st.currentStage) st.charge
  }
wrong st = (stamp st) { wrongKeys = st.wrongKeys + 1 }

-- | A correct key of a Bomb Challenge: it counts for Accuracy and words per
-- minute, and fills no Charge.
correctBomb :: GameState -> GameState
correctBomb st = (stamp st) { correctKeys = st.correctKeys + 1 }

-- | Notes the typing time of the first Keystroke.
stamp :: GameState -> GameState
stamp st = st { firstKeyAt = st.firstKeyAt <|> Just (typingTime st) }

-- | Accuracy in percent: correct / (correct + wrong) Keystrokes, 100 when
-- there are none.
accuracy :: GameState -> Double
accuracy st
  | total == 0 = 100
  | otherwise = 100 * fromIntegral st.correctKeys / fromIntegral total
  where
    total = st.correctKeys + st.wrongKeys

-- | Correct characters typed: one per correct Keystroke.
correctChars :: GameState -> Int
correctChars = (.correctKeys)

-- | Words per minute: (correct characters / 5) over the minutes from the
-- first Keystroke to now (the last Tick; Round end freezes it, as no Tick
-- advances an Over state). 0 before there is any time to divide by.
wpm :: GameState -> Double
wpm st = case st.firstKeyAt of
  Just t0 | typingTime st > t0 -> (fromIntegral (correctChars st) / 5) / ((typingTime st - t0) / 60)
  _ -> 0
