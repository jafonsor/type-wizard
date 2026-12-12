{-# LANGUAGE OverloadedStrings #-}

-- | The dev build: the frontend run natively under jsaddle-warp, for a quick
-- edit, reload and look loop (see tools/dev.sh). Not part of the game: the
-- shipped page is the wasm build. It serves what the page asks for under
-- @/static/@ from @static/src@; the names Obelisk gives static files carry a
-- hash prefix (@js/<hash>-renderer.js@), which is dropped here.
module Main (main) where

import Control.Concurrent (forkIO, threadDelay)
import Control.Concurrent.STM (TVar, atomically, modifyTVar', newTVarIO, readTVar, retry)
import Control.Exception (SomeException, catch)
import Control.Monad (forever, void, when)
import Control.Monad.IO.Class (liftIO)
import Data.ByteString (ByteString)
import Data.Maybe (isNothing)
import Data.Text qualified as T
import Data.Time.Clock (getCurrentTime)
import Data.Word (Word32)
import Foreign.Store (Store (..), lookupStore, readStore, writeStore)
import Language.Javascript.JSaddle (JSM, askJSM, eval, runJSM, syncPoint)
import Language.Javascript.JSaddle.WebSockets (jsaddleAppWithJsOr, jsaddleJs, jsaddleOr)
import Network.WebSockets (defaultConnectionOptions)
import Network.Wai.Handler.Warp (defaultSettings, runSettings, setPort, setTimeout)
import Network.HTTP.Types (status200, status404)
import Data.ByteString.Lazy qualified as LBS
import Network.Wai (Application, Middleware, pathInfo, requestMethod, responseFile, responseLBS)
import Obelisk.Frontend (runFrontend)
import System.Directory (doesFileExist)
import System.Environment (lookupEnv)
import System.FilePath (joinPath, takeExtension, (</>))

import Frontend.DevHook (begin)
import Common.Route (checkedFullRouteEncoder)
import Frontend (frontend)

main :: IO ()
main = do
  port <- maybe 3003 read <$> lookupEnv "JSADDLE_WARP_PORT"
  putStrLn ("Dev build on http://localhost:" <> show port <> "/")
  -- Hot reload prototype: the server starts once and survives ghci reloads
  -- (its slots live in foreign-store, holding only base types so a reload
  -- cannot invalidate them). Each reload only publishes the new app and bumps
  -- the generation; every open page runs 'pageLoop' and remounts in place.
  hub <- getHub
  started <- lookupStore serverSlot
  when (isNothing started) do
    _ <- forkIO $
      runSettings (setPort port (setTimeout 3600 defaultSettings))
        =<< jsaddleOr defaultConnectionOptions (pageLoop hub)
              (indexApp (jsaddleAppWithJsOr (jsaddleJs False) staticApp))
    writeStore (Store serverSlot) ()
  t <- getCurrentTime
  atomically (modifyTVar' hub \(g, _) -> (g + 1, \swap -> liftIO (begin swap) >> runFrontend checkedFullRouteEncoder frontend >> syncPoint))
  putStrLn ("swap published at " <> show t)
  -- Under ghci the server thread outlives this call; a compiled run must wait.
  standalone <- lookupEnv "DEV_BLOCK"
  when (standalone /= Nothing) (forever (threadDelay maxBound))

serverSlot, hubSlot :: Word32
serverSlot = 40
hubSlot = 41

-- | The generation and the app of that generation.
type Hub = TVar (Int, Bool -> JSM ())

getHub :: IO Hub
getHub = do
  found <- lookupStore hubSlot
  case found of
    Just s -> readStore s
    Nothing -> do
      hub <- newTVarIO (0, \_ -> pure ())
      writeStore (Store hubSlot) hub
      pure hub

-- | One per open page: mount each generation's app, in the same JS context.
pageLoop :: Hub -> JSM ()
pageLoop hub = go 0
  where
    go seen = do
      (g, app) <- liftIO $ atomically do
        (g, a) <- readTVar hub
        when (g == seen) retry
        pure (g, a)
      when (seen /= 0) $ void $ eval (T.pack clearDom)
      ctx <- askJSM
      liftIO (runJSM (app (seen /= 0)) ctx `catch` \(e :: SomeException) -> putStrLn ("app failed: " <> show e))
      _ <- eval (T.pack ("window.__twGen=" <> show g))
      go g
    clearDom = "document.body.innerHTML='';document.querySelectorAll('head > :not(script):not(link)').forEach(function(e){e.remove()})"

staticApp :: Application
staticApp req respond = case map T.unpack (pathInfo req) of
  "static" : rest@(_ : _)
    | ".." `notElem` rest -> do
        let file = last rest
            plain = if '-' `elem` file then drop 1 (dropWhile (/= '-') file) else file
            path = "static/src" </> joinPath (init rest) </> plain
        found <- doesFileExist path
        if found
          then respond (responseFile status200 [("Content-Type", mime (takeExtension path))] path Nothing)
          else notFound
  _ -> notFound
  where
    notFound = respond (responseLBS status404 [] "not found")

mime :: String -> ByteString
mime ext = case ext of
  ".js" -> "text/javascript"
  ".css" -> "text/css"
  ".html" -> "text/html"
  ".png" -> "image/png"
  ".svg" -> "image/svg+xml"
  ".json" -> "application/json"
  _ -> "application/octet-stream"

-- | The page: the game's scripts and style first, then jsaddle's.
indexApp :: Middleware
indexApp next req respond = case (requestMethod req, pathInfo req) of
  ("GET", []) -> respond (responseLBS status200 [("Content-Type", "text/html")] indexHtml)
  _ -> next req respond

indexHtml :: LBS.ByteString
indexHtml = LBS.intercalate "\n"
  [ "<!DOCTYPE html><html><head><title>Type Wizard (dev)</title>"
  , "<link rel=\"stylesheet\" href=\"/static/css/app.css\">"
  , "<script src=\"/static/js/storage.js\"></script>"
  , "<script src=\"/static/js/spleen.js\"></script>"
  , "<script src=\"/static/js/renderer.js\"></script>"
  , "<script src=\"/static/js/audio.js\"></script>"
  , "<script src=\"/static/js/keys.js\"></script>"
  , "</head><body></body><script src=\"/jsaddle.js\"></script></html>"
  ]
