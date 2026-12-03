-- | The Round Summary's lines (spec section 16): pure, so the order and the
-- formatting are tested. The scene draws each as a line of text.
module Game.Summary
  ( summaryRows
  , endedText
  , stagesPassed
  , upgradesActive
  , furthestRow
  , fixed1
  ) where

import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Text (Text)
import Data.Text qualified as T

import Game.Save (Save (..), Upgrade (..))
import Game.State (RoundResult (..))

-- | The statistics, as (key, label, value) in the spec's order: Points (this
-- Round's, all earned), Bolts earned, words per minute, Accuracy, Kills, Longest Streak and
-- Streak (current, carried out).
summaryRows :: RoundResult -> [(Text, Text, Text)]
summaryRows r =
  [ ("points", "Points", num r.resPoints)
  , ("bolts", "Bolts", num r.resBolts)
  , ("wpm", "Words per minute", fixed1 r.resWpm)
  , ("accuracy", "Accuracy", fixed1 r.resAccuracy <> "%")
  , ("kills", "Kills", num r.resKills)
  , ("longest", "Longest Streak", num r.resLongestStreak)
  , ("streak", "Streak", num r.resStreak)
  ]
  where
    num = T.pack . show

-- | How the Round ended: "Round won", or the Stage it was lost in.
endedText :: RoundResult -> Text
endedText r = if r.resWon then "Round won" else "Lost in Stage " <> T.pack (show r.resStage)

-- | How many Stages were passed (their Boss killed): all 18 in a won Round,
-- and those before the one it was lost in otherwise.
stagesPassed :: RoundResult -> Int
stagesPassed r = if r.resWon then r.resStage else max 0 (r.resStage - 1)

-- | The Upgrades in force this Round, one entry for each that had ranks (name,
-- then the Hangar's ranks and the Trader Outpost's: "Maximum Life: 2 + 1"), in
-- the order of the Trader Outpost's cards; none when it had none. The Hangar's
-- are the active ranks the Round started with (a switched-off Upgrade gives
-- none), and the Outpost's are those bought in it.
upgradesActive :: Map Upgrade Int -> RoundResult -> [Text]
upgradesActive active r =
  [ name <> ": " <> T.pack (show h) <> " + " <> T.pack (show n)
  | (u, name, n) <- [ (MaxLife, "Maximum Life", r.resLifeRanks), (GracePeriod, "Grace Period", r.resGraceRanks)
                    , (SlowerEnemies, "Slower Enemies", r.resSlowRanks), (MorePoints, "More Points", r.resPointsRanks) ]
  , let h = Map.findWithDefault 0 u active
  , h + n > 0 ]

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
