{-# LANGUAGE CPP #-}

-- | The pages and the switch between them: Start and Game, and in the local
-- build (cabal flag @local-settings@, ADR 0007) Settings, which is also a panel
-- over the Game page. The current page is a
-- 'Dynamic' held above the switch; there is no URL routing and no
-- @routeLink@ (spec section 8). Above the switch also sit the two pieces of
-- state that outlive a page: the 'Settings' record and the 'Save' (spec
-- sections 11 and 12), each one 'Dynamic' written on change. The deployed
-- build's 'Settings' are always the defaults.
module Frontend.Page
  ( Page (..)
  , pageSwitch
  ) where

import Control.Monad.Fix (MonadFix)
import Data.Text (Text)
import Data.Text qualified as T
import Language.Javascript.JSaddle (liftJSM)
import Reflex.Dom.Core

import Frontend.Game (GameOut (..), gameCanvas)
#if defined(LOCAL_SETTINGS)
import Frontend.Settings (settingsPage, settingsPanel)
#endif
import Frontend.Storage (loadSave, loadSettings, storeSave, storeSettings)
import Frontend.Words (allWords, gameWords)
import Game.Save (Save (..), emptySave)
import Game.State (bankRound)
import Game.Settings qualified as S

data Page
  = Start
  | Game
#if defined(LOCAL_SETTINGS)
  | Settings
#endif
  deriving stock (Eq, Show)

-- | What a page hands back to the switch: a page to go to, and edits to the
-- state above it.
data PageOut t = PageOut
  { pageRequest :: Event t Page
  , settingsEdit :: Event t (S.Settings -> S.Settings)
  , saveEdit :: Event t (Save -> Save)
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
  page <- holdDyn Start requested
  out <- dyn (pageWidget settings save <$> page)
  requested <- switchHold never (pageRequest <$> out)
  settingsEdits <- switchHold never (settingsEdit <$> out)
  saveEdits <- switchHold never (saveEdit <$> out)
  loaded <- fmap switchDyn $ prerender (pure never) do
    pb <- getPostBuild
    performEvent (liftJSM ((,) <$> loadSettings <*> loadSave) <$ pb)
  settings <- foldDyn ($) S.defaultSettings (leftmost [const . fst <$> loaded, settingsEdits])
  save <- foldDyn ($) emptySave (leftmost [const . snd <$> loaded, saveEdits])
  prerender_ blank do
    performEvent_ (liftJSM . storeSettings <$> updated settings)
    performEvent_ (liftJSM . storeSave <$> updated save)

pageWidget
  :: (DomBuilder t m, PostBuild t m, MonadHold t m, MonadFix m, Prerender t m)
  => Dynamic t S.Settings -> Dynamic t Save -> Page -> m (PageOut t)
pageWidget settings save = \case
  Start -> section "start" "Start" do
    el "p" $ text $ "Words: " <> T.pack (show (length allWords))
    stat "total-points" "Total Points" (.totalPoints)
    stat "streak" "Streak" (.streak)
    stat "bonus" "Bonus" (.bonus)
    play <- button "Play"
    toSettings <- settingsButton
    progress <- resetProgress
    pure (pageOnly (leftmost [Game <$ play, toSettings])) { saveEdit = progress }
  Game -> section "game" "Game" do
    menu <- button "Menu"
    (panelOpen, edits) <- gamePanel settings
    out <- gameCanvas gameWords settings save panelOpen
    -- RoundEnded: the root banks the Round Points once (the Over transition
    -- fires once per Round) and the save is stored by the persistence below.
    -- Menu, Escape and "Back to start" leave; leaving mid-Round banks nothing.
    pure (pageOnly (Start <$ leftmost [menu, goLeave out]))
      { settingsEdit = edits
      , saveEdit = mergeWith (.) [goSave out, bankRound <$> goRoundEnded out] }
#if defined(LOCAL_SETTINGS)
  Settings -> section "settings" "Settings" do
    back <- button "Back"
    edits <- settingsPage settings
    pure (pageOnly (Start <$ back)) { settingsEdit = edits }
#endif
  where
    stat key label get =
      elAttr "p" ("data-stat" =: key) do
        text (label <> ": ")
        dynText (T.pack . show . get <$> save)

-- | The Start page's button to the Settings page, which only the local build
-- has.
settingsButton :: DomBuilder t m => m (Event t Page)
#if defined(LOCAL_SETTINGS)
settingsButton = fmap (Settings <$) (button "Settings")
#else
settingsButton = pure never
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

-- | A page: a wrapper tagged with @data-page@ and a title.
section :: DomBuilder t m => Text -> Text -> m a -> m a
section key title body =
  elAttr "section" ("data-page" =: key) do
    el "h1" $ text title
    body

-- | "Reset progress", on the Start page of every build: it needs a second
-- click, "Really reset?", and then clears Total Points, Streak and Bonus. The
-- settings are left alone.
resetProgress
  :: (DomBuilder t m, MonadHold t m, MonadFix m, PostBuild t m)
  => m (Event t (Save -> Save))
resetProgress = elClass "div" "reset-progress" do
  rec armed <- holdDyn False (leftmost [True <$ arm, False <$ confirm])
      (b, _) <- el' "button" $ dynText (label <$> armed)
      let click = domEvent Click b
          arm = gate (not <$> current armed) click
          confirm = gate (current armed) click
  pure (const emptySave <$ confirm)
  where
    label a = if a then "Really reset?" else "Reset progress"
