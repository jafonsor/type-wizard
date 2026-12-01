-- | Every tunable of the game (spec section 11) as one record, with a field
-- table that gives each field its label, description, default, minimum and
-- maximum, a clamp that keeps a record valid, versioned JSON, and group resets.
-- Pure: no IO, no Reflex. The settings page and the JSON codec are both driven
-- by 'fields'.
module Game.Settings
  ( Settings (..)
  , defaultSettings
    -- * The field table
  , Group (..)
  , groups
  , groupLabel
  , Field (..)
  , Spec (..)
  , NumSpec (..)
  , ColourSpec (..)
  , fields
  , fieldsIn
  , fieldBounds
    -- * Editing and clamping
  , clampSettings
  , setNumber
  , setColour
  , resetGroup
  , resetAll
  , validColour
    -- * Storage format
  , storageKey
  , currentVersion
  , encodeSettings
  , decodeSettings
  , settingsToValue
  , settingsFromValue
  , migrateWith
  ) where

import Data.Aeson (Object, Value (..), eitherDecodeStrict, encode, object, (.=))
import Data.Aeson.Key qualified as Key
import Data.Aeson.KeyMap qualified as KeyMap
import Data.ByteString.Lazy qualified as LBS
import Data.Char (isHexDigit)
import Data.Scientific (fromFloatDigits, toRealFloat)
import Data.Text (Text)
import Data.Text qualified as T
import Data.Text.Encoding (decodeUtf8, encodeUtf8)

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
  deriving stock (Eq, Show)

-- | Defaults from spec sections 9 and 11, as later specs changed them. A
-- changed default also needs a step in 'migrations'.
defaultSettings :: Settings
defaultSettings = Settings
  { startingLives = 3
  , gracePeriod = 2
  , enemiesPerStage = 100
  , firstStage = 1
  , lastStage = 6
  , streakGroupSize = 10
  , intervalStart = 2
  , intervalEnd = 0.7
  , spawnRadius = 0
  , enemySpeed = 1
  , worldHeight = 26
  , cameraTimeConstant = 0.6
  , cameraInset = 0.1
  , playerMargin = 3
  , cameraFollow = 0.1
  , shotDuration = 0.12
  , plusFlyDuration = 1
  , plusHold = 0.15
  , plusStagger = 0.08
  , plusStaggerMax = 1.5
  , plusSpreadRadius = 0.6
  , cursorSnapTime = 0.15
  , cursorSnapScale = 2.5
  , cursorPulseAmount = 0.06
  , cursorPulsePeriod = 0.8
  , maxTickDt = 0.1
  , stage1Colour = "#5ec8e5"
  , stage2Colour = "#6fd68a"
  , stage3Colour = "#d6e06a"
  , stage4Colour = "#f2b45a"
  , stage5Colour = "#ee7f5c"
  , stage6Colour = "#e0577f"
  , playerColour = "#f5f5f5"
  , backgroundColour = "#0e1117"
  , wordPlateOpacity = 0.5
  , dotGridColour = "#2a3140"
  , letterDefaultColour = "#e6e6e6"
  , letterTypedColour = "#6fe08a"
  , letterLockColour = "#ff5c5c"
  , shotStartColour = "#4aa3ff"
  , shotEndColour = "#ff3b3b"
  }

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

real :: Text -> Text -> Text -> Group -> (Settings -> Double) -> (Double -> Settings -> Settings)
     -> (Settings -> Double) -> (Settings -> Double) -> Field
real key label description grp get put lo hi =
  Field key label description grp (Num (NumSpec False (get defaultSettings) lo hi get put))

whole :: Text -> Text -> Text -> Group -> (Settings -> Int) -> (Int -> Settings -> Settings)
      -> (Settings -> Double) -> (Settings -> Double) -> Field
whole key label description grp get put lo hi =
  Field key label description grp
    (Num (NumSpec True (fromIntegral (get defaultSettings)) lo hi (fromIntegral . get) (put . round)))

colour :: Text -> Text -> Text -> (Settings -> Text) -> (Text -> Settings -> Settings) -> Field
colour key label description get put =
  Field key label description Colours (Colour (ColourSpec (get defaultSettings) get put))

