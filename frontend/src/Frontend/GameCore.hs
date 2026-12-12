{-# LANGUAGE RecursiveDo #-}

-- | The game network of the Game page without the canvas, the renderer or
-- JSaddle: the events that come in from the page (post build, the frame Ticks,
-- the aspect, the keys, the seed's source), the 'GameState' folded from them,
-- and what goes back out (the requests of the menus, the edits of the saved
-- progress).
--
-- It is split from "Frontend.Game" so a test can run it headless
-- (@frontend/test@), because the one thing that goes wrong in this wiring is a
-- causality loop: the state's own output must not reach its inputs in the same
-- propagation. A loop makes Reflex throw at load, and the pure tests of the
-- state cannot see it. Anything that derives from the 'Save' or the state
-- (the save, the newer-save flag, a request for a Round) comes back in through
-- @delay 0@.
module Frontend.GameCore
  ( CoreIn (..)
  , CoreOut (..)
  , gameCore
  ) where

import Control.Monad.Fix (MonadFix)
import Control.Monad.IO.Class (MonadIO)
import Data.Word (Word64)
import Reflex.Dom.Core

import Game.Menu (MenuAction (..))
import Game.Save (Save (..), SoundPrefs)
import Game.Settings (Settings)
import Game.State (GameState (..), step)
import Game.State qualified as S
import Game.Words (Words)

-- | What the page gives the network. @ciSeed@ makes a Round's seed.
data CoreIn t m = CoreIn
  { ciWords :: Words
  , ciSettings :: Dynamic t Settings
  , ciSave :: Dynamic t Save
  , ciNewer :: Dynamic t Bool
  , ciPanelShown :: Dynamic t Bool
  , ciHasSettings :: Bool
  , ciStaged :: Bool
  , ciStart :: GameState
  , ciPostBuild :: Event t ()
  , ciTick :: Event t [Double]
  , ciAspect :: Event t Double
  , ciKey :: Event t S.Input
  , ciSeed :: Performable m Word64
  }

data CoreOut t = CoreOut
  { coInputs :: Event t [S.Input]
  , coState :: Dynamic t GameState
  , coAsked :: Event t MenuAction
  , coSaveEdits :: Event t (Save -> Save)
  , coSoundChanged :: Event t (SoundPrefs, SoundPrefs)
    -- ^ the Settings menu changed the sound choices: the old and the new
  }

-- | The event, unless the page is staged.
whenNotStaged :: Reflex t => Bool -> Event t a -> Event t a
whenNotStaged staged = ffilter (const (not staged))

gameCore
  :: (MonadHold t m, MonadFix m, PerformEvent t m, TriggerEvent t m, MonadIO (Performable m))
  => CoreIn t m -> m (CoreOut t)
gameCore ci = mdo
  let ws = ciWords ci
      pb = ciPostBuild ci
  -- Inputs of one batch are merged, never dropped: Start, Aspect and Tick
  -- are different events and may fire together. They apply in this order, so
  -- a Tick that spawns has the aspect of its frame.
  seedE <- performEvent (ciSeed ci <$ playAsked)
  -- The Save changes because of the state (a Kill saves the Furthest Stage and Bolts), so the
  -- state hears of a change a propagation later, as it hears of a request for
  -- a Round: the same propagation would be a causality loop. The same goes for
  -- the newer-save flag, which derives from the Save slot.
  savedLater <- delay 0 (updated (ciSave ci))
  newerLater <- delay 0 (updated (ciNewer ci))
  -- A staged page ignores the saved progress, newer or not.
  let inputs = mergeWith (<>)
        [ pure <$> attachWith (\sv sd -> S.Start sd sv) (current (ciSave ci)) seedE
        , pure (S.TuningWord (ciHasSettings ci)) <$ pb
        , pure . S.SaveNewer <$> whenNotStaged (ciStaged ci) (leftmost [tag (current (ciNewer ci)) pb, newerLater])
        , pure . S.Saved <$> whenNotStaged (ciStaged ci) (leftmost [tag (current (ciSave ci)) pb, savedLater])
        , pure . S.Aspect <$> ciAspect ci
        , map S.Tick <$> ciTick ci
        , pure <$> ciKey ci
        , pure . S.SettingsPanel <$> updated (ciPanelShown ci)
        ]
  gameState <- foldDyn (\(s, is) st -> foldl' (flip (step s ws)) st is) (ciStart ci)
    (attachWith (,) (current (ciSettings ci)) inputs)

  -- What the menus ask for: each request of the state, once (its count rises).
  let asked = attachWithMaybe
        (\old new -> if new.menuSeq /= old.menuSeq then new.menuRequest else Nothing)
        (current gameState) (updated gameState)
  -- The Round starts a propagation later: the state's own update must not feed
  -- the inputs that make it.
  playAsked <- delay 0 (() <$ ffilter (\a -> a == Play) asked)

  -- A Kill, a Typo, a Stage reached or the Round's end just happened: persist
  -- the Furthest Stage, Bolts and a win (no Streak or Bonus: neither is saved).
  let progress = attachWithMaybe
        (\old new -> if S.progressChanged old new then Just (S.progressSave new) else Nothing)
        (current gameState) (updated gameState)

  -- The Hangar bought a rank, switched an Upgrade or cut ranks above a lowered
  -- maximum: persist its ranks, switches and the Bolts they cost the moment it
  -- happens (the page's save keeps everything else as it is).
  let hangarEdits = attachWithMaybe
        (\old new -> if new.hangarSeq /= old.hangarSeq then Just (S.hangarSaveEdit new) else Nothing)
        (current gameState) (updated gameState)

  -- The Settings menu changed the sound choices: persist them at once, and say
  -- what they were and are, so the page plays the feedback.
  let soundEdits = attachWithMaybe
        (\old new -> if new.soundSeq /= old.soundSeq then Just (S.soundSaveEdit new) else Nothing)
        (current gameState) (updated gameState)
      soundChanged = attachWithMaybe
        (\old new -> if new.soundSeq /= old.soundSeq then Just (old.savedProgress.sound, new.savedProgress.sound) else Nothing)
        (current gameState) (updated gameState)

  pure CoreOut
    { coInputs = inputs
    , coState = gameState
    , coAsked = asked
    , coSaveEdits = if ciStaged ci then never else leftmost [progress, hangarEdits, soundEdits]
    , coSoundChanged = soundChanged
    }
