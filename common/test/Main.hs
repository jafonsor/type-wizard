module Main (main) where

import Control.Monad (unless)
import Data.Aeson (Value (..), decode, object, (.=))
import Data.Aeson.Key qualified as Key
import Data.Aeson.KeyMap qualified as KeyMap
import Data.Char (isUpper)
import Data.Text (Text)
import Data.Text qualified as T
import Data.Text.Encoding qualified as T
import Data.ByteString.Lazy qualified as LBS
import Test.HUnit

import Game.Save qualified as Save
import Game.Settings
import AnimationTests (animationTests)
import CameraTests (cameraTests)
import CursorTests (cursorTests)
import FeedbackTests (feedbackTests)
import HitTests (hitTests)
import SceneTests (sceneTests)
import ScoringTests (scoringTests)
import StateTests (stateTests)
import TypingTests (typingTests)
import VisibilityTests (visibilityTests)
import WordsTests (wordsTests)

main :: IO ()
main = do
  result <- runTestTT (TestList [settingsTests, migrationTests, saveTests, wordsTests, stateTests, typingTests, scoringTests, hitTests, sceneTests, animationTests, cameraTests, cursorTests, feedbackTests, visibilityTests])
  unless (errors result == 0 && failures result == 0) (ioError (userError "tests failed"))

field :: Text -> Field
field k = case filter ((== k) . (.fieldKey)) fields of
  f : _ -> f
  [] -> error ("no field " <> T.unpack k)

num :: Text -> NumSpec
num k = case (field k).fieldSpec of
  Num n -> n
  Colour _ -> error "not a number"

col :: Text -> ColourSpec
col k = case (field k).fieldSpec of
  Colour c -> c
  Num _ -> error "not a colour"

-- | Edit a number field the way the page does.
edit :: Text -> Double -> Settings -> Settings
edit k = setNumber (num k)