-- | Every field, in an order that puts a field after the one its bounds read
-- ('firstStage' before 'lastStage', 'intervalStart' before 'intervalEnd'), so one
-- pass of 'clampSettings' settles the cross-field rules.
fields :: [Field]
fields =
  [ whole "startingLives" "Starting Lives"
      "How many Lives you have when a Round starts; losing the last one ends the Round."
      Rules (.startingLives) (\v s -> s {startingLives = v}) (const 1) (const 10)
  , real "gracePeriod" "Grace Period (s)"
      "How long the Player is safe after a Hit; an Enemy still touching the Player when this ends Hits again."
      Rules (.gracePeriod) (\v s -> s {gracePeriod = v}) (const 0.5) (const 10)
  , whole "enemiesPerStage" "Enemies per Stage"
      "How many Enemies each Stage has before the next starts (the Last Stage never ends); the spawn interval shrinks over them."
      Rules (.enemiesPerStage) (\v s -> s {enemiesPerStage = v}) (const 10) (const 200)
  , whole "firstStage" "First Stage"
      "The Stage a Round starts at, with Words 2 letters longer than its number; raising it above the Last Stage raises that too."
      Rules (.firstStage) (\v s -> s {firstStage = v}) (const 1) (const 6)
  , whole "lastStage" "Last Stage"
      "The highest Stage a Round reaches; it cannot be lower than the First Stage."
      Rules (.lastStage) (\v s -> s {lastStage = v}) (fromIntegral . (.firstStage)) (const 6)
  , whole "streakGroupSize" "Streak group size"
      "How many Kills without a Typo fill the Streak Meter and add 1 to the Bonus; lower means more Points."
      Rules (.streakGroupSize) (\v s -> s {streakGroupSize = v}) (const 2) (const 50)

  , real "intervalStart" "Spawn interval at start (s)"
      "Seconds between Enemies as each Stage begins (a Round's first appears at once); lower is more crowded."
      Spawning (.intervalStart) (\v s -> s {intervalStart = v}) (const 0.5) (const 10)
  , real "intervalEnd" "Spawn interval at end (s)"
      "Seconds between Enemies by the end of each Stage, kept from then on in the Last Stage; never above the start value."
      Spawning (.intervalEnd) (\v s -> s {intervalEnd = v}) (const 0.2) (.intervalStart)
  , real "spawnRadius" "Extra spawn distance (units)"
      "Extra distance added to where Enemies appear off screen; higher means they take longer to show up and arrive."
      Spawning (.spawnRadius) (\v s -> s {spawnRadius = v}) (const 0) (const 5)
  , real "enemySpeed" "Enemy speed (units/s)"
      "How fast Enemies move towards the Player; higher leaves less time to type their Words."
      Spawning (.enemySpeed) (\v s -> s {enemySpeed = v}) (const 0.2) (const 5)

  , real "worldHeight" "World height (units)"
      "How much of the world the screen shows from top to bottom; higher zooms out and spawns Enemies further away."
      Camera (.worldHeight) (\v s -> s {worldHeight = v}) (const 8) (const 60)
  , real "cameraTimeConstant" "Camera time constant (s)"
      "How long a Camera slide, to a Focused Enemy or back, takes to get about two thirds of the way; higher is slower."
      Camera (.cameraTimeConstant) (\v s -> s {cameraTimeConstant = v}) (const 0.05) (const 2)
  , real "cameraInset" "Camera inset (units)"
      "When Focus begins, the Camera tries to bring the whole Word at least this far inside the screen edges."
      Camera (.cameraInset) (\v s -> s {cameraInset = v}) (const 0) (const 6)
  , real "playerMargin" "Player margin (units)"
      "A Camera slide never brings the Player closer to a screen edge than this, even if the Word stays off screen."
      Camera (.playerMargin) (\v s -> s {playerMargin = v}) (const 1) (const 8)
  , real "cameraFollow" "Camera follow"
      "How far towards a Focused Enemy the Camera slides, or further to show its Word; higher spawns Enemies further out."
      Camera (.cameraFollow) (\v s -> s {cameraFollow = v}) (const 0) (const 0.6)

  , real "shotDuration" "Shot duration (s)"
      "How long the Shot takes to reach a killed Enemy, whose square stays on screen until then."
      Animation (.shotDuration) (\v s -> s {shotDuration = v}) (const 0.05) (const 1)
  , real "plusFlyDuration" "Plus Sign fly duration (s)"
      "How long a Plus Sign takes to fly to the Player, where it adds 1 to the Points Counter."
      Animation (.plusFlyDuration) (\v s -> s {plusFlyDuration = v}) (const 0.1) (const 2)
  , real "plusHold" "Plus Sign hold (s)"
      "How long a Kill's Plus Signs wait where they appear before the first one flies to the Player."
      Animation (.plusHold) (\v s -> s {plusHold = v}) (const 0) (const 1)
  , real "plusStagger" "Plus Sign gap (s)"
      "The gap between one Plus Sign leaving and the next, shortened to fit the longest stagger; 0 sends them together."
      Animation (.plusStagger) (\v s -> s {plusStagger = v}) (const 0) (const 0.5)
  , real "plusStaggerMax" "Plus Sign longest stagger (s)"
      "The most time from a Kill's first Plus Sign leaving to its last; 0 sends them all together."
      Animation (.plusStaggerMax) (\v s -> s {plusStaggerMax = v}) (const 0) (const 5)
  , real "plusSpreadRadius" "Plus Sign spread radius (units)"
      "How far from the killed Enemy its Plus Signs can appear, scattered at random; 0 stacks them on one spot."
      Animation (.plusSpreadRadius) (\v s -> s {plusSpreadRadius = v}) (const 0) (const 2)
  , real "cursorSnapTime" "Cursor snap time (s)"
      "How long the Cursor's brackets take to close in on an Enemy when Focus begins."
      Animation (.cursorSnapTime) (\v s -> s {cursorSnapTime = v}) (const 0.05) (const 1)
  , real "cursorSnapScale" "Cursor snap scale"
      "How far apart the Cursor's brackets start, as a multiple of their resting gap; 1 means no closing in."
      Animation (.cursorSnapScale) (\v s -> s {cursorSnapScale = v}) (const 1) (const 5)
  , real "cursorPulseAmount" "Cursor pulse amount"
      "How far the Cursor's brackets move in and out once closed, as a fraction of their gap; 0 keeps them still."
      Animation (.cursorPulseAmount) (\v s -> s {cursorPulseAmount = v}) (const 0) (const 0.3)
  , real "cursorPulsePeriod" "Cursor pulse period (s)"
      "How long one in-and-out pulse of the Cursor takes; higher pulses more slowly."
      Animation (.cursorPulsePeriod) (\v s -> s {cursorPulsePeriod = v}) (const 0.2) (const 3)

  , real "maxTickDt" "Longest tick (s)"
      "The most time the Round can advance in one screen update; a longer gap slows play, and higher allows bigger jumps."
      Timing (.maxTickDt) (\v s -> s {maxTickDt = v}) (const 0.02) (const 0.5)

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

fieldsIn :: Group -> [Field]
fieldsIn g = filter ((== g) . fieldGroup) fields

-- | The bounds a number field has right now, given the other fields.
fieldBounds :: NumSpec -> Settings -> (Double, Double)
fieldBounds n s = (n.numMin s, n.numMax s)

-- | Is it @#rrggbb@ (either case)?
validColour :: Text -> Bool
validColour t = case T.uncons t of
  Just ('#', hex) -> T.length hex == 6 && T.all isHexDigit hex
  _ -> False

clampNum :: NumSpec -> Settings -> Double -> Double
clampNum n s x
  | isNaN x = n.numDefault
  | otherwise = max (n.numMin s) (min (n.numMax s) x')
  where
    x' = if n.integral && not (isInfinite x) then fromIntegral (round x :: Integer) else x

clampField :: Field -> Settings -> Settings
clampField f s = case f.fieldSpec of
  Num n -> n.putNum (clampNum n s (n.getNum s)) s
  Colour c
    | validColour v -> c.putColour (T.toLower v) s
    | otherwise -> c.putColour c.colourDefault s
    where v = c.getColour s

-- | Brings every field inside its bounds, including the cross-field rules
-- (@intervalEnd <= intervalStart@, @lastStage >= firstStage@; the dependent
-- field moves). Idempotent.
clampSettings :: Settings -> Settings
clampSettings s0 = foldl' (flip clampField) s0 fields

-- | Sets a number field (a user edit), clamped, and re-settles the others.
setNumber :: NumSpec -> Double -> Settings -> Settings
setNumber n v s = clampSettings (n.putNum v s)

-- | Sets a colour field; an invalid value leaves it at its default.
setColour :: ColourSpec -> Text -> Settings -> Settings
setColour c v s = clampSettings (c.putColour v s)

-- | Puts every field of the group back to its default.
resetGroup :: Group -> Settings -> Settings
resetGroup g s = clampSettings (foldl' reset s (fieldsIn g))
  where
    reset acc f = case f.fieldSpec of
      Num n -> n.putNum n.numDefault acc
      Colour c -> c.putColour c.colourDefault acc

resetAll :: Settings -> Settings
resetAll = const defaultSettings

-- * Storage format

storageKey :: Text
storageKey = "typewizard.settings"

currentVersion :: Int
currentVersion = 3

settingsToValue :: Settings -> Value
settingsToValue s = object (("version" .= currentVersion) : map pair fields)
  where
    pair f = Key.fromText f.fieldKey .= case f.fieldSpec of
      Num n
        | n.integral -> Number (fromIntegral (round (n.getNum s) :: Int))
        | otherwise -> Number (realToFrac (n.getNum s))
      Colour c -> String (c.getColour s)

encodeSettings :: Settings -> Text
encodeSettings = decodeUtf8 . LBS.toStrict . encode . settingsToValue

-- | Anything unreadable gives the defaults.
decodeSettings :: Text -> Settings
decodeSettings t = case eitherDecodeStrict (encodeUtf8 t) of
  Right v -> settingsFromValue v
  Left _ -> defaultSettings

-- | The version check and the field-by-field read. A missing or wrong-typed
-- field keeps its default; a number out of range is clamped. A version that is
-- not the current one is migrated if 'migrations' reach the current one, and
-- otherwise gives the defaults.
settingsFromValue :: Value -> Settings
settingsFromValue = \case
  Object o
    | Just (Number n) <- KeyMap.lookup "version" o
    , let v = toRealFloat n :: Double
    , v == fromIntegral (round v :: Int)
    , Just o' <- migrateWith migrations (round v) o -> fromObject o'
  _ -> defaultSettings

-- | Migrations, each taking an object of version @n@ to version @n + 1@.
migrations :: [(Int, Object -> Object)]
migrations = [(1, moveOldDefaults), (2, moveCalmerDefaults)]

-- | Version 1 to 2: moves the defaults that changed ('moveDefaults'). The
-- exception is 'intervalStart', which stays if the new value is below the
-- stored 'intervalEnd', because the clamp would then change that customised
-- end.
--
-- Both columns are history: a later change of a default needs its own step.
-- The step also moved @enemiesPerTier@, as records then named
-- 'enemiesPerStage', from 50 to 100. No setting reads the Tier names any more,
-- so what a record holds under them is dropped and the step does not list it.
moveOldDefaults :: Object -> Object
moveOldDefaults o = moveDefaults (filter (not . clampsEnd) changed) o
  where
    changed =
      [ ("worldHeight", 20, 26)
      , ("intervalStart", 3, 2)
      , ("intervalEnd", 1, 0.7)
      , ("plusFlyDuration", 0.5, 1)
      , ("plusHold", 0.1, 0.15)
      ]
    clampsEnd (key, _, new) =
      key == "intervalStart" && any (> new) (storedNumber "intervalEnd" o)

-- | Version 2 to 3: the calmer view's defaults ('moveDefaults'). Both columns
-- are history.
moveCalmerDefaults :: Object -> Object
moveCalmerDefaults = moveDefaults
  [ ("spawnRadius", 1, 0)
  , ("cameraFollow", 0.25, 0.1)
  , ("cameraTimeConstant", 0.25, 0.6)
  , ("cameraInset", 2, 0.1)
  ]

-- | For each (key, old default, new default): a stored value equal to the old
-- default moves to the new one, each on its own; any other value stays, and a
-- missing key stays missing. The page stores the whole record on every load, so
-- a browser that ever ran an older version holds its defaults. Numbers are
-- compared as 'Double's, since version 1 wrote some as the exact binary value
-- (@0.1000000000000000055511151231257827...@).
moveDefaults :: [(Text, Double, Double)] -> Object -> Object
moveDefaults changed o = foldl' move o changed
  where
    move acc (key, old, new)
      | storedNumber key o == Just old =
          KeyMap.insert (Key.fromText key) (Number (fromFloatDigits new)) acc
      | otherwise = acc

storedNumber :: Text -> Object -> Maybe Double
storedNumber key o = case KeyMap.lookup (Key.fromText key) o of
  Just (Number x) -> Just (toRealFloat x)
  _ -> Nothing

-- | Walks an object from @from@ up to 'currentVersion' through the steps;
-- 'Nothing' if a step is missing or the version is newer than this build.
migrateWith :: [(Int, Object -> Object)] -> Int -> Object -> Maybe Object
migrateWith steps from o
  | from == currentVersion = Just o
  | from > currentVersion = Nothing
  | otherwise = do
      step <- lookup from steps
      migrateWith steps (from + 1) (step o)

fromObject :: Object -> Settings
fromObject o = foldl' readField defaultSettings fields
  where
    readField s f = clampField f case (f.fieldSpec, KeyMap.lookup (Key.fromText f.fieldKey) o) of
      (Num n, Just (Number x))
        | not n.integral || isInfinite d || d == fromIntegral (round d :: Int) -> n.putNum d s
        where d = toRealFloat x
      (Colour c, Just (String v)) -> c.putColour v s
      _ -> s
