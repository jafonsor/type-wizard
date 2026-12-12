{-# LANGUAGE CPP #-}
{-# LANGUAGE OverloadedStrings #-}

-- | Hot reload prototype (cabal flag @hot-reload@, which defines HOT_RELOAD;
-- dev build only, every other build gets the no-op stubs at the bottom). The game's inputs are logged as plain tuples (base
-- types only, so they survive a ghci reload that changes the types of
-- "Game.State"); after a reload the new network folds them again through the
-- new 'step' to get back to the same game moment.
module Frontend.DevHook (begin, watch, startState) where

#ifdef HOT_RELOAD

import Control.Exception (SomeException, evaluate, try)
import Control.Monad.IO.Class (MonadIO, liftIO)
import Data.Text (Text)
import Game.Settings (Settings)
import Game.State qualified as S
import Game.Words (Words)
import Reflex.Dom.Core (Event, PerformEvent, Performable, performEvent_)


import Control.Monad (when)
import Data.IORef (IORef, modifyIORef', newIORef, readIORef, writeIORef)
import Data.Text qualified as T
import Foreign.Store (Store (..), lookupStore, readStore, writeStore)
import Game.Save (LoadedSave (..), decodeSave, emptySave, encodeSave)

type Raw = (Char, Text, Double)

slot :: IO (IORef [Raw])
slot = do
  found <- lookupStore 50
  case found of
    Just s -> readStore s
    Nothing -> do
      r <- newIORef []
      writeStore (Store 50) r
      pure r

-- | A fresh page forgets the log; a hot swap keeps it for 'replayed'.
begin :: Bool -> IO ()
begin swap = do
  r <- slot
  f <- flag
  writeIORef f swap
  when (not swap) (writeIORef r [])

flag :: IO (IORef Bool)
flag = do
  found <- lookupStore 51
  case found of
    Just s -> readStore s
    Nothing -> do
      r <- newIORef False
      writeStore (Store 51) r
      pure r

logInputs :: [S.Input] -> IO ()
logInputs is = do
  r <- slot
  modifyIORef' r (\old -> foldl (\acc i -> toRaw i : acc) old is)

-- | The state this build reaches by folding the old network's logged inputs
-- (the initial state on a fresh page or if the fold fails).
startState :: Settings -> Words -> IO S.GameState
startState s0 ws = do
  past <- replayed
  if null past then pure S.initialState else
    try (evaluate (foldl' (flip (S.step s0 ws)) S.initialState past)) >>= \case
      Right st -> pure st
      Left (e :: SomeException) -> putStrLn ("replay failed: " <> show e) >> pure S.initialState

-- | Log every input of the network.
watch :: (PerformEvent t m, MonadIO (Performable m)) => Event t [S.Input] -> m ()
watch inputs = performEvent_ (liftIO . logInputs <$> inputs)

replayed :: IO [S.Input]
replayed = do
  f <- flag
  swap <- readIORef f
  if swap then (\l -> map fromRaw (reverse l)) <$> (slot >>= readIORef) else pure []

toRaw :: S.Input -> Raw
toRaw = \case
  S.Key c -> ('K', T.singleton c, 0)
  S.Tab -> ('T', "", 0)
  S.Tick d -> ('t', "", d)
  S.Start seed sv -> ('S', T.pack (show seed) <> "|" <> encodeSave sv, 0)
  S.Aspect d -> ('a', "", d)
  S.Enter -> ('E', "", 0)
  S.Escape -> ('X', "", 0)
  S.Press x y -> ('P', T.pack (show y), x)
  S.Saved sv -> ('V', encodeSave sv, 0)
  S.SaveNewer b -> ('N', T.pack (show b), 0)
  S.TuningWord b -> ('W', T.pack (show b), 0)
  S.Blur -> ('B', "", 0)
  S.Focus -> ('F', "", 0)
  S.Click -> ('C', "", 0)
  S.CapsLock b -> ('L', T.pack (show b), 0)
  S.Space b -> ('Z', T.pack (show b), 0)
  S.SettingsPanel b -> ('O', T.pack (show b), 0)
  S.BarDrag x y -> ('D', T.pack (show y), x)
  S.Release -> ('R', "", 0)

fromRaw :: Raw -> S.Input
fromRaw (c, t, d) = case c of
  'K' -> S.Key (T.head t)
  'T' -> S.Tab
  't' -> S.Tick d
  'S' -> let (a, b) = T.breakOn "|" t in S.Start (read (T.unpack a)) (save (T.drop 1 b))
  'a' -> S.Aspect d
  'E' -> S.Enter
  'X' -> S.Escape
  'P' -> S.Press d (read (T.unpack t))
  'V' -> S.Saved (save t)
  'N' -> S.SaveNewer (read (T.unpack t))
  'W' -> S.TuningWord (read (T.unpack t))
  'B' -> S.Blur
  'F' -> S.Focus
  'C' -> S.Click
  'L' -> S.CapsLock (read (T.unpack t))
  'Z' -> S.Space (read (T.unpack t))
  'D' -> S.BarDrag d (read (T.unpack t))
  'R' -> S.Release
  _ -> S.SettingsPanel (read (T.unpack t))
  where
    save x = case decodeSave x of
      Loaded sv -> sv
      FromNewerBuild -> emptySave

#else

import Game.Settings (Settings)
import Game.State (GameState, Input, initialState)
import Game.Words (Words)
import Reflex.Dom.Core (Event)

begin :: Bool -> IO ()
begin _ = pure ()

watch :: Applicative m => Event t [Input] -> m ()
watch _ = pure ()

startState :: Settings -> Words -> IO GameState
startState _ _ = pure initialState

#endif