settingsTests :: Test
settingsTests = TestLabel "settings" $ TestList
  [ "defaults are inside their bounds" ~: clampSettings defaultSettings @?= defaultSettings
  , "every number field's default is within its min and max" ~:
      sequence_ [ assertBool (T.unpack f.fieldKey) (lo <= n.numDefault && n.numDefault <= hi)
                | f <- fields, Num n <- [f.fieldSpec], let (lo, hi) = fieldBounds n defaultSettings ]
  , "there are 27 numbers and 14 colours (spec section 11, less the Word lookahead)" ~:
      (length [ () | f <- fields, Num _ <- [f.fieldSpec] ], length [ () | f <- fields, Colour _ <- [f.fieldSpec] ]) @?= (27, 14)
  , "field keys are unique" ~: length (uniq (map (.fieldKey) fields)) @?= length fields
  , "every field has a description (ADR 0005)" ~:
      [ f.fieldKey | f <- fields, T.null (T.strip f.fieldDescription) ] @?= []
  , "every description is one short sentence" ~:
      [ f.fieldKey | f <- fields, not (oneShortSentence f.fieldDescription) ] @?= []
  , "no two fields share a description" ~:
      length (uniq (map (.fieldDescription) fields)) @?= length fields
  , "no description names a stored key" ~:
      [ (f.fieldKey, k) | f <- fields, k <- map (.fieldKey) fields, k `T.isInfixOf` f.fieldDescription ] @?= []
  , "defaults match spec sections 9 and 11" ~: do
      defaultSettings.startingLives @?= 3
      defaultSettings.shotDuration @?= 0.12
      defaultSettings.maxTickDt @?= 0.1
      defaultSettings.stage1Colour @?= "#5ec8e5"
      defaultSettings.shotEndColour @?= "#ff3b3b"
  , "the game-improvements defaults: zoomed out, longer Stages, denser spawning" ~: do
      defaultSettings.worldHeight @?= 26
      defaultSettings.enemiesPerStage @?= 100
      defaultSettings.intervalStart @?= 2
      defaultSettings.intervalEnd @?= 0.7
  , "the new defaults sit inside their ranges (world height 8 to 60, per Stage 10 to 200)" ~: do
      let b k = fieldBounds (num k) defaultSettings
      b "worldHeight" @?= (8, 60)
      b "enemiesPerStage" @?= (10, 200)
      b "intervalStart" @?= (0.5, 10)
      b "intervalEnd" @?= (0.2, 2)

  , "the Stage rules: whole Rules numbers with their labels, defaults 100, 1 and 6" ~: do
      let keys = ["enemiesPerStage", "firstStage", "lastStage"]
      map (\k -> (field k).fieldLabel) keys @?= ["Enemies per Stage", "First Stage", "Last Stage"]
      sequence_ [ ((field k).fieldGroup, (num k).integral) @?= (Rules, True) | k <- keys ]
      map (`numberOf` defaultSettings) keys @?= [100, 1, 6]
  , "the First and Last Stage run from 1 to 6, the Last from the First" ~: do
      fieldBounds (num "firstStage") defaultSettings @?= (1, 6)
      fieldBounds (num "lastStage") defaultSettings @?= (1, 6)
      fieldBounds (num "lastStage") (edit "firstStage" 4 defaultSettings) @?= (4, 6)
      map (\x -> (edit "firstStage" x defaultSettings).firstStage) [0, 9] @?= [1, 6]
  , "the six Stage colours: Colours fields labelled Stage 1 to Stage 6, with today's colours in order" ~: do
      let colours = map stageColourField stages
      map (.fieldLabel) colours @?= map (\n -> "Stage " <> tshow n) stages
      map (.fieldGroup) colours @?= replicate 6 Colours
      map (\f -> (col f.fieldKey).colourDefault) colours
        @?= ["#5ec8e5", "#6fd68a", "#d6e06a", "#f2b45a", "#ee7f5c", "#e0577f"]
  , "each Stage colour's sentence names its Stage and that Stage's letters" ~:
      map (\n -> (stageColourField n).fieldDescription) stages
        @?= map (\n -> "The colour of the squares of Enemies in Stage " <> tshow n <> ", whose Words have "
                         <> tshow (n + 2) <> " letters.") stages
  , "the stored record holds the Stage settings under their Stage names" ~:
      let record = encodeSettings (edit "firstStage" 2 (edit "lastStage" 5 (edit "enemiesPerStage" 30 defaultSettings)))
      in map (`lookupKey` record) ["enemiesPerStage", "firstStage", "lastStage", "stage1Colour", "stage6Colour"]
           @?= map Just [Number 30, Number 2, Number 5, String "#5ec8e5", String "#e0577f"]

  , "the Camera follow setting: default and range (calmer view, section 2)" ~: do
      defaultSettings.cameraFollow @?= 0.1
      fieldBounds (num "cameraFollow") defaultSettings @?= (0, 0.6)
  , "the calmer-view defaults: slower Camera, small inset, no extra spawn distance" ~:
      (defaultSettings.cameraTimeConstant, defaultSettings.cameraInset, defaultSettings.spawnRadius)
        @?= (0.6, 0.1, 0)
  , "the calmer-view ranges are unchanged" ~: do
      let b k = fieldBounds (num k) defaultSettings
      map b ["cameraTimeConstant", "cameraInset", "spawnRadius"] @?= [(0.05, 2), (0, 6), (0, 5)]

  , "the Cursor settings: defaults and ranges (spec section 4)" ~: do
      defaultSettings.cursorSnapTime @?= 0.15
      defaultSettings.cursorSnapScale @?= 2.5
      defaultSettings.cursorPulseAmount @?= 0.06
      defaultSettings.cursorPulsePeriod @?= 0.8
      let b k = fieldBounds (num k) defaultSettings
      b "cursorSnapTime" @?= (0.05, 1)
      b "cursorSnapScale" @?= (1, 5)
      b "cursorPulseAmount" @?= (0, 0.3)
      b "cursorPulsePeriod" @?= (0.2, 3)

  , "the Plus Sign stagger settings: Animation numbers, defaults 0.08 and 1.5, ranges 0 to 0.5 and 0 to 5" ~: do
      sequence_ [ ((field k).fieldGroup, (num k).integral) @?= (Animation, False) | k <- ["plusStagger", "plusStaggerMax"] ]
      map (\k -> (field k).fieldLabel) ["plusStagger", "plusStaggerMax"] @?= ["Plus Sign gap (s)", "Plus Sign longest stagger (s)"]
      (defaultSettings.plusStagger, defaultSettings.plusStaggerMax) @?= (0.08, 1.5)
      fieldBounds (num "plusStagger") defaultSettings @?= (0, 0.5)
      fieldBounds (num "plusStaggerMax") defaultSettings @?= (0, 5)
  , "a saved record without the stagger keys loads with their defaults, keeping the rest" ~:
      sequence_
        [ decodeSettings ("{\"version\":" <> v <> ",\"plusHold\":0.3}")
            @?= (edit "plusHold" 0.3 defaultSettings) { plusStagger = 0.08, plusStaggerMax = 1.5 }
        | v <- ["1", "2", "3"] ]
  , "stored stagger settings are read, and clamped to their ranges" ~: do
      let load k x = numberOf k (decodeSettings ("{\"version\":2,\"" <> k <> "\":" <> x <> "}"))
      map (load "plusStagger") ["0", "0.2", "0.5", "3", "-1"] @?= [0, 0.2, 0.5, 0.5, 0]
      map (load "plusStaggerMax") ["0", "2.5", "5", "9", "-1"] @?= [0, 2.5, 5, 5, 0]
  , "reset Animation restores the stagger settings" ~:
      let s = resetGroup Animation (edit "plusStagger" 0.4 (edit "plusStaggerMax" 4 defaultSettings))
      in (s.plusStagger, s.plusStaggerMax) @?= (0.08, 1.5)

  , "the Word plate opacity setting: a Colours number, default 0.5, range 0 to 1" ~: do
      let f = field "wordPlateOpacity"
      (f.fieldLabel, f.fieldGroup) @?= ("Word plate opacity", Colours)
      (num "wordPlateOpacity").integral @?= False
      defaultSettings.wordPlateOpacity @?= 0.5
      fieldBounds (num "wordPlateOpacity") defaultSettings @?= (0, 1)
  , "a saved record without wordPlateOpacity loads with the default, keeping the rest" ~:
      decodeSettings "{\"version\":2,\"startingLives\":5}"
        @?= (edit "startingLives" 5 defaultSettings) { wordPlateOpacity = 0.5 }
  , "a stored wordPlateOpacity is read, and clamped to 0 to 1" ~:
      [ (decodeSettings ("{\"version\":2,\"wordPlateOpacity\":" <> x <> "}")).wordPlateOpacity | x <- ["0", "0.2", "1", "3", "-1"] ]
        @?= ([0, 0.2, 1, 1, 0] :: [Double])

  , "an edit above the max clamps to the max" ~: (edit "startingLives" 99 defaultSettings).startingLives @?= 10
  , "an edit below the min clamps to the min" ~: (edit "gracePeriod" 0 defaultSettings).gracePeriod @?= 0.5
  , "a whole-number field rounds" ~: (edit "enemiesPerStage" 20.6 defaultSettings).enemiesPerStage @?= 21
  , "clamping is idempotent" ~:
      let s = clampSettings defaultSettings {startingLives = 500, intervalEnd = 9, lastStage = 0}
      in clampSettings s @?= s

  , "intervalEnd is clamped to intervalStart when intervalStart drops" ~:
      let s = edit "intervalStart" 0.5 (edit "intervalEnd" 1 defaultSettings)
      in (s.intervalStart, s.intervalEnd) @?= (0.5, 0.5)
  , "intervalEnd cannot be set above intervalStart" ~:
      (edit "intervalEnd" 9 defaultSettings).intervalEnd @?= 2
  , "intervalEnd's max follows intervalStart" ~:
      snd (fieldBounds (num "intervalEnd") (edit "intervalStart" 7 defaultSettings)) @?= 7
  , "lastStage is raised to firstStage when firstStage rises past it" ~:
      let s = edit "firstStage" 6 (edit "lastStage" 3 defaultSettings)
      in (s.firstStage, s.lastStage) @?= (6, 6)
  , "lastStage cannot be set below firstStage" ~:
      (edit "lastStage" 1 (edit "firstStage" 4 defaultSettings)).lastStage @?= 4
  , "an invalid colour edit falls back to the default" ~:
      (setColour (col "playerColour") "red" defaultSettings).playerColour @?= "#f5f5f5"
  , "a colour edit is lower-cased" ~:
      (setColour (col "playerColour") "#ABCDEF" defaultSettings).playerColour @?= "#abcdef"

  , "reset Rules touches only Rules" ~:
      let s = edit "startingLives" 7 (edit "enemySpeed" 4 defaultSettings)
          r = resetGroup Rules s
      in (r.startingLives, r.enemySpeed) @?= (3, 4)
  , "reset Spawning touches only Spawning" ~:
      let s = edit "startingLives" 7 (edit "enemySpeed" 4 defaultSettings)
          r = resetGroup Spawning s
      in (r.startingLives, r.enemySpeed) @?= (7, 1)
  , "reset Camera, Animation, Timing, Colours" ~: do
      let s = edit "worldHeight" 30 $ edit "shotDuration" 0.9 $ edit "maxTickDt" 0.4
                $ edit "wordPlateOpacity" 0.9 $ setColour (col "dotGridColour") "#123456" defaultSettings
      (resetGroup Camera s).worldHeight @?= 26
      (resetGroup Camera s).shotDuration @?= 0.9
      (resetGroup Animation s).shotDuration @?= 0.12
      (resetGroup Timing s).maxTickDt @?= 0.1
      (resetGroup Colours s).dotGridColour @?= "#2a3140"
      (resetGroup Colours s).wordPlateOpacity @?= 0.5
      (resetGroup Camera s).wordPlateOpacity @?= 0.9
      (resetGroup Colours s).worldHeight @?= 30
  , "every group reset, applied to a fully edited record, gives the defaults back" ~:
      let wild = foldr (\f s -> case f.fieldSpec of
                                  Num n -> setNumber n 1e9 s
                                  Colour c -> setColour c "#010203" s) defaultSettings fields
      in foldr resetGroup wild groups @?= defaultSettings
  , "reset all" ~: resetAll (edit "startingLives" 7 defaultSettings) @?= defaultSettings

  , "codec round trip, defaults" ~: decodeSettings (encodeSettings defaultSettings) @?= defaultSettings
  , "codec round trip, edited" ~:
      let s = edit "intervalStart" 4.25 $ edit "spawnRadius" 2.5 $ edit "plusSpreadRadius" 1.5
                $ edit "plusStagger" 0.31 $ edit "plusStaggerMax" 3.25
                $ edit "wordPlateOpacity" 0.75 $ setColour (col "stage3Colour") "#102030" defaultSettings
      in decodeSettings (encodeSettings s) @?= s
  , "the stored JSON carries version 3" ~:
      lookupKey "version" (encodeSettings defaultSettings) @?= Just (Number 3)
  , "whole-number fields are stored as integers" ~:
      T.isInfixOf "\"startingLives\":3," (encodeSettings defaultSettings) @?= True

  , "a saved record that still holds the removed plusDrawCap loads, ignoring it" ~:
      decodeSettings "{\"version\":1,\"plusDrawCap\":5,\"startingLives\":5,\"plusHold\":0.3}"
        @?= (edit "plusHold" 0.3 (edit "startingLives" 5 defaultSettings))
  , "the Word lookahead setting is gone: no field, and not in the stored record" ~: do
      [ f.fieldKey | f <- fields, f.fieldKey == "wordLookahead" || f.fieldLabel == "Word lookahead" ] @?= []
      lookupKey "wordLookahead" (encodeSettings defaultSettings) @?= Nothing
  , "a saved record that still holds the removed wordLookahead loads, ignoring it" ~:
      sequence_
        [ decodeSettings ("{\"version\":" <> v <> ",\"wordLookahead\":" <> x <> ",\"startingLives\":5,\"plusHold\":0.3}")
            @?= edit "plusHold" 0.3 (edit "startingLives" 5 defaultSettings)
        | v <- ["1", "2", "3"], x <- ["0", "10", "50", "\"ten\""] ]
  , "garbage text gives the defaults" ~: decodeSettings "not json{" @?= defaultSettings
  , "a non-object gives the defaults" ~: decodeSettings "[1,2]" @?= defaultSettings
  , "an empty object (no version) gives the defaults" ~: decodeSettings "{}" @?= defaultSettings
  , "a missing field falls back to its default" ~:
      let s = decodeSettings "{\"version\":2,\"startingLives\":5}"
      in (s.startingLives, s.gracePeriod, s.playerColour) @?= (5, 2, "#f5f5f5")
  , "a wrong-typed number falls back to its default" ~:
      (decodeSettings "{\"version\":2,\"startingLives\":\"five\",\"gracePeriod\":true,\"enemySpeed\":null}")
        `seq` let s = decodeSettings "{\"version\":2,\"startingLives\":\"five\",\"gracePeriod\":true,\"enemySpeed\":null}"
              in (s.startingLives, s.gracePeriod, s.enemySpeed) @?= (3, 2, 1)
  , "a wrong-typed colour falls back to its default" ~:
      (decodeSettings "{\"version\":2,\"playerColour\":12,\"stage1Colour\":\"blue\"}").playerColour @?= "#f5f5f5"
  , "an invalid colour string falls back to its default" ~:
      (decodeSettings "{\"version\":2,\"stage1Colour\":\"blue\"}").stage1Colour @?= "#5ec8e5"
  , "a fractional value in a whole-number field falls back" ~:
      (decodeSettings "{\"version\":2,\"startingLives\":4.5}").startingLives @?= 3
  , "an out-of-range stored value is clamped" ~:
      let s = decodeSettings "{\"version\":2,\"startingLives\":99,\"gracePeriod\":-3,\"worldHeight\":1e999}"
      in (s.startingLives, s.gracePeriod, s.worldHeight) @?= (10, 0.5, 60)
  , "a stored cross-field violation clamps the dependent field" ~:
      let s = decodeSettings "{\"version\":2,\"intervalStart\":2,\"intervalEnd\":5,\"firstStage\":5,\"lastStage\":2}"
      in (s.intervalEnd, s.lastStage) @?= (2, 5)
  , "an upper-case stored colour is normalised" ~:
      (decodeSettings "{\"version\":2,\"playerColour\":\"#ABCDEF\"}").playerColour @?= "#abcdef"
  , "version mismatch (older, no migration) gives defaults, ignoring the fields" ~:
      decodeSettings "{\"version\":0,\"startingLives\":5}" @?= defaultSettings
  , "version mismatch (newer) gives defaults" ~:
      decodeSettings "{\"version\":4,\"startingLives\":5}" @?= defaultSettings
  , "a non-numeric version gives defaults" ~:
      decodeSettings "{\"version\":\"1\",\"startingLives\":5}" @?= defaultSettings

  , "migrateWith: current version passes through" ~:
      migrateWith [] 3 KeyMap.empty @?= Just KeyMap.empty
  , "migrateWith: a known step runs" ~:
      fmap (KeyMap.member "migrated") (migrateWith [(2, KeyMap.insert "migrated" Null)] 2 KeyMap.empty) @?= Just True
  , "migrateWith: steps run in turn from the stored version" ~:
      let steps = [(2, \o -> KeyMap.insert "second" (Bool (KeyMap.member "first" o)) o), (1, KeyMap.insert "first" Null)]
      in (migrateWith steps 1 KeyMap.empty >>= KeyMap.lookup "second") @?= Just (Bool True)
  , "migrateWith: a missing step gives Nothing" ~:
      fmap (const ()) (migrateWith [] 0 KeyMap.empty) @?= Nothing
  , "migrateWith: a newer version gives Nothing" ~:
      fmap (const ()) (migrateWith [] 4 KeyMap.empty) @?= Nothing
  ]
  where
    stages :: [Int]
    stages = [1, 2, 3, 4, 5, 6]
    tshow :: Int -> Text
    tshow = T.pack . show
    stageColourField n = field ("stage" <> tshow n <> "Colour")
    uniq :: Eq a => [a] -> [a]
    uniq = foldr (\x acc -> if x `elem` acc then acc else x : acc) []
    -- A capital first, one full stop at the end and none before it, no line
    -- break, and at most 'sentenceLimit' characters.
    oneShortSentence d =
      T.length d <= sentenceLimit
        && T.any isUpper (T.take 1 d)
        && T.count "." d == 1 && "." `T.isSuffixOf` d
        && not (T.any (`elem` ['!', '?', '\n']) d)
    sentenceLimit = 125

