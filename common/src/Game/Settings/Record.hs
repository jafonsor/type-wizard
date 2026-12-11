-- | The 'Settings' record itself, apart from "Game.Settings" so that the
-- defaults file can be read at compile time ("Game.Settings.DefaultsFile"),
-- before there are any defaults. A field's name is its key in that file and in
-- storage.
module Game.Settings.Record
  ( Settings (..)
  , stageCount
  , stageColumns
  , stageKey
  ) where

import Control.Monad (forM, when)
import Data.Aeson (FromJSON (..), Options (..), Value (..), defaultOptions, genericParseJSON, withObject, (.:))
import Data.Aeson.Key qualified as Key
import Data.Aeson.KeyMap qualified as KeyMap
import Data.Text (Text)
import Data.Text qualified as T
import Data.Aeson.Types (Parser)
import GHC.Exts (fromList)
import GHC.Generics (Generic)
import Language.Haskell.TH.Syntax (Lift)

-- | Seconds unless stated; distances in world units.
data Settings = Settings
  { -- Rules
    startingLives :: Int
  , gracePeriod :: Double
  , streakGroupSize :: Int
    -- Spawning
  , breather :: Double -- ^ the pause between two Waves, in seconds
  , wavePaceStart :: Double -- ^ the pace at the start of a Stage's Wave time, in percent of its average
  , wavePaceEnd :: Double -- ^ and at the end of it
  , hitDistance :: Double -- ^ between centres, for an ordinary Enemy
  , miniHitDistance :: Double -- ^ the same for a Mini-boss
  , bossHitDistance :: Double -- ^ and for a Boss
  , extraLettersMin :: Int -- ^ the fewest letters of an Extra Enemy's Word
  , extraLettersMax :: Int -- ^ and the most
  , boltEnemies :: Int -- ^ the Bolt Enemies in each Stage, each in place of an ordinary spawn
  , powerEnemies :: Int -- ^ the Power Enemies in each Stage, each in place of an ordinary spawn that is not a Bolt Enemy
  , cometsPerStage :: Int -- ^ the Comets in each Stage from the next one on (once a kind is bought), each in place of an ordinary spawn that is no Bolt or Power Enemy
    -- Stages: the 18 rows of the Stage table, one list per column, Stage 1 first
  , stagePaces :: [Double] -- ^ words per minute, averaged over the Stage
  , stageLengths :: [Double] -- ^ seconds: three Waves and two breathers
  , stageWordLetters :: [Int] -- ^ the letters of an ordinary Enemy's Word
  , stageMinis :: [Int] -- ^ the Mini-bosses among the Stage's Waves
  , stageBossWords :: [Int] -- ^ the Words of the Stage's Boss
  , stageSpeeds :: [Double] -- ^ Enemy speed, units per second
  , stageExtraLetters :: [Double] -- ^ the letters of a Stage's Extra Enemies, in percent of the letters its pace brings
    -- Mini-bosses and Bosses
  , miniBossWords :: Int -- ^ the Words of a Mini-boss
  , miniLongerChance :: Double -- ^ the chance, in percent, that a Mini-boss's Word is longer than the Stage's letters
  , miniLongerMax :: Int -- ^ the most letters it is longer by
  , miniApproach :: Double -- ^ the time a Mini-boss takes to reach the Player, as a multiple of the time typing its characters at the Stage's pace takes
  , miniPushback :: Double -- ^ how far a Hit slides a Mini-boss, in percent of the way from where it is to the edge of the default view
    -- Upgrades and Prices (the Trader Outpost)
  , lifePerRank :: Int -- ^ the Lives one rank of Maximum Life adds
  , outpostLifeRanks :: Int -- ^ the most ranks of Maximum Life a Round buys at the Trader Outpost
  , gracePerRank :: Double -- ^ the seconds one rank of Grace Period adds to the Grace Period
  , outpostGraceRanks :: Int -- ^ the most ranks of Grace Period a Round buys at the Trader Outpost
  , slowerPerRank :: Double -- ^ the percent one rank of slower Enemy movement takes off every Enemy's speed (ranks add up)
  , outpostSlowerRanks :: Int -- ^ the most ranks of slower Enemy movement a Round buys at the Trader Outpost
  , pointsPerRank :: Double -- ^ the percent one rank of More Points adds to every award (ranks add up)
  , outpostPointsRanks :: Int -- ^ the most ranks of More Points a Round buys at the Trader Outpost
  , hangarLifeRanks :: Int -- ^ the most permanent ranks of Maximum Life the Hangar sells
  , hangarGraceRanks :: Int -- ^ the most permanent ranks of Grace Period the Hangar sells
  , hangarSlowerRanks :: Int -- ^ the most permanent ranks of slower Enemy movement the Hangar sells
  , hangarPointsRanks :: Int -- ^ the most permanent ranks of More Points the Hangar sells
  , upgradeRankPrice :: Int -- ^ the Points of the first rank of an Upgrade
  , upgradeRankStep :: Int -- ^ what each rank of that Upgrade already bought adds to its price
  , restorePrice :: Int -- ^ the Points of the first restore of a Life
  , restoreStep :: Int -- ^ what each restore already bought adds to its price
  , hangarPrice1 :: Int -- ^ the Bolts of the first Hangar rank of an Upgrade
  , hangarPrice2 :: Int -- ^ the Bolts of the second
  , hangarPrice3 :: Int -- ^ the Bolts of the third
  , bombPrice :: Int -- ^ the Points of the first Bomb of a Round
  , bombStep :: Int -- ^ what each Bomb already bought this Round adds to its price
  , extraPrice1 :: Int -- ^ the Points of the first extra Power Enemy bought in a Break
  , extraPrice2 :: Int -- ^ the Points of the second
  , extraPrice3 :: Int -- ^ the Points of the third (a Break buys no more than these three)
  , cometKindPrice :: Int -- ^ the Points of a Comet kind, once a Round
  , cometRankPrice :: Int -- ^ the Points of the first rank of a Comet kind
  , cometRankStep :: Int -- ^ what each rank of that kind already bought adds to its price
  , cometUnlockPrice :: Int -- ^ the Bolts that unlock a Comet kind in the Hangar
  , restoreUnlockPrice :: Int -- ^ the Bolts that unlock the Restore a Life Power in the Hangar
  , freezeUnlockPrice :: Int -- ^ the Bolts that unlock the Freeze Power
  , pushUnlockPrice :: Int -- ^ the Bolts that unlock the Push back Power
  , doubleUnlockPrice :: Int -- ^ the Bolts that unlock the Double Points Power
    -- Bombs
  , bombsHeld :: Int -- ^ the most Bombs held at once
  , bombWords :: Int -- ^ the Words of a Bomb Challenge
  , bombLettersMin :: Int -- ^ the fewest letters of a Challenge Word
  , bombLettersMax :: Int -- ^ the most letters of a Challenge Word
  , bombRadiusMin :: Double -- ^ the blast's radius at the lowest challenge speed, and after a Typo (units)
  , bombRadiusMax :: Double -- ^ the radius at the highest speed (units)
  , bombSpeedMin :: Double -- ^ the challenge speed, in percent of the Stage's pace, at or below which the radius is the lowest
  , bombSpeedMax :: Double -- ^ the speed, in percent, at or above which the radius is the highest
    -- Charge
  , chargeHold :: Double -- ^ seconds the Sticky Fill holds once the fill is below it
  , chargeSlide :: Double -- ^ how many Steps a second faster than the drain the Sticky Fill then slides down
  , rhythmFill :: Double -- ^ seconds of steady typing that fill the Rhythm once
  , rhythmGap :: Double -- ^ the longest gap between two correct letters that still counts as steady typing (s)
  , bonusFirst :: Int -- ^ the Bonus a full Rhythm pays at Charge Step 1 (the Steps between go up in even groups)
  , bonusLast :: Int -- ^ the Bonus a full Rhythm pays at Charge Step 20
  , chargeThrobPeriod :: Double -- ^ seconds one throb of the Charge Step's border takes
  , chargeThrobPeak :: Double -- ^ the top of the border's throb wave (the wave runs from 0.3 of it up to it), times the Rhythm's fill
  , chargeBorderThickness :: Double -- ^ how thick that border is at its fullest, in HUD units
  , chargeHaloReach :: Double -- ^ how far the soft halo round it spills outside the cell at its fullest, in HUD units
    -- Powers
  , doubleSecondsStep1 :: Double -- ^ seconds of double Points at Charge Step 1 (the Steps between are even)
  , doubleSecondsStep20 :: Double -- ^ at Step 20
  , reachStep1 :: Double -- ^ units from the Player that Freeze and Push back reach at Charge Step 1 (the Steps between are even)
  , reachStep20 :: Double -- ^ at Step 20
  , freezeSeconds :: Double -- ^ seconds an Enemy within reach is frozen for
  , pushDistance :: Double -- ^ units an Enemy within reach is pushed away from the Player
    -- Comets
  , cometSpeed :: Double -- ^ a Comet's speed, as a multiple of its Stage's Enemy speed
  , cometSymbolsMin :: Int -- ^ the fewest symbols of a Comet's Word
  , cometSymbolsMax :: Int -- ^ the most symbols of a Comet's Word
  , cometReachStep1 :: Double -- ^ units from where a Comet dies that its effect reaches, at Charge Step 1 (the Steps between are even)
  , cometReachStep20 :: Double -- ^ at Step 20
  , shockwavePush :: Double -- ^ units a Shockwave Comet pushes each Enemy in reach away from the Player, with no ranks
  , shockwaveStep :: Double -- ^ the units each rank of Shockwave adds
  , freezeCometSeconds :: Double -- ^ seconds a Freeze Comet stops each Enemy in reach, with no ranks
  , freezeCometStep :: Double -- ^ the seconds each rank of Freeze adds
  , jackpotSeconds :: Double -- ^ seconds a Jackpot Comet doubles what each Enemy in reach awards, with no ranks
  , jackpotStep :: Double -- ^ the seconds each rank of Jackpot adds
  , cometRanks :: Int -- ^ the most ranks of a Comet kind a Round buys at the Trader Outpost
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
  , explodeReturnTime :: Double -- ^ seconds a bought item's Enemy is gone in a menu before it returns
  , floatPixels :: Double -- ^ field pixels a menu Enemy's sprite floats toward and away from the ship
  , shakeTime :: Double -- ^ seconds a menu Enemy shakes when its word cannot be bought
  , rangeFade :: Double -- ^ seconds the Focus circle takes to fade out on a Typo or a Tab
  , starHueEase :: Double -- ^ seconds the stars take to settle on the hue of the Charge Step
  , otherWordsPercent :: Double -- ^ the percent of its brightness a Word keeps while the Player types another
  , unaffordablePercent :: Double -- ^ the percent opacity of a menu Enemy the Player cannot pay for
    -- Timing
  , maxTickDt :: Double
    -- Colours, as @#rrggbb@
  , stage1Colour :: Text -- ^ the colour of Stages 1 to 3
  , stage2Colour :: Text
  , stage3Colour :: Text
  , stage4Colour :: Text
  , stage5Colour :: Text
  , stage6Colour :: Text
  , playerColour :: Text
  , backgroundColour :: Text
  , wordPlateOpacity :: Double -- ^ of a Word's backing plate (background colour), 0 to 1
  , spaceSpeedFactor :: Double -- ^ how many times faster Enemies and stars move while Space is held (a Speed-up)
  , rushStarFactor :: Double -- ^ how many times faster stars move than the idle drift while Space is held; their streaks are that long
  , chargeBehindOpacity :: Double -- ^ the percent opacity of the Charge bar while an Enemy body or Word is behind it
  , chargeFade :: Double -- ^ seconds the Charge bar takes to fade to or from that opacity
  , counterOpacity :: Double -- ^ of the Watermark (the Points or Bolts number behind the ship), as a percentage, 0 to 100
  , starColour :: Text
  , letterDefaultColour :: Text
  , letterTypedColour :: Text
  , letterLockColour :: Text
  , shotStartColour :: Text
  , shotEndColour :: Text
    -- Testing shortcuts: kept out of the defaults file (it is always 1 there)
  , startingStage :: Int
  , savedBolts :: Int -- ^ the Bolts the saved progress is set to when this changes to more than 0
  }
  deriving stock (Eq, Show, Generic, Lift)

