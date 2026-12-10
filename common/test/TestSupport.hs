-- | What several test modules share.
module TestSupport
  ( typeNext
  , placedRect
  ) where

import Game.Menu (MenuKind, Rect (..), menuScale, placeUnit)

import Game.Settings (Settings)
import Game.State (GameState, Input (..), step)
import Game.Words (Words)

-- | Types the word @next@ of the Break's menu, which starts the next Stage.
typeNext :: Settings -> Words -> GameState -> GameState
typeNext cfg ws st = foldl' (flip (step cfg ws)) st (map Key "next")

-- | A rectangle of a menu's units (a card) as the menu draws it at an aspect:
-- its place on the screen in HUD units and its size scaled.
placedRect :: MenuKind -> Double -> Rect -> Rect
placedRect kind asp r = Rect x y (s * r.rectW) (s * r.rectH)
  where
    s = menuScale kind asp
    (x, y) = placeUnit kind asp (r.rectX, r.rectY)
