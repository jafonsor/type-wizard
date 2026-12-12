-- | The sounds the pure game asks for (spec "Sound" sections 2 and 4). The step
-- appends 'SoundEvent's to the state's @soundOut@; the page turns each into a
-- call of @audio.js@ (see @Frontend.Audio@). Haskell reports every event and
-- never filters by the player's choices.
module Game.Sound
  ( SoundKind (..)
  , SoundEvent (..)
  , shotParam
  ) where

-- | What sounded. An Impact is a Shot landing on its Enemy.
data SoundKind
  = ShotFired
  | ImpactOrdinary
  | ImpactArmour -- ^ a Mini-boss's or Boss's Word that is not its last
  | ImpactMiniKill -- ^ a Mini-boss's or Boss's last Word
  | ImpactComet
  | ImpactBolt
  | ImpactPower
  | EnemyExplosion
  deriving stock (Eq, Show, Enum, Bounded)

-- | One sound: its kind, its modulation value (0 when it has none) and its
-- delay in seconds from the input that reported it.
data SoundEvent = SoundEvent
  { soundKind :: SoundKind
  , soundParam :: Double
  , soundDelay :: Double
  }
  deriving stock (Eq, Show)

-- | The Shot fired's pitch value from the Bonus: @Bonus / (Bonus + 30)@, 0 at no
-- Bonus, one half at 30, never above 1.
shotParam :: Int -> Double
shotParam bonus = b / (b + shotParamHalf)
  where b = fromIntegral (max 0 bonus)

-- | The Bonus at which the Shot fired's value is one half.
shotParamHalf :: Double
shotParamHalf = 30
