{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE RecursiveDo #-}

-- | The game network ("Frontend.GameCore") run headless, wired to a Save slot
-- the way "Frontend.Page" wires it: the game's edits go into the slot, and the
-- slot's save and its newer-build flag go back into the game. A causality loop
-- in that wiring makes Reflex throw when the page loads (it did once: the
-- newer-save flag reached the state in the propagation its own edits caused),
-- which no pure test of the state can see.
module GameCoreTests (tests) where

import Control.Concurrent (forkIO, threadDelay)
import Control.Exception (SomeException, toException, try)
import Control.Monad (forM_, void)
import Control.Monad.IO.Class (liftIO)
import Data.IORef (IORef, modifyIORef', newIORef, readIORef, writeIORef)
import Reflex.Dom.Core
import Reflex.Host.Headless (runHeadlessApp)
import System.Timeout (timeout)
import Test.HUnit

import Frontend.GameCore (CoreIn (..), CoreOut (..), gameCore)
import Game.Save (LoadedSave (..), Save (..), SaveSlot (..), SoundPrefs (..), defaultSound, editSlot, emptySave, emptySlot, slotFromLoad)
import Game.Settings (defaultSettings)
import Game.State qualified as S
import Game.Words (mkWords)

-- | Runs the network, drives it with the script (each step is given a
-- millisecond pause so the @delay 0@ propagations run) and returns every input
-- the state received, or the exception the network threw.
run :: LoadedSave -> String -> IO (Either SomeException [S.Input])
run = runWith False

-- | 'run' for a page that is staged or not.
runWith :: Bool -> LoadedSave -> String -> IO (Either SomeException [S.Input])
runWith staged loadedSave typed = fmap fst <$> runCounting staged loadedSave typed

runCounting :: Bool -> LoadedSave -> String -> IO (Either SomeException ([S.Input], Int))
runCounting staged loadedSave typed = fmap (\(is, n, _, _) -> (is, n)) <$> runFull staged loadedSave typed

-- | 'runCounting' that also returns the sound changes the network reported and
-- the sound choices of the slot's save at the end.
runFull :: Bool -> LoadedSave -> String -> IO (Either SomeException ([S.Input], Int, [(SoundPrefs, SoundPrefs)], SoundPrefs))
runFull staged loadedSave typed = do
  seen <- newIORef []
  sounds <- newIORef []
  final <- newIORef defaultSound
  edits <- newIORef (0 :: Int)
  r <- try $ timeout 20000000 $ runHeadlessApp $ do
    pb <- getPostBuild
    (tickE, fireTick) <- newTriggerEvent
    (keyE, fireKey) <- newTriggerEvent
    (loadE, fireLoad) <- newTriggerEvent
    (doneE, fireDone) <- newTriggerEvent
    rec
      slot <- foldDyn ($) emptySlot
        (leftmost [const . slotFromLoad <$> loadE, editSlot <$> coSaveEdits core])
      core <- gameCore CoreIn
        { ciWords = mkWords ["spell", "wizard", "comet"]
        , ciSettings = constDyn defaultSettings
        , ciSave = slotSave <$> slot
        , ciNewer = not . slotWritable <$> slot
        , ciPanelShown = constDyn False
        , ciHasSettings = True
        , ciStaged = staged
        , ciStart = S.initialState
        , ciPostBuild = pb
        , ciTick = tickE
        , ciAspect = never
        , ciKey = S.Key <$> keyE
        , ciSeed = pure 1
        }
    performEvent_ (liftIO . record seen <$> coInputs core)
    performEvent_ (liftIO (modifyIORef' edits (+ 1)) <$ coSaveEdits core)
    performEvent_ (liftIO . modifyIORef' sounds . (:) <$> coSoundChanged core)
    performEvent_ (liftIO . writeIORef final . (.sound) . slotSave <$> updated slot)
    performEvent_ $ liftIO (void (forkIO (script fireLoad fireKey fireTick fireDone))) <$ pb
    pure doneE
  case r of
    Left e -> pure (Left e)
    Right Nothing -> pure (Left (toException (userError "the network never finished (a causality loop stops it; see Frontend.GameCore)")))
    Right (Just ()) -> do
      is <- concat . reverse <$> readIORef seen
      n <- readIORef edits
      ch <- reverse <$> readIORef sounds
      sv <- readIORef final
      pure (Right (is, n, ch, sv))
  where
    script fireLoad fireKey fireTick fireDone = do
      let pause = threadDelay 20000
      pause
      fireLoad loadedSave
      pause
      forM_ typed \c -> fireKey c >> pause
      fireTick [0.016]
      pause
      pause
      fireDone ()
    record :: IORef [[S.Input]] -> [S.Input] -> IO ()
    record ref is = modifyIORef' ref (is :)

savedSeen :: S.Input -> Bool
savedSeen = \case S.Saved _ -> True; _ -> False

anyNewer :: S.Input -> Bool
anyNewer = \case S.SaveNewer _ -> True; _ -> False

started :: S.Input -> Bool
started = \case S.Start _ _ -> True; _ -> False

newerSeen :: S.Input -> Bool
newerSeen = \case S.SaveNewer True -> True; _ -> False

tests :: Test
tests = TestList
  [ "a save from a newer build loaded after the page starts reaches the state, with no causality loop" ~: do
      r <- run FromNewerBuild ""
      case r of
        Left e -> assertFailure ("the network threw: " <> show e)
        Right is -> assertBool "the state never heard that the save is newer" (any newerSeen is)
  , "a staged page never sends a save edit and never hears of a save or of a newer one" ~: do
      r <- runCounting True FromNewerBuild "play"
      case r of
        Left e -> assertFailure ("the network threw: " <> show e)
        Right (is, edits) -> do
          assertBool "a Round was not started" (any started is)
          assertEqual "save edits sent" 0 edits
          assertBool "the state heard of a save" (not (any savedSeen is))
          assertBool "the state heard of a newer save" (not (any anyNewer is))
  , "an unstaged page does hear of a save and of a newer one" ~: do
      r <- runCounting False FromNewerBuild ""
      case r of
        Left e -> assertFailure ("the network threw: " <> show e)
        Right (is, _) -> do
          assertBool "no Saved" (any savedSeen is)
          assertBool "no SaveNewer" (any anyNewer is)
  , "typing play on the start page starts a Round, with no causality loop" ~: do
      r <- runWith False (Loaded emptySave) "play"
      case r of
        Left e -> assertFailure ("the network threw: " <> show e)
        Right is -> assertBool "no Round was started" (any started is)
    , "a change in the Settings menu reaches the Save at once and is reported with the old and new choices, with no causality loop" ~: do
      r <- runFull False (Loaded emptySave) "settingssoundtypingquieter"
      case r of
        Left e -> assertFailure ("the network threw: " <> show e)
        Right (_, edits, changes, final) -> do
          assertEqual "save edits (one for each change)" 3 edits
          assertEqual "changes reported"
            [ (defaultSound, defaultSound { masterOn = False })
            , (defaultSound { masterOn = False }, defaultSound { masterOn = False, typingOn = False })
            , (defaultSound { masterOn = False, typingOn = False }, defaultSound { masterOn = False, typingOn = False, effectsStep = 9 }) ]
            changes
          assertEqual "the slot's save" (SoundPrefs False 9 False) final
  ]