lookupKey :: Text -> Text -> Maybe Value
lookupKey k t = case decode (LBS.fromStrict (T.encodeUtf8 t)) of
  Just (Object o) -> KeyMap.lookup (Key.fromText k) o
  _ -> Nothing

-- | The settings read from a stored record of this version holding just these
-- numbers.
stored :: Int -> [(Text, Double)] -> Settings
stored v kvs = settingsFromValue (object (("version" .= v) : [Key.fromText k .= x | (k, x) <- kvs]))

numberOf :: Text -> Settings -> Double
numberOf k = (num k).getNum

-- | The defaults the game-improvements spec changed: key, version 1 default,
-- version 2 default and a customised value.
movedDefaults :: [(Text, Double, Double, Double)]
movedDefaults =
  [ ("worldHeight", 20, 26, 30)
  , ("intervalStart", 3, 2, 4)
  , ("intervalEnd", 1, 0.7, 1.5)
  , ("plusFlyDuration", 0.5, 1, 0.8)
  , ("plusHold", 0.1, 0.15, 0.3)
  ]

nearOldDefaults :: [(Text, Double)]
nearOldDefaults =
  [ ("worldHeight", 20.5), ("intervalStart", 3.01)
  , ("intervalEnd", 0.99), ("plusFlyDuration", 0.51), ("plusHold", 0.1001) ]

