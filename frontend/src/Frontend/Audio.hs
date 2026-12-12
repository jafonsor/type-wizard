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
module Frontend.Audio (Code (..), codeNumber, play, configure, feedbackCode) where

import Game.Save (SoundFeedback (..), SoundPrefs (..))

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
  deriving stock (Eq, Show, Enum, Bounded)

-- | The number @audio.js@ knows the sound by.
codeNumber :: Code -> Int
codeNumber = fromEnum

-- | @play code param delay@: the sound, its modulation value (0 when it has
-- none) and its delay in seconds from now.
play :: Code -> Double -> Double -> JSM ()

-- | @configure prefs@: the Settings menu's choices, for @audio.js@ to hold
-- (master on, the effects step 0 to 10, key clicks on). Called at load and on
-- every change of the Save.
configure :: SoundPrefs -> JSM ()

-- | The sound the Settings menu plays for a change of the choices: a sample
-- ordinary Impact for a volume step, one key click for typing on, the Bolt
-- collected two-note for master on (the short chime).
feedbackCode :: SoundFeedback -> Code
feedbackCode = \case
  StepSample -> ImpactOrdinary
  TypingClick -> KeyPress
  MasterChime -> BoltCollected

#if defined(wasm32_HOST_ARCH)
foreign import javascript unsafe "if (window.TypeWizardAudio) window.TypeWizardAudio.play($1, $2, $3)"
  jsPlay :: Int -> Double -> Double -> IO ()

foreign import javascript unsafe "if (window.TypeWizardAudio) window.TypeWizardAudio.configure($1, $2, $3)"
  jsConfigure :: Bool -> Int -> Bool -> IO ()

play c p d = liftIO (jsPlay (codeNumber c) p d)

configure s = liftIO (jsConfigure s.masterOn s.effectsStep s.typingOn)

#elif defined(HOT_RELOAD)
play c p d = () <$ (jsg ("TypeWizardAudio" :: Text) # ("play" :: Text) $ (codeNumber c, p, d))

configure s = () <$ (jsg ("TypeWizardAudio" :: Text) # ("configure" :: Text) $ (s.masterOn, s.effectsStep, s.typingOn))

#else
play _ _ _ = pure ()

configure _ = pure ()

#endif
