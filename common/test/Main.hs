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

import Game.Settings
import AnimationTests (animationTests)
import BossTests (bossTests)
import BuildTests (buildTests)
import CameraTests (cameraTests)
import BoltTests (boltTests)
import BombTests (bombTests)
import CapitalsTests (capitalsTests)
import ChargeTests (chargeTests)
import ClockTests (clockTests)
import StagedTests (stagedTests)
import CometTests (cometTests)
import CursorTests (cursorTests)
import DefaultsTests (defaultsTests)
import ExtraTests (extraTests)
import FeedbackTests (feedbackTests)
import FreezeJackpotTests (freezeJackpotTests)
import FocusTests (focusTests)
import FreezeTests (freezeTests)
import FurthestTests (furthestTests)
import HitTests (hitTests)
import HudTests (hudTests)
import LiveSettingsTests (liveSettingsTests)
import DisabledTests (disabledTests)
import WatermarkTests (watermarkTests)
import ChargeFadeTests (chargeFadeTests)
import SpeedUpTests (speedUpTests)
import ExtraPowerTests (extraPowerTests)
import LookTests (lookTests)
import MenuTests (menuTests)
import MiniBossTests (miniBossTests)
import HangarTests (hangarTests)
import OutpostTests (outpostTests)
import PowerTests (powerTests)
import PowerUnlockTests (powerUnlockTests)
import RhythmTests (rhythmTests)
import RingTests (ringTests)
import SaveTests (saveTests)
import SceneTests (sceneTests)
import ScoringTests (scoringTests)
import StageTests (stageClockTests)
import SoundTests (soundTests)
import StateTests (stateTests)
import TypingTests (typingTests)
import VisibilityTests (visibilityTests)
import WordsTests (wordsTests)