-- | The defaults the calmer-view spec changed: key, version 2 default, version
-- 3 default and a customised value.
calmerDefaults :: [(Text, Double, Double, Double)]
calmerDefaults =
  [ ("spawnRadius", 1, 0, 2.5)
  , ("cameraFollow", 0.25, 0.1, 0.4)
  , ("cameraTimeConstant", 0.25, 0.6, 0.9)
  , ("cameraInset", 2, 0.1, 3)
  ]

-- | What the version 2 build (commit 6fd256c) stored on a first visit with no
-- edit, copied from a browser, less the keys under Tier names (Enemies per
-- Tier, First and Last Tier and the six Tier colours): no setting reads them any
-- more.
versionTwoRecord :: Text
versionTwoRecord =
  "{\"backgroundColour\":\"#0e1117\",\"cameraFollow\":0.25,\"cameraInset\":2,\
  \\"cameraTimeConstant\":0.25,\
  \\"cursorPulseAmount\":5.9999999999999997779553950749686919152736663818359375e-2,\
  \\"cursorPulsePeriod\":0.8000000000000000444089209850062616169452667236328125,\
  \\"cursorSnapScale\":2.5,\
  \\"cursorSnapTime\":0.1499999999999999944488848768742172978818416595458984375,\
  \\"dotGridColour\":\"#2a3140\",\"enemySpeed\":1,\
  \\"gracePeriod\":2,\
  \\"intervalEnd\":0.6999999999999999555910790149937383830547332763671875,\
  \\"intervalStart\":2,\"letterDefaultColour\":\"#e6e6e6\",\
  \\"letterLockColour\":\"#ff5c5c\",\"letterTypedColour\":\"#6fe08a\",\
  \\"maxTickDt\":0.1000000000000000055511151231257827021181583404541015625,\
  \\"playerColour\":\"#f5f5f5\",\"playerMargin\":3,\"plusFlyDuration\":1,\
  \\"plusHold\":0.1499999999999999944488848768742172978818416595458984375,\
  \\"plusSpreadRadius\":0.59999999999999997779553950749686919152736663818359375,\
  \\"plusStagger\":8.000000000000000166533453693773481063544750213623046875e-2,\
  \\"plusStaggerMax\":1.5,\
  \\"shotDuration\":0.11999999999999999555910790149937383830547332763671875,\
  \\"shotEndColour\":\"#ff3b3b\",\"shotStartColour\":\"#4aa3ff\",\"spawnRadius\":1,\
  \\"startingLives\":3,\"streakGroupSize\":10,\"version\":2,\
  \\"wordPlateOpacity\":0.5,\"worldHeight\":26}"

