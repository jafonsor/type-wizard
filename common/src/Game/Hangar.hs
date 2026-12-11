-- | The Hangar's rules (spec sections 8 and 10), pure: what a permanent rank of
-- an Upgrade costs in Bolts, whether it can be bought and why not, the switch
-- of an owned Upgrade, which ranks count in a Round, and the cut of ranks
-- above a lowered maximum. The ranks and switches are the saved progress
-- ("Game.Save"); the menu is "Game.Menu" and "Game.Scene.Menu", and the state
-- ("Game.State.Menus") applies these to the progress it holds.
--
-- /Ranks./ Each Upgrade has a Hangar rank from 0 to its maximum (a setting, 0
-- to 3, as there are three prices): the first rank costs @hangarPrice1@ Bolts,
-- the second @hangarPrice2@ and the third @hangarPrice3@, with no refunds.
-- Buying does not touch the switch (an Upgrade switched off stays so). The
-- ranks that count ('activeRank') are those of an owned Upgrade whose switch is
-- on, up to the maximum in force; they apply from the next Round and add to the
-- ranks the Trader Outpost sells ("Game.Outpost"), whose prices ignore them.
--
-- /Comets./ A Comet kind is unlocked once for @cometUnlockPrice@ Bolts (40) and
-- the Trader Outpost then sells it for the Round ('unlockComet').
module Game.Hangar
  ( WhyNot (..)
  , maxRank
  , rankPrice
  , verdict
  , canBuy
  , buyRank
  , switchUpgrade
  , switchComet
  , activeRank
  , activeRanks
  , cutRanks
  , unlockVerdict
  , canUnlock
  , unlockComet
  , powerPrice
  , unlockPowerVerdict
  , canUnlockPower
  , unlockPower
  , switchPower
  ) where

import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map

import Data.Set qualified as Set

import Game.Power (Power (..))
import Game.Save (CometKind, Owned (..), Save (..), Upgrade (..), ownedRank, upgradeOn)
import Game.Settings (Settings (..))

-- | Why a rank cannot be bought.
data WhyNot = NotEnoughBolts | FullyRanked | AlreadyUnlocked
  deriving stock (Eq, Show)

-- | The most Hangar ranks of an Upgrade (a setting).
maxRank :: Settings -> Upgrade -> Int
maxRank cfg = \case
  MaxLife -> cfg.hangarLifeRanks
  GracePeriod -> cfg.hangarGraceRanks
  SlowerEnemies -> cfg.hangarSlowerRanks
  MorePoints -> cfg.hangarPointsRanks

-- | What the next rank costs when this many ranks are owned.
rankPrice :: Settings -> Int -> Int
rankPrice cfg owned = case owned of
  0 -> cfg.hangarPrice1
  1 -> cfg.hangarPrice2
  _ -> cfg.hangarPrice3

-- | 'Nothing' when the next rank of the Upgrade can be bought, else why not
-- (the limit before the money, as in the Trader Outpost).
verdict :: Settings -> Save -> Upgrade -> Maybe WhyNot
verdict cfg sv u
  | ownedRank u sv >= maxRank cfg u = Just FullyRanked
  | sv.bolts < rankPrice cfg (ownedRank u sv) = Just NotEnoughBolts
  | otherwise = Nothing

canBuy :: Settings -> Save -> Upgrade -> Bool
canBuy cfg sv u = verdict cfg sv u == Nothing

-- | Buys the next rank if it can be: the price leaves the Bolts and the rank
-- is owned (switched on when it is the first, as it was when it was owned).
buyRank :: Settings -> Upgrade -> Save -> Save
buyRank cfg u sv
  | not (canBuy cfg sv u) = sv
  | otherwise = sv
      { bolts = sv.bolts - rankPrice cfg (ownedRank u sv)
      , hangar = Map.alter (Just . bump) u sv.hangar }
  where
    bump = maybe (Owned 1 True) (\o -> o { rank = o.rank + 1 })

-- | Switches an owned Upgrade off, or on again; an Upgrade not owned has no
-- switch.
switchUpgrade :: Upgrade -> Save -> Save
switchUpgrade u sv = sv { hangar = Map.adjust (\o -> o { switchedOn = not o.switchedOn }) u sv.hangar }

