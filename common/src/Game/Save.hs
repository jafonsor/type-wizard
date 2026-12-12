-- | Saved progress (spec section 18): Bolts, the Hangar's ranks
-- and switches, the unlocked Comet kinds, the Furthest Stage and whether a
-- Round was ever won. These are saved state, not settings, and have their own
-- key ('Game.Build.saveKey') and codec. Pure: the @localStorage@ access is in
-- the frontend.
--
-- Version 2 is the current shape. Version 1 (Total Points, Streak, Bonus) is
-- migrated on load: all three are dropped, everything else starts empty. A
-- version 2 record that still holds a @streak@ or @bonus@ (an older build wrote
-- them) is read and the two are dropped: neither is saved any more. A record of a /newer/ version is not read
-- ('FromNewerBuild'), and the 'SaveSlot' that holds it never offers text to
-- store, so the build that cannot read it leaves it as it is.
--
-- /Adding an entry./ A new Upgrade or Comet kind is one more constructor and
-- its key in 'upgradeKey' or 'cometKey' (the compiler asks for it): the codec,
-- the clamping and the tests that walk @[minBound ..]@ follow. A new saved
-- field is a field here, its default in 'emptySave', its clamp in 'clampSave'
-- and its key in 'saveToValue' and 'saveFromValue', with a new version only
-- if an old record could no longer be read as it is.
module Game.Save
  ( Save (..)
  , Upgrade (..)
  , CometKind (..)
  , Owned (..)
  , emptySave
  , SoundPrefs (..)
  , defaultSound
  , effectsCeiling
  , SoundFeedback (..)
  , soundFeedback
  , currentVersion
  , upgradeKey
  , cometKey
  , powerKey
  , rankCeiling
  , stageCeiling
  , countCeiling
  , ownedRank
  , upgradeOn
  , cometOn
  , powerOn
  , withBolts
  , clampSave
  , encodeSave
  , LoadedSave (..)
  , decodeSave
  , saveToValue
  , saveFromValue
  , SaveSlot (..)
  , emptySlot
  , slotFromLoad
  , editSlot
  , resetSlot
  , slotText
  , newerSaveNotice
  , newerSaveNoticeLines
  , slotNotice
  ) where

import Data.Aeson (Value (..), eitherDecodeStrict, encode, object, (.=))
import Data.Aeson.Key qualified as Key
import Data.Aeson.KeyMap qualified as KeyMap
import Data.ByteString.Lazy qualified as LBS
import Data.Foldable (toList)
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Maybe (fromMaybe, mapMaybe)
import Data.Scientific (toRealFloat)
import Data.Set (Set)
import Data.Set qualified as Set
import Data.Text (Text)
import Data.Text qualified as T
import Data.Text.Encoding (decodeUtf8, encodeUtf8)

import Game.Power (Power)
import Game.Power qualified as P

-- | The four Upgrades the Hangar sells (spec section 8): Maximum Life, Grace
-- Period, slower Enemy movement and More Points.
data Upgrade = MaxLife | GracePeriod | SlowerEnemies | MorePoints
  deriving stock (Eq, Ord, Show, Enum, Bounded)

-- | The Comet kinds the Hangar unlocks (spec section 13).
data CometKind = Shockwave | Freeze | Jackpot
  deriving stock (Eq, Ord, Show, Enum, Bounded)

-- | A permanent Upgrade the player owns: its Hangar rank (1 or more, see
-- 'rankCeiling') and whether its switch is on. A switched-off Upgrade gives
-- none of its ranks.
data Owned = Owned
  { rank :: Int
  , switchedOn :: Bool
  }
  deriving stock (Eq, Show)

-- | Whole numbers are non-negative.
--
-- 'hangar' holds only owned Upgrades (rank 1 or more): an Upgrade not in it
-- has rank 0 and no switch to speak of. 'furthestStage' is 'Nothing' before
-- the first Round; 'Game.State.progressSave' writes it and 'won'.
data Save = Save
  { bolts :: Int
  , hangar :: Map Upgrade Owned
  , unlockedComets :: Set CometKind
  , cometsOff :: Set CometKind -- ^ the unlocked kinds whose switch is off (a kind not in it is on)
  , ownedPowers :: Set Power -- ^ the Powers unlocked in the Hangar (none in a save made before they were sold)
  , powersOff :: Set Power -- ^ the owned Powers whose switch is off (a Power not in it is on)
  , furthestStage :: Maybe Int
  , won :: Bool -- ^ a Round was ever won
  , sound :: SoundPrefs -- ^ the Settings menu's choices (they survive "Reset progress")
  }
  deriving stock (Eq, Show)

