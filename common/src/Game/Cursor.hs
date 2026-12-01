-- | The Cursor's animation record.
--
-- It is a start-time record ('CursorAnim': the Focused Enemy's id and the
-- state's @lastTime@ at which Focus on it began, up to one frame early like the
-- Camera's). 'Game.State.step' makes it when an Enemy gets Focus, replaces it
-- when a different Enemy gets Focus and clears it when Focus ends (Kill, Tab,
-- Round end); more letters, a Typo and a Lock keep it ('followFocus'). It keeps
-- the four Cursor settings as they were when it was made, so a change of one
-- applies from the next Focus. The scene builder evaluates it at @Frame.time@
-- ('cursorScaleAt').
module Game.Cursor
  ( CursorAnim (..)
  , followFocus
  , cursorScaleAt
  ) where

import Game.Settings (Settings (..))

-- | The Cursor's start-time record: the Focused Enemy's id, the time (the
-- Tick clock, as for the Camera) at which Focus on it began, and how it closes
-- in and pulses.
data CursorAnim = CursorAnim
  { cuEnemy :: Int
  , cuStart :: Double
  , cuSnapTime :: Double
  , cuSnapScale :: Double
  , cuPulseAmount :: Double
  , cuPulsePeriod :: Double
  }
  deriving stock (Eq, Show)

-- | The record that matches the Focus (the Focused Enemy's id, if any) at time
-- @t@: no Focus clears it; Focus on an Enemy other than the record's (Focus
-- begins, or a different Enemy gets it) makes a new record at @t@ with the
-- settings given; the same Enemy keeps its record, so more letters, a Typo and
-- a Lock never restart it, nor does a change of the settings.
followFocus :: Settings -> Double -> Maybe Int -> Maybe CursorAnim -> Maybe CursorAnim
followFocus cfg t focused old = case focused of
  Nothing -> Nothing
  Just i
    | Just c <- old, c.cuEnemy == i -> old
    | otherwise -> Just CursorAnim
        { cuEnemy = i
        , cuStart = t
        , cuSnapTime = cfg.cursorSnapTime
        , cuSnapScale = cfg.cursorSnapScale
        , cuPulseAmount = cfg.cursorPulseAmount
        , cuPulsePeriod = cfg.cursorPulsePeriod
        }

-- | The factor on the Cursor's rest half-gap at time @t@: from the record's
-- snap scale closing to 1 over its snap time (quadratic ease-out), then
-- @1 + amount * sin (2 pi s / period)@ with @s@ the time since the snap ended
-- (so the two parts meet at 1).
cursorScaleAt :: Double -> CursorAnim -> Double
cursorScaleAt t c
  | c.cuSnapTime > 0 && u < c.cuSnapTime = c.cuSnapScale + (1 - c.cuSnapScale) * (1 - (1 - p) * (1 - p))
  | otherwise = 1 + c.cuPulseAmount * sin (2 * pi * (u - max 0 c.cuSnapTime) / c.cuPulsePeriod)
  where
    u = max 0 (t - c.cuStart)
    p = u / c.cuSnapTime
