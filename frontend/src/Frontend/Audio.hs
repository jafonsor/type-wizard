{-# LANGUAGE CPP #-}
{-# LANGUAGE ForeignFunctionInterface #-}

-- | The call into the sound (spec "Sound" section 2): one function,
-- @TypeWizardAudio.play(code, param, delay)@ of @static/src/js/audio.js@.
-- 'Code' is the table of codes: its constructors, in order, are the entries
-- of @CODES@ in @audio.js@ (the pure test checks that they are distinct and
-- contiguous from 0; the JS counts any other as unknown).
--
-- * wasm: a @foreign import javascript@, as "Frontend.Bench".
-- * the native dev build (@tools/dev.sh@, flag @hot-reload@): the same call
--   through jsaddle, so the page there is audible.
-- * any other native build (@tools/check.sh@, the tests): a no-op.
module Frontend.Audio (Code (..), codeNumber, play, configure, setClickMuted, setRush, feedbackCode, soundCode, playEvent) where

import Game.Save (SoundFeedback (..), SoundPrefs (..))
import Game.Sound (SoundEvent (..), SoundKind)
import Game.Sound qualified as S

import Language.Javascript.JSaddle (JSM)

#if defined(wasm32_HOST_ARCH)
import Control.Monad.IO.Class (liftIO)
#elif defined(HOT_RELOAD)
import Data.Text (Text)
import Language.Javascript.JSaddle (jsg, (#))
#endif

-- | Every sound the game asks for by code.
data Code
  = KeyPress
  | ShotFired
  | ImpactOrdinary
  | ImpactArmour
  | ImpactComet
  | ImpactBolt
  | ImpactPower
  | EnemyExplosion
  | PointsCollected
  | BoltCollected
  | ChargeStepUp
  | UpgradeBought
  | CannotBuy
  | Typo
  | PlayerHit
  | BonusLost
  | LifeRestored
  | CometShockwave
  | CometFreeze
  | CometJackpot
  | PowerPicked
  | MenuConfirmed
  | BombFired
  | BombFuseTick
  | BombExplosion
  | StageCleared
  | BreakStart
  | RoundWon
  | RoundLost
  | SpeedUpEngage
  | MasterOnChime -- ^ the Settings menu's feedback for master on (no 'SoundKind': the menu plays it)
  deriving stock (Eq, Show, Enum, Bounded)

-- | The number @audio.js@ knows the sound by.
codeNumber :: Code -> Int
codeNumber = fromEnum

-- | @play code param delay@: the sound, its modulation value (0 when it has
-- none) and its delay in seconds from now.
play :: Code -> Double -> Double -> JSM ()

-- | The code a sound of the pure game plays as. A Mini-boss's or Boss's kill
-- rings like an armour hit (the explosion follows it).
soundCode :: SoundKind -> Code
soundCode = \case
  S.ShotFired -> ShotFired
  S.ImpactOrdinary -> ImpactOrdinary
  S.ImpactArmour -> ImpactArmour
  S.ImpactMiniKill -> ImpactArmour
  S.ImpactComet -> ImpactComet
  S.ImpactBolt -> ImpactBolt
  S.ImpactPower -> ImpactPower
  S.EnemyExplosion -> EnemyExplosion
  S.PointsCollected -> PointsCollected
  S.BoltCollected -> BoltCollected
  S.ChargeStepUp -> ChargeStepUp
  S.Typo -> Typo
  S.BonusLost -> BonusLost
  S.PlayerHit -> PlayerHit
  S.LifeRestored -> LifeRestored
  S.CometShockwave -> CometShockwave
  S.CometFreeze -> CometFreeze
  S.CometJackpot -> CometJackpot
  S.PowerPicked -> PowerPicked
  S.UpgradeBought -> UpgradeBought
  S.CannotBuy -> CannotBuy
  S.MenuConfirmed -> MenuConfirmed
  S.BombFired -> BombFired
  S.BombFuseTick -> BombFuseTick
  S.BombExplosion -> BombExplosion
  S.StageCleared -> StageCleared
  S.BreakStart -> BreakStart
  S.RoundWon -> RoundWon
  S.RoundLost -> RoundLost
  S.SpeedUpEngage -> SpeedUpEngage

-- | One event of the step's @soundOut@ as a call of @audio.js@.
playEvent :: SoundEvent -> JSM ()
playEvent e = play (soundCode e.soundKind) e.soundParam e.soundDelay

-- | @configure prefs@: the Settings menu's choices, for @audio.js@ to hold
-- (master on, the effects step 0 to 10, key clicks on). Called at load and on
-- every change of the Save.
configure :: SoundPrefs -> JSM ()

-- | @setClickMuted muted@: no key click while a Round is paused or sped up
-- (@Game.State.keyClickMuted@); the page tells it on every change.
setClickMuted :: Bool -> JSM ()

-- | @setRush on@: the looping whoosh of a Speed-up (@Game.State.speedUp@), a
-- ship moving very fast; the page tells it on every change.
setRush :: Bool -> JSM ()

-- | The sound the Settings menu plays for a change of the choices: a sample
-- ordinary Impact for a volume step, one key click for typing on, the Bolt
-- collected two-note for master on (the short chime, its own code at tier 2 so the mix's per-code gap and tier 1 cuts do not drop it).
feedbackCode :: SoundFeedback -> Code
feedbackCode = \case
  StepSample -> ImpactOrdinary
  TypingClick -> KeyPress
  MasterChime -> MasterOnChime

#if defined(wasm32_HOST_ARCH)
foreign import javascript unsafe "if (window.TypeWizardAudio) window.TypeWizardAudio.play($1, $2, $3)"
  jsPlay :: Int -> Double -> Double -> IO ()

foreign import javascript unsafe "if (window.TypeWizardAudio) window.TypeWizardAudio.configure($1, $2, $3)"
  jsConfigure :: Bool -> Int -> Bool -> IO ()

foreign import javascript unsafe "if (window.TypeWizardAudio) window.TypeWizardAudio.setClickMuted($1)"
  jsSetClickMuted :: Bool -> IO ()

foreign import javascript unsafe "if (window.TypeWizardAudio) window.TypeWizardAudio.setRush($1)"
  jsSetRush :: Bool -> IO ()

setRush on = liftIO (jsSetRush on)

play c p d = liftIO (jsPlay (codeNumber c) p d)

setClickMuted m = liftIO (jsSetClickMuted m)

configure s = liftIO (jsConfigure s.masterOn s.effectsStep s.typingOn)

#elif defined(HOT_RELOAD)
play c p d = () <$ (jsg ("TypeWizardAudio" :: Text) # ("play" :: Text) $ (codeNumber c, p, d))

setRush on = () <$ (jsg ("TypeWizardAudio" :: Text) # ("setRush" :: Text) $ [on])

configure s = () <$ (jsg ("TypeWizardAudio" :: Text) # ("configure" :: Text) $ (s.masterOn, s.effectsStep, s.typingOn))

setClickMuted m = () <$ (jsg ("TypeWizardAudio" :: Text) # ("setClickMuted" :: Text) $ [m])

#else
play _ _ _ = pure ()

configure _ = pure ()

setClickMuted _ = pure ()

setRush _ = pure ()

#endif
