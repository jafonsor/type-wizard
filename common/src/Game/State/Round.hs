-- | How a Round starts and ends (spec sections 4 and 7).
--
-- /Start./ A Round begins at the first Stage with an empty field and its
-- counters at 0. It carries the saved progress in (its Streak and Total Points;
-- the saved Bonus is ignored and re-derived). The First Stage and Starting
-- Lives are read here and nowhere else, so a change to them waits for the next
-- Round. A Round that starts while the settings panel is open starts paused.
--
-- /End./ 'endRound' (at 0 Lives, see "Game.State.Hits") makes the Phase
-- 'Over': Focus and Lock drop, the Enemies are discarded with no Points,
-- @totalPoints@ becomes the banked value (carried-in plus Round Points) and
-- @roundResult@ holds the 'RoundResult'. Points are banked only here. Over
-- ignores every input but @Start@ (and @Aspect@), so the counters, @roundTime@
-- and so WPM and Accuracy are final. 'roundEnded' derives the one-shot result
-- from a Running to Over transition; 'bankRound' adds the Round Points to a
-- 'Save'.
module Game.State.Round
  ( startRound
  , endRound
  , roundEnded
  , bankRound
  ) where

import Data.Bits (xor)
import System.Random.SplitMix (mkSMGen)

import Game.Camera (restingCamera)
import Game.Enemy (Vec2 (..))
import Game.Save (Save)
import Game.Save qualified as Save
import Game.Settings (Settings (..))
import Game.State.Core
import Game.State.Score (accuracy, wpm)

-- | Round start (spec section 4): first Stage, empty field, counters 0. The
-- view aspect and whether the settings panel is open carry over.
startRound :: Settings -> Seed -> Save -> GameState -> GameState
startRound settings seed carried st = initialState
  { phase = Running
  , streak = max 0 carried.streak
  , totalPoints = max 0 carried.totalPoints
  , liveSettings = settings
  , currentStage = settings.firstStage
  , lives = startLives
  , maxLives = startLives
  , paused = st.panelOpen
  , panelOpen = st.panelOpen
  , rng = Rng (mkSMGen seed)
  , animRng = Rng (mkSMGen (seed `xor` 0x9e3779b97f4a7c15))
  , viewAspect = st.viewAspect
  , camera = restingCamera settings.cameraTimeConstant (Vec2 0 0)
  }
  where
    startLives = max 1 settings.startingLives

-- | Lives are 0: Over. Focus and Lock drop, the Enemies are discarded with no
-- Points, the Round Points are banked into @totalPoints@ and the result is kept.
endRound :: GameState -> GameState
endRound st = st
  { phase = Over
  , focus = NoFocus
  , enemies = []
  , graceStart = Nothing
  , paused = False
  , totalPoints = banked
  , roundResult = Just RoundResult
      { resPoints = st.roundPoints
      , resTotalPoints = banked
      , resWpm = wpm st
      , resAccuracy = accuracy st
      , resKills = st.kills
      , resLongestStreak = st.longestStreak
      , resStreak = st.streak
      }
  }
  where
    banked = st.totalPoints + st.roundPoints

-- | The 'RoundResult' of a Running to Over transition (old state, new state)
-- and nothing for any other pair, so a state re-emitted while Over cannot end
-- the Round (or bank) twice.
roundEnded :: GameState -> GameState -> Maybe RoundResult
roundEnded old new
  | old.phase == Running, new.phase == Over = new.roundResult
  | otherwise = Nothing

-- | Banking: the Round Points join the saved Total Points. The Streak and
-- Bonus are already saved per Kill or Typo.
bankRound :: RoundResult -> Save -> Save
bankRound r sv = sv { Save.totalPoints = sv.totalPoints + r.resPoints }
