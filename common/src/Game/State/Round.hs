-- | How a Round starts and ends (spec sections 4 and 7).
--
-- /Start./ A Round begins at the Starting Stage (Stage 1 unless the local
-- build's testing shortcut says otherwise) with an empty field and its
-- counters at 0. It carries the saved progress in (its Streak; the saved
-- Bonus is ignored and re-derived). The Starting Stage and Starting
-- Lives are read here and nowhere else, so a change to them waits for the next
-- Round. A Round that starts while the settings panel is open starts paused.
--
-- /End./ 'endRound' (at 0 Lives, see "Game.State.Hits") makes the Phase
-- 'Over': Focus and Lock drop, the Enemies are discarded with no Points,
-- and @roundResult@ holds the 'RoundResult'. 'winRound' (Stage 18 cleared,
-- "Game.State.Stage") ends the Round the same way, as won. Over
-- ignores every input but @Start@ (and @Aspect@), so the counters, @roundTime@
-- and so WPM and Accuracy are final. 'roundEnded' derives the one-shot result
-- from a Running to Over transition.
module Game.State.Round
  ( startRound
  , leaveToStart
  , endRound
  , winRound
  , roundEnded
  ) where

import Data.Bits (xor)
import Data.Map.Strict qualified as Map
import Data.Maybe (fromMaybe)
import System.Random.SplitMix (mkSMGen)

import Game.Camera (restingCamera)
import Game.Enemy (Vec2 (..))
import Game.Hangar (activeRanks)
import Game.Save (Save (..), Upgrade (..))
import Game.Settings (Settings (..))
import Game.State.Core
import Game.State.Score (accuracy, wpm)

-- | Round start (spec section 4): first Stage, empty field, counters 0. The
-- view aspect and whether the settings panel is open carry over.
startRound :: Settings -> Seed -> Save -> GameState -> GameState
startRound settings seed carried st = initialState
  { phase = Running
  , streak = max 0 carried.streak
  , boltsAtStart = max 0 carried.bolts
  , liveSettings = settings
  , currentStage = settings.startingStage
  , lives = fullLives
  , maxLives = fullLives
  , hangarRanks = ranks
  , paused = st.panelOpen
  , panelOpen = st.panelOpen
  , rng = Rng (mkSMGen seed)
  , animRng = Rng (mkSMGen (seed `xor` 0x9e3779b97f4a7c15))
  , viewAspect = st.viewAspect
  , capsLock = st.capsLock
  , savedProgress = carried
  , settingsWord = st.settingsWord
  , menuSeq = st.menuSeq
  , hangarSeq = st.hangarSeq
  , camera = restingCamera settings.cameraTimeConstant (Vec2 0 0)
  }
  where
    startLives = max 1 settings.startingLives
    -- the Hangar's ranks of Maximum Life start filled
    ranks = activeRanks settings carried
    fullLives = startLives + settings.lifePerRank * Map.findWithDefault 0 MaxLife ranks

-- | Leaves for the start page (Escape, the Menu control, the word @start@): the
-- Round is dropped as it stands, with nothing saved or banked (the Streak and
-- Bonus were saved at each Kill or Typo). What belongs to the window and the
-- page carries over, as at 'startRound'; the Streak too, so nothing reads a
-- cleared one.
leaveToStart :: GameState -> GameState
leaveToStart st = initialState
  { liveSettings = st.liveSettings
  , streak = st.streak
  , panelOpen = st.panelOpen
  , lastTime = st.lastTime
  , viewAspect = st.viewAspect
  , capsLock = st.capsLock
  , windowFocused = st.windowFocused
  , savedProgress = st.savedProgress
  , settingsWord = st.settingsWord
  , menuSeq = st.menuSeq
  , hangarSeq = st.hangarSeq
  , camera = restingCamera st.liveSettings.cameraTimeConstant (Vec2 0 0)
  }

-- | Lives are 0: Over. Focus and Lock drop, the Enemies are discarded with no
-- Points, and the result is kept. The Round's Points end with the Round: nothing
-- is banked, and the Streak and Bonus are saved per Kill or Typo.
endRound :: GameState -> GameState
endRound = finishRound False

-- | Stage 18 is cleared: the Round is Over, as won.
winRound :: GameState -> GameState
winRound = finishRound True

finishRound :: Bool -> GameState -> GameState
finishRound isWin st = st
  { phase = Over
  , focus = NoFocus
  , enemies = []
  , graceStart = Nothing
  , paused = False
  , overScreen = if isWin then WinWait (fromMaybe 0 st.lastTime) else SummaryScreen
  , roundResult = Just RoundResult
      { resPoints = st.roundPoints
      , resBolts = st.roundBolts
      , resWpm = wpm st
      , resAccuracy = accuracy st
      , resKills = st.kills
      , resLongestStreak = st.longestStreak
      , resStreak = st.streak
      , resWon = isWin
      , resStage = st.currentStage
      , resLifeRanks = st.lifeRanks
      , resGraceRanks = st.graceRanks
      , resSlowRanks = st.slowRanks
      , resPointsRanks = st.pointsRanks
      }
  }

-- | The 'RoundResult' of a Running to Over transition (old state, new state)
-- and nothing for any other pair, so a state re-emitted while Over cannot end
-- the Round (or bank) twice.
roundEnded :: GameState -> GameState -> Maybe RoundResult
roundEnded old new
  | old.phase == Running, new.phase == Over = new.roundResult
  | otherwise = Nothing
