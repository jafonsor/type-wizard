-- | The Game page's canvas and the game network on it (spec sections 5 to 8).
-- Reflex creates a fresh @canvas@ on each visit; once it is in the page the
-- renderer takes it over. Leaving the page removes the canvas, and the render
-- loop stops by itself on its next frame, so nothing here tears anything down
-- (the network lives in the page's widget and goes with it).
--
-- The network, per visit:
--
-- * the render pull (which the JS-owned rAF loop calls once per frame) fires
--   an @Aspect@ through @newTriggerEvent@ when the viewport's aspect ratio
--   changes (always on a visit's first frame), then one @Tick@ with the frame
--   time. 'step' therefore knows the real aspect at the first @Tick@ that
--   spawns, which places the Round's first Enemy ("Play again" keeps it:
--   @Start@ carries the aspect over). A key pressed after a frame is applied
--   after that frame's @Aspect@ and @Tick@, so 'step' judges which Words are
--   Visible by the aspect and the Camera centre of the last frame drawn;
-- * the page opens on the start page, a menu drawn on the canvas (the state is
--   'Idle'; the page tells it the app's 'Save' and whether the build has a
--   Settings page, and again at each change of the Save). Typing the word
--   @play@ (or pressing it) makes the state ask for a Round ('S.menuRequest'),
--   and the page then fires @Start seed save@ with a clock-derived seed and
--   the app's current 'Save' (the carried-in Streak), a moment later (one
--   propagation after the request, so the state's own update does not feed
--   back into its inputs). "Play again" does the same;
-- * the key shim (@static/src/js/keys.js@) listens to @keydown@ on @window@
--   while this canvas is attached and fires one @Key c@ (as typed, case
--   included), @CapsLock@ or @Tab@ per Keystroke through @newTriggerEvent@ (Tab's default is prevented in JS);
-- * the inputs are merged into one event and folded with 'step' under the
--   app's current 'Settings', so a change applies to the Round in play (see
--   "Game.State"); the Scene is built with the settings the state holds;
-- * every new state is written to an 'IORef' (the handoff cell, never an
--   @MVar@: the pull only peeks and never blocks);
-- * the pull returns @Nothing@ until the first state exists, then a freshly
--   built 'Scene' on every frame.
--
-- Scoring is persisted from here: each new state in which a Kill or a Typo
-- just happened fires one @Save -> Save@ edit (the Streak and its Bonus) that
-- the page switch applies to the app's @Dynamic Save@ and stores.
--
-- /Round end./ At 0 Lives the Phase is Over and the page shows the Round
-- Summary (a DOM panel over the frozen canvas). The Round's Points end with the
-- Round: nothing is saved at its end (the Streak and Bonus were saved per Kill
-- or Typo). "Play again" and Enter (Over only) re-fire @Start@ with a fresh
-- seed and the current 'Save'; "Back to start" sends @Leave@ and Escape is the
-- state's own @Escape@: both bring the start page back on the same canvas.
--
-- /Menus./ The start page and the Break are drawn on the canvas and moved
-- through by typing or by pressing a word ("Game.Menu", "Game.State.Menus");
-- the page only carries what they ask for out: the Settings page (@goSettings@)
-- and the reset of the saved progress (@goReset@).
--
-- /Blur./ The key shim reports window @blur@, @focus@ and any pointer press
-- as inputs; 'step' keeps the pause (see "Game.State"), and a DOM overlay
-- says "Paused, click or press any key to resume" while @paused@ is set.
--
-- /Settings panel./ In the local build the page has a panel over the game
-- ("Frontend.Settings"), and tells the canvas whether it is open: that is the
-- 'S.SettingsPanel' input, which pauses the Round. While it is open the key
-- shim reports no key and no pointer press, 'step' would not resume on one
-- anyway, Enter and Escape do nothing, the Round Summary's buttons do nothing,
-- and the Paused overlay is not shown, so the field is in full view. The
-- deployed build passes a panel that is always closed.
--
-- Dev hook: with @?hook@ in the page URL each new state also writes a JSON
-- summary to @window.TypeWizardGame.json@ (@TypeWizardGame.state()@ parses
-- it), for the browser check. Without @?hook@ nothing is built.
module Frontend.Game
  ( GameOut (..)
  , gameCanvas
  ) where

