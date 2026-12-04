-- | What several test modules share.
module TestSupport
  ( typeNext
  ) where

import Game.Settings (Settings)
import Game.State (GameState, Input (..), step)
import Game.Words (Words)

-- | Types the word @next@ of the Break's menu, which starts the next Stage.
typeNext :: Settings -> Words -> GameState -> GameState
typeNext cfg ws st = foldl' (flip (step cfg ws)) st (map Key "next")
