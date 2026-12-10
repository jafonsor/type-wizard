{-# LANGUAGE CPP #-}

-- | The pages and the switch between them: Game, and in the local build (cabal
-- flag @local-settings@, ADR 0007) Settings, which is also a panel over the
-- Game page. The Game page is the canvas: the start page, the Round and its
-- menus are all drawn on it ("Frontend.Game"); Settings is an ordinary web
-- page. The current page is a
-- 'Dynamic' held above the switch; there is no URL routing and no
-- @routeLink@ (spec section 8). Above the switch also sit the two pieces of
-- state that outlive a page: the 'Settings' record and the 'Save' (spec
-- sections 11 and 12), each one 'Dynamic' written on change. The deployed
-- build's 'Settings' are always the defaults.
module Frontend.Page
  ( Page (..)
  , pages
  , hasSettingsPage
  , pageSwitch
  ) where

import Control.Exception (evaluate)
import Control.Monad.Fix (MonadFix)
import Control.Monad.IO.Class (liftIO)
import Data.Map.Strict qualified as Map
import Data.Text (Text)
import Language.Javascript.JSaddle (liftJSM)
import Reflex.Dom.Core

import Frontend.Game (GameOut (..), gameCanvas)
#if defined(LOCAL_SETTINGS)
import Frontend.Settings (settingsPage, settingsPanel)
#endif
import Frontend.Storage (loadSave, loadSettings, storeSave, storeSettings)
import Frontend.Words (allWords, gameWords)
import Game.Save (Save (..), SaveSlot (..), editSlot, emptySlot, resetSlot, slotFromLoad, withBolts)
import Game.Settings qualified as S
import Game.Words (buildSteps)

data Page
  = Game
#if defined(LOCAL_SETTINGS)
  | Settings
#endif
  deriving stock (Eq, Show)

-- | The pages this build has (the Settings page is the local build's alone).
pages :: [Page]
#if defined(LOCAL_SETTINGS)
pages = [Game, Settings]
#else
pages = [Game]
#endif

-- | What a page hands back to the switch: a page to go to, and edits to the
-- state above it.
data PageOut t = PageOut
  { pageRequest :: Event t Page
  , settingsEdit :: Event t (S.Settings -> S.Settings)
  , saveEdit :: Event t (SaveSlot -> SaveSlot)
  }

pageOnly :: Reflex t => Event t Page -> PageOut t
pageOnly p = PageOut p never never

-- | Runs the pages. The 'S.Settings' and the 'Save' are read from storage once
-- the app runs in the browser (the exported page shows the defaults until
-- then), and each change is written back. A failing storage leaves the
-- in-memory values in charge.
pageSwitch
  :: (DomBuilder t m, PostBuild t m, MonadHold t m, MonadFix m, Prerender t m)
  => m ()
pageSwitch = mdo
  page <- holdDyn Game requested
  out <- dyn (pageWidget settings save locked <$> page)
  requested <- switchHold never (pageRequest <$> out)
  settingsEdits <- switchHold never (settingsEdit <$> out)
  saveEdits <- switchHold never (saveEdit <$> out)
  loaded <- fmap switchDyn $ prerender (pure never) do
    pb <- getPostBuild
    performEvent (liftJSM ((,) <$> loadSettings <*> loadSave) <$ pb)
  settings <- foldDyn ($) S.defaultSettings (leftmost [const . fst <$> loaded, settingsEdits])
  slot <- foldDyn ($) emptySlot (leftmost [const . slotFromLoad . snd <$> loaded, saveEdits])
  let save = slotSave <$> slot
      locked = not . slotWritable <$> slot
  -- The Words are built while the start page is shown, so the first Round does
  -- not (it cost over a second of the first Round after a page load). The work
  -- is forced in steps (the list's text, then 'buildSteps'), one every 20 ms, so
  -- the page keeps drawing frames and answering keys between them.
  prerender_ blank $ mdo
    pb <- getPostBuild
    next <- delay 0.02 (leftmost [0 <$ pb, (+ 1) <$> forced])
    done <- performEvent (liftIO . forceStep <$> next)
    let forced = fmapMaybe id done
    pure ()
  prerender_ blank do
    performEvent_ (liftJSM . storeSettings <$> updated settings)
    -- What was just loaded is not written back: a page that only looks (a staged
    -- URL, a page that is left at once) leaves the stored progress as it was.
    performEvent_ (liftJSM . storeSave <$> difference (updated slot) loaded)

-- | Forces step @n@ of the Words' build and returns the step just done (@n@)
-- while there is another after it, else Nothing; the caller adds 1.
forceStep :: Int -> IO (Maybe Int)
forceStep n = do
  mapM_ evaluate (take 1 (drop n steps))
  pure (if null (drop (n + 1) steps) then Nothing else Just n)
  where steps = (length allWords `seq` ()) : buildSteps gameWords

pageWidget
  :: ( DomBuilder t m, PostBuild t m, Prerender t m
#if defined(LOCAL_SETTINGS)
     , MonadHold t m, MonadFix m
#endif
     )
  => Dynamic t S.Settings -> Dynamic t Save -> Dynamic t Bool -> Page -> m (PageOut t)
pageWidget settings save locked = \case
  Game -> sectionWith (lockedAttr <$> locked) "game" "Game" do
    (panelOpen, edits) <- gamePanel settings
    out <- gameCanvas gameWords settings save locked panelOpen hasSettingsPage
    -- The Round's Points end with it: nothing is banked. The Streak and Bonus
    -- are saved per Kill or Typo, and stored by the persistence above.
    pure (pageOnly (settingsPage' out))
      { settingsEdit = edits
      , saveEdit = leftmost [editSlot <$> goSave out, resetSlot <$ goReset out, boltsSet settings edits] }
#if defined(LOCAL_SETTINGS)
  Settings -> section "settings" "Settings" do
    back <- button "Back"
    edits <- settingsPage settings
    pure (pageOnly (Game <$ back)) { settingsEdit = edits, saveEdit = boltsSet settings edits }
#endif
  where
    -- the word @settings@ of the start page goes to the Settings page, which
    -- only the local build has
#if defined(LOCAL_SETTINGS)
    settingsPage' out = Settings <$ goSettings out
#else
    settingsPage' _ = never
#endif

-- | The "Saved Bolts" testing shortcut (local build): an edit of the settings
-- that changes it to more than 0 sets the saved Bolts to it. Only edits made on
-- the Settings page or its panel count, so settings read from storage never
-- overwrite the saved progress, and a reset to 0 leaves it alone.
boltsSet
  :: Reflex t
  => Dynamic t S.Settings -> Event t (S.Settings -> S.Settings) -> Event t (SaveSlot -> SaveSlot)
boltsSet settings = attachWithMaybe
  (\old edit -> editSlot . withBolts <$> S.savedBoltsSet old (edit old))
  (current settings)

-- | Does the start page offer the word @settings@: the local build only.
hasSettingsPage :: Bool
#if defined(LOCAL_SETTINGS)
hasSettingsPage = True
#else
hasSettingsPage = False
#endif

-- | The Game page's button to the settings panel and the panel, which only the
-- local build has: whether it is open, and the edits made in it.
#if defined(LOCAL_SETTINGS)
gamePanel
  :: (DomBuilder t m, PostBuild t m, MonadHold t m, MonadFix m, Prerender t m)
  => Dynamic t S.Settings -> m (Dynamic t Bool, Event t (S.Settings -> S.Settings))
gamePanel = settingsPanel
#else
gamePanel
  :: (Reflex t, Monad m)
  => Dynamic t S.Settings -> m (Dynamic t Bool, Event t (S.Settings -> S.Settings))
gamePanel _ = pure (constDyn False, never)
#endif

#if defined(LOCAL_SETTINGS)
-- | A page: a wrapper tagged with @data-page@ and a title.
section :: DomBuilder t m => Text -> Text -> m a -> m a
section key title body =
  elAttr "section" ("data-page" =: key) do
    el "h1" $ text title
    body
#endif

-- | A page whose wrapper also carries these attributes, which change.
sectionWith
  :: (DomBuilder t m, PostBuild t m)
  => Dynamic t (Map.Map Text Text) -> Text -> Text -> m a -> m a
sectionWith extra key title body =
  elDynAttr "section" (Map.insert "data-page" key <$> extra) do
    el "h1" $ text title
    body

-- | @data-save-locked@ on the Game page while the stored progress came from
-- a newer build and is left alone (no text: what to tell the player is the
-- owner's to decide).
lockedAttr :: Bool -> Map.Map Text Text
lockedAttr True = Map.singleton "data-save-locked" ""
lockedAttr False = Map.empty