main :: IO ()
main = do
  result <- runTestTT (TestList [settingsTests, defaultsTests, buildTests, saveTests, wordsTests, stateTests, typingTests, scoringTests, hitTests, stageClockTests, extraTests, furthestTests, sceneTests, animationTests, cameraTests, cursorTests, feedbackTests, visibilityTests, liveSettingsTests, miniBossTests, capitalsTests, bossTests, menuTests, outpostTests, hangarTests, boltTests, chargeTests, powerTests, freezeTests, bombTests, cometTests, freezeJackpotTests, ringTests, clockTests, stagedTests, rhythmTests, powerUnlockTests, hudTests, focusTests, lookTests, disabledTests, extraPowerTests, watermarkTests, chargeFadeTests, speedUpTests, soundTests])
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
  , "there are 18 numbers of the Stage table in seven columns, 115 other numbers and 14 colours" ~: do
      let nums = [ f | f <- fields, Num _ <- [f.fieldSpec] ]
      (length (filter ((== Stages) . (.fieldGroup)) nums), length (filter ((/= Stages) . (.fieldGroup)) nums)) @?= (126, 115)
      length [ () | f <- fields, Colour _ <- [f.fieldSpec] ] @?= 14
  , "field keys are unique" ~: length (uniq (map (.fieldKey) fields)) @?= length fields
  , "every field has a description (ADR 0005)" ~:
      [ f.fieldKey | f <- fields, T.null (T.strip f.fieldDescription) ] @?= []
  , "every description is one short sentence" ~:
      [ f.fieldKey | f <- fields, not (oneShortSentence f.fieldDescription) ] @?= []
  , "no two fields share a description, but the cells of a Stage table column, which have one (ADR 0005)" ~: do
      let outside = [ f | f <- fields, f.fieldGroup /= Stages ]
          column f = T.dropWhile (`elem` ['0' .. '9']) (T.drop 5 f.fieldKey)
          columns = [ (column f, f.fieldDescription) | f <- fields, f.fieldGroup == Stages ]
      length (uniq (map (.fieldDescription) outside)) @?= length outside
      map fst (uniq columns) @?= ["Pace", "Length", "Letters", "Minis", "Boss", "Speed", "Extra"]
      length (uniq (map snd columns)) @?= 7
      -- no description of the table is a description of anything else
      [ f.fieldKey | f <- outside, f.fieldDescription `elem` map snd columns ] @?= []
  , "every cell of the Stage table has its own key and label, row by row" ~: do
      let table = filter ((== Stages) . (.fieldGroup)) fields
      map (.fieldKey) table @?= [ "stage" <> tshow n <> c | n <- [1 .. 18], c <- ["Pace", "Length", "Letters", "Minis", "Boss", "Speed", "Extra"] ]
      length (uniq (map (.fieldLabel) table)) @?= 126
  , "no description names a stored key" ~:
      [ (f.fieldKey, k) | f <- fields, k <- map (.fieldKey) fields, k `T.isInfixOf` f.fieldDescription ] @?= []
  , "defaults match spec sections 4 and 17" ~: do
      defaultSettings.startingLives @?= 3
      defaultSettings.shotDuration @?= 0.3
      defaultSettings.maxTickDt @?= 0.1
      defaultSettings.stage1Colour @?= "#5ec8e5"
      defaultSettings.shotEndColour @?= "#ff3b3b"
  , "the defaults: a 35-unit view (spec section 17)" ~: defaultSettings.worldHeight @?= 35

  , "the Crowd: a third more Enemies than before in Stage 1 and half the growth of their number per Stage, so the Word letters are the difficulty that grows" ~: do
      let baseCount = [ p * l / (12 * w) | (p, l, w) <- zip3 (map (* 1.25) basePace) defaultSettings.stageLengths (map fromIntegral defaultSettings.stageWordLetters) ]
          basePace = [20, 27, 34, 41, 48, 55, 62, 70, 78, 86, 95, 105, 116, 128, 142, 158, 178, 200]
          count = [ p * l / (12 * w) | (p, l, w) <- zip3 defaultSettings.stagePaces defaultSettings.stageLengths (map fromIntegral defaultSettings.stageWordLetters) ]
          first = minimum baseCount
          expected = [ 4 / 3 * first * (1 + (c / first - 1) / 2) | c <- baseCount ]
      mapM_ (\(n, c, e) -> assertBool ("Stage " <> show n <> ": " <> show c <> " near " <> show e) (abs (c - e) < 0.02 * e)) (zip3 [1 :: Int ..] count expected)
      (stagePaceAt defaultSettings 1, stageSpeedAt defaultSettings 1) @?= (33.25, 0.6)
      stageSpeedAt defaultSettings 18 @?= 0.84
  , "the Stage table has the values of spec section 4 (length, Word letters)" ~: do
      defaultSettings.stageLengths @?= [35, 40, 45, 50] <> replicate 14 55
      defaultSettings.stageWordLetters @?= [3 .. 12] <> replicate 8 12
  , "the Stage table's Mini-bosses are spec section 4's: 2, 3, 3, 4, 4, 4, 5, 5, 5, 5, 5, 6, 7, 7, 8, 9, 10, 11" ~:
      defaultSettings.stageMinis @?= [2, 3, 3, 4, 4, 4, 5, 5, 5, 5, 5, 6, 7, 7, 8, 9, 10, 11]
  , "the Stage table's Boss Words are spec section 4's: 5 to 15 (15 from Stage 11), and the Boss Hit distance is 2.4" ~: do
      defaultSettings.stageBossWords @?= [5 .. 15] <> replicate 7 15
      defaultSettings.bossHitDistance @?= 2.4
  , "the Mini-boss settings are spec section 17's: 2 Words, 70% longer by up to 3, approach 1.3, pushback 50%, Hit distance 1.6" ~: do
      (defaultSettings.miniBossWords, defaultSettings.miniLongerChance, defaultSettings.miniLongerMax) @?= (2, 70, 3)
      (defaultSettings.miniApproach, defaultSettings.miniPushback, defaultSettings.miniHitDistance) @?= (1.3, 50, 1.6)
  , "the Stage table's extra letters are 0 to Stage 10 and then 4% more each Stage, to 32% (spec section 4)" ~:
      defaultSettings.stageExtraLetters @?= replicate 10 0 <> [4, 8 .. 32]
  , "the Extra Enemy letters are 3 to 12 (spec section 17)" ~:
      (defaultSettings.extraLettersMin, defaultSettings.extraLettersMax) @?= (3, 12)
  , "the spawning settings: breather 4 s, Wave pace from 92% to 108%, Hit distance 1.1" ~:
      (defaultSettings.breather, defaultSettings.wavePaceStart, defaultSettings.wavePaceEnd, defaultSettings.hitDistance)
        @?= (4, 92, 108, 1.1)
  , "the Stage table's ranges: pace 1 to 2000, length 1 to 3600, 3 to 14 letters, speed 0.01 to 100" ~: do
      fieldBounds (num "stage5Pace") defaultSettings @?= (1, 2000)
      fieldBounds (num "stage5Length") defaultSettings @?= (1, 3600)
      fieldBounds (num "stage5Letters") defaultSettings @?= (3, 14)
      fieldBounds (num "stage5Speed") defaultSettings @?= (0.01, 100)
      sequence_ [ (num (stageKey n "Letters")).integral @?= True | n <- [1 .. 18 :: Int] ]
  , "editing a cell of the Stage table changes that Stage's value and no other" ~: do
      let s = edit "stage7Pace" 99 defaultSettings
      s.stagePaces @?= take 6 defaultSettings.stagePaces <> [99] <> drop 7 defaultSettings.stagePaces
      (s.stageLengths, s.stageSpeeds) @?= (defaultSettings.stageLengths, defaultSettings.stageSpeeds)
  , "Starting Stage is a testing shortcut: 1 to 18, default 1, in the Testing shortcuts group, and not in the defaults file" ~: do
      let f = field "startingStage"
      (f.fieldGroup, f.fieldInDefaultsFile, fieldBounds (num "startingStage") defaultSettings) @?= (Testing, False, (1, 18))
      defaultSettings.startingStage @?= 1
      assertBool "not in the file" (not ("startingStage" `T.isInfixOf` renderDefaultsFile defaultSettings))
      assertBool "no empty group" (not ("Testing" `T.isInfixOf` renderDefaultsFile defaultSettings))
      [ g | g <- groups, any (.fieldInDefaultsFile) (fieldsIn g) ] @?= filter (/= Testing) groups
  , "Starting Stage is stored like any change and read back" ~: do
      let s = edit "startingStage" 9 defaultSettings
      encodeSettings s @?= "{\"startingStage\":9}"
      decodeSettings (encodeSettings s) @?= s
  , "the six Stage colours: Colours fields, each for three Stages, with today's colours in order" ~: do
      let colours = map stageColourField stages
      map (.fieldLabel) colours @?= [ "Stages " <> tshow a <> " to " <> tshow (a + 2) | a <- [1, 4 .. 16] ]
      map (.fieldGroup) colours @?= replicate 6 Colours
      map (\f -> (col f.fieldKey).colourDefault) colours
        @?= ["#5ec8e5", "#6fd68a", "#d6e06a", "#f2b45a", "#ee7f5c", "#e0577f"]
  , "each Stage colour's sentence names the three Stages it covers" ~:
      map (\n -> (stageColourField n).fieldDescription) stages
        @?= [ "The colour of the squares of Enemies in Stages " <> tshow a <> " to " <> tshow (a + 2) <> "." | a <- [1, 4 .. 16] ]
  , "the stored record holds the Stage settings under their Stage names" ~:
      let record = encodeSettings (setColour (col "stage1Colour") "#101010" $ setColour (col "stage6Colour") "#202020"
                     $ edit "stage2Pace" 30 $ edit "stage18Letters" 14 defaultSettings)
      in map (`lookupKey` record) ["stage2Pace", "stage18Letters", "stage1Colour", "stage6Colour", "stage3Pace"]
           @?= [Just (Number 30), Just (Number 14), Just (String "#101010"), Just (String "#202020"), Nothing]

  , "the Camera follow default (calmer view, section 2)" ~: defaultSettings.cameraFollow @?= 0.1
  , "the calmer-view defaults: slower Camera, small inset" ~:
      (defaultSettings.cameraTimeConstant, defaultSettings.cameraInset) @?= (0.6, 0.1)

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
  , "the spaceSpeedFactor setting: an Animation number, default 3, range 1 to 10, with a description" ~: do
      let f = field "spaceSpeedFactor"
      f.fieldGroup @?= Animation
      assertBool "described, in one sentence" (not (T.null f.fieldDescription))
      (num "spaceSpeedFactor").integral @?= False
      defaultSettings.spaceSpeedFactor @?= 3
      fieldBounds (num "spaceSpeedFactor") defaultSettings @?= (1, 10)
  , "the counterOpacity setting: an Animation number, default 18, range 0 to 100, with a description" ~: do
      let f = field "counterOpacity"
      (f.fieldLabel, f.fieldGroup) @?= ("Counter opacity (%)", Animation)
      assertBool "described" (not (T.null f.fieldDescription))
      (num "counterOpacity").integral @?= False
      defaultSettings.counterOpacity @?= 18
      fieldBounds (num "counterOpacity") defaultSettings @?= (0, 100)
  , "a stored record without wordPlateOpacity loads with the default, keeping the rest" ~:
      decodeSettings "{\"startingLives\":5}"
        @?= (edit "startingLives" 5 defaultSettings) { wordPlateOpacity = 0.5 }
  , "a stored wordPlateOpacity is read, and clamped to 0 to 1" ~:
      [ (decodeSettings ("{\"wordPlateOpacity\":" <> x <> "}")).wordPlateOpacity | x <- ["0", "0.2", "1", "3", "-1"] ]
        @?= ([0, 0.2, 1, 1, 0] :: [Double])

  , "an edit above the max clamps to the max" ~: (edit "startingLives" 5000 defaultSettings).startingLives @?= 1000
  , "an edit below the min clamps to the min" ~: (edit "stage1Speed" 0 defaultSettings).stageSpeeds @?= 0.01 : drop 1 defaultSettings.stageSpeeds
  , "a whole-number field rounds" ~: (edit "stage1Letters" 4.6 defaultSettings).stageWordLetters @?= 5 : drop 1 defaultSettings.stageWordLetters
  , "clamping is idempotent" ~:
      let s = clampSettings defaultSettings {startingLives = 5000, breather = 99, stageLengths = replicate 18 0}
      in clampSettings s @?= s
  , "the Wave pace at the end may be below the start: no rule ties them" ~:
      let s = edit "wavePaceStart" 120 (edit "wavePaceEnd" 80 defaultSettings)
      in (s.wavePaceStart, s.wavePaceEnd) @?= (120, 80)
  , "an invalid colour edit falls back to the default" ~:
      (setColour (col "playerColour") "red" defaultSettings).playerColour @?= defaultSettings.playerColour
  , "a colour edit is lower-cased" ~:
      (setColour (col "playerColour") "#ABCDEF" defaultSettings).playerColour @?= "#abcdef"

  , "reset Rules touches only Rules" ~:
      let s = edit "startingLives" 7 (edit "hitDistance" 2 defaultSettings)
          r = resetGroup Rules s
      in (r.startingLives, r.hitDistance) @?= (defaultSettings.startingLives, 2)
  , "reset Spawning touches only Spawning" ~:
      let s = edit "startingLives" 7 (edit "hitDistance" 2 defaultSettings)
          r = resetGroup Spawning s
      in (r.startingLives, r.hitDistance) @?= (7, defaultSettings.hitDistance)
  , "reset Stages touches only the Stage table" ~:
      let s = edit "stage3Pace" 90 (edit "breather" 2 defaultSettings)
          r = resetGroup Stages s
      in (r.stagePaces, r.breather) @?= (defaultSettings.stagePaces, 2)
  , "reset Camera, Animation, Timing, Colours" ~: do
      let s = edit "worldHeight" 30 $ edit "shotDuration" 0.9 $ edit "maxTickDt" 0.4
                $ edit "wordPlateOpacity" 0.9 $ setColour (col "starColour") "#123456" defaultSettings
      (resetGroup Camera s).worldHeight @?= 35
      (resetGroup Camera s).shotDuration @?= 0.9
      (resetGroup Animation s).shotDuration @?= 0.3
      (resetGroup Timing s).maxTickDt @?= 0.1
      (resetGroup Colours s).starColour @?= "#2a3140"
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
      let s = edit "stage4Pace" 44.25 $ edit "hitDistance" 1.5 $ edit "plusSpreadRadius" 1.5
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
      let s = decodeSettings "{\"startingLives\":\"five\",\"gracePeriod\":true,\"stage2Speed\":null}"
      in (s.startingLives, s.gracePeriod, s.stageSpeeds)
           @?= (defaultSettings.startingLives, defaultSettings.gracePeriod, defaultSettings.stageSpeeds)
  , "a wrong-typed colour falls back to its default" ~:
      (decodeSettings "{\"playerColour\":12,\"stage1Colour\":\"blue\"}").playerColour @?= defaultSettings.playerColour
  , "an invalid colour string falls back to its default" ~:
      (decodeSettings "{\"stage1Colour\":\"blue\"}").stage1Colour @?= defaultSettings.stage1Colour
  , "a fractional value in a whole-number field falls back" ~:
      (decodeSettings "{\"startingLives\":4.5}").startingLives @?= defaultSettings.startingLives
  , "an out-of-range stored value is clamped" ~:
      let s = decodeSettings "{\"startingLives\":5000,\"gracePeriod\":-3,\"worldHeight\":1e999}"
      in (s.startingLives, s.gracePeriod, s.worldHeight) @?= (1000, 0, 200)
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