-- | The Stages there are.
stageCount :: Int
stageCount = 18

-- | The columns of the Stage table, as the last part of a Stage's key
-- (@stage3Pace@), and the record field each fills.
stageColumns :: [(Text, Text)]
stageColumns =
  [ ("Pace", "stagePaces"), ("Length", "stageLengths"), ("Letters", "stageWordLetters"), ("Minis", "stageMinis"), ("Boss", "stageBossWords"), ("Speed", "stageSpeeds")
  , ("Extra", "stageExtraLetters") ]

-- | A Stage's key for a column: @stageKey 3 "Pace"@ is @stage3Pace@.
stageKey :: Int -> Text -> Text
stageKey n column = "stage" <> T.pack (show n) <> column

-- | A complete record only: every field present, none unknown (so a misspelt
-- key cannot leave a default behind unnoticed). The Stage table is flat in the
-- file, one key per cell (@stage3Pace@), and each column is gathered into its
-- list here. @startingStage@ and @savedBolts@ are testing shortcuts: they are not in the file, and
-- a Round of the defaults starts at Stage 1 with the saved Bolts left alone.
instance FromJSON Settings where
  parseJSON = withObject "Settings" \o -> do
    let shortcuts = "startingStage" : "savedBolts" : map snd stageColumns
    when (any (\k -> KeyMap.member (Key.fromText k) o) shortcuts) $
      fail "startingStage, savedBolts and the Stage lists are not in the defaults file"
    columns <- forM stageColumns \(column, listKey) -> do
      cells <- forM [1 .. stageCount] \n -> (o .: Key.fromText (stageKey n column) :: Parser Value)
      pure (Key.fromText listKey, Array (fromList cells))
    let cellKeys = [ Key.fromText (stageKey n column) | n <- [1 .. stageCount], (column, _) <- stageColumns ]
        rest = foldr KeyMap.delete o cellKeys
        whole = KeyMap.union (KeyMap.fromList (("startingStage", Number 1) : ("savedBolts", Number 0) : columns)) rest
    genericParseJSON defaultOptions {rejectUnknownFields = True} (Object whole)