-- | Switches an unlocked Comet kind off, or on again (spec section 13); a kind
-- not unlocked has no switch. A switched-off kind is not sold in the Trader
-- Outpost and is not drawn for a Stage's Comets.
switchComet :: CometKind -> Save -> Save
switchComet k sv
  | k `Set.notMember` sv.unlockedComets = sv
  | k `Set.member` sv.cometsOff = sv { cometsOff = Set.delete k sv.cometsOff }
  | otherwise = sv { cometsOff = Set.insert k sv.cometsOff }

-- | The ranks of an Upgrade that count in a Round: its Hangar ranks when it is
-- owned and switched on, up to the maximum in force; else 0.
activeRank :: Settings -> Save -> Upgrade -> Int
activeRank cfg sv u
  | upgradeOn u sv = min (maxRank cfg u) (ownedRank u sv)
  | otherwise = 0

-- | Every Upgrade whose Hangar ranks count, with them.
activeRanks :: Settings -> Save -> Map Upgrade Int
activeRanks cfg sv = Map.fromList [ (u, n) | u <- [minBound .. maxBound], let n = activeRank cfg sv u, n > 0 ]

-- | 'Nothing' when the Comet kind can be unlocked now, else why not (spec section
-- 10: @cometUnlockPrice@ Bolts, once, no refund).
unlockVerdict :: Settings -> Save -> CometKind -> Maybe WhyNot
unlockVerdict cfg sv k
  | k `Set.member` sv.unlockedComets = Just AlreadyUnlocked
  | sv.bolts < cfg.cometUnlockPrice = Just NotEnoughBolts
  | otherwise = Nothing

canUnlock :: Settings -> Save -> CometKind -> Bool
canUnlock cfg sv k = unlockVerdict cfg sv k == Nothing

-- | Unlocks the Comet kind if it can be: the price leaves the Bolts.
unlockComet :: Settings -> CometKind -> Save -> Save
unlockComet cfg k sv
  | not (canUnlock cfg sv k) = sv
  | otherwise = sv { bolts = sv.bolts - cfg.cometUnlockPrice, unlockedComets = Set.insert k sv.unlockedComets }

-- | What a Power costs to unlock in the Hangar, in Bolts (settings; the defaults
-- are amendment A6's 20, 30, 40 and 50, 140 together, so the whole Hangar is 1050).
powerPrice :: Settings -> Power -> Int
powerPrice cfg = \case
  Restore -> cfg.restoreUnlockPrice
  Freeze -> cfg.freezeUnlockPrice
  PushBack -> cfg.pushUnlockPrice
  DoublePoints -> cfg.doubleUnlockPrice

-- | 'Nothing' when the Power can be unlocked now, else why not (once, no refund).
unlockPowerVerdict :: Settings -> Save -> Power -> Maybe WhyNot
unlockPowerVerdict cfg sv p
  | p `Set.member` sv.ownedPowers = Just AlreadyUnlocked
  | sv.bolts < powerPrice cfg p = Just NotEnoughBolts
  | otherwise = Nothing

canUnlockPower :: Settings -> Save -> Power -> Bool
canUnlockPower cfg sv p = unlockPowerVerdict cfg sv p == Nothing

-- | Unlocks the Power if it can be: the price leaves the Bolts. It is on.
unlockPower :: Settings -> Save -> Power -> Save
unlockPower cfg sv p
  | not (canUnlockPower cfg sv p) = sv
  | otherwise = sv { bolts = sv.bolts - powerPrice cfg p, ownedPowers = Set.insert p sv.ownedPowers }

-- | Switches an owned Power off, or on again; a Power not owned has no switch.
-- A switched-off Power never spawns.
switchPower :: Power -> Save -> Save
switchPower p sv
  | p `Set.notMember` sv.ownedPowers = sv
  | p `Set.member` sv.powersOff = sv { powersOff = Set.delete p sv.powersOff }
  | otherwise = sv { powersOff = Set.insert p sv.powersOff }

-- | Ranks above the maximum in force are cut to it, with no refund; an Upgrade
-- left with no rank is not owned, and its switch goes with it.
cutRanks :: Settings -> Save -> Save
cutRanks cfg sv = sv { hangar = Map.mapMaybeWithKey cut sv.hangar }
  where
    cut u o
      | n >= 1 = Just o { rank = n }
      | otherwise = Nothing
      where n = min o.rank (maxRank cfg u)
