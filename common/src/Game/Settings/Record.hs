-- | The 'Settings' record itself, apart from "Game.Settings" so that the
-- defaults file can be read at compile time ("Game.Settings.DefaultsFile"),
-- before there are any defaults. A field's name is its key in that file and in
-- storage.
module Game.Settings.Record
  ( Settings (..)
  ) where

import Data.Aeson (FromJSON (..), Options (..), defaultOptions, genericParseJSON)
import Data.Text (Text)
import GHC.Generics (Generic)
import Language.Haskell.TH.Syntax (Lift)

-- | Seconds unless stated; distances in world units.
data Settings = Settings
  { -- Rules
    startingLives :: Int
  , gracePeriod :: Double
  , enemiesPerStage :: Int
  , firstStage :: Int -- ^ 1 to 6
  , lastStage :: Int -- ^ 'firstStage' to 6
  , streakGroupSize :: Int
    -- Spawning
  , intervalStart :: Double
  , intervalEnd :: Double
  , spawnRadius :: Double
  , enemySpeed :: Double
    -- Camera
  , worldHeight :: Double
  , cameraTimeConstant :: Double
  , cameraInset :: Double
  , playerMargin :: Double
  , cameraFollow :: Double
    -- Animation
  , shotDuration :: Double
  , plusFlyDuration :: Double
  , plusHold :: Double
  , plusStagger :: Double -- ^ the gap between two of a Kill's Plus Signs leaving
  , plusStaggerMax :: Double -- ^ the longest time from the first leaving to the last
  , plusSpreadRadius :: Double
  , cursorSnapTime :: Double
  , cursorSnapScale :: Double
  , cursorPulseAmount :: Double
  , cursorPulsePeriod :: Double
    -- Timing
  , maxTickDt :: Double
    -- Colours, as @#rrggbb@
  , stage1Colour :: Text
  , stage2Colour :: Text
  , stage3Colour :: Text
  , stage4Colour :: Text
  , stage5Colour :: Text
  , stage6Colour :: Text
  , playerColour :: Text
  , backgroundColour :: Text
  , wordPlateOpacity :: Double -- ^ of a Word's backing plate (background colour), 0 to 1
  , dotGridColour :: Text
  , letterDefaultColour :: Text
  , letterTypedColour :: Text
  , letterLockColour :: Text
  , shotStartColour :: Text
  , shotEndColour :: Text
  }
  deriving stock (Eq, Show, Generic, Lift)

-- | A complete record only: every field present, none unknown (so a misspelt
-- key cannot leave a default behind unnoticed).
instance FromJSON Settings where
  parseJSON = genericParseJSON defaultOptions {rejectUnknownFields = True}