-- | What the version 1 build (commit 35c99a8) stored on a first visit with no
-- edit, copied from a browser: every setting but those under Tier names (as in
-- 'versionTwoRecord'), some numbers written out as the exact binary value.
versionOneRecord :: Text
versionOneRecord =
  "{\"backgroundColour\":\"#0e1117\",\"cameraInset\":2,\"cameraTimeConstant\":0.25,\
  \\"dotGridColour\":\"#2a3140\",\"enemySpeed\":1,\
  \\"gracePeriod\":2,\"intervalEnd\":1,\"intervalStart\":3,\
  \\"letterDefaultColour\":\"#e6e6e6\",\"letterLockColour\":\"#ff5c5c\",\
  \\"letterTypedColour\":\"#6fe08a\",\
  \\"maxTickDt\":0.1000000000000000055511151231257827021181583404541015625,\
  \\"playerColour\":\"#f5f5f5\",\"playerMargin\":3,\"plusDrawCap\":30,\"plusFlyDuration\":0.5,\
  \\"plusHold\":0.1000000000000000055511151231257827021181583404541015625,\
  \\"plusSpreadRadius\":0.59999999999999997779553950749686919152736663818359375,\
  \\"shotDuration\":0.11999999999999999555910790149937383830547332763671875,\
  \\"shotEndColour\":\"#ff3b3b\",\"shotStartColour\":\"#4aa3ff\",\"spawnRadius\":1,\"startingLives\":3,\
  \\"streakGroupSize\":10,\"version\":1,\"wordLookahead\":10,\"worldHeight\":20}"