-- | What the Settings menu keeps (spec "Sound" section 1): master sound on or
-- off, the effects volume in steps of a tenth ('effectsCeiling' is full) and
-- whether key presses click. A save that holds none of them (an older one)
-- reads as 'defaultSound', which is why the version stays 2.
data SoundPrefs = SoundPrefs
  { masterOn :: Bool
  , effectsStep :: Int
  , typingOn :: Bool
  }
  deriving stock (Eq, Show)

-- | All on, full volume.
defaultSound :: SoundPrefs
defaultSound = SoundPrefs { masterOn = True, effectsStep = effectsCeiling, typingOn = True }

-- | The top step of the effects volume.
effectsCeiling :: Int
effectsCeiling = 10

-- | The sound the Settings menu plays for a change (the page maps each to a
-- sound): a sample Impact when the effects step moved, one key click when
-- typing came on, a short chime when master came on; nothing when something
-- went off.
data SoundFeedback = StepSample | TypingClick | MasterChime
  deriving stock (Eq, Show)

-- | The feedback of a change of the choices, from the old to the new.
soundFeedback :: SoundPrefs -> SoundPrefs -> [SoundFeedback]
soundFeedback old new =
  [ MasterChime | new.masterOn, not old.masterOn ]
  <> [ TypingClick | new.typingOn, not old.typingOn ]
  <> [ StepSample | new.effectsStep /= old.effectsStep ]

emptySave :: Save
emptySave = Save
  { bolts = 0, hangar = Map.empty
  , unlockedComets = Set.empty, cometsOff = Set.empty
  , ownedPowers = Set.empty, powersOff = Set.empty, furthestStage = Nothing, won = False
  , sound = defaultSound }

currentVersion :: Int
currentVersion = 2

-- | The key of each Upgrade and Comet kind in the stored record.
upgradeKey :: Upgrade -> Text
upgradeKey = \case
  MaxLife -> "maxLife"
  GracePeriod -> "gracePeriod"
  SlowerEnemies -> "slowerEnemies"
  MorePoints -> "morePoints"

cometKey :: CometKind -> Text
cometKey = \case
  Shockwave -> "shockwave"
  Freeze -> "freeze"
  Jackpot -> "jackpot"

-- | The key of each Power in the stored record, and the word that unlocks it in the Hangar.
powerKey :: Power -> Text
powerKey = \case
  P.Restore -> "heal"
  P.Freeze -> "chill"
  P.PushBack -> "push"
  P.DoublePoints -> "double"

-- | The widest Hangar rank the save holds. The maximum Hangar ranks are
-- settings (spec section 17) and cut what is above them with no refund, so
-- the save only stops what no setting could allow.
rankCeiling :: Int
rankCeiling = 99

-- | The highest Stage the save holds (spec section 4: 18 Stages).
stageCeiling :: Int
stageCeiling = 18

-- | The largest whole number the save holds. It fits an 'Int' of 32 bits,
-- which is what the wasm build has.
countCeiling :: Int
countCeiling = 1_000_000_000

-- | The Hangar rank of an Upgrade: 0 when not owned.
ownedRank :: Upgrade -> Save -> Int
ownedRank u s = maybe 0 (.rank) (Map.lookup u s.hangar)

-- | Whether the Upgrade's ranks count: owned and switched on.
upgradeOn :: Upgrade -> Save -> Bool
upgradeOn u s = maybe False (.switchedOn) (Map.lookup u s.hangar)

-- | Whether the Comet kind's ranks can be sold and its Comets drawn: unlocked
-- in the Hangar and its switch not off.
cometOn :: CometKind -> Save -> Bool
cometOn k s = k `Set.member` s.unlockedComets && k `Set.notMember` s.cometsOff

