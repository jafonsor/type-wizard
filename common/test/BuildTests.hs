-- | What each build keeps in the browser (ADR 0007), for both, whichever the
-- page is compiled as.
module BuildTests (buildTests) where

import Data.Maybe (isNothing, maybeToList)
import Data.Text (Text)
import Data.Text qualified as T
import Test.HUnit

import Game.Build
import Game.Save (LoadedSave (..), decodeSave, emptySave)
import Game.Save qualified as Save
import Game.Settings

-- | A number of Starting Lives that is not the default.
lives :: Int
lives = if defaultSettings.startingLives == 7 then 8 else 7

changed :: Settings
changed = defaultSettings {startingLives = lives}

-- | A record holding only what differs from the defaults.
ownRecord :: Text
ownRecord = "{\"startingLives\":" <> T.pack (show lives) <> "}"

-- | What the build before this one stored: every value, with a version.
earlierRecord :: Text
earlierRecord = "{\"version\":3,\"startingLives\":9,\"worldHeight\":20}"

builds :: [Build]
builds = [Deployed, Local]

-- | Every @localStorage@ key a build uses.
keys :: Build -> [Text]
keys b = maybeToList (settingsKey b) <> [saveKey b]

buildTests :: Test
buildTests = TestLabel "builds" $ TestList
  [ "the deployed build has no settings storage" ~: assertBool "has a key" (isNothing (settingsKey Deployed))
  , "the deployed build ignores stored settings and starts with the defaults" ~:
      map (startingSettings Deployed) [Nothing, Just ownRecord, Just earlierRecord]
        @?= replicate 3 defaultSettings
  , "the deployed build writes no settings" ~:
      storedSettings Deployed changed @?= Nothing
  , "the local build starts with the defaults when nothing is stored" ~:
      startingSettings Local Nothing @?= defaultSettings
  , "the local build reads what it stored" ~:
      startingSettings Local (Just ownRecord) @?= changed
  , "the local build stores only the differences, under its own key" ~:
      storedSettings Local changed @?= Just ("typewizard.local.settings", ownRecord)
  , "what the local build stores is what it starts with next" ~:
      let s = changed {playerColour = "#123456"}
      in startingSettings Local (snd <$> storedSettings Local s) @?= s
  , "the local build's keys" ~: keys Local @?= ["typewizard.local.settings", "typewizard.local.save"]
  , "the deployed build keeps the published progress key" ~: keys Deployed @?= ["typewizard.save"]
  , "the two builds share no key" ~: [ k | k <- keys Local, k `elem` keys Deployed ] @?= []
  , "both builds read the save under their own key with the same codec, so a version 1 record is migrated in each" ~:
      [ (saveKey b, decodeSave "{\"version\":1,\"totalPoints\":100,\"streak\":7,\"bonus\":0}") | b <- builds ]
        @?= [ (k, Loaded emptySave { Save.streak = 7 }) | k <- ["typewizard.save", "typewizard.local.save"] ]
  , "no build reads the settings earlier builds stored, so they are discarded" ~:
      filter (elem "typewizard.settings" . keys) builds @?= []
  ]
