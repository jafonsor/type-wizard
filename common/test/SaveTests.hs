-- | Saved progress (spec section 18): the version 2 shape, its clamping, the
-- migration of version 1, a newer version left alone, and Reset progress.
module SaveTests (saveTests) where

import Data.Aeson (Value (..), decode)
import Data.Aeson.Key qualified as Key
import Data.Aeson.KeyMap qualified as KeyMap
import Data.ByteString.Lazy qualified as LBS
import Data.Map.Strict qualified as Map
import Data.Set qualified as Set
import Data.Text (Text)
import Data.Text qualified as T
import Data.Text.Encoding qualified as T
import Test.HUnit

import Game.Power (Power (DoublePoints, Restore))
import Game.Save

upgrades :: [Upgrade]
upgrades = [minBound .. maxBound]

cometKinds :: [CometKind]
cometKinds = [minBound .. maxBound]

-- | A stored record of this text, read.
load :: Text -> Save
load t = case decodeSave t of
  Loaded s -> s
  FromNewerBuild -> error "a newer version"

lookupKey :: Text -> Text -> Maybe Value
lookupKey k t = case decode (LBS.fromStrict (T.encodeUtf8 t)) of
  Just (Object o) -> KeyMap.lookup (Key.fromText k) o
  _ -> Nothing

-- | A save with every field set to something.
full :: Save
full = Save
  { bolts = 1234
  , hangar = Map.fromList [(MaxLife, Owned 2 True), (MorePoints, Owned 3 False)]
  , unlockedComets = Set.fromList [Shockwave, Jackpot]
  , cometsOff = Set.fromList [Jackpot]
  , ownedPowers = Set.fromList [Restore, DoublePoints], powersOff = Set.fromList [DoublePoints]
  , furthestStage = Just 12, won = True
  , sound = SoundPrefs { masterOn = False, effectsStep = 4, typingOn = False } }

-- | A version 1 record: Total Points 100, Streak 7, Bonus 2.
v1 :: Text
v1 = "{\"version\":1,\"totalPoints\":100,\"streak\":7,\"bonus\":2}"

