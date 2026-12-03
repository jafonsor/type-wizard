-- | The Trader Outpost's rules (spec sections 8 and 9), pure: what an item
-- costs, whether it can be bought and why not. The state ("Game.State.Menus")
-- keeps what was bought; the menu ("Game.Menu", "Game.Scene.Menu") shows the
-- answers.
--
-- So far two items: @hull@ (one rank of Maximum Life: its Lives arrive empty,
-- up to the Trader Outpost's ranks, at the Upgrade rank price plus a step for
-- each rank bought this Round) and @repair@ (fills one empty Life, only while
-- one is empty, at the restore price plus a step for each restore bought this
-- Round). Points spent leave the Round's Points; the ranks last the Round.
module Game.Outpost
  ( Item (..)
  , Stock (..)
  , WhyNot (..)
  , price
  , verdict
  , canBuy
  , ranksOf
  , rankLimit
  ) where

import Game.Settings (Settings (..))

-- | The items on sale.
data Item = Hull | Repair
  deriving stock (Eq, Show, Enum, Bounded)

-- | What the Round holds, as the Trader Outpost reads it.
data Stock = Stock
  { stPoints :: Int -- ^ Points earned less Points spent
  , stLives :: Int
  , stMaxLives :: Int
  , stLifeRanks :: Int -- ^ ranks of Maximum Life bought this Round
  , stRestores :: Int -- ^ restores bought this Round
  }
  deriving stock (Eq, Show)

-- | Why an item cannot be bought.
data WhyNot = NotEnoughPoints | FullyRanked | NoEmptyLife
  deriving stock (Eq, Show)

-- | What the next one of an item costs now.
price :: Settings -> Stock -> Item -> Int
price cfg st = \case
  Hull -> cfg.upgradeRankPrice + cfg.upgradeRankStep * st.stLifeRanks
  Repair -> cfg.restorePrice + cfg.restoreStep * st.stRestores

-- | How many of an item were bought this Round.
ranksOf :: Stock -> Item -> Int
ranksOf st = \case
  Hull -> st.stLifeRanks
  Repair -> st.stRestores

-- | The most of an item a Round buys, if it has a limit (a restore is limited
-- only by the empty Lives).
rankLimit :: Settings -> Item -> Maybe Int
rankLimit cfg = \case
  Hull -> Just cfg.outpostLifeRanks
  Repair -> Nothing

-- | 'Nothing' when the item can be bought now, else why not (the limit before
-- the money, as the card says the thing that cannot change first).
verdict :: Settings -> Stock -> Item -> Maybe WhyNot
verdict cfg st item
  | item == Hull, st.stLifeRanks >= cfg.outpostLifeRanks = Just FullyRanked
  | item == Repair, st.stLives >= st.stMaxLives = Just NoEmptyLife
  | st.stPoints < price cfg st item = Just NotEnoughPoints
  | otherwise = Nothing

canBuy :: Settings -> Stock -> Item -> Bool
canBuy cfg st item = verdict cfg st item == Nothing
