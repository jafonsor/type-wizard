-- | The Settings page of the local build (ADR 0007), and the same page as a
-- panel over the game. The cabal flag @local-settings@ lists this module; the
-- deployed build does not compile it.
--
-- It shows, in order: the values that differ from the defaults, each with its
-- own reset, or "All defaults"; "Copy defaults file"; the groups of fields with
-- their resets; and "Reset all". Everything on it comes from the field table
-- ('S.fields'), and what it says and does with a record is pure
-- ("Game.Settings").
module Frontend.Settings
  ( settingsPage
  , settingsPanel
  ) where

import Control.Monad (void)
import Control.Monad.Fix (MonadFix)
import Control.Monad.IO.Class (liftIO)
import Data.Map.Strict qualified as Map
import Data.Text (Text)
import Data.Text qualified as T
import Language.Javascript.JSaddle
  (JSM, function, jsg, liftJSM, valIsNull, valIsUndefined, (!), (#))
import Reflex.Dom.Core
import Text.Read (readMaybe)

import Game.Settings qualified as S

-- | The page's content, below whatever frames it. Hands out the edits.
settingsPage
  :: (DomBuilder t m, PostBuild t m, MonadHold t m, MonadFix m, Prerender t m)
  => Dynamic t S.Settings -> m (Event t (S.Settings -> S.Settings))
settingsPage settings = do
  valueReset <- changesSection settings
  copyDefaults settings
  groupEdits <- traverse (settingsGroup settings) S.groups
  resetAll <- button "Reset all"
  pure (leftmost (valueReset : (S.resetAll <$ resetAll) : groupEdits))

-- | The Game page's "Settings" button and the panel it opens, closed to begin
-- with: whether it is open, and the edits. The panel is 'settingsPage' under a
-- "Close settings" button and a title, built anew each time it is opened. The
-- key shim (@static/src/js/keys.js@) knows both by their @data-@ attributes: it
-- reports nothing to the game while the panel is in the page, and leaves a press
-- of the button to the browser.
settingsPanel
  :: (DomBuilder t m, PostBuild t m, MonadHold t m, MonadFix m, Prerender t m)
  => Dynamic t S.Settings -> m (Dynamic t Bool, Event t (S.Settings -> S.Settings))
settingsPanel settings = mdo
  (toggle, _) <- elAttr' "button" ("type" =: "button" <> "data-settings-toggle" =: "") (text "Settings")
  open <- holdUniqDyn =<< holdDyn False (leftmost [True <$ domEvent Click toggle, False <$ close])
  shown <- dyn $ ffor open \case
    False -> pure (never, never)
    True -> elAttr "div" ("class" =: "settings-panel" <> "data-settings-panel" =: "") do
      (doneEl, _) <- elAttr' "button" ("type" =: "button" <> "data-settings-close" =: "") (text "Close settings")
      let done = domEvent Click doneEl
      el "h2" $ text "Settings"
      inPanel <- settingsPage settings
      pure (done, inPanel)
  close <- switchHold never (fst <$> shown)
  edits <- switchHold never (snd <$> shown)
  pure (open, edits)

-- | The values that differ from the defaults, each worded
-- "name: default → current" with its own "Reset", or "All defaults".
changesSection
  :: (DomBuilder t m, PostBuild t m, MonadHold t m, MonadFix m)
  => Dynamic t S.Settings -> m (Event t (S.Settings -> S.Settings))
changesSection settings = elAttr "div" ("class" =: "changes" <> "data-section" =: "changes") do
  differing <- holdUniqDyn (S.changes <$> settings)
  resets <- dyn $ ffor differing \case
    [] -> never <$ el "p" (text "All defaults")
    cs -> el "ul" (leftmost <$> traverse change cs)
  switchHold never resets
  where
    change c = elAttr "li" ("data-change" =: c.changeKey) do
      el "span" $ text (S.changeText c)
      reset <- button "Reset"
      pure (S.resetValue c.changeKey <$ reset)

-- | "Copy defaults file": puts the whole of the defaults file, with the current
-- values, on the clipboard, to be pasted over @common/defaults.json@. If the
-- browser refuses the clipboard (a page served from neither HTTPS nor
-- localhost has none), the text is shown to be copied by hand.
copyDefaults
  :: (DomBuilder t m, PostBuild t m, MonadHold t m, Prerender t m)
  => Dynamic t S.Settings -> m ()
copyDefaults settings = elClass "div" "copy-defaults" do
  click <- button "Copy defaults file"
  let file = tag (S.renderDefaultsFile <$> current settings) click
  results <- fmap switchDyn $ prerender (pure never) do
    (done, fire) <- newTriggerEvent
    performEvent_ $ ffor file \t -> liftJSM (writeClipboard t (fire . (,) t))
    pure done
  -- What was last copied goes stale with the next change, and its note with it.
  outcome <- holdDyn Nothing (leftmost [Just <$> results, Nothing <$ updated settings])
  dyn_ $ ffor outcome \case
    Nothing -> blank
    Just (_, True) -> status "Copied. Paste it over common/defaults.json."
    Just (t, False) -> do
      status "The browser refused the clipboard. Copy the text below over common/defaults.json."
      elAttr "textarea" ("readonly" =: "" <> "rows" =: "20" <> "data-defaults-file" =: "") (text t)
  where
    status = elAttr "p" ("data-copy-status" =: "") . text

-- | Writes the text to the clipboard and says whether it worked.
writeClipboard :: Text -> (Bool -> IO ()) -> JSM ()
writeClipboard t done = do
  clipboard <- jsg ("navigator" :: Text) ! ("clipboard" :: Text)
  none <- (||) <$> valIsUndefined clipboard <*> valIsNull clipboard
  if none
    then liftIO (done False)
    else do
      written <- clipboard # ("writeText" :: Text) $ [t]
      yes <- function \_ _ _ -> liftIO (done True)
      no <- function \_ _ _ -> liftIO (done False)
      void $ written # ("then" :: Text) $ (yes, no)

-- | One group of settings: its fields and its reset button.
settingsGroup
  :: (DomBuilder t m, MonadHold t m, MonadFix m)
  => Dynamic t S.Settings -> S.Group -> m (Event t (S.Settings -> S.Settings))
settingsGroup settings g =
  elAttr "fieldset" ("data-group" =: S.groupLabel g) do
    el "legend" $ text (S.groupLabel g)
    edits <- traverse (fieldWidget settings) (S.fieldsIn g)
    reset <- button ("Reset " <> S.groupLabel g)
    pure $ leftmost ((S.resetGroup g <$ reset) : edits)

-- | One field: its label and control, and under them its description, always
-- shown. The description is outside the @label@, so it is not part of the
-- control's name.
fieldWidget
  :: (DomBuilder t m, MonadHold t m, MonadFix m)
  => Dynamic t S.Settings -> S.Field -> m (Event t (S.Settings -> S.Settings))
fieldWidget settings f = elClass "div" "setting" do
  edit <- el "label" do
    text (f.fieldLabel <> " ")
    case f.fieldSpec of
      S.Num n -> numberField settings f.fieldKey n
      S.Colour c -> colourField settings f.fieldKey c
  elClass "p" "setting-description" $ text f.fieldDescription
  pure edit

-- | A number control. It clamps while editing: every parsable keystroke edits
-- the record (so the stored value is always in range), a value above the
-- maximum is rewritten in the box at once, and one below the minimum is
-- rewritten when the edit is committed (so typing @0.8@ with a minimum of
-- @0.5@ is not cut short at the @0@). Changes that come from elsewhere (a
-- reset, a cross-field clamp) are written to the box too.
numberField
  :: forall t m. (DomBuilder t m, MonadHold t m, MonadFix m)
  => Dynamic t S.Settings -> Text -> S.NumSpec -> m (Event t (S.Settings -> S.Settings))
numberField settings key n = mdo
  s0 <- sample (current settings)
  let valueOf = n.getNum
      bounds = S.fieldBounds n <$> settings
      attrsOf (lo, hi) = Map.fromList
        [("min", Just (S.renderNum lo)), ("max", Just (S.renderNum hi))]
      (lo0, hi0) = S.fieldBounds n s0
      config = (def :: InputElementConfig EventResult t (DomBuilderSpace m))
        { _inputElementConfig_initialValue = S.renderNum (valueOf s0)
        , _inputElementConfig_setValue = Just (leftmost [overshoot, committed, external])
        , _inputElementConfig_elementConfig = elementCfg
            (Map.fromList
              [ ("type", "number"), ("data-key", key)
              , ("step", if n.integral then "1" else "any")
              , ("min", S.renderNum lo0), ("max", S.renderNum hi0)
              ])
            (Just (attrsOf <$> updated bounds))
        }
  ie <- inputElement config
  let typed = _inputElement_input ie
      parsed = fmapMaybe parseNum typed
      overshoot = attachWithMaybe
        (\s v -> let hi = snd (S.fieldBounds n s) in if v > hi then Just (S.renderNum hi) else Nothing)
        (current settings) parsed
      committed = tag (S.renderNum . valueOf <$> current settings) (domEvent Change (_inputElement_element ie))
      external = S.renderNum <$> difference (changed (valueOf <$> settings)) typed
  pure (S.setNumber n <$> parsed)

-- | A colour control, a plain @input type=color@.
colourField
  :: forall t m. (DomBuilder t m, MonadHold t m, MonadFix m)
  => Dynamic t S.Settings -> Text -> S.ColourSpec -> m (Event t (S.Settings -> S.Settings))
colourField settings key c = mdo
  s0 <- sample (current settings)
  let external = difference (changed (c.getColour <$> settings)) (_inputElement_input ie)
      config = (def :: InputElementConfig EventResult t (DomBuilderSpace m))
        { _inputElementConfig_initialValue = c.getColour s0
        , _inputElementConfig_setValue = Just external
        , _inputElementConfig_elementConfig = elementCfg
            (Map.fromList [("type", "color"), ("data-key", key)]) Nothing
        }
  ie <- inputElement config
  pure (S.setColour c <$> _inputElement_input ie)

parseNum :: Text -> Maybe Double
parseNum t = readMaybe (fixup (T.unpack (T.strip t)))
  where
    fixup s = case s of
      '.' : _ -> '0' : s
      _ | not (null s), last s == '.' -> s <> "0"
      _ -> s

-- | The updates of a 'Dynamic' that really change its value.
changed :: (Reflex t, Eq a) => Dynamic t a -> Event t a
changed d = attachWithMaybe (\old new -> if old == new then Nothing else Just new) (current d) (updated d)

elementCfg
  :: forall t s. (Reflex t, DomSpace s)
  => Map.Map AttributeName Text -> Maybe (Event t (Map.Map AttributeName (Maybe Text)))
  -> ElementConfig EventResult t s
elementCfg attrs modify = (def :: ElementConfig EventResult t s)
  { _elementConfig_initialAttributes = attrs
  , _elementConfig_modifyAttributes = modify
  }