-- | Whether the Power can be drawn for a Stage: unlocked in the Hangar and its
-- switch not off.
powerOn :: Power -> Save -> Bool
powerOn p s = p `Set.member` s.ownedPowers && p `Set.notMember` s.powersOff

-- | Every value brought into what the save can hold: counts to 0 to
-- 'countCeiling', ranks to 1 to 'rankCeiling' (an Upgrade of rank 0 is not
-- owned, so it is dropped), the Furthest Stage to 1 to 'stageCeiling'.
clampSave :: Save -> Save
clampSave s = Save
  { bolts = count s.bolts
  , hangar = Map.mapMaybe owned s.hangar
  , unlockedComets = s.unlockedComets
  , cometsOff = s.cometsOff `Set.intersection` s.unlockedComets
  , ownedPowers = s.ownedPowers
  , powersOff = s.powersOff `Set.intersection` s.ownedPowers
  , furthestStage = min stageCeiling <$> (s.furthestStage >>= \n -> if n >= 1 then Just n else Nothing)
  , won = s.won
  , sound = s.sound { effectsStep = min effectsCeiling (max 0 s.sound.effectsStep) }
  }
  where
    count = min countCeiling . max 0
    owned o | o.rank >= 1 = Just o { rank = min rankCeiling o.rank }
            | otherwise = Nothing

saveToValue :: Save -> Value
saveToValue s = object
  [ "version" .= currentVersion
  , "bolts" .= s.bolts
  , "hangar" .= object
      [ Key.fromText (upgradeKey u) .= object ["rank" .= o.rank, "on" .= o.switchedOn]
      | (u, o) <- Map.toList s.hangar ]
  , "comets" .= map cometKey (Set.toList s.unlockedComets)
  , "cometsOff" .= map cometKey (Set.toList s.cometsOff)
  , "powers" .= map powerKey (Set.toList s.ownedPowers)
  , "powersOff" .= map powerKey (Set.toList s.powersOff)
  , "furthestStage" .= s.furthestStage
  , "won" .= s.won
  , "soundMaster" .= s.sound.masterOn
  , "soundEffects" .= s.sound.effectsStep
  , "soundTyping" .= s.sound.typingOn
  ]

encodeSave :: Save -> Text
encodeSave = decodeUtf8 . LBS.toStrict . encode . saveToValue . clampSave

-- | What reading a stored record gives: the progress, or the news that a newer
-- build wrote it and this one cannot read it.
data LoadedSave
  = Loaded Save
  | FromNewerBuild
  deriving stock (Eq, Show)

-- | Unreadable text, a non-object or a record with no readable version gives
-- the empty save.
decodeSave :: Text -> LoadedSave
decodeSave t = either (const (Loaded emptySave)) saveFromValue (eitherDecodeStrict (encodeUtf8 t))

