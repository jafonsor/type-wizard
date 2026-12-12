-- | The sounds the pure game asks for (spec "Sound" sections 2 and 4). The step
-- appends 'SoundEvent's to the state's @soundOut@; the page turns each into a
-- call of @audio.js@ (see @Frontend.Audio@). Haskell reports every event and
-- never filters by the player's choices.
module Game.Sound
  ( SoundKind (..)
  , SoundEvent (..)
  , shotParam
  , stepUp
  , powerNoteDelay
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
  | PointsCollected -- ^ a Plus Sign reaches the counter
  | BoltCollected -- ^ a hex nut reaches the counter
  | ChargeStepUp -- ^ param: the Step reached, 1 to 20
  | Typo -- ^ param: 0 for the Typo, 1 for a further wrong letter while Locked (half gain)
  | BonusLost -- ^ a Typo cleared a Bonus above 0
  | PlayerHit
  | LifeRestored
  | CometShockwave -- ^ a Shockwave Comet's effect, at its Impact
  | CometFreeze
  | CometJackpot
  | PowerPicked -- ^ the second note after the Power Enemy's trill; param: 0 Restore, 1 double Points, 2 Freeze, 3 Push back
  | UpgradeBought -- ^ the purchase's Shot arrives
  | CannotBuy -- ^ a word typed that cannot be bought
  | MenuConfirmed -- ^ a menu word completed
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

-- | The Charge Step up's event for a move from one Step to another: only a rise
-- sounds, and a jump of several Steps sounds the highest (the new Step) alone.
stepUp :: Int -> Int -> Maybe SoundEvent
stepUp old new
  | new > old = Just (SoundEvent ChargeStepUp (fromIntegral new) 0)
  | otherwise = Nothing

-- | Seconds after a Power Enemy's Impact that its second note (and the Life
-- restored of a Restore) sounds: the Impact's trill lasts about 0.2 s.
powerNoteDelay :: Double
powerNoteDelay = 0.22
