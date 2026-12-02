-- | The field table: each setting's key, label, description, group and range.
-- It holds no values: it is given the defaults ('fieldTable'), so that the
-- check of the defaults file can read the ranges before there are any. A range
-- is wide and only stops values that would break the game.
module Game.Settings.Fields
  ( Group (..)
  , groups
  , groupLabel
  , Field (..)
  , Spec (..)
  , NumSpec (..)
  , ColourSpec (..)
  , fieldTable
  , validColour
  ) where

import Data.Char (isHexDigit)
import Data.Text (Text)
import Data.Text qualified as T

import Game.Settings.Record (Settings (..))

-- | The reset groups, in page order.
data Group = Rules | Spawning | Camera | Animation | Timing | Colours
  deriving stock (Eq, Ord, Show, Enum, Bounded)

groups :: [Group]
groups = [minBound .. maxBound]

groupLabel :: Group -> Text
groupLabel = \case
  Rules -> "Rules"
  Spawning -> "Spawning"
  Camera -> "Camera"
  Animation -> "Animation"
  Timing -> "Timing"
  Colours -> "Colours"

data Field = Field
  { fieldKey :: Text -- ^ the JSON key
  , fieldLabel :: Text
  , fieldDescription :: Text
    -- ^ one short sentence for the Player, shown under the control (ADR 0005);
    -- it says what the code does with the value, so it changes with that code
  , fieldGroup :: Group
  , fieldSpec :: Spec
  }

data Spec = Num NumSpec | Colour ColourSpec

-- | A number. Whole-number fields have @integral@; their value is held as a
-- 'Double' here and rounded when stored. The bounds may depend on other fields
-- (the cross-field rules).
data NumSpec = NumSpec
  { integral :: Bool
  , numDefault :: Double
  , numMin :: Settings -> Double
  , numMax :: Settings -> Double
  , getNum :: Settings -> Double
  , putNum :: Double -> Settings -> Settings
  }

-- | A colour, @#rrggbb@.
data ColourSpec = ColourSpec
  { colourDefault :: Text
  , getColour :: Settings -> Text
  , putColour :: Text -> Settings -> Settings
  }

-- | Is it @#rrggbb@ (either case)?
validColour :: Text -> Bool
validColour t = case T.uncons t of
  Just ('#', hex) -> T.length hex == 6 && T.all isHexDigit hex
  _ -> False

