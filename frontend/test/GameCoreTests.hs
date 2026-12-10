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
import Data.IORef (IORef, modifyIORef', newIORef, readIORef)
import Reflex.Dom.Core
import Reflex.Host.Headless (runHeadlessApp)
import System.Timeout (timeout)
import Test.HUnit

import Frontend.GameCore (CoreIn (..), CoreOut (..), gameCore)
import Game.Save (LoadedSave (..), SaveSlot (..), editSlot, emptySave, emptySlot, slotFromLoad)
import Game.Settings (defaultSettings)
import Game.State qualified as S
import Game.Words (mkWords)

-- | Runs the network, drives it with the script (each step is given a
-- millisecond pause so the @delay 0@ propagations run) and returns every input
-- the state received, or the exception the network threw.
run :: LoadedSave -> String -> IO (Either SomeException [S.Input])
run loadedSave typed = do
  seen <- newIORef []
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
        , ciHasSettings = False
        , ciStaged = False
        , ciStart = S.initialState
        , ciPostBuild = pb
        , ciTick = tickE
        , ciAspect = never
        , ciKey = S.Key <$> keyE
        , ciSeed = pure 1
        }
    performEvent_ (liftIO . record seen <$> coInputs core)
    performEvent_ $ liftIO (void (forkIO (script fireLoad fireKey fireTick fireDone))) <$ pb
    pure doneE
  case r of
    Left e -> pure (Left e)
    Right Nothing -> pure (Left (toException (userError "the network never finished (a causality loop stops it; see Frontend.GameCore)")))
    Right (Just ()) -> Right . concat . reverse <$> readIORef seen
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
  , "typing play on the start page starts a Round, with no causality loop" ~: do
      r <- run (Loaded emptySave) "play"
      case r of
        Left e -> assertFailure ("the network threw: " <> show e)
        Right is -> assertBool "no Round was started" (any started is)
  ]