migrationTests :: Test
migrationTests = TestLabel "settings migration" $ TestList
  [ "each old default moves to its new default" ~:
      sequence_ [ assertEqual (T.unpack k) new (numberOf k (stored 1 [(k, old)])) | (k, old, new, _) <- movedDefaults ]
  , "each moves on its own, whatever the other four hold" ~:
      sequence_
        [ assertEqual (T.unpack (moving <> " old, reading " <> k)) (if k == moving then new else custom) (numberOf k s)
        | (moving, was, _, _) <- movedDefaults
        , let s = stored 1 ((moving, was) : [ (k, c) | (k, _, _, c) <- movedDefaults, k /= moving ])
        , (k, _, new, custom) <- movedDefaults ]
  , "each customised value is kept, whatever the other four hold" ~:
      sequence_
        [ assertEqual (T.unpack (kept <> " customised, reading " <> k)) (if k == kept then custom else new) (numberOf k s)
        | (kept, _, _, mine) <- movedDefaults
        , let s = stored 1 ((kept, mine) : [ (k, old) | (k, old, _, _) <- movedDefaults, k /= kept ])
        , (k, _, new, custom) <- movedDefaults ]
  , "a value near an old default is not the old default" ~:
      sequence_ [ assertEqual (T.unpack k) near (numberOf k (stored 1 [(k, near)]))
                | (k, near) <- nearOldDefaults ]
  , "the record a version 1 build stored on a first visit loads as the current defaults" ~:
      decodeSettings versionOneRecord @?= defaultSettings

  , "every other setting is kept: a fully customised record" ~:
      let custom = foldl' (\s f -> case f.fieldSpec of
                             Num n -> let (lo, hi) = fieldBounds n s in setNumber n ((lo + hi) / 2) s
                             Colour c -> setColour c "#010203" s) defaultSettings fields
      in case settingsToValue custom of
           Object o -> settingsFromValue (Object (KeyMap.insert "version" (Number 1) o)) @?= custom
           _ -> assertFailure "not an object"
  , "every other number is kept, even when it equals one of the old defaults" ~:
      sequence_
        [ assertEqual (show x) (stored 2 others) (stored 1 others)
        | (_, x, _, _) <- movedDefaults
        , let others = [ (f.fieldKey, x) | f <- fields, Num _ <- [f.fieldSpec]
                       , f.fieldKey `notElem` [ k | (k, _, _, _) <- movedDefaults ] ] ]

  , "a missing key takes the current default" ~: do
      stored 1 [] @?= defaultSettings
      stored 1 [("startingLives", 5)] @?= edit "startingLives" 5 defaultSettings
  , "plusDrawCap in a version 1 record is ignored" ~:
      stored 1 [("plusDrawCap", 30), ("startingLives", 5)] @?= edit "startingLives" 5 defaultSettings

  , "intervalStart stays at 3 when moving it would clamp a customised intervalEnd" ~:
      sequence_ [ assertEqual (show end) (3, end) (intervals (stored 1 [("intervalStart", 3), ("intervalEnd", end)]))
                | end <- [2.01, 2.5, 3] ]
  , "intervalStart moves when the new default clamps nothing" ~: do
      intervals (stored 1 [("intervalStart", 3), ("intervalEnd", 2)]) @?= (2, 2)
      intervals (stored 1 [("intervalStart", 3), ("intervalEnd", 1.5)]) @?= (2, 1.5)
      intervals (stored 1 [("intervalStart", 3), ("intervalEnd", 1)]) @?= (2, 0.7)
      intervals (stored 1 [("intervalStart", 3)]) @?= (2, 0.7)
  , "the other settings still move when intervalStart stays" ~:
      let record = [ (k, if k == "intervalEnd" then 2.5 else old) | (k, old, _, _) <- movedDefaults ]
      in stored 1 record @?= defaultSettings {intervalStart = 3, intervalEnd = 2.5}

  , "the version 1 step does not run on a version 2 record" ~:
      let s = stored 2 [ (k, old) | (k, old, _, _) <- movedDefaults ]
      in [ numberOf k s | (k, _, _, _) <- movedDefaults ] @?= [ old | (_, old, _, _) <- movedDefaults ]
  , "a value set back to an old default after the migration stays" ~:
      let migrated = decodeSettings versionOneRecord
          back = foldl' (\s (k, old, _, _) -> edit k old s) migrated movedDefaults
          reloaded = decodeSettings (encodeSettings back)
      in [ numberOf k reloaded | (k, _, _, _) <- movedDefaults ] @?= [ old | (_, old, _, _) <- movedDefaults ]

  , "version 2 to 3: each old default moves to its new default, on its own" ~:
      sequence_ [ stored 2 [(k, old)] @?= edit k new defaultSettings | (k, old, new, _) <- calmerDefaults ]
  , "version 2 to 3: each moves, whatever the other three hold" ~:
      sequence_
        [ assertEqual (T.unpack (moving <> " old, reading " <> k)) (if k == moving then new else custom) (numberOf k s)
        | (moving, was, _, _) <- calmerDefaults
        , let s = stored 2 ((moving, was) : [ (k, c) | (k, _, _, c) <- calmerDefaults, k /= moving ])
        , (k, _, new, custom) <- calmerDefaults ]
  , "version 2 to 3: each customised value is kept, whatever the other three hold" ~:
      sequence_
        [ assertEqual (T.unpack (kept <> " customised, reading " <> k)) (if k == kept then custom else new) (numberOf k s)
        | (kept, _, _, mine) <- calmerDefaults
        , let s = stored 2 ((kept, mine) : [ (k, old) | (k, old, _, _) <- calmerDefaults, k /= kept ])
        , (k, _, new, custom) <- calmerDefaults ]
  , "version 2 to 3: a value near an old default, or equal to the new one, is kept" ~:
      sequence_
        [ assertEqual (T.unpack k) x (numberOf k (stored 2 [(k, x)]))
        | (k, x) <- [ ("spawnRadius", 1.01), ("cameraFollow", 0.2501), ("cameraTimeConstant", 0.26), ("cameraInset", 1.99) ]
                      <> [ (k, new) | (k, _, new, _) <- calmerDefaults ] ]
  , "the record a version 2 build stored on a first visit loads as the current defaults" ~:
      decodeSettings versionTwoRecord @?= defaultSettings
  , "version 2 to 3: every other setting is kept, in a fully customised record" ~:
      let custom = foldl' (\s f -> case f.fieldSpec of
                             Num n -> let (lo, hi) = fieldBounds n s in setNumber n ((lo + hi) / 2) s
                             Colour c -> setColour c "#010203" s) defaultSettings fields
      in case settingsToValue custom of
           Object o -> settingsFromValue (Object (KeyMap.insert "version" (Number 2) o)) @?= custom
           _ -> assertFailure "not an object"
  , "version 2 to 3: every other number is kept, even when it equals one of the old defaults" ~:
      sequence_
        [ assertEqual (show x) (stored 3 others) (stored 2 others)
        | (_, x, _, _) <- calmerDefaults
        , let others = [ (f.fieldKey, x) | f <- fields, Num _ <- [f.fieldSpec]
                       , f.fieldKey `notElem` [ k | (k, _, _, _) <- calmerDefaults ] ] ]
  , "version 2 to 3: a missing key takes the current default" ~:
      stored 2 [] @?= defaultSettings
  , "a version 1 record goes through both steps: all nine old defaults move" ~:
      stored 1 ([ (k, old) | (k, old, _, _) <- movedDefaults ] <> [ (k, old) | (k, old, _, _) <- calmerDefaults ])
        @?= defaultSettings
  , "a version 1 record keeps its customised calmer values through both steps" ~:
      let s = stored 1 ([ (k, old) | (k, old, _, _) <- movedDefaults ] <> [ (k, c) | (k, _, _, c) <- calmerDefaults ])
      in s @?= foldl' (\acc (k, _, _, c) -> edit k c acc) defaultSettings calmerDefaults
  , "a version 1 record whose intervalStart stays still gets both steps' other moves" ~:
      let record = [ (k, if k == "intervalEnd" then 2.5 else old) | (k, old, _, _) <- movedDefaults ]
                     <> [ (k, old) | (k, old, _, _) <- calmerDefaults ]
      in stored 1 record @?= defaultSettings {intervalStart = 3, intervalEnd = 2.5}

  , "a version 3 record is not migrated" ~: do
      let s = stored 3 [ (k, old) | (k, old, _, _) <- calmerDefaults <> movedDefaults ]
      [ numberOf k s | (k, _, _, _) <- calmerDefaults <> movedDefaults ]
        @?= [ old | (_, old, _, _) <- calmerDefaults <> movedDefaults ]
  , "a value set back to an old calmer default after the migration stays" ~:
      let migrated = decodeSettings versionTwoRecord
          back = foldl' (\s (k, old, _, _) -> edit k old s) migrated calmerDefaults
          reloaded = decodeSettings (encodeSettings back)
      in [ numberOf k reloaded | (k, _, _, _) <- calmerDefaults ] @?= [ old | (_, old, _, _) <- calmerDefaults ]
  ]
  where
    intervals s = (s.intervalStart, s.intervalEnd)

