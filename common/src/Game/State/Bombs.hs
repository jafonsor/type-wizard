-- | Bombs in the state (spec section 14, "Game.Bomb"): firing one, the paused
-- field while its Challenge is typed, and the blast.
--
-- /Firing./ Enter, in a Stage in play, with a Bomb held and any Enemy on the
-- field. The Bomb is spent, Focus ends as with Tab (no Typo) and a Challenge is
-- drawn ('newChallenge', from the animation generator, so the Words of the
-- field's bags and its spawns are the ones a seed always gave).
--
-- /The pause./ While there is a 'challenge' a Tick moves only the clock the
-- scene reads ('lastTime') and the Challenge's own: nothing moves or spawns,
-- and the Stage's clock, the Round's, the Grace Period, the Charge and every
-- Power timer hold. Tab, Enter and a press do nothing; Escape leaves the Round;
-- a window that lost focus holds the Challenge and its clock like any pause (the
-- next key only wakes it). The clock runs from the first key and its time joins
-- the Round's for words per minute ('typingTime').
--
-- /The circle./ The range is the Challenge's 'bcShown' bar of 20 Steps ('Game.Bomb'):
-- the Charge's Sticky Fill logic on the speed's Step, set at each key and each Tick
-- of the clock; the drawn radius eases to the lagged Step's, and the blast uses
-- that Step's radius at the last key, starting from the radius drawn.
--
-- /Typing./ A letter is a Keystroke: right, it counts for Accuracy and words per
-- minute but fills no Charge; at a Word's last letter the Word is done and the
-- next one is on (a Streak step, no Points, no Kill); wrong, it is a Typo: the
-- Streak, Rhythm and Bonus clear at the key, then a 0.6 s beat ('typoTime') runs
-- with keys ignored and the field paused (the Word shakes, the circle and bar ease
-- to the lowest range), and then the Bomb goes off at the lowest radius, its ring
-- starting from the radius drawn by then.
--
-- /The blast./ After the last Word, at the radius the range reached
-- ('progressStep'), or when the fuse arrives, or after a Typo at the lowest: every ordinary Enemy whose
-- centre is within the radius (the edge counts), on screen or not, is removed
-- and paid ('payBombed'). Mini-bosses and Bosses stay. Play goes on at once.
module Game.State.Bombs
  ( fireBomb
  , canFire
  , bombKey
  , bombTick
  ) where

import Data.List (partition)
import Data.Maybe (fromMaybe, isJust, isNothing)
import Data.Text qualified as T

import Game.Bomb (Blast (..), Challenge (..), challengeWord, fuseTime, newChallenge, shownAdvance, typoAdvance, typoStart, shownRadius, shownSet)
import Game.Enemy (isMini)
import Game.Settings (Settings (..))
import Game.State.Core
import Game.State.Score (bombTypo, bombWord, correctBomb, payBombed)
import Game.Words (Words)

-- | May Enter fire a Bomb now?
canFire :: GameState -> Bool
canFire st =
  st.phase == Running && st.stageStatus == Fighting && not st.paused
    && st.challenge == Nothing && st.bombs > 0 && not (null st.enemies)

-- | Fires a Bomb: it is spent, Focus ends and the Challenge begins.
fireBomb :: Words -> GameState -> GameState
fireBomb ws st
  | not (canFire st) = st
  | null c.bcWords = blastAt lowestR lowestR fired
  | otherwise = fired { challenge = Just c }
  where
    cfg = st.liveSettings
    lowestR = cfg.bombRadiusMin
    (c, g) = newChallenge cfg ws (unRng st.animRng)
    fired = st { bombs = st.bombs - 1, focus = NoFocus, animRng = Rng g, capsHintAt = Nothing }

-- | A letter typed in the Challenge.
bombKey :: Char -> GameState -> GameState
bombKey k st = case st.challenge of
  Nothing -> st
  Just ch | isJust ch.bcTypo -> st
  Just ch -> case challengeWord ch of
    Nothing -> st
    Just w
      | T.index w ch.bcTyped == k -> right ch w
      | otherwise -> (bombTypo st) { challenge = Just (typoStart k ch) }
  where
    cfg = st.liveSettings
    right ch w
      | ch'.bcTyped < T.length w = (correctBomb st) { challenge = Just ch' }
      | ch'.bcDone + 1 >= length ch'.bcWords = blastAt ch.bcDrawn (shownRadius cfg done) (bombWord (correctBomb st)) { challenge = Nothing }
      | otherwise = (bombWord (correctBomb st)) { challenge = Just done }
      where
        ch' = shownSet ch { bcStarted = True, bcTyped = ch.bcTyped + 1, bcChars = ch.bcChars + 1 }
        done = ch' { bcDone = ch'.bcDone + 1, bcTyped = 0 }

-- | A Tick while a Challenge is on: the scene's clock moves on and the
-- Challenge's own clock runs (by the clamped step) once its first key is typed.
bombTick :: Double -> GameState -> GameState
bombTick now st = case advanced of
  Just (c, Just radius) -> blastAt c.bcDrawn radius moved { challenge = Nothing }
  _ -> moved
  where
    moved = st
      { lastTime = Just now
      , challenge = fst <$> advanced
      , bombTime = st.bombTime + (if maybe False (\c -> c.bcStarted && isNothing c.bcTypo) st.challenge then dt else 0)
      }
    advanced = go <$> st.challenge
    -- the radius to blast at, once the beat of a Typo or the fuse is over
    go c
      | isJust c.bcTypo = let (c', over) = typoAdvance cfg dt c in (c', if over then Just cfg.bombRadiusMin else Nothing)
      | otherwise =
          let burnt = c { bcFuse = c.bcFuse + dt, bcElapsed = if c.bcStarted then c.bcElapsed + dt else c.bcElapsed }
              c' = shownAdvance cfg dt (shownSet burnt)
          in (c', if c'.bcFuse >= fuseTime cfg st.currentStage c' then Just (shownRadius cfg c') else Nothing)
    cfg = st.liveSettings
    dt = case st.lastTime of
      Nothing -> 0
      Just prev -> max 0 (min st.liveSettings.maxTickDt (now - prev))

-- | The Bomb goes off with this radius: every ordinary Enemy whose centre is
-- within it is removed and paid; a Mini-boss or Boss stays.
blastAt :: Double -> Double -> GameState -> GameState
blastAt from radius st = (foldl' (flip payBombed) st hit)
  { challenge = Nothing
  , blast = Just (Blast (fromMaybe 0 st.lastTime) radius from)
  }
  where
    (hit, _) = partition (\e -> not (isMini e) && distanceToPlayer st e <= radius) st.enemies