-- | Every field, given the defaults, in page order (also the order of the
-- defaults file). A field comes after the one its bounds read ('firstStage'
-- before 'lastStage'), so one pass of 'Game.Settings.clampSettings' settles the
-- cross-field rules. The argument is only read for 'numDefault' and
-- 'colourDefault'.
fieldTable :: Settings -> [Field]
fieldTable defaults =
  [ whole "startingLives" "Starting Lives"
      "How many Lives you have when a Round starts; losing the last one ends the Round."
      Rules (.startingLives) (\v s -> s {startingLives = v}) (const 1) (const 1000)
  , real "gracePeriod" "Grace Period (s)"
      "How long the Player is safe after a Hit; an Enemy still touching the Player when this ends Hits again."
      Rules (.gracePeriod) (\v s -> s {gracePeriod = v}) (const 0) (const 3600)
  , whole "enemiesPerStage" "Enemies per Stage"
      "How many Enemies each Stage has before the next starts (the Last Stage never ends); the spawn interval changes over them."
      Rules (.enemiesPerStage) (\v s -> s {enemiesPerStage = v}) (const 1) (const 100000)
  , whole "firstStage" "First Stage"
      "The Stage a Round starts at, with Words 2 letters longer than its number; raising it above the Last Stage raises that too."
      Rules (.firstStage) (\v s -> s {firstStage = v}) (const 1) (const 6)
  , whole "lastStage" "Last Stage"
      "The Stage a Round climbs no further than (it never goes back down); it cannot be lower than the First Stage."
      Rules (.lastStage) (\v s -> s {lastStage = v}) (fromIntegral . (.firstStage)) (const 6)
  , whole "streakGroupSize" "Streak group size"
      "How many Kills without a Typo fill the Streak Meter and add 1 to the Bonus; lower means more Points."
      Rules (.streakGroupSize) (\v s -> s {streakGroupSize = v}) (const 1) (const 10000)

  , real "intervalStart" "Spawn interval at start (s)"
      "Seconds between Enemies as each Stage begins (a Round's first appears at once); lower is more crowded."
      Spawning (.intervalStart) (\v s -> s {intervalStart = v}) (const 0) (const 3600)
  , real "intervalEnd" "Spawn interval at end (s)"
      "Seconds between Enemies by the end of each Stage, kept from then on in the Last Stage; lower is more crowded."
      Spawning (.intervalEnd) (\v s -> s {intervalEnd = v}) (const 0) (const 3600)
  , real "spawnRadius" "Extra spawn distance (units)"
      "Extra distance added to where Enemies appear off screen; higher means they take longer to show up and arrive."
      Spawning (.spawnRadius) (\v s -> s {spawnRadius = v}) (const 0) (const 100)
  , real "enemySpeed" "Enemy speed (units/s)"
      "How fast Enemies move towards the Player; higher leaves less time to type their Words."
      Spawning (.enemySpeed) (\v s -> s {enemySpeed = v}) (const 0.01) (const 100)

  , real "worldHeight" "World height (units)"
      "How many units the field shows from top to bottom (the HUD keeps its size); higher zooms out and makes Words smaller."
      Camera (.worldHeight) (\v s -> s {worldHeight = v}) (const 4) (const 200)
  , real "cameraTimeConstant" "Camera time constant (s)"
      "How long a Camera slide, to a Focused Enemy or back, takes to get about two thirds of the way; higher is slower."
      Camera (.cameraTimeConstant) (\v s -> s {cameraTimeConstant = v}) (const 0) (const 60)
  , real "cameraInset" "Camera inset (units)"
      "When Focus begins, the Camera tries to bring the whole Word at least this far inside the screen edges."
      Camera (.cameraInset) (\v s -> s {cameraInset = v}) (const 0) (const 100)
  , real "playerMargin" "Player margin (units)"
      "When Focus begins, the Camera never slides the Player closer to an edge than this, even if the Word stays off screen."
      Camera (.playerMargin) (\v s -> s {playerMargin = v}) (const 0) (const 100)
  , real "cameraFollow" "Camera follow"
      "How far towards a Focused Enemy the Camera slides, or further to show its Word; higher spawns Enemies further out."
      Camera (.cameraFollow) (\v s -> s {cameraFollow = v}) (const 0) (const 2)

  , real "shotDuration" "Shot duration (s)"
      "How long the Shot takes to reach a killed Enemy, whose square stays on screen until then."
      Animation (.shotDuration) (\v s -> s {shotDuration = v}) (const 0) (const 60)
  , real "plusFlyDuration" "Plus Sign fly duration (s)"
      "How long a Plus Sign takes to fly to the Player, where it adds 1 to the Points Counter."
      Animation (.plusFlyDuration) (\v s -> s {plusFlyDuration = v}) (const 0) (const 60)
  , real "plusHold" "Plus Sign hold (s)"
      "How long a Kill's Plus Signs wait where they appear before the first one flies to the Player."
      Animation (.plusHold) (\v s -> s {plusHold = v}) (const 0) (const 60)
  , real "plusStagger" "Plus Sign gap (s)"
      "The gap between one Plus Sign leaving and the next, shortened to fit the longest stagger; 0 sends them together."
      Animation (.plusStagger) (\v s -> s {plusStagger = v}) (const 0) (const 60)
  , real "plusStaggerMax" "Plus Sign longest stagger (s)"
      "The most time from a Kill's first Plus Sign leaving to its last; 0 sends them all together."
      Animation (.plusStaggerMax) (\v s -> s {plusStaggerMax = v}) (const 0) (const 60)
  , real "plusSpreadRadius" "Plus Sign spread radius (units)"
      "How far from the killed Enemy its Plus Signs can appear, scattered at random; 0 stacks them on one spot."
      Animation (.plusSpreadRadius) (\v s -> s {plusSpreadRadius = v}) (const 0) (const 100)
  , real "cursorSnapTime" "Cursor snap time (s)"
      "How long the Cursor's brackets take to close in on an Enemy when Focus begins."
      Animation (.cursorSnapTime) (\v s -> s {cursorSnapTime = v}) (const 0) (const 60)
  , real "cursorSnapScale" "Cursor snap scale"
      "How far apart the Cursor's brackets start, as a multiple of their resting gap; 1 means no closing in."
      Animation (.cursorSnapScale) (\v s -> s {cursorSnapScale = v}) (const 0) (const 100)
  , real "cursorPulseAmount" "Cursor pulse amount"
      "How far the Cursor's brackets move in and out once closed, as a fraction of their gap; 0 keeps them still."
      Animation (.cursorPulseAmount) (\v s -> s {cursorPulseAmount = v}) (const 0) (const 10)
  , real "cursorPulsePeriod" "Cursor pulse period (s)"
      "How long one in-and-out pulse of the Cursor takes; higher pulses more slowly."
      Animation (.cursorPulsePeriod) (\v s -> s {cursorPulsePeriod = v}) (const 0.01) (const 60)

  , real "maxTickDt" "Longest tick (s)"
      "The most time the Round can advance in one screen update; a longer gap slows play, and higher allows bigger jumps."
      Timing (.maxTickDt) (\v s -> s {maxTickDt = v}) (const 0.001) (const 10)

  , colour "stage1Colour" "Stage 1"
      "The colour of the squares of Enemies in Stage 1, whose Words have 3 letters."
      (.stage1Colour) (\v s -> s {stage1Colour = v})
  , colour "stage2Colour" "Stage 2"
      "The colour of the squares of Enemies in Stage 2, whose Words have 4 letters."
      (.stage2Colour) (\v s -> s {stage2Colour = v})
  , colour "stage3Colour" "Stage 3"
      "The colour of the squares of Enemies in Stage 3, whose Words have 5 letters."
      (.stage3Colour) (\v s -> s {stage3Colour = v})
  , colour "stage4Colour" "Stage 4"
      "The colour of the squares of Enemies in Stage 4, whose Words have 6 letters."
      (.stage4Colour) (\v s -> s {stage4Colour = v})
  , colour "stage5Colour" "Stage 5"
      "The colour of the squares of Enemies in Stage 5, whose Words have 7 letters."
      (.stage5Colour) (\v s -> s {stage5Colour = v})
  , colour "stage6Colour" "Stage 6"
      "The colour of the squares of Enemies in Stage 6, whose Words have 8 letters."
      (.stage6Colour) (\v s -> s {stage6Colour = v})
  , colour "playerColour" "Player"
      "The colour of the Player's square."
      (.playerColour) (\v s -> s {playerColour = v})
  , colour "backgroundColour" "Background"
      "The colour of the background during a Round, and of the plate behind each Word."
      (.backgroundColour) (\v s -> s {backgroundColour = v})
  , real "wordPlateOpacity" "Word plate opacity"
      "How solid the background-coloured plate behind each Word is: 0 is invisible, 1 hides what is behind it."
      Colours (.wordPlateOpacity) (\v s -> s {wordPlateOpacity = v}) (const 0) (const 1)
  , colour "dotGridColour" "Dot grid"
      "The colour of the grid of dots on the background."
      (.dotGridColour) (\v s -> s {dotGridColour = v})
  , colour "letterDefaultColour" "Letter"
      "The colour of letters still to be typed in Words, and of the Points, Total and Streak lines."
      (.letterDefaultColour) (\v s -> s {letterDefaultColour = v})
  , colour "letterTypedColour" "Letter typed"
      "The colour of the typed letters of the Focused Word, and of the Cursor outside Lock."
      (.letterTypedColour) (\v s -> s {letterTypedColour = v})
  , colour "letterLockColour" "Letter Lock-expected"
      "During Lock, the colour of the letter you must type next, and of the Cursor."
      (.letterLockColour) (\v s -> s {letterLockColour = v})
  , colour "shotStartColour" "Shot ramp start"
      "The Shot, Plus Signs, Streak Meter and +N Bonus start at this colour and shift to the end one as the Streak grows."
      (.shotStartColour) (\v s -> s {shotStartColour = v})
  , colour "shotEndColour" "Shot ramp end"
      "The colour the Shot, Plus Signs, Streak Meter and +N Bonus reach once one Streak has filled the Meter 10 times."
      (.shotEndColour) (\v s -> s {shotEndColour = v})
  ]
  where
    real :: Text -> Text -> Text -> Group -> (Settings -> Double) -> (Double -> Settings -> Settings)
         -> (Settings -> Double) -> (Settings -> Double) -> Field
    real key label description grp get put lo hi =
      Field key label description grp (Num (NumSpec False (get defaults) lo hi get put))

    whole :: Text -> Text -> Text -> Group -> (Settings -> Int) -> (Int -> Settings -> Settings)
          -> (Settings -> Double) -> (Settings -> Double) -> Field
    whole key label description grp get put lo hi =
      Field key label description grp
        (Num (NumSpec True (fromIntegral (get defaults)) lo hi (fromIntegral . get) (put . round)))

    colour :: Text -> Text -> Text -> (Settings -> Text) -> (Text -> Settings -> Settings) -> Field
    colour key label description get put =
      Field key label description Colours (Colour (ColourSpec (get defaults) get put))