saveTests :: Test
saveTests = TestLabel "save" $ TestList
  [ "the empty save has no Bolts, ranks, unlocks, Furthest Stage or win" ~:
      emptySave @?= Save { bolts = 0, hangar = Map.empty
                         , unlockedComets = Set.empty, cometsOff = Set.empty
                         , ownedPowers = Set.empty, powersOff = Set.empty, furthestStage = Nothing, won = False
                         , sound = SoundPrefs { masterOn = True, effectsStep = 10, typingOn = True } }
  , "a record with no switches (an older save) has every kind on" ~: do
      let s = load "{\"version\":2,\"comets\":[\"freeze\"]}"
      (cometOn Freeze s, cometOn Shockwave s) @?= (True, False)
  , "a Comet switch survives a store and a read; one for a kind not unlocked is dropped" ~: do
      let s = load (encodeSave emptySave { unlockedComets = Set.fromList [Freeze], cometsOff = Set.fromList [Freeze, Jackpot] })
      (s.cometsOff, cometOn Freeze s) @?= (Set.fromList [Freeze], False)
  , "round trip, every field" ~: load (encodeSave full) @?= full
  , "round trip, empty" ~: load (encodeSave emptySave) @?= emptySave
  , "stored with version 2" ~: lookupKey "version" (encodeSave emptySave) @?= Just (Number 2)
  , "an Upgrade's switch is kept apart from its rank" ~: do
      let s = load (encodeSave emptySave { hangar = Map.fromList [ (u, Owned 1 (u == GracePeriod)) | u <- upgrades ] })
      [ (u, upgradeOn u s) | u <- upgrades ] @?= [ (u, u == GracePeriod) | u <- upgrades ]
      map (`ownedRank` s) upgrades @?= map (const 1) upgrades
  , "an Upgrade not owned has rank 0 and no switch on" ~: (ownedRank MaxLife emptySave, upgradeOn MaxLife emptySave) @?= (0, False)
  , "every Upgrade and Comet kind has its own key, and round-trips on it" ~: do
      map upgradeKey upgrades @?= ["maxLife", "gracePeriod", "slowerEnemies", "morePoints"]
      map cometKey cometKinds @?= ["shockwave", "freeze", "jackpot"]
      let s = emptySave { hangar = Map.fromList [ (u, Owned 2 True) | u <- upgrades ], unlockedComets = Set.fromList cometKinds }
      load (encodeSave s) @?= s
  , "the Furthest Stage is none before the first Round, and stays none" ~: do
      (load (encodeSave emptySave)).furthestStage @?= Nothing
      lookupKey "furthestStage" (encodeSave emptySave) @?= Just Null

  -- Reading what is unreadable
  , "garbage gives the empty save" ~: decodeSave "%%%" @?= Loaded emptySave
  , "an empty text gives the empty save" ~: decodeSave "" @?= Loaded emptySave
  , "a non-object gives the empty save" ~: decodeSave "5" @?= Loaded emptySave
  , "an array gives the empty save" ~: decodeSave "[2]" @?= Loaded emptySave
  , "no version gives the empty save" ~: decodeSave "{\"streak\":9}" @?= Loaded emptySave
  , "a version of the wrong type gives the empty save" ~:
      map decodeSave ["{\"version\":\"2\",\"streak\":9}", "{\"version\":null}", "{\"version\":[2]}"] @?= replicate 3 (Loaded emptySave)
  , "a version below 1, or between 1 and 2, gives the empty save" ~:
      map decodeSave ["{\"version\":0,\"streak\":9}", "{\"version\":-3,\"streak\":9}", "{\"version\":1.5,\"streak\":9}"]
        @?= replicate 3 (Loaded emptySave)
  , "missing fields are empty" ~: decodeSave "{\"version\":2,\"bolts\":9}" @?= Loaded emptySave { bolts = 9 }
  , "wrong-typed fields are empty" ~:
      decodeSave "{\"version\":2,\"streak\":\"9\",\"bonus\":null,\"bolts\":[1],\"hangar\":5,\"comets\":\"freeze\",\"furthestStage\":\"3\",\"won\":1}"
        @?= Loaded emptySave
  , "an Upgrade entry of the wrong type is not owned; an unknown key is ignored" ~:
      decodeSave "{\"version\":2,\"hangar\":{\"maxLife\":3,\"gracePeriod\":{\"rank\":2},\"jetpack\":{\"rank\":9}},\"comets\":[\"freeze\",7,\"laser\"]}"
        @?= Loaded emptySave { hangar = Map.fromList [(GracePeriod, Owned 2 True)], unlockedComets = Set.fromList [Freeze] }

  -- Clamping
  , "negative and fractional counts are 0" ~:
      decodeSave "{\"version\":2,\"streak\":-1,\"bonus\":2.5,\"bolts\":-5}" @?= Loaded emptySave
  , "huge counts cap at the ceiling instead of overflowing" ~:
      (load "{\"version\":2,\"streak\":1e999,\"bonus\":1e30,\"bolts\":1e999}").bolts @?= countCeiling
  , "a Hangar rank is 1 to the ceiling: rank 0 or less is not owned, more is cut" ~: do
      let s = load "{\"version\":2,\"hangar\":{\"maxLife\":{\"rank\":0},\"gracePeriod\":{\"rank\":-2},\"slowerEnemies\":{\"rank\":1e9},\"morePoints\":{\"rank\":1.5}}}"
      s.hangar @?= Map.fromList [(SlowerEnemies, Owned rankCeiling True)]
  , "the Furthest Stage is 1 to the ceiling, or none" ~:
      map (\n -> (load ("{\"version\":2,\"furthestStage\":" <> n <> "}")).furthestStage) ["0", "-4", "2.5", "1", "7", "18", "19", "1e9", "null"]
        @?= [Nothing, Nothing, Nothing, Just 1, Just 7, Just stageCeiling, Just stageCeiling, Just stageCeiling, Nothing]
  , "encoding clamps what a caller built out of range" ~:
      load (encodeSave emptySave { bolts = -3, hangar = Map.fromList [(MaxLife, Owned 0 True), (GracePeriod, Owned 500 False)], furthestStage = Just 0 })
        @?= emptySave { hangar = Map.fromList [(GracePeriod, Owned rankCeiling False)] }

  -- Migration
  , "version 1 is migrated: Total Points, Streak and Bonus all dropped, Bolts 0, the rest empty" ~:
      decodeSave v1 @?= Loaded emptySave
  , "a migrated record is stored as version 2 without the Total Points" ~: do
      let stored = encodeSave (load v1)
      lookupKey "version" stored @?= Just (Number 2)
      lookupKey "totalPoints" stored @?= Nothing
      lookupKey "bolts" stored @?= Just (Number 0)
  , "version 1 is the empty save whatever its fields hold" ~: do
      decodeSave "{\"version\":1,\"totalPoints\":9}" @?= Loaded emptySave
      decodeSave "{\"version\":1,\"streak\":\"9\",\"bonus\":[1]}" @?= Loaded emptySave
      decodeSave "{\"version\":1,\"totalPoints\":-5,\"streak\":-1,\"bonus\":2}" @?= Loaded emptySave
      decodeSave "{\"version\":1,\"streak\":2.5,\"bonus\":1}" @?= Loaded emptySave
  , "version 1 keeps nothing that only version 2 holds" ~:
      decodeSave "{\"version\":1,\"streak\":3,\"bolts\":50,\"won\":true,\"furthestStage\":5,\"hangar\":{\"maxLife\":{\"rank\":2}}}"
        @?= Loaded emptySave

  -- A newer version
  , "a version above the current one is from a newer build" ~:
      map decodeSave ["{\"version\":3}", "{\"version\":99,\"streak\":9}", "{\"version\":2.5}", "{\"version\":1e999}"] @?= replicate 4 FromNewerBuild
  , "a newer record is not read, whatever it holds" ~: decodeSave "{\"version\":99,\"newThing\":[1],\"bolts\":\"x\"}" @?= FromNewerBuild
  , "found from a newer build, the slot plays with the empty save and offers nothing to store" ~: do
      let sl = slotFromLoad (decodeSave "{\"version\":99,\"streak\":9}")
      sl @?= SaveSlot emptySave False
      slotText sl @?= Nothing
  , "no edit of a newer build's slot ever offers text to store (nothing is written, so the record stays byte for byte)" ~: do
      let sl0 = slotFromLoad FromNewerBuild
          edits = [ \s -> s { bolts = 5 }, \s -> s { bolts = 10 }, \s -> s { won = True }, id ]
          steps = scanl (flip editSlot) sl0 edits
      map slotText steps @?= replicate (length steps) Nothing
      map slotWritable steps @?= replicate (length steps) False
      (slotSave (last steps)).bolts @?= 10
  , "a readable slot offers its text, which reads back as the save" ~: do
      let sl = editSlot (\s -> s { bolts = 4 }) (slotFromLoad (decodeSave v1))
      fmap (decodeSave) (slotText sl) @?= Just (Loaded emptySave { bolts = 4 })
  , "Reset progress clears all of it" ~: do
      let sl = editSlot (const full) emptySlot
      slotSave (resetSlot sl) @?= emptySave { sound = full.sound }
      slotText (resetSlot sl) @?= Just (encodeSave emptySave { sound = full.sound })
  , "an old save without the sound fields reads master on, effects 10 and typing on, and keeps the version 2" ~: do
      let old = "{\"version\":2,\"bolts\":9,\"won\":true}"
      decodeSave old @?= Loaded emptySave { bolts = 9, won = True }
      (load old).sound @?= SoundPrefs True 10 True
      lookupKey "version" (encodeSave (load old)) @?= Just (Number 2)
  , "the sound choices round-trip, whatever they are" ~:
      mapM_ (\p -> (load (encodeSave emptySave { sound = p })).sound @?= p)
        [ SoundPrefs m e t | m <- [True, False], e <- [0 .. 10], t <- [True, False] ]
  , "a wrong sound field reads its default, and a step outside 0 to 10 is held to it" ~: do
      (load "{\"version\":2,\"soundMaster\":1,\"soundEffects\":\"3\",\"soundTyping\":null}").sound @?= SoundPrefs True 10 True
      (load "{\"version\":2,\"soundEffects\":99}").sound.effectsStep @?= 10
      (load "{\"version\":2,\"soundEffects\":-4}").sound.effectsStep @?= 10
      (load "{\"version\":2,\"soundEffects\":2.5}").sound.effectsStep @?= 10
      (clampSave emptySave { sound = SoundPrefs True 40 True }).sound.effectsStep @?= 10
      (clampSave emptySave { sound = SoundPrefs True (-2) True }).sound.effectsStep @?= 0
  , "Reset progress keeps the sound choices and clears the rest" ~: do
      let sl = SaveSlot full { sound = SoundPrefs False 3 True } True
      slotSave (resetSlot sl) @?= emptySave { sound = SoundPrefs False 3 True }
      slotWritable (resetSlot (SaveSlot emptySave False)) @?= True
  , "a newer build's slot plays with the default choices, and a change of them stores nothing" ~: do
      let sl = slotFromLoad FromNewerBuild
      sl.slotSave.sound @?= defaultSound
      slotText (editSlot (\s -> s { sound = SoundPrefs False 0 False }) sl) @?= Nothing
  , "Reset progress is the one thing that overwrites a newer build's record: the slot is writable again" ~: do
      let sl = resetSlot (slotFromLoad FromNewerBuild)
      sl @?= emptySlot
      slotText sl @?= Just (encodeSave emptySave)
  , "the menu notice: a newer build's slot says so, an ordinary slot says nothing" ~: do
      slotNotice (slotFromLoad (decodeSave "{\"version\":99}")) @?= Just newerSaveNotice
      slotNotice (slotFromLoad (decodeSave v1)) @?= Nothing
      slotNotice (slotFromLoad (decodeSave (encodeSave emptySave { bolts = 3 }))) @?= Nothing
      slotNotice emptySlot @?= Nothing
      T.toLower newerSaveNotice @?= "progress is from a newer version and will not be saved"
  , "Reset progress on a newer build's slot writes an empty save of the current version, and the notice goes" ~: do
      let sl = resetSlot (slotFromLoad FromNewerBuild)
      slotNotice sl @?= Nothing
      fmap (\t -> (lookupKey "version" t, decodeSave t)) (slotText sl) @?= Just (Just (Number (fromIntegral currentVersion)), Loaded emptySave)
  , "an edit after the reset of a newer build's slot is stored" ~:
      fmap T.length (slotText (editSlot (\s -> s { bolts = 1 }) (resetSlot (slotFromLoad FromNewerBuild)))) /= Nothing @? "not stored"
  ]
