-- | The two builds of the game and what each keeps in the browser (ADR 0007).
-- The deployed build is the published page: it plays with the defaults in code
-- and neither reads nor writes settings. The local build is the owner's
-- playtesting tool: it has the Settings page and stores its settings. Each has
-- its own @localStorage@ keys, so the two share nothing even on one origin.
--
-- Pure, so both builds' behaviour is tested whichever is compiled. Which one
-- the page is, a compiler pragma decides ("Frontend.Storage").
module Game.Build
  ( Build (..)
  , settingsKey
  , startingSettings
  , storedSettings
  , saveKey
  ) where

import Data.Text (Text)

import Game.Settings (Settings, decodeSettings, defaultSettings, encodeSettings)

data Build = Deployed | Local
  deriving stock (Eq, Show)

-- | Where a build stores its settings, if it stores any. The key is not the one
-- earlier builds used (@typewizard.settings@), so what they stored is never
-- read.
settingsKey :: Build -> Maybe Text
settingsKey = \case
  Deployed -> Nothing
  Local -> Just "typewizard.local.settings"
{-# INLINE settingsKey #-}

-- | The settings a build starts with, given the text stored under its
-- 'settingsKey' (if any).
startingSettings :: Build -> Maybe Text -> Settings
startingSettings build stored = case settingsKey build of
  Just _ | Just t <- stored -> decodeSettings t
  _ -> defaultSettings
{-# INLINE startingSettings #-}

-- | What a build writes for these settings: the key and the text, or nothing.
storedSettings :: Build -> Settings -> Maybe (Text, Text)
storedSettings build s = (\key -> (key, encodeSettings s)) <$> settingsKey build
{-# INLINE storedSettings #-}

-- | Where a build stores its saved progress ("Game.Save").
saveKey :: Build -> Text
saveKey = \case
  Deployed -> "typewizard.save"
  Local -> "typewizard.local.save"
{-# INLINE saveKey #-}