import Control.Monad (when)
import Data.Foldable (for_)
import Control.Monad.IO.Class (liftIO)
import Data.IORef (IORef, newIORef, readIORef, writeIORef)
import Data.Text (Text)
import Data.Text qualified as T
import Data.Word (Word64)
import Text.Read (readMaybe)
import Language.Javascript.JSaddle (JSM, function, jsg, liftJSM, toJSVal, valToNumber, valToText, (!), (#), (<#))
import Reflex.Dom.Core

import Frontend.Bench (runBench)
import Game.Debug (stateSummaryText)
import Game.Menu (MenuAction (..))
import Game.Save (Save)
import Game.Scene (buildScene)
import Game.Settings (Settings)
import Game.State (GameState (..), Phase (..), RoundResult (..), initialState, step)
import Game.State qualified as S
import Game.Summary (furthestRow, summaryRows)
import Game.Words (Words)
import Renderer

-- | What the page hands out: edits of the app's 'Save' (the Streak after a
-- Kill or Typo), and the requests of the start page that are not the canvas's
-- own: open the Settings page (local build) and reset the saved progress.
data GameOut t = GameOut
  { goSave :: Event t (Save -> Save)
  , goSettings :: Event t ()
  , goReset :: Event t ()
  }

-- | A choice on the Round Summary.
data Choice = PlayAgain | BackToStart
  deriving stock (Eq)

-- | The canvas, filling the window behind the page's controls, with the game
-- on it. If the renderer cannot start (no WebGL), the page shows the reason
-- in place of a blank canvas. The two last arguments say whether the settings
-- panel is open and whether the build has a Settings page (the start page then
-- offers the word @settings@).
gameCanvas
  :: (DomBuilder t m, Prerender t m)
  => Words -> Dynamic t Settings -> Dynamic t Save -> Dynamic t Bool -> Bool -> m (GameOut t)
gameCanvas ws settings save panelShown hasSettings = do
  out <- gameCanvas' ws settings save panelShown hasSettings
  pure GameOut
    { goSave = switchDyn (goSave <$> out)
    , goSettings = switchDyn (goSettings <$> out)
    , goReset = switchDyn (goReset <$> out)
    }

gameCanvas'
  :: (DomBuilder t m, Prerender t m)
  => Words -> Dynamic t Settings -> Dynamic t Save -> Dynamic t Bool -> Bool -> m (Dynamic t (GameOut t))
gameCanvas' ws settings save panelShown hasSettings = prerender (pure (GameOut never never never)) $ mdo
  (canvas, _) <- elAttr' "canvas" ("class" =: "game-canvas") blank
  pb <- getPostBuild
  (tickE, fireTick) <- newTriggerEvent
  (aspectE, fireAspect) <- newTriggerEvent
  (keyE, fireKey) <- newTriggerEvent
  cell <- liftIO (newIORef Nothing)
  hookOn <- liftIO (newIORef False)
  lastAspect <- liftIO (newIORef Nothing)

  -- Inputs of one batch are merged, never dropped: Start, Aspect and Tick
  -- are different events and may fire together. They apply in this order, so
  -- a Tick that spawns has the aspect of its frame.
  seedE <- performEvent (liftJSM clockSeed <$ leftmost [playAgain, playAsked])
  -- The Save changes because of the state (a Kill saves the Streak), so the
  -- state hears of a change a propagation later, as it hears of a request for
  -- a Round: the same propagation would be a causality loop.
  savedLater <- delay 0 (updated save)
  let inputs = mergeWith (<>)
        [ pure <$> attachWith (\sv sd -> S.Start sd sv) (current save) seedE
        , pure (S.SettingsWord hasSettings) <$ pb
        , pure . S.Saved <$> leftmost [tag (current save) pb, savedLater]
        , pure S.Leave <$ backToStart
        , pure . S.Aspect <$> aspectE
        , pure . S.Tick <$> tickE
        , pure . keyInput <$> keyE
        , pure . S.SettingsPanel <$> updated panelShown
        ]
  gameState <- foldDyn (\(s, is) st -> foldl' (flip (step s ws)) st is) initialState
    (attachWith (,) (current settings) inputs)

  -- Enter plays again, but only while the Round Summary shows. With the
  -- settings panel open, Enter does nothing (nor does Escape: 'step' knows).
  let isOver = (\st -> st.phase == Over) <$> current gameState
      closed = not <$> current panelShown
      enterPlay = () <$ gate ((&&) <$> isOver <*> closed) (ffilter (== "Enter") keyE)

  -- What the menus ask for: each request of the state, once (its count rises).
  let asked = attachWithMaybe
        (\old new -> if new.menuSeq /= old.menuSeq then new.menuRequest else Nothing)
        (current gameState) (updated gameState)
  -- The Round starts a propagation later: the state's own update must not feed
  -- the inputs that make it.
  playAsked <- delay 0 (() <$ ffilter (== Play) asked)

  -- The Round Summary (Phase Over) and the Paused overlay (blur).
  overDyn <- holdUniqDyn (S.roundResult <$> gameState)
  panels <- dyn $ ffor overDyn \case
    Nothing -> pure never
    Just r -> summaryPanel save r
  choice <- gate closed <$> switchHold never panels
  pausedDyn <- holdUniqDyn ((\st open -> st.paused && not open) <$> gameState <*> panelShown)
  dyn_ $ ffor pausedDyn \p -> when p $
    elAttr "div" ("class" =: "paused-overlay" <> "data-paused" =: "") (text "Paused, click or press any key to resume")
  let playAgain = leftmost [() <$ ffilter (== PlayAgain) choice, enterPlay]
      backToStart = () <$ ffilter (== BackToStart) choice

  -- A Kill, a Typo, a Stage reached or the Round's end just happened: persist
  -- the Streak (and its Bonus), the Furthest Stage and a win.
  let progress = attachWithMaybe
        (\old new -> if S.progressChanged old new then Just (S.progressSave new) else Nothing)
        (current gameState) (updated gameState)

  -- The only writer of the handoff cell.
  performEvent_ $ ffor (updated gameState) \st -> do
    liftIO (writeIORef cell (Just st))
    on <- liftIO (readIORef hookOn)
    when on $ liftJSM do
      hook <- jsg ("TypeWizardGame" :: Text)
      hook <# ("json" :: Text) $ stateSummaryText st

  started <- performEvent $ ffor pb \() -> liftJSM do
    raw <- toJSVal (_element_raw canvas)
    initRenderer raw >>= \case
      Left err -> pure (Just err)
      Right r -> do
        search <- jsg ("location" :: Text) >>= (! ("search" :: Text)) >>= valToText
        liftIO (writeIORef hookOn ("hook" `T.isInfixOf` search))
        raw' <- toJSVal (_element_raw canvas)
        cb <- function \_ _ args -> case args of
          a : _ -> valToText a >>= liftIO . fireKey
          [] -> pure ()
        _ <- jsg ("TypeWizardKeys" :: Text) # ("attach" :: Text) $ (raw', cb)
        startRenderLoop r (pullScene cell lastAspect fireTick fireAspect)
        when ("bench" `T.isInfixOf` search) runBench
        pure Nothing
  failure <- holdDyn Nothing started
  dyn_ $ ffor failure \case
    Nothing -> blank
    Just err -> elAttr "p" ("class" =: "game-error" <> "data-error" =: "renderer") (text err)
  pure GameOut
    { goSave = progress
    , goSettings = () <$ ffilter (== OpenSettings) asked
    , goReset = () <$ ffilter (== ResetProgress) asked
    }

-- | What the key shim sends: @"Tab"@, one letter as typed (a-z or A-Z),
-- @"CapsOn"@ or @"CapsOff"@ (when the Caps Lock state changes), @"Blur"@,
-- @"Focus"@, @"Click"@ (or @"Click:fx:fy"@, a press at those fractions of the
-- canvas, from its left and from its top: 'S.Press'), @"Enter"@ (which does nothing
-- on a menu, as 'S.Enter'), @"Escape"@ or
-- @"Other"@ (a key that is no Keystroke, Shift alone and dead keys among them).
keyInput :: Text -> S.Input
keyInput t
  | Just rest <- T.stripPrefix "Click:" t
  , [fx, fy] <- T.splitOn ":" rest
  , Just x <- readMaybe (T.unpack fx), Just y <- readMaybe (T.unpack fy) = S.Press x y
keyInput t = case T.unpack t of
  "Escape" -> S.Escape
  "Tab" -> S.Tab
  "Blur" -> S.Blur
  "Focus" -> S.Focus
  "Click" -> S.Click
  "Enter" -> S.Enter
  "CapsOn" -> S.CapsLock True
  "CapsOff" -> S.CapsLock False
  [c] -> S.Key c
  _ -> S.Key ' ' -- ignored by 'step' unless the Round is paused (any key resumes)

-- | The Round Summary: a DOM panel with the seven rows in order, the Furthest
-- Stage (once there is one) and the two buttons. Each row is @tr[data-row=key]@
-- (result, points, wpm, accuracy, kills, longest, streak, furthest) with its value in the @td@.
summaryPanel :: (DomBuilder t m, PostBuild t m) => Dynamic t Save -> RoundResult -> m (Event t Choice)
summaryPanel save r = elAttr "div" ("class" =: "round-summary" <> "data-summary" =: "round") do
  el "h2" (text (if r.resWon then "Round won" else "Round over"))
  el "table" $ el "tbody" do
    for_ (summaryRows r) \(rowKey, label, cell) -> summaryRow rowKey label cell
    -- the Furthest Stage, or the win once any Round was won (saved at the
    -- Round's end, so it follows a moment after the rows above)
    dyn_ $ ffor (furthestRow <$> save) \case
      Nothing -> blank
      Just (rowKey, label, cell) -> summaryRow rowKey label cell
  elAttr "div" ("class" =: "actions") do
    again <- button "Play again"
    back <- button "Back to start"
    pure (leftmost [PlayAgain <$ again, BackToStart <$ back])

summaryRow :: DomBuilder t m => Text -> Text -> Text -> m ()
summaryRow rowKey label cell = elAttr "tr" ("data-row" =: rowKey) do
  el "th" (text label)
  el "td" (text cell)

-- | The render pull, run by JS's rAF task once per frame: fire the Tick (and
-- the aspect when it changed), then peek the cell. It never blocks.
pullScene
  :: IORef (Maybe GameState) -> IORef (Maybe Double) -> (Double -> IO ()) -> (Double -> IO ())
  -> Frame -> IO (Maybe Scene)
pullScene cell lastAspect fireTick fireAspect frame = do
  let ratio = realToFrac frame.viewport.aspect
  seen <- readIORef lastAspect
  when (seen /= Just ratio) do
    writeIORef lastAspect (Just ratio)
    fireAspect ratio
  fireTick frame.time
  fmap (\st -> buildScene st.liveSettings frame st) <$> readIORef cell

-- | A seed from the clock: the wall clock in microseconds plus the
-- high-resolution timer's fraction, so two visits in one millisecond differ.
clockSeed :: JSM Word64
clockSeed = do
  d <- valToNumber =<< (jsg ("Date" :: Text) # ("now" :: Text)) ([] :: [Int])
  p <- valToNumber =<< (jsg ("performance" :: Text) # ("now" :: Text)) ([] :: [Int])
  pure (fromIntegral (round (d * 1000 + p * 1000) :: Integer))
