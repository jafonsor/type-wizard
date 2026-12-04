-- | Reading the defaults file, @common/defaults.json@ (ADR 0007): the one place
-- the defaults are written down. 'embedDefaults' reads it while the game is
-- compiled and puts the record in the code, so a file the game cannot use fails
-- the build, naming what is wrong, and no build reads it at run time.
module Game.Settings.DefaultsFile
  ( parseDefaults
  , embedDefaults
  ) where

import Data.Aeson (eitherDecodeStrict)
import Data.ByteString (ByteString)
import Data.ByteString qualified as BS
import Data.List (intercalate)
import Data.Text qualified as T
import Language.Haskell.TH (Exp, Q, runIO)
import Language.Haskell.TH.Syntax (addDependentFile, lift, makeRelativeToProject)

import Game.Settings.Fields
import Game.Settings.Record (Settings)

-- | A defaults file's record, or why it cannot be used: it is not JSON, a key
-- is missing, unknown or of the wrong type, a number is outside its range, or a
-- colour is not @#rrggbb@ in lower case.
parseDefaults :: ByteString -> Either String Settings
parseDefaults bytes = do
  s <- eitherDecodeStrict bytes
  case concatMap (problems s) (fieldTable s) of
    [] -> Right s
    found -> Left (intercalate "; " found)
  where
    problems s f = case f.fieldSpec of
      Num n ->
        let v = n.getNum s
            (lo, hi) = (n.numMin s, n.numMax s)
        in [ T.unpack f.fieldKey <> " is " <> show v <> ", outside " <> show lo <> " to " <> show hi
           | v < lo || v > hi ]
      Colour c ->
        let v = c.getColour s
        in [ T.unpack f.fieldKey <> " is " <> show v <> ", not a lower-case #rrggbb colour"
           | not (validColour v) || v /= T.toLower v ]

-- | The record of the file at this path (from the package's folder), as an
-- expression. The file is a dependency of the module, so a change recompiles it.
embedDefaults :: FilePath -> Q Exp
embedDefaults relative = do
  path <- makeRelativeToProject relative
  addDependentFile path
  bytes <- runIO (BS.readFile path)
  either (fail . ((relative <> ": ") <>)) lift (parseDefaults bytes)
