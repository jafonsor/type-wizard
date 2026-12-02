-- | The Round Summary's rows (spec section 4, "Round Summary rows"): pure, so
-- the order and the formatting are tested. The page renders each as a table
-- row tagged with its key.
module Game.Summary
  ( summaryRows
  , furthestRow
  , fixed1
  ) where

import Data.Text (Text)
import Data.Text qualified as T

import Game.Save (Save (..))
import Game.State (RoundResult (..))

-- | (key, label, value) in the spec's order: the Result (won, or the Stage it
-- was lost in), Points (this Round), WPM, Accuracy, Kills, Longest Streak,
-- Streak (current, carried out).
summaryRows :: RoundResult -> [(Text, Text, Text)]
summaryRows r =
  [ ("result", "Result", if r.resWon then "Won" else "Lost in Stage " <> num r.resStage)
  , ("points", "Points", num r.resPoints)
  , ("wpm", "WPM", fixed1 r.resWpm)
  , ("accuracy", "Accuracy", fixed1 r.resAccuracy <> "%")
  , ("kills", "Kills", num r.resKills)
  , ("longest", "Longest Streak", num r.resLongestStreak)
  , ("streak", "Streak", num r.resStreak)
  ]
  where
    num = T.pack . show

-- | The Furthest Stage as a row of the Start page and the Round Summary, as
-- (key, label, value): the Stage number, or "Won" once any Round was won (the
-- win in place of the number), and nothing before the first Round.
furthestRow :: Save -> Maybe (Text, Text, Text)
furthestRow sv
  | sv.won = Just ("furthest", "Furthest Stage", "Won")
  | otherwise = (\n -> ("furthest", "Furthest Stage", T.pack (show n))) <$> sv.furthestStage

-- | One decimal, rounded half up (non-negative values: "12.3", "100.0").
fixed1 :: Double -> Text
fixed1 x = T.pack (show (n `div` 10) <> "." <> show (n `mod` 10))
  where
    n = round (max 0 x * 10) :: Int
