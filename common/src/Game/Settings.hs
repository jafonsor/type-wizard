-- | Every tunable of the game (spec section 11) as one record, with a field
-- table that gives each field its label, description, default, minimum and
-- maximum, and a clamp that keeps a record valid. Pure: no IO, no Reflex.
--
-- This module is the whole interface of the settings. The record is in
-- "Game.Settings.Record", the field table in "Game.Settings.Fields" and the
-- reading of the defaults file in "Game.Settings.DefaultsFile". Everything
-- here (the clamp, the resets, the differences from the defaults, the stored
-- form, the defaults file) runs from 'fields', and so does the Settings page of
-- the local build (ADR 0007).
--
-- /Defaults./ @common/defaults.json@ holds them all and is compiled in
-- ('defaultSettings'). 'renderDefaultsFile' writes a record as that file.
--
-- /Stored form./ Only the values that differ from the defaults, as one flat
-- JSON object ('encodeSettings'). A changed default therefore applies to every
-- value that was not changed, with no migration, and there is no version.
module Game.Settings
  ( Settings (..)
  , defaultSettings
    -- * The Stage table
  , stageCount
  , stageKey
  , stagePaceAt
  , stageLengthAt
  , stageLettersAt
  , stageSpeedAt
  , stageExtraAt
  , stageMinisAt
  , stageBossWordsAt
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
  , savedBoltsSet
    -- * Differences from the defaults
  , Change (..)
  , changes
  , changeText
  , resetValue
    -- * Stored form
  , encodeSettings
  , decodeSettings
    -- * The defaults file
  , renderDefaultsFile
  , parseDefaults
  , renderNum
  ) where

import Data.Aeson (Object, Value (..), eitherDecodeStrict, encode, object, toJSON, (.=))
import Data.Aeson.Key qualified as Key
import Data.Aeson.KeyMap qualified as KeyMap
import Data.ByteString.Lazy qualified as LBS
import Data.Scientific (toRealFloat)
import Data.Text (Text)
import Data.Text qualified as T
import Data.Text.Encoding (decodeUtf8, encodeUtf8)
import Numeric (showFFloat)

import Game.Settings.DefaultsFile (embedDefaults, parseDefaults)
import Game.Settings.Fields
import Game.Settings.Record (Settings (..), stageCount, stageKey)

-- | The defaults, as @common/defaults.json@ holds them.
defaultSettings :: Settings
defaultSettings = $(embedDefaults "defaults.json")

-- | A Stage's cell of each column of the Stage table. A Stage outside 1 to
-- 'stageCount' reads as the nearest one.
stagePaceAt, stageLengthAt, stageSpeedAt :: Settings -> Int -> Double
stagePaceAt s = cellOf s.stagePaces
stageLengthAt s = cellOf s.stageLengths
stageSpeedAt s = cellOf s.stageSpeeds

-- | The share of a Stage's paced letters its Extra Enemies bring, in percent.
stageExtraAt :: Settings -> Int -> Double
stageExtraAt s = cellOf s.stageExtraLetters

-- | The Mini-bosses among a Stage's Waves.
stageMinisAt :: Settings -> Int -> Int
stageMinisAt s = cellOf s.stageMinis

-- | The Words of a Stage's Boss.
stageBossWordsAt :: Settings -> Int -> Int
stageBossWordsAt s = cellOf s.stageBossWords

stageLettersAt :: Settings -> Int -> Int
stageLettersAt s = cellOf s.stageWordLetters

cellOf :: [a] -> Int -> a
cellOf cells stage = cells !! (max 1 (min stageCount stage) - 1)

-- | Every field, in page order (see 'fieldTable').
fields :: [Field]
fields = fieldTable defaultSettings

fieldsIn :: Group -> [Field]
fieldsIn g = filter ((== g) . fieldGroup) fields

-- | The bounds a number field has right now, given the other fields.
fieldBounds :: NumSpec -> Settings -> (Double, Double)
fieldBounds n s = (n.numMin s, n.numMax s)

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

-- | Brings every field inside its bounds (a bound may read another field, so
-- one pass settles them in table order; none does today). Idempotent.
clampSettings :: Settings -> Settings
clampSettings s0 = foldl' (flip clampField) s0 fields

-- | Sets a number field (a user edit), clamped, and re-settles the others.
setNumber :: NumSpec -> Double -> Settings -> Settings
setNumber n v s = clampSettings (n.putNum v s)

-- | Sets a colour field; an invalid value leaves it at its default.
setColour :: ColourSpec -> Text -> Settings -> Settings
setColour c v s = clampSettings (c.putColour v s)

putDefault :: Field -> Settings -> Settings
putDefault f = case f.fieldSpec of
  Num n -> n.putNum n.numDefault
  Colour c -> c.putColour c.colourDefault

