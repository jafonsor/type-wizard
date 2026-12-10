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
--   back into its inputs). The word @again@ of the Round Summary does the same;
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
-- the page switch applies to the app's @Dynamic Save@ and stores; so does each
-- change the Hangar makes (a rank bought, a switch, ranks cut: @hangarSeq@).
--
-- /Round end./ At 0 Lives the Phase is Over and the Round Summary is drawn on
-- the canvas; a won Round shows the winning screen first ("Game.State.Menus").
-- The Round's Points end with the Round: nothing is saved at its end (the
-- Streak and Bonus were saved per Kill or Typo). The word @again@ re-fires
-- @Start@ with a fresh seed and the current 'Save'; @start@ and Escape are the
-- state's own: they bring the start page back on the same canvas.
--
-- /Menus./ The start page, the Break, the winning screen, the Round Summary and the Hangar are drawn on the canvas and moved
-- through by typing or by pressing a word ("Game.Menu", "Game.State.Menus");
-- the page only carries what they ask for out: a new Round, the Settings page (@goSettings@)
-- and the reset of the saved progress (@goReset@).
--
-- /Blur./ The key shim reports window @blur@, @focus@ and any pointer press
-- as inputs; 'step' keeps the pause (see "Game.State"), and the scene draws
-- "Paused, click or press any key to resume" while @paused@ is set.
--
-- /Settings panel./ In the local build the page has a panel over the game
-- ("Frontend.Settings"), and tells the canvas whether it is open: that is the
-- 'S.SettingsPanel' input, which pauses the Round. While it is open the key
-- shim reports no key and no pointer press, 'step' would not resume on one
-- anyway, Enter does nothing, Escape closes the panel (the shim reports it and presses "Close settings"), and the paused notice is not drawn, so the field is in full view. The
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
import Control.Monad.IO.Class (liftIO)
import Data.IORef (IORef, modifyIORef', newIORef, readIORef, writeIORef)
import Data.Text (Text)
import Data.Text qualified as T
import Data.Word (Word64)
import Text.Read (readMaybe)
import Language.Javascript.JSaddle (JSM, function, jsg, liftJSM, toJSVal, valToNumber, valToText, (!), (#), (<#))
import Reflex.Dom.Core

import Frontend.Bench (runBench)
import Frontend.DevHook (startState, watch)
import Game.Clock (Clock, advance, newClock, setSpeed, speedFromSearch)
import Game.Comet (otherKey)
import Game.Debug (stateSummaryText)
import Game.Menu (MenuAction (..))
import Game.Save (Save)
import Game.Scene (buildScene)
import Game.Settings (Settings)
import Game.Staged (parseStaged, stagedState)
import Game.State (GameState (..), step)
import Game.State qualified as S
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

-- | The canvas, filling the window behind the page's controls, with the game
-- on it. If the renderer cannot start (no WebGL), the page shows the reason
-- in place of a blank canvas. The three last arguments say whether the saved
-- progress is a newer build's (the start page then says it is not saved),
-- whether the settings
-- panel is open and whether the build has a Settings page (the start page then
-- offers the word @settings@).
gameCanvas
  :: (DomBuilder t m, Prerender t m)
  => Words -> Dynamic t Settings -> Dynamic t Save -> Dynamic t Bool -> Dynamic t Bool -> Bool -> m (GameOut t)
gameCanvas ws settings save newer panelShown hasSettings = do
  out <- gameCanvas' ws settings save newer panelShown hasSettings
  pure GameOut
    { goSave = switchDyn (goSave <$> out)
    , goSettings = switchDyn (goSettings <$> out)
    , goReset = switchDyn (goReset <$> out)
    }

gameCanvas'
  :: (DomBuilder t m, Prerender t m)
  => Words -> Dynamic t Settings -> Dynamic t Save -> Dynamic t Bool -> Dynamic t Bool -> Bool -> m (Dynamic t (GameOut t))
gameCanvas' ws settings save newer panelShown hasSettings = prerender (pure (GameOut never never never)) $ mdo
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
  seedE <- performEvent (liftJSM clockSeed <$ playAsked)
  -- The Save changes because of the state (a Kill saves the Streak), so the
  -- state hears of a change a propagation later, as it hears of a request for
  -- a Round: the same propagation would be a causality loop.
  savedLater <- delay 0 (updated save)
  let inputs = mergeWith (<>)
        [ pure <$> attachWith (\sv sd -> S.Start sd sv) (current save) seedE
        , pure (S.SettingsWord hasSettings) <$ pb
        , pure . S.SaveNewer <$> leftmost [tag (current newer) pb, updated newer]
        , pure . S.Saved <$> ffilter (const (not staged)) (leftmost [tag (current save) pb, savedLater])
        , pure . S.Aspect <$> aspectE
        , map S.Tick <$> tickE
        , pure . keyInput <$> keyE
        , pure . S.SettingsPanel <$> updated panelShown
        ]
  -- Hot reload hooks (flag hot-reload; no-ops otherwise, see Frontend.DevHook).
  s0 <- sample (current settings)
  -- A staged URL (local build only): the state starts where the parameters say,
  -- and nothing is written to the saved progress while it is staged.
  search0 <- liftJSM (jsg ("location" :: Text) >>= (! ("search" :: Text)) >>= valToText)
  let params = if hasSettings then parseStaged s0 search0 else []
      staged = not (null params)
  stagedSeed <- liftJSM clockSeed
  start0 <- if staged then pure (stagedState s0 ws stagedSeed params) else liftIO (startState s0 ws)
  watch inputs
  gameState <- foldDyn (\(s, is) st -> foldl' (flip (step s ws)) st is) start0
    (attachWith (,) (current settings) inputs)

  -- What the menus ask for: each request of the state, once (its count rises).
  let asked = attachWithMaybe
        (\old new -> if new.menuSeq /= old.menuSeq then new.menuRequest else Nothing)
        (current gameState) (updated gameState)
  -- The Round starts a propagation later: the state's own update must not feed
  -- the inputs that make it.
  playAsked <- delay 0 (() <$ ffilter (\a -> a == Play || a == PlayAgain) asked)

  -- A Kill, a Typo, a Stage reached or the Round's end just happened: persist
  -- the Streak (and its Bonus), the Furthest Stage and a win.
  let progress = attachWithMaybe
        (\old new -> if S.progressChanged old new then Just (S.progressSave new) else Nothing)
        (current gameState) (updated gameState)

  -- The Hangar bought a rank, switched an Upgrade or cut ranks above a lowered
  -- maximum: persist its ranks, switches and the Bolts they cost the moment it
  -- happens (the page's save keeps everything else as it is).
  let hangarEdits = attachWithMaybe
        (\old new -> if new.hangarSeq /= old.hangarSeq then Just (S.hangarSaveEdit new) else Nothing)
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
        let hooked = "hook" `T.isInfixOf` search
        liftIO (writeIORef hookOn hooked)
        -- The speed is for the local build only (hasSettings): the deployed
        -- build plays at 1 whatever the URL says.
        clock <- liftIO (newIORef (newClock (if hasSettings then speedFromSearch search else 1)))
        when (hasSettings && hooked) do
          setter <- function \_ _ args -> case args of
            a : _ -> valToNumber a >>= liftIO . modifyIORef' clock . setSpeed
            [] -> pure ()
          hook <- jsg ("TypeWizardGame" :: Text)
          hook <# ("setSpeed" :: Text) $ setter
        raw' <- toJSVal (_element_raw canvas)
        cb <- function \_ _ args -> case args of
          a : _ -> valToText a >>= liftIO . fireKey
          [] -> pure ()
        _ <- jsg ("TypeWizardKeys" :: Text) # ("attach" :: Text) $ (raw', cb)
        startRenderLoop r (pullScene cell lastAspect clock fireTick fireAspect)
        when ("bench" `T.isInfixOf` search) runBench
        pure Nothing
  failure <- holdDyn Nothing started
  dyn_ $ ffor failure \case
    Nothing -> blank
    Just err -> elAttr "p" ("class" =: "game-error" <> "data-error" =: "renderer") (text err)
  pure GameOut
    { goSave = if staged then never else leftmost [progress, hangarEdits]
    , goSettings = () <$ ffilter (== OpenSettings) asked
    , goReset = () <$ ffilter (== ResetProgress) asked
    }

-- | What the key shim sends: @"Tab"@, one letter as typed (a-z or A-Z),
-- @"CapsOn"@ or @"CapsOff"@ (when the Caps Lock state changes), @"Blur"@,
-- @"Focus"@, @"Click"@ (or @"Click:fx:fy"@, a press at those fractions of the
-- canvas, from its left and from its top: 'S.Press'), @"Enter"@ (which does nothing
-- on a menu, as 'S.Enter'), @"Escape"@ or
-- @"Symbol"@ (a printable key that is no letter or Comet symbol: a Typo in a Bomb
-- Challenge) or @"Other"@ (a key that is no Keystroke, Shift alone and dead keys among them).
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
  "Symbol" -> S.Key otherKey
  [c] -> S.Key c
  _ -> S.Key ' ' -- ignored by 'step' unless the Round is paused (any key resumes)

-- | The render pull, run by JS's rAF task once per frame: fire the Ticks (and
-- the aspect when it changed), then peek the cell. It never blocks. The rAF time
-- goes through the game clock once ('Game.Clock': speed, and slices of at most
-- 1/30 s), and the frame is drawn at the last slice's game time.
pullScene
  :: IORef (Maybe GameState) -> IORef (Maybe Double) -> IORef Clock -> ([Double] -> IO ()) -> (Double -> IO ())
  -> Frame -> IO (Maybe Scene)
pullScene cell lastAspect clock fireTick fireAspect frame0 = do
  c <- readIORef clock
  let (slices, c') = advance frame0.time c
      frame = frame0 { time = foldl' (\_ x -> x) frame0.time slices }
  writeIORef clock c'
  let ratio = realToFrac frame.viewport.aspect
  seen <- readIORef lastAspect
  when (seen /= Just ratio) do
    writeIORef lastAspect (Just ratio)
    fireAspect ratio
  fireTick slices
  fmap (\st -> buildScene st.liveSettings frame st) <$> readIORef cell

-- | A seed from the clock: the wall clock in microseconds plus the
-- high-resolution timer's fraction, so two visits in one millisecond differ.
clockSeed :: JSM Word64
clockSeed = do
  d <- valToNumber =<< (jsg ("Date" :: Text) # ("now" :: Text)) ([] :: [Int])
  p <- valToNumber =<< (jsg ("performance" :: Text) # ("now" :: Text)) ([] :: [Int])
  pure (fromIntegral (round (d * 1000 + p * 1000) :: Integer))