-- | Version 2 is read as it is, version 1 is migrated, a newer version is
-- 'FromNewerBuild', anything else (no version, a fractional or older one, a
-- wrong type) is the empty save. Within a record, a missing or wrongly typed
-- field is its empty value; a negative number is 0, a fractional count is 0,
-- one beyond the range of 'Int' is the largest, and the rest is 'clampSave'.
saveFromValue :: Value -> LoadedSave
saveFromValue = \case
  Object o
    | Just (Number v) <- KeyMap.lookup "version" o ->
        let d = toRealFloat v :: Double
        in if d == 2 then Loaded (clampSave (current o))
           else if d == 1 then Loaded migrated
           else if d > 2 then FromNewerBuild
           else Loaded emptySave
  _ -> Loaded emptySave
  where
    -- Version 1: the Total Points, Streak and Bonus are all dropped.
    migrated = emptySave
    current o = Save
      { bolts = field "bolts" o
      , hangar = Map.fromList (mapMaybe (owned o) [minBound .. maxBound])
      , unlockedComets = kinds "comets" o
      , cometsOff = kinds "cometsOff" o
      , ownedPowers = powers "powers" o
      , powersOff = powers "powersOff" o
      , furthestStage = case KeyMap.lookup "furthestStage" o of
          Just (Number n) -> wholeCount (toRealFloat n)
          _ -> Nothing
      , won = KeyMap.lookup "won" o == Just (Bool True)
      , sound = SoundPrefs
          { masterOn = KeyMap.lookup "soundMaster" o /= Just (Bool False)
          , effectsStep = case KeyMap.lookup "soundEffects" o of
              Just (Number n) -> maybe effectsCeiling (min effectsCeiling) (wholeCount (toRealFloat n))
              _ -> effectsCeiling
          , typingOn = KeyMap.lookup "soundTyping" o /= Just (Bool False)
          }
      }
    kinds name o = case KeyMap.lookup name o of
      Just (Array xs) -> Set.fromList [ k | String n <- toList xs, k <- [minBound .. maxBound], cometKey k == n ]
      _ -> Set.empty
    powers name o = case KeyMap.lookup name o of
      Just (Array xs) -> Set.fromList [ p | String n <- toList xs, p <- [minBound .. maxBound], powerKey p == n ]
      _ -> Set.empty
    owned o u = case KeyMap.lookup "hangar" o >>= \case { Object h -> KeyMap.lookup (Key.fromText (upgradeKey u)) h; _ -> Nothing } of
      Just (Object e) -> Just (u, Owned { rank = field "rank" e, switchedOn = KeyMap.lookup "on" e /= Just (Bool False) })
      _ -> Nothing
    -- A whole non-negative number, capped at 'countCeiling'.
    wholeCount :: Double -> Maybe Int
    wholeCount d
      | d >= fromIntegral countCeiling = Just countCeiling
      | d >= 0 && d == fromIntegral (floor d :: Int) = Just (floor d)
      | otherwise = Nothing
    field :: Key.Key -> KeyMap.KeyMap Value -> Int
    field k o = case KeyMap.lookup k o of
      Just (Number n) -> fromMaybe 0 (wholeCount (toRealFloat n))
      _ -> 0

-- | What the page holds above its pages: the progress, and whether it may be
-- stored. It cannot be when the record found was from a newer build: that
-- page plays with an empty save in memory and leaves the record alone.
data SaveSlot = SaveSlot
  { slotSave :: Save
  , slotWritable :: Bool
  }
  deriving stock (Eq, Show)

emptySlot :: SaveSlot
emptySlot = SaveSlot emptySave True

slotFromLoad :: LoadedSave -> SaveSlot
slotFromLoad = \case
  Loaded s -> SaveSlot s True
  FromNewerBuild -> SaveSlot emptySave False

-- | An edit of the progress; it never makes a locked slot writable.
editSlot :: (Save -> Save) -> SaveSlot -> SaveSlot
editSlot f sl = sl { slotSave = f sl.slotSave }

-- | The save with its Bolts set to this many (held to 'countCeiling'): the
-- local build's "Saved Bolts" testing shortcut.
withBolts :: Int -> Save -> Save
withBolts n sv = sv { bolts = min countCeiling (max 0 n) }

-- | "Reset progress": everything cleared, and the slot writable again, so a
-- newer build's record is overwritten by the empty one (the player asked for
-- it, with two clicks). The Settings menu's choices are not progress and stay.
resetSlot :: SaveSlot -> SaveSlot
resetSlot sl = emptySlot { slotSave = emptySave { sound = sl.slotSave.sound } }

-- | The text to store for the slot's progress, or 'Nothing' when it must not
-- be stored.
slotText :: SaveSlot -> Maybe Text
slotText sl
  | sl.slotWritable = Just (encodeSave sl.slotSave)
  | otherwise = Nothing

-- | The one line the start page shows while the slot holds a newer build's
-- record (spec section 18).
newerSaveNotice :: Text
newerSaveNotice = T.unwords newerSaveNoticeLines

-- | The notice as the start page draws it: two lines, so that it fits the
-- 18-unit start menu at its narrowest.
newerSaveNoticeLines :: [Text]
newerSaveNoticeLines = ["Progress is from a newer version", "and will not be saved"]

-- | The notice to show for the slot: only when it cannot be stored.
slotNotice :: SaveSlot -> Maybe Text
slotNotice sl
  | sl.slotWritable = Nothing
  | otherwise = Just newerSaveNotice
