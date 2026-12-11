-- | The Trader Outpost's rules (spec sections 7 to 9), pure: what an item
-- costs, whether it can be bought and why not, and what the ranks bought are
-- worth. The state ("Game.State.Menus") keeps what was bought; the menu
-- ("Game.Menu", "Game.Scene.Menu") shows the answers.
--
-- Nine items. Four are ranks of an Upgrade, bought up to the Trader
-- Outpost's ranks for it at the Upgrade rank price plus a step for each rank of
-- that Upgrade bought this Round: @hull@ (Maximum Life, its Lives arrive
-- empty), @ward@ (a longer Grace Period), @drag@ (slower Enemies) and @loot@
-- (more Points). @repair@ fills one empty Life, only while one is empty, at the
-- restore price plus a step for each restore bought this Round. @bomb@ is one
-- Bomb ("Game.Bomb"), at the Bomb price plus a step for each Bomb bought this
-- Round, only while fewer than @bombsHeld@ are held. @shockwave@, @freeze@ and @jackpot@ are Comet kinds
-- (spec section 13): it needs the kind unlocked in the Hangar, costs @cometKindPrice@
-- Points once a Round and then sells up to @cometRanks@ ranks at @cometRankPrice@
-- plus @cometRankStep@ for each rank of that kind already bought; what a Comet
-- does is "Game.Comet" and "Game.State.Score". Points spent leave the
-- Round's Points; the ranks last the Round, and an unused Bomb ends with it.
--
-- /Worth./ Each rank of a kind adds its setting's value, and ranks add up:
-- 'graceExtra' seconds, 'slowFactor' of every Enemy's speed, 'pointsFactor' of
-- every award. The Hangar's active ranks add to the same counts ('Game.Hangar').
module Game.Outpost
  ( Item (..)
  , Stock (..)
  , WhyNot (..)
  , price
  , verdict
  , canBuy
  , ranksOf
  , rankLimit
  , graceExtra
  , slowFactor
  , pointsFactor
  , upgradeItem
  , itemUpgrade
  , cometOf
  , itemOfComet
  , extraOf
  , extraCap
  , itemOfExtra
  ) where

import Data.Maybe (listToMaybe)
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Set (Set)
import Data.Set qualified as Set

import Game.Power (Power)
import Game.Power qualified as P
import Game.Save (CometKind (..), Upgrade (..))
import Game.Settings (Settings (..))

-- | The items on sale.
data Item = Hull | Ward | Drag | Loot | Repair | Bomb | ShockwaveItem | FreezeItem | JackpotItem | HealItem | ChillItem | PushItem | DoubleItem
  deriving stock (Eq, Show, Enum, Bounded)

-- | What the Round holds, as the Trader Outpost reads it.
data Stock = Stock
  { stPoints :: Int -- ^ Points earned less Points spent
  , stLives :: Int
  , stMaxLives :: Int
  , stLifeRanks :: Int -- ^ ranks of Maximum Life bought this Round
  , stRestores :: Int -- ^ restores bought this Round
  , stGraceRanks :: Int -- ^ ranks of Grace Period bought this Round
  , stSlowRanks :: Int -- ^ ranks of slower Enemy movement bought this Round
  , stPointsRanks :: Int -- ^ ranks of More Points bought this Round
  , stBombs :: Int -- ^ Bombs held now
  , stBombsBought :: Int -- ^ Bombs bought this Round
  , stUnlocked :: Set CometKind -- ^ the Comet kinds unlocked in the Hangar
  , stComets :: Map CometKind Int -- ^ the Comet kinds bought this Round, each with the ranks bought of it
  , stPowers :: Set Power -- ^ the Powers owned in the Hangar and switched on
  , stExtras :: Int -- ^ extra Power Enemies bought this Break
  }
  deriving stock (Eq, Show)

-- | Why an item cannot be bought.
data WhyNot = NotEnoughPoints | FullyRanked | NoEmptyLife | HoldingMax | NotUnlocked
  deriving stock (Eq, Show)

-- | What the next one of an item costs now.
price :: Settings -> Stock -> Item -> Int
price cfg st = \case
  Repair -> cfg.restorePrice + cfg.restoreStep * st.stRestores
  Bomb -> cfg.bombPrice + cfg.bombStep * st.stBombsBought
  item | Just _ <- extraOf item -> case drop st.stExtras (extraPrices cfg) of
    p : _ -> p
    [] -> maybe 0 id (listToMaybe (reverse (extraPrices cfg)))
  item | Just k <- cometOf item ->
    if Map.member k st.stComets then cfg.cometRankPrice + cfg.cometRankStep * ranksOf st item else cfg.cometKindPrice
  item -> cfg.upgradeRankPrice + cfg.upgradeRankStep * ranksOf st item

-- | How many of an item were bought this Round (a Comet kind: its ranks, 0 when
-- only the kind is bought or not even that).
ranksOf :: Stock -> Item -> Int
ranksOf st = \case
  Hull -> st.stLifeRanks
  Ward -> st.stGraceRanks
  Drag -> st.stSlowRanks
  Loot -> st.stPointsRanks
  Repair -> st.stRestores
  Bomb -> st.stBombsBought
  ShockwaveItem -> Map.findWithDefault 0 Shockwave st.stComets
  FreezeItem -> Map.findWithDefault 0 Freeze st.stComets
  JackpotItem -> Map.findWithDefault 0 Jackpot st.stComets
  _ -> 0

