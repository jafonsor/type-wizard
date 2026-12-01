module Main (main) where

import Control.Monad (unless)
import Data.Aeson (Value (..), decode)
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
import BuildTests (buildTests)
import CameraTests (cameraTests)
import CursorTests (cursorTests)
import DefaultsTests (defaultsTests)
import FeedbackTests (feedbackTests)
import HitTests (hitTests)
import LiveSettingsTests (liveSettingsTests)
import SceneTests (sceneTests)
import ScoringTests (scoringTests)
import StateTests (stateTests)
import TypingTests (typingTests)
import VisibilityTests (visibilityTests)
import WordsTests (wordsTests)

main :: IO ()
main = do
  result <- runTestTT (TestList [settingsTests, defaultsTests, buildTests, saveTests, wordsTests, stateTests, typingTests, scoringTests, hitTests, sceneTests, animationTests, cameraTests, cursorTests, feedbackTests, visibilityTests, liveSettingsTests])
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
      let record = encodeSettings (setColour (col "stage1Colour") "#101010" $ setColour (col "stage6Colour") "#202020"
                     $ edit "firstStage" 2 $ edit "lastStage" 5 $ edit "enemiesPerStage" 30 defaultSettings)
      in map (`lookupKey` record) ["enemiesPerStage", "firstStage", "lastStage", "stage1Colour", "stage6Colour"]
           @?= map Just [Number 30, Number 2, Number 5, String "#101010", String "#202020"]

  , "the Camera follow default (calmer view, section 2)" ~: defaultSettings.cameraFollow @?= 0.1
  , "the calmer-view defaults: slower Camera, small inset, no extra spawn distance" ~:
      (defaultSettings.cameraTimeConstant, defaultSettings.cameraInset, defaultSettings.spawnRadius)
        @?= (0.6, 0.1, 0)

  , "the Cursor settings: defaults (spec section 4)" ~: do
      defaultSettings.cursorSnapTime @?= 0.15
      defaultSettings.cursorSnapScale @?= 2.5
      defaultSettings.cursorPulseAmount @?= 0.06
      defaultSettings.cursorPulsePeriod @?= 0.8

  , "the Plus Sign stagger settings: Animation numbers, defaults 0.08 and 1.5" ~: do
      sequence_ [ ((field k).fieldGroup, (num k).integral) @?= (Animation, False) | k <- ["plusStagger", "plusStaggerMax"] ]
      map (\k -> (field k).fieldLabel) ["plusStagger", "plusStaggerMax"] @?= ["Plus Sign gap (s)", "Plus Sign longest stagger (s)"]
      (defaultSettings.plusStagger, defaultSettings.plusStaggerMax) @?= (0.08, 1.5)
  , "a stored record without the stagger keys loads with their defaults, keeping the rest" ~:
      decodeSettings "{\"plusHold\":0.3}"
        @?= (edit "plusHold" 0.3 defaultSettings) { plusStagger = 0.08, plusStaggerMax = 1.5 }
  , "stored stagger settings are read, and clamped to their ranges" ~: do
      let load k x = numberOf k (decodeSettings ("{\"" <> k <> "\":" <> x <> "}"))
      map (load "plusStagger") ["0", "0.2", "60", "90", "-1"] @?= [0, 0.2, 60, 60, 0]
      map (load "plusStaggerMax") ["0", "2.5", "60", "90", "-1"] @?= [0, 2.5, 60, 60, 0]
  , "reset Animation restores the stagger settings" ~:
      let s = resetGroup Animation (edit "plusStagger" 0.4 (edit "plusStaggerMax" 4 defaultSettings))
      in (s.plusStagger, s.plusStaggerMax) @?= (0.08, 1.5)

  , "the Word plate opacity setting: a Colours number, default 0.5, range 0 to 1" ~: do
      let f = field "wordPlateOpacity"
      (f.fieldLabel, f.fieldGroup) @?= ("Word plate opacity", Colours)
      (num "wordPlateOpacity").integral @?= False
      defaultSettings.wordPlateOpacity @?= 0.5
      fieldBounds (num "wordPlateOpacity") defaultSettings @?= (0, 1)
  , "a stored record without wordPlateOpacity loads with the default, keeping the rest" ~:
      decodeSettings "{\"startingLives\":5}"
        @?= (edit "startingLives" 5 defaultSettings) { wordPlateOpacity = 0.5 }
  , "a stored wordPlateOpacity is read, and clamped to 0 to 1" ~:
      [ (decodeSettings ("{\"wordPlateOpacity\":" <> x <> "}")).wordPlateOpacity | x <- ["0", "0.2", "1", "3", "-1"] ]
        @?= ([0, 0.2, 1, 1, 0] :: [Double])

  , "an edit above the max clamps to the max" ~: (edit "startingLives" 5000 defaultSettings).startingLives @?= 1000
  , "an edit below the min clamps to the min" ~: (edit "enemySpeed" 0 defaultSettings).enemySpeed @?= 0.01
  , "a whole-number field rounds" ~: (edit "enemiesPerStage" 20.6 defaultSettings).enemiesPerStage @?= 21
  , "clamping is idempotent" ~:
      let s = clampSettings defaultSettings {startingLives = 5000, intervalEnd = -9, lastStage = 0}
      in clampSettings s @?= s

  , "the spawn interval at the end may be longer than at the start: no rule ties them" ~:
      let s = edit "intervalStart" 0.5 (edit "intervalEnd" 9 defaultSettings)
      in (s.intervalStart, s.intervalEnd) @?= (0.5, 9)
  , "lastStage is raised to firstStage when firstStage rises past it" ~:
      let s = edit "firstStage" 6 (edit "lastStage" 3 defaultSettings)
      in (s.firstStage, s.lastStage) @?= (6, 6)
  , "lastStage cannot be set below firstStage" ~:
      (edit "lastStage" 1 (edit "firstStage" 4 defaultSettings)).lastStage @?= 4
  , "an invalid colour edit falls back to the default" ~:
      (setColour (col "playerColour") "red" defaultSettings).playerColour @?= defaultSettings.playerColour
  , "a colour edit is lower-cased" ~:
      (setColour (col "playerColour") "#ABCDEF" defaultSettings).playerColour @?= "#abcdef"

  , "reset Rules touches only Rules" ~:
      let s = edit "startingLives" 7 (edit "enemySpeed" 4 defaultSettings)
          r = resetGroup Rules s
      in (r.startingLives, r.enemySpeed) @?= (defaultSettings.startingLives, 4)
  , "reset Spawning touches only Spawning" ~:
      let s = edit "startingLives" 7 (edit "enemySpeed" 4 defaultSettings)
          r = resetGroup Spawning s
      in (r.startingLives, r.enemySpeed) @?= (7, defaultSettings.enemySpeed)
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
  , "whole-number fields are stored as integers" ~:
      let lives = defaultSettings.startingLives + 1
      in encodeSettings defaultSettings {startingLives = lives} @?= "{\"startingLives\":" <> tshow lives <> "}"

  , "a stored record that holds keys no setting has loads, ignoring them" ~:
      sequence_
        [ decodeSettings ("{\"plusDrawCap\":5,\"wordLookahead\":" <> x <> ",\"version\":1,\"startingLives\":5,\"plusHold\":0.3}")
            @?= edit "plusHold" 0.3 (edit "startingLives" 5 defaultSettings)
        | x <- ["0", "50", "\"ten\""] ]
  , "the Word lookahead setting is gone: no field" ~:
      [ f.fieldKey | f <- fields, f.fieldKey == "wordLookahead" || f.fieldLabel == "Word lookahead" ] @?= []
  , "garbage text gives the defaults" ~: decodeSettings "not json{" @?= defaultSettings
  , "a non-object gives the defaults" ~: decodeSettings "[1,2]" @?= defaultSettings
  , "an empty object gives the defaults" ~: decodeSettings "{}" @?= defaultSettings
  , "a missing field falls back to its default" ~:
      let s = decodeSettings "{\"startingLives\":5}"
      in (s.startingLives, s.gracePeriod, s.playerColour)
           @?= (5, defaultSettings.gracePeriod, defaultSettings.playerColour)
  , "a wrong-typed number falls back to its default" ~:
      let s = decodeSettings "{\"startingLives\":\"five\",\"gracePeriod\":true,\"enemySpeed\":null}"
      in (s.startingLives, s.gracePeriod, s.enemySpeed)
           @?= (defaultSettings.startingLives, defaultSettings.gracePeriod, defaultSettings.enemySpeed)
  , "a wrong-typed colour falls back to its default" ~:
      (decodeSettings "{\"playerColour\":12,\"stage1Colour\":\"blue\"}").playerColour @?= defaultSettings.playerColour
  , "an invalid colour string falls back to its default" ~:
      (decodeSettings "{\"stage1Colour\":\"blue\"}").stage1Colour @?= defaultSettings.stage1Colour
  , "a fractional value in a whole-number field falls back" ~:
      (decodeSettings "{\"startingLives\":4.5}").startingLives @?= defaultSettings.startingLives
  , "an out-of-range stored value is clamped" ~:
      let s = decodeSettings "{\"startingLives\":5000,\"gracePeriod\":-3,\"worldHeight\":1e999}"
      in (s.startingLives, s.gracePeriod, s.worldHeight) @?= (1000, 0, 200)
  , "a stored cross-field violation clamps the dependent field" ~:
      (decodeSettings "{\"firstStage\":5,\"lastStage\":2}").lastStage @?= 5
  , "an upper-case stored colour is normalised" ~:
      (decodeSettings "{\"playerColour\":\"#ABCDEF\"}").playerColour @?= "#abcdef"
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

numberOf :: Text -> Settings -> Double
numberOf k = (num k).getNum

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
