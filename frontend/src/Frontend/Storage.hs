{-# LANGUAGE CPP #-}

-- | The @localStorage@ seam (spec section 12): a thin wrapper over the JS shim
-- @static/src/js/storage.js@ (@window.TypeWizardStorage@). Every call also
-- tolerates the shim being absent or throwing, so a failure means defaults
-- on load and a dropped write on store. The pure codecs are in
-- "Game.Settings" and "Game.Save"; what each build reads and writes, and under
-- which keys, is "Game.Build".
--
-- The interface is @JSM@ rather than the spec's bare @IO@, because the
-- calls go through the JavaScript context.
module Frontend.Storage
  ( loadSave
  , storeSave
  , loadSettings
  , storeSettings
  , thisBuild
  ) where

import Control.Exception (SomeException)
import Control.Monad (void)
import Data.Foldable (for_)
import Data.Text (Text)
import Language.Javascript.JSaddle

import Game.Build
import Game.Save (LoadedSave (..), SaveSlot, decodeSave, emptySave, slotText)
import Game.Settings (Settings)

-- | Which build this page is: the local one when compiled with the cabal flag
-- @local-settings@.
thisBuild :: Build
#if defined(LOCAL_SETTINGS)
thisBuild = Local
#else
thisBuild = Deployed
#endif

-- | What the build's save key holds: nothing stored is the empty save.
loadSave :: JSM LoadedSave
loadSave = maybe (Loaded emptySave) decodeSave <$> load (saveKey thisBuild)

-- | Writes the slot's progress, unless it holds none to write (it was found
-- written by a newer build, see "Game.Save").
storeSave :: SaveSlot -> JSM ()
storeSave sl = for_ (slotText sl) (store (saveKey thisBuild))

-- | The deployed build reads nothing: it gets the defaults.
loadSettings :: JSM Settings
loadSettings = startingSettings thisBuild <$> maybe (pure Nothing) load (settingsKey thisBuild)

-- | The deployed build writes nothing.
storeSettings :: Settings -> JSM ()
storeSettings s = for_ (storedSettings thisBuild s) (uncurry store)

-- | The stored text, or 'Nothing' if there is none or storage failed.
load :: Text -> JSM (Maybe Text)
load key = attempt Nothing do
  v <- jsg ("TypeWizardStorage" :: Text) # ("load" :: Text) $ [key]
  fromJSVal v

store :: Text -> Text -> JSM ()
store key value = attempt () do
  void $ jsg ("TypeWizardStorage" :: Text) # ("store" :: Text) $ (key, value)

attempt :: a -> JSM a -> JSM a
attempt fallback act = act `catch` \(_ :: SomeException) -> pure fallback