-- | The most of an item a Round buys, if it has a limit (a restore is limited
-- only by the empty Lives).
rankLimit :: Settings -> Item -> Maybe Int
rankLimit cfg = \case
  Hull -> Just cfg.outpostLifeRanks
  Ward -> Just cfg.outpostGraceRanks
  Drag -> Just cfg.outpostSlowerRanks
  Loot -> Just cfg.outpostPointsRanks
  Repair -> Nothing
  Bomb -> Nothing
  ShockwaveItem -> Just cfg.cometRanks
  FreezeItem -> Just cfg.cometRanks
  JackpotItem -> Just cfg.cometRanks
  _ -> Nothing

-- | 'Nothing' when the item can be bought now, else why not (the limit before
-- the money, as the card says the thing that cannot change first).
verdict :: Settings -> Stock -> Item -> Maybe WhyNot
verdict cfg st item
  | Just k <- cometOf item, k `Set.notMember` st.stUnlocked = Just NotUnlocked
  | Just limit <- rankLimit cfg item, started st item, ranksOf st item >= limit = Just FullyRanked
  | item == Repair, st.stLives >= st.stMaxLives = Just NoEmptyLife
  | item == Bomb, st.stBombs >= cfg.bombsHeld = Just HoldingMax
  | Just p <- extraOf item, p `Set.notMember` st.stPowers = Just NotUnlocked
  | Just _ <- extraOf item, st.stExtras >= extraCap cfg = Just HoldingMax
  | st.stPoints < price cfg st item = Just NotEnoughPoints
  | otherwise = Nothing

-- | The Points of the first, second and third extra Power Enemy bought in a Break.
extraPrices :: Settings -> [Int]
extraPrices cfg = [cfg.extraPrice1, cfg.extraPrice2, cfg.extraPrice3]

-- | The most extra Power Enemies a Break buys, shared across the kinds (one for each price).
extraCap :: Settings -> Int
extraCap = length . extraPrices

-- | Do the ranks of the item count yet? Always, but for a Comet kind not bought
-- (its first purchase is the kind, which no limit on ranks stops).
started :: Stock -> Item -> Bool
started st item = maybe True (`Map.member` st.stComets) (cometOf item)

canBuy :: Settings -> Stock -> Item -> Bool
canBuy cfg st item = verdict cfg st item == Nothing

-- | The seconds this many ranks of Grace Period add to the Grace Period.
graceExtra :: Settings -> Int -> Double
graceExtra cfg ranks = cfg.gracePerRank * fromIntegral ranks

-- | What an Enemy's speed is multiplied by, given this many ranks of slower
-- movement: each takes @slowerPerRank@ percent off, ranks adding up (8 ranks of
-- 4% are 32%), never below 0.
slowFactor :: Settings -> Int -> Double
slowFactor cfg ranks = max 0 (1 - cfg.slowerPerRank / 100 * fromIntegral ranks)

-- | What every award of Points is multiplied by, given this many ranks of More
-- Points: @1 + pointsPerRank / 100@ for each, exact (a 'Rational', so the
-- fractions the Round carries add up without error: five awards of 1.2 pay 6).
pointsFactor :: Settings -> Int -> Rational
pointsFactor cfg ranks = 1 + toRational cfg.pointsPerRank / 100 * fromIntegral ranks

-- | The item of the Trader Outpost that sells ranks of an Upgrade (the Hangar
-- sells the same Upgrades; its cards and words are the Outpost's).
upgradeItem :: Upgrade -> Item
upgradeItem = \case
  MaxLife -> Hull
  GracePeriod -> Ward
  SlowerEnemies -> Drag
  MorePoints -> Loot

-- | The Upgrade an item sells ranks of; a restore and a Bomb are none.
itemUpgrade :: Item -> Maybe Upgrade
itemUpgrade = \case
  Hull -> Just MaxLife
  Ward -> Just GracePeriod
  Drag -> Just SlowerEnemies
  Loot -> Just MorePoints
  _ -> Nothing

-- | The Comet kind an item sells; the other items are none.
cometOf :: Item -> Maybe CometKind
cometOf = \case
  ShockwaveItem -> Just Shockwave
  FreezeItem -> Just Freeze
  JackpotItem -> Just Jackpot
  _ -> Nothing

-- | The item of the Trader Outpost that sells a Comet kind, if it is built.
itemOfComet :: CometKind -> Maybe Item
itemOfComet = \case
  Shockwave -> Just ShockwaveItem
  Freeze -> Just FreezeItem
  Jackpot -> Just JackpotItem

-- | The Power an item of the Trader Outpost buys an extra Enemy of; the other
-- items are none.
extraOf :: Item -> Maybe Power
extraOf = \case
  HealItem -> Just P.Restore
  ChillItem -> Just P.Freeze
  PushItem -> Just P.PushBack
  DoubleItem -> Just P.DoublePoints
  _ -> Nothing

-- | The item that buys an extra Enemy of a Power.
itemOfExtra :: Power -> Item
itemOfExtra = \case
  P.Restore -> HealItem
  P.Freeze -> ChillItem
  P.PushBack -> PushItem
  P.DoublePoints -> DoubleItem
