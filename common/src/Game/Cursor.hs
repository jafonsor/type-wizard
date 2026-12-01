-- | The Cursor's animation record.
--
-- It is a start-time record ('CursorAnim': the Focused Enemy's id and the
-- state's @lastTime@ at which Focus on it began, up to one frame early like the
-- Camera's). 'Game.State.step' makes it when an Enemy gets Focus, replaces it
-- when a different Enemy gets Focus and clears it when Focus ends (Kill, Tab,
-- Round end); more letters, a Typo and a Lock keep it ('followFocus'). The
-- scene builder evaluates it at @Frame.time@ ('cursorScaleAt').
module Game.Cursor
  ( CursorAnim (..)
  , followFocus
  , cursorScaleAt
  ) where

import Game.Settings (Settings (..))

-- | The Cursor's start-time record: the Focused Enemy's id and the time
-- (the Tick clock, as for the Camera) at which Focus on it began.
data CursorAnim = CursorAnim
  { cuEnemy :: Int
  , cuStart :: Double
  }
  deriving stock (Eq, Show)

-- | The record that matches the Focus (the Focused Enemy's id, if any) at time
-- @t@: no Focus clears it; Focus on an Enemy other than the record's (Focus
-- begins, or a different Enemy gets it) makes a new record at @t@; the same
-- Enemy keeps its record, so more letters, a Typo and a Lock never restart it.
followFocus :: Double -> Maybe Int -> Maybe CursorAnim -> Maybe CursorAnim
followFocus t focused old = case focused of
  Nothing -> Nothing
  Just i
    | Just c <- old, c.cuEnemy == i -> old
    | otherwise -> Just CursorAnim { cuEnemy = i, cuStart = t }

-- | The factor on the Cursor's rest half-gap at time @t@: from
-- @cursorSnapScale@ closing to 1 over @cursorSnapTime@ (quadratic ease-out),
-- then @1 + cursorPulseAmount * sin (2 pi s / cursorPulsePeriod)@ with @s@ the
-- time since the snap ended (so the two parts meet at 1).
cursorScaleAt :: Settings -> Double -> CursorAnim -> Double
cursorScaleAt cfg t c
  | cfg.cursorSnapTime > 0 && u < cfg.cursorSnapTime = cfg.cursorSnapScale + (1 - cfg.cursorSnapScale) * (1 - (1 - p) * (1 - p))
  | otherwise = 1 + cfg.cursorPulseAmount * sin (2 * pi * (u - max 0 cfg.cursorSnapTime) / cfg.cursorPulsePeriod)
  where
    u = max 0 (t - c.cuStart)
    p = u / cfg.cursorSnapTime