-- | Puts every field of the group back to its default.
resetGroup :: Group -> Settings -> Settings
resetGroup g s = clampSettings (foldl' (flip putDefault) s (fieldsIn g))

resetAll :: Settings -> Settings
resetAll = const defaultSettings

-- * Differences from the defaults

-- | A field's value as the stored form holds it.
fieldValue :: Field -> Settings -> Value
fieldValue f s = case f.fieldSpec of
  Num n
    | n.integral -> toJSON (round (n.getNum s) :: Int)
    | otherwise -> toJSON (n.getNum s)
  Colour c -> String (c.getColour s)

-- | A field's value as a person reads it, and as the defaults file writes it
-- (less a colour's quotes).
shownValue :: Field -> Settings -> Text
shownValue f s = case f.fieldSpec of
  Num n -> renderNum (n.getNum s)
  Colour c -> c.getColour s

differs :: Settings -> Field -> Bool
differs s f = fieldValue f s /= fieldValue f defaultSettings

-- | A value that is not its default.
data Change = Change
  { changeKey :: Text
  , changeName :: Text -- ^ the field's label
  , changeDefault :: Text
  , changeCurrent :: Text
  }
  deriving stock (Eq, Show)

-- | Every value that differs from its default, in page order.
changes :: Settings -> [Change]
changes s =
  [ Change f.fieldKey f.fieldLabel (shownValue f defaultSettings) (shownValue f s)
  | f <- fields, differs s f ]

-- | A change as the Settings page words it: @name: default → current@.
changeText :: Change -> Text
changeText c = c.changeName <> ": " <> c.changeDefault <> " → " <> c.changeCurrent

-- | Puts the value with this key back to its default (an unknown key changes
-- nothing). A bound that reads another field still holds.
resetValue :: Text -> Settings -> Settings
resetValue key s =
  clampSettings (foldl' (flip putDefault) s (filter ((== key) . (.fieldKey)) fields))

-- * Stored form

-- | The values that differ from the defaults, as a flat JSON object (@{}@ when
-- none does).
encodeSettings :: Settings -> Text
encodeSettings s = decodeUtf8 (LBS.toStrict (encode (object
  [ Key.fromText f.fieldKey .= fieldValue f s | f <- fields, differs s f ])))

-- | The defaults with the stored values over them. Anything unreadable gives the
-- defaults; a key no field has is ignored; a value of the wrong type keeps its
-- default; a number out of range is clamped.
decodeSettings :: Text -> Settings
decodeSettings t = case eitherDecodeStrict (encodeUtf8 t) of
  Right (Object o) -> fromObject o
  _ -> defaultSettings

fromObject :: Object -> Settings
fromObject o = foldl' readField defaultSettings fields
  where
    readField s f = clampField f case (f.fieldSpec, KeyMap.lookup (Key.fromText f.fieldKey) o) of
      (Num n, Just (Number x))
        | not n.integral || isInfinite d || d == fromIntegral (round d :: Integer) -> n.putNum d s
        where d = toRealFloat x
      (Colour c, Just (String v)) -> c.putColour v s
      _ -> s

-- * The defaults file

-- | A record written as the defaults file: every value, one to a line, in page
-- order with a blank line between groups. Pasted over @common/defaults.json@ it
-- makes the record the new defaults.
renderDefaultsFile :: Settings -> Text
renderDefaultsFile s = "{\n" <> T.intercalate ",\n\n" (map block (filter inFile groups)) <> "\n}\n"
  where
    block g = T.intercalate ",\n" (map line (filter (.fieldInDefaultsFile) (fieldsIn g)))
    line f = "  " <> json (String f.fieldKey) <> ": " <> case f.fieldSpec of
      Num _ -> shownValue f s
      Colour _ -> json (String (shownValue f s))
    inFile g = any (.fieldInDefaultsFile) (fieldsIn g)
    json = decodeUtf8 . LBS.toStrict . encode

-- | A number as the Settings page and the defaults file write it: whole numbers
-- without a point, and no exponent notation ('show' would give @6.0e-2@ for
-- 0.06). The shortest digits that read back as the same number.
renderNum :: Double -> Text
renderNum x
  | x == fromIntegral r = T.pack (show r)
  | otherwise = T.pack (showFFloat Nothing x "")
  where r = round x :: Integer

-- | The \"Saved Bolts\" testing shortcut: the Bolts the saved progress is to be
-- set to when an edit takes the settings from the first record to the second:
-- the new value if it is more than 0 and not the old one, otherwise nothing (0
-- leaves the saved Bolts alone, so a reset of the settings never wipes them).
savedBoltsSet :: Settings -> Settings -> Maybe Int
savedBoltsSet old new
  | new.savedBolts > 0 && new.savedBolts /= old.savedBolts = Just new.savedBolts
  | otherwise = Nothing
