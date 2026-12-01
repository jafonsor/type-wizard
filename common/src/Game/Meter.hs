-- | The Streak Meter's animation record.
--
-- A start-time record on the same clock as the Kill records (the state's
-- @lastTime@, see "Game.KillAnim"). The state's @meterAnim@ is one 'MeterAnim'
-- record (the latest Kill or Typo event; 'Nothing' at rest, where the meter is
-- the static fill of the Streak, see 'Game.State.Score.meterViewAt'). Its
-- 'maFrom' is the 'MeterView' /displayed/ at the event (evaluated at
-- @lastTime@), so back-to-back events continue from what was on screen: Kill
-- after Kill grows from the shown fill to the new fill; any event during a
-- group-completion flash or emptying starts from the shown fill (the white
-- drops); a Typo fades the label from its shown scale and alpha. A Grow keeps a
-- pop in progress, finishing it at the pop's own speed. 'Game.State.step' drops
-- the record once it ends, so it does not grow. The state's @groupCompletedAt@
-- stays the @roundTime@ record of the completing Kill; the builder uses the
-- raw-clock 'MeterKind' 'MeterComplete' record instead.
module Game.Meter
  ( MeterKind (..)
  , MeterView (..)
  , LabelView (..)
  , MeterAnim (..)
  , meterAfterKill
  , meterAfterTypo
  , meterShownAt
  , meterAnimEnd
  ) where

import Data.Maybe (isNothing)

import Game.Layout (labelPopScale, labelPopTime, meterEmptyTime, meterFlashTime, meterGrowTime, typoFadeTime)

-- | What a 'MeterAnim' does.
data MeterKind
  = MeterGrow -- ^ a Kill: the fill moves to the new fill over 'meterGrowTime'
  | MeterComplete -- ^ a group-completing Kill: full and white, then empties; the label pops
  | MeterTypo -- ^ a Typo: the bar empties and the label fades over 'typoFadeTime'
  deriving stock (Eq, Show)

-- | The "+N" label as drawn: its Bonus, scale (1 at rest) and alpha (1 at rest).
data LabelView = LabelView { lvBonus :: Int, lvScale :: Double, lvAlpha :: Double }
  deriving stock (Eq, Show)

-- | The Streak Meter as drawn at one time: the fill (0 to 1; 1 only during a
-- completion's flash and the start of its emptying), whether the bar is white,
-- the Streak whose 'Game.Scene.shotColour' colours it, and the label (hidden
-- at Bonus 0).
data MeterView = MeterView
  { mvFill :: Double
  , mvWhite :: Bool
  , mvStreak :: Int
  , mvLabel :: Maybe LabelView
  }
  deriving stock (Eq, Show)

-- | The meter's animation record: the event, its time, the view shown at that
-- moment, and the Streak after it.
data MeterAnim = MeterAnim
  { maStart :: Double
  , maKind :: MeterKind
  , maFrom :: MeterView
  , maStreak :: Int
  }
  deriving stock (Eq, Show)

-- | The record of a Kill at time @t@, from the group size, the view shown then
-- and the Streak after the Kill: a completion when that Streak ends a group,
-- else a Grow.
meterAfterKill :: Double -> Int -> MeterView -> Int -> MeterAnim
meterAfterKill t size shown streakAfter = MeterAnim
  { maStart = t
  , maKind = if streakAfter `mod` size == 0 then MeterComplete else MeterGrow
  , maFrom = shown
  , maStreak = streakAfter
  }

-- | The record of a Typo at time @t@, from the view shown then; none when there
-- is nothing on show to empty or fade.
meterAfterTypo :: Double -> MeterView -> Maybe MeterAnim
meterAfterTypo t shown
  | shown.mvFill <= 0 && not shown.mvWhite && isNothing shown.mvLabel = Nothing
  | otherwise = Just MeterAnim { maStart = t, maKind = MeterTypo, maFrom = shown, maStreak = 0 }

-- | How long a Grow keeps going: the fill, or a pop it inherited, whichever is longer.
meterAnimEnd :: MeterAnim -> Double
meterAnimEnd a = a.maStart + case a.maKind of
  MeterGrow -> max meterGrowTime (popRemaining a.maFrom)
  MeterComplete -> max labelPopTime (meterFlashTime + meterEmptyTime)
  MeterTypo -> typoFadeTime

-- | Time for a label at its shown scale to settle to 1 at the pop's own speed.
popRemaining :: MeterView -> Double
popRemaining v = case v.mvLabel of
  Just l -> max 0 (l.lvScale - 1) * labelPopTime / (labelPopScale - 1)
  Nothing -> 0

-- | The meter evaluated at time t (the builder's clock, the records' base),
-- from the group size and the view at rest: the record's animation, or the rest
-- view when there is none or it is over. All ramps are linear.
meterShownAt :: Int -> MeterView -> Maybe MeterAnim -> Double -> MeterView
meterShownAt size rest anim t = case anim of
  Just a | t < meterAnimEnd a -> animView size a (max 0 (t - a.maStart))
  _ -> rest

animView :: Int -> MeterAnim -> Double -> MeterView
animView size a u = case a.maKind of
  MeterGrow -> MeterView
    { mvFill = a.maFrom.mvFill + (target - a.maFrom.mvFill) * ramp meterGrowTime
    , mvWhite = False
    , mvStreak = a.maStreak
    , mvLabel = if bonus >= 1
        then Just (LabelView bonus (max 1 (maybe 1 (.lvScale) a.maFrom.mvLabel - u * (labelPopScale - 1) / labelPopTime)) 1)
        else Nothing
    }
  MeterComplete -> MeterView
    { mvFill = if u < meterFlashTime then 1 else 1 - clamp01 ((u - meterFlashTime) / meterEmptyTime)
    , mvWhite = u < meterFlashTime
    , mvStreak = a.maStreak
    , mvLabel = Just (LabelView bonus (labelPopScale + (1 - labelPopScale) * ramp labelPopTime) 1)
    }
  MeterTypo -> MeterView
    { mvFill = a.maFrom.mvFill * (1 - ramp typoFadeTime)
    , mvWhite = False
    , mvStreak = a.maFrom.mvStreak
    , mvLabel = fmap (\l -> l { lvAlpha = l.lvAlpha * (1 - ramp typoFadeTime) }) a.maFrom.mvLabel
    }
  where
    bonus = a.maStreak `div` size
    target = fromIntegral (a.maStreak `mod` size) / fromIntegral size
    ramp d = clamp01 (u / d)

clamp01 :: Double -> Double
clamp01 = max 0 . min 1