saveTests :: Test
saveTests = TestLabel "save" $ TestList
  [ "round trip" ~:
      let s = Save.Save {Save.totalPoints = 1234, Save.streak = 17, Save.bonus = 1}
      in Save.decodeSave (Save.encodeSave s) @?= s
  , "round trip, empty" ~: Save.decodeSave (Save.encodeSave Save.emptySave) @?= Save.emptySave
  , "stored with version 1" ~: lookupKey "version" (Save.encodeSave Save.emptySave) @?= Just (Number 1)
  , "garbage gives the empty save" ~: Save.decodeSave "%%%" @?= Save.emptySave
  , "a non-object gives the empty save" ~: Save.decodeSave "5" @?= Save.emptySave
  , "a version mismatch gives the empty save" ~:
      Save.decodeSave "{\"version\":2,\"totalPoints\":9,\"streak\":9,\"bonus\":9}" @?= Save.emptySave
  , "no version gives the empty save" ~:
      Save.decodeSave "{\"totalPoints\":9}" @?= Save.emptySave
  , "missing fields are 0" ~:
      Save.decodeSave "{\"version\":1,\"totalPoints\":9}" @?= Save.Save 9 0 0
  , "wrong-typed fields are 0" ~:
      Save.decodeSave "{\"version\":1,\"totalPoints\":\"9\",\"streak\":null,\"bonus\":[1]}" @?= Save.emptySave
  , "negative fields are 0" ~:
      Save.decodeSave "{\"version\":1,\"totalPoints\":-5,\"streak\":-1,\"bonus\":2}" @?= Save.Save 0 0 2
  , "fractional fields are 0" ~:
      Save.decodeSave "{\"version\":1,\"totalPoints\":2.5,\"streak\":3,\"bonus\":0}" @?= Save.Save 0 3 0
  , "huge fields cap instead of overflowing" ~:
      (Save.decodeSave "{\"version\":1,\"totalPoints\":1e999,\"streak\":3,\"bonus\":0}").totalPoints @?= 9_000_000_000_000_000
  , "encoding clamps negatives" ~:
      Save.decodeSave (Save.encodeSave (Save.Save (-1) (-2) (-3))) @?= Save.emptySave
  ]
