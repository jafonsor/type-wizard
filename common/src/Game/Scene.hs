-- | The pure scene builder (spec section 6): a 'GameState' and the 'Frame'
-- become the renderer's 'Scene'. Called once per frame by the render pull.
--
-- This module is the whole interface of the builder. It places the Camera and
-- puts the Scene together from "Game.Scene.World" (what the Camera moves over)
-- and "Game.Scene.Hud" (the screen-fixed HUD); "Game.Scene.Paint" has the
-- colours.
--
-- The Camera centre is the Camera record ('GameState.camera') evaluated at
-- @Frame.time@ (spec section 9, "Game.Camera"), at the world height of the
-- settings given (the page gives the state's @liveSettings@, so colours and the
-- view height change at once). The overlay holds the HUD, which the Camera does not move
-- (on the start page the menu in its place, "Game.Scene.Menu") and which is 'hudViewHeight' high whatever the world's height,
-- and after it, last (on top), the red Hit overlay (only while its alpha is
-- above 0).
module Game.Scene
  ( buildScene
  , shotColour
  , stageColour
  , hexColour
  , goldColour
  ) where

import Renderer

import Game.Layout (hudViewHeight, menuHintText)
import Game.Scene.Challenge (challengeNodes)
import Game.Scene.Hud (hudNodes)
import Game.Scene.Menu (goldColour, pauseMenuNodes, hangarNodes, menuShotNodes, pausedNodes, settingsNodes, startNodes, summaryNodes)
import Game.Scene.Paint
import Game.Scene.World (worldNodes)
import Game.Settings (Settings (..))
import Game.State (GameState (..), OverScreen (..), Phase (..), cameraCentreAt, hitFlashAt)

buildScene :: Settings -> Frame -> GameState -> Scene
buildScene cfg frame st = Scene
  { sceneCamera = Camera centre worldH (realToFrac hudViewHeight)
  , sceneWorld = worldNodes cfg frame centre worldH st
  , sceneOverlay = overlay <> menuShotNodes cfg frame st <> hitFlashNodes frame st
  }
  where
    worldH = realToFrac cfg.worldHeight
    centre = v2 (cameraCentreAt frame.time st.camera)
    overlay = case (st.phase, st.overScreen) of
      _ | Just _ <- st.hangarFrom -> hangarNodes cfg frame st <> menuHint
      _ | st.settingsOpen -> settingsNodes cfg frame st <> menuHint
      (Idle, _) -> startNodes cfg frame st <> menuHint
      (Over, SummaryScreen) -> summaryNodes cfg frame st <> menuHint
      _ | Just ch <- st.challenge -> challengeNodes cfg frame st ch <> pauseOverlay
      _ -> hudNodes cfg frame st <> pauseOverlay
    -- the gray Tab hint at the bottom of the menu screens, as on the live field
    menuHint = [ Text (Transform (V2 0 (negate (realToFrac hudViewHeight / 2) + 0.42)) 0 (V2 1 1)) AnchorCentre 0.75 [ (ch, Colour 0.55 0.55 0.55 0.8) | ch <- menuHintText ] ]
    pauseOverlay
      | st.pauseMenu = pauseMenuNodes cfg frame st <> menuHint
      | st.paused, not st.panelOpen = pausedNodes frame
      | otherwise = []

-- | The red full-screen Hit overlay: a screen-fixed square, red at the
-- evaluated alpha, larger than the overlay (its height and the aspect, plus a
-- margin) so it always covers; nothing when the alpha is 0.
hitFlashNodes :: Frame -> GameState -> [Node]
hitFlashNodes frame st =
  [ Square (at (V2 0 0) (h * frame.viewport.aspect + 2) (h + 2)) (Colour 1 0 0 (realToFrac a)) | a > 0 ]
  where
    h = realToFrac hudViewHeight
    a = hitFlashAt st frame.time
