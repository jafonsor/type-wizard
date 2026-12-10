-- | A staged state from the URL (ticket 39; the local build only, ADR 0007: the
-- deployed build ignores every parameter). An agent opens one URL and is at the
-- state to test, without playing there.
--
-- 'parseStaged' reads the query string into 'Param's: a parameter that is
-- unknown, not a number where one is wanted, or not one of the names allowed is
-- ignored, and every value is clamped to what the game allows (the Stage table,
-- the Hangar maxima, the Outpost limits, the save's ceilings), like Settings.
-- 'stagedState' builds the 'GameState' from them: a Round started the usual way
-- ('Start', with a carried 'Save' made from the parameters) and then moved to
-- the wanted place. Nothing here touches the saved progress: the page keeps
-- its own 'Save' and writes nothing while staged.
--
-- Parameters (README "Staged URL"): @stage@, @lives@, @bolts@ (saved Bolts),
-- @seed@, @streak@, @bonus@ (as the Streak that makes it, when @streak@ is
-- missing), @upgrades@ (Hangar ranks, @maxLife:2,gracePeriod:1@), @bombs@,
-- @comets@ (kinds bought this Round and unlocked, @shockwave,freeze:2@),
-- @powers@ (@double@: double Points running), @caps@ (@on@: the Caps Lock line shows until the key shim reports otherwise), @points@ and @earned@ (the Round's
-- Points and Bolts so far), @phase@ (@round@, @break@, @hangar@, @outpost@,
-- @over@, @won@) and @spawn@ (@boss@, @power@ or @power:freeze@: that Enemy first
-- in the Stage).
module Game.Staged
  ( Param (..)
  , Target (..)
  , Spawn (..)
  , parseStaged
  , describeStaged
  , stagedState
  ) where

import Data.Char (toLower)
import Data.Function ((&))
import Data.List (find)
import Data.Map.Strict qualified as Map
import Data.Maybe (fromMaybe, mapMaybe)
import Data.Set qualified as Set
import Data.Text (Text)
import Data.Text qualified as T
import Data.Word (Word64)
import Text.Read (readMaybe)

import Game.Hangar (maxRank)
import Game.Menu (MenuKind (..))
import Game.Power (Power, doubleLongest)
import Game.Power qualified as P
import Game.Save (CometKind (..), Owned (..), Save (..), Upgrade (..), countCeiling, emptySave, upgradeKey, cometKey)
import Game.Settings (Settings (..), stageCount, stageMinisAt)
import Game.State.Core
import Game.State.Round (endRound, leaveToStart, winRound)
import Game.State.Stage (lengthAt, openBreak)
import Game.State (Input (..), step)
import Game.Words (Words)

-- | Where the staged state is.
data Target = ToRound | ToBreak | ToHangar | ToOutpost | ToOver | ToWon
  deriving stock (Eq, Show)

-- | The Enemy put first in the Stage.
data Spawn = SpawnBoss | SpawnPower (Maybe Power)
  deriving stock (Eq, Show)

-- | One parameter that was understood, its value already clamped.
data Param
  = PStage Int
  | PLives Int
  | PBolts Int
  | PSeed Word64
  | PStreak Int
  | PBonus Int
  | PUpgrade Upgrade Int
  | PBombs Int
  | PComet CometKind Int
  | PDouble
  | PCaps
  | PPoints Int
  | PEarned Int
  | PPhase Target
  | PSpawn Spawn
  deriving stock (Eq, Show)

-- | The parameters a query string (@?hook&stage=5&lives=2@) holds. Ignored:
-- anything unknown or invalid. A parameter given twice counts twice, the later
-- one applying last.
parseStaged :: Settings -> Text -> [Param]
parseStaged cfg search = concatMap param (pairs search)
  where
    pairs = mapMaybe split . T.split (`elem` ['?', '&'])
    split p = case T.breakOn (T.pack "=") p of
      (k, v) | not (T.null v) -> Just (T.toLower k, T.drop 1 v)
      _ -> Nothing
    num :: Text -> Maybe Int
    num = readMaybe . T.unpack
    count hi = fmap (max 0 . min hi) . num
    param (k, v) = case T.unpack k of
      "stage" -> [ PStage (max 1 (min stageCount n)) | Just n <- [num v] ]
      "lives" -> [ PLives n | Just n <- [num v], n >= 1 ]
      "bolts" -> [ PBolts n | Just n <- [count countCeiling v] ]
      "seed" -> [ PSeed (fromInteger n) | Just n <- [readMaybe (T.unpack v) :: Maybe Integer], n >= 0, n <= toInteger (maxBound :: Word64) ]
      "streak" -> [ PStreak n | Just n <- [count countCeiling v] ]
      "bonus" -> [ PBonus n | Just n <- [count (countCeiling `div` max 1 cfg.streakGroupSize) v] ]
      "upgrades" -> mapMaybe upgrade (T.splitOn (T.pack ",") v)
      "bombs" -> [ PBombs n | Just n <- [count cfg.bombsHeld v] ]
      "comets" -> mapMaybe comet (T.splitOn (T.pack ",") v)
      "powers" -> [ PDouble | T.toLower v `elem` map T.pack ["double", "doublepoints"] ]
      "caps" -> [ PCaps | T.toLower v `elem` map T.pack ["on", "1", "true"] ]
      "points" -> [ PPoints n | Just n <- [count countCeiling v] ]
      "earned" -> [ PEarned n | Just n <- [count countCeiling v] ]
      "phase" -> [ PPhase t | Just t <- [lookup (T.unpack (T.toLower v)) targets] ]
      "spawn" -> [ PSpawn s | Just s <- [spawnOf (T.unpack (T.toLower v))] ]
      _ -> []
    upgrade item = case T.splitOn (T.pack ":") item of
      [name, r] | Just u <- find (\x -> T.toLower (upgradeKey x) == T.toLower name) [minBound .. maxBound], Just n <- num r ->
        Just (PUpgrade u (max 0 (min (maxRank cfg u) n)))
      _ -> Nothing
    comet item = case T.splitOn (T.pack ":") item of
      [name] | Just k <- cometNamed name -> Just (PComet k 0)
      [name, r] | Just k <- cometNamed name, Just n <- num r -> Just (PComet k (max 0 (min cfg.cometRanks n)))
      _ -> Nothing
    cometNamed name = find (\k -> T.toLower (cometKey k) == T.toLower name) [minBound .. maxBound]
    targets =
      [ ("round", ToRound), ("break", ToBreak), ("hangar", ToHangar), ("outpost", ToOutpost), ("over", ToOver), ("won", ToWon) ]
    spawnOf = \case
      "boss" -> Just SpawnBoss
      "power" -> Just (SpawnPower Nothing)
      'p' : 'o' : 'w' : 'e' : 'r' : ':' : name -> SpawnPower . Just <$> find (\p -> map toLower (show p) == name) [P.Restore, P.Freeze, P.PushBack, P.DoublePoints]
      _ -> Nothing

-- | What was understood, as @key=value@ (the hook's state shows it).
describeStaged :: [Param] -> [Text]
describeStaged = map (T.pack . one)
  where
    one = \case
      PStage n -> "stage=" <> show n
      PLives n -> "lives=" <> show n
      PBolts n -> "bolts=" <> show n
      PSeed n -> "seed=" <> show n
      PStreak n -> "streak=" <> show n
      PBonus n -> "bonus=" <> show n
      PUpgrade u n -> "upgrades=" <> T.unpack (upgradeKey u) <> ":" <> show n
      PBombs n -> "bombs=" <> show n
      PComet k n -> "comets=" <> T.unpack (cometKey k) <> ":" <> show n
      PDouble -> "powers=double"
      PCaps -> "caps=on"
      PPoints n -> "points=" <> show n
      PEarned n -> "earned=" <> show n
      PPhase t -> "phase=" <> map toLower (drop 2 (show t))
      PSpawn SpawnBoss -> "spawn=boss"
      PSpawn (SpawnPower Nothing) -> "spawn=power"
      PSpawn (SpawnPower (Just p)) -> "spawn=power:" <> map toLower (show p)

-- | The state these parameters stage, with this seed unless @seed@ says one.
-- The Round starts the usual way, at the Stage named, with a carried 'Save'
-- made from the parameters (the page's own is not touched), and is then moved
-- to the phase and given the Lives, Bombs, Comets and so on. Values the game
-- bounds are clamped here too: Lives to the Lives the Round has.
stagedState :: Settings -> Words -> Word64 -> [Param] -> GameState
stagedState cfg ws seed0 ps = finish placed
  { stagedWith = describeStaged ps }
  where
    lastOf :: (Param -> Maybe a) -> Maybe a
    lastOf f = case mapMaybe f ps of
      [] -> Nothing
      xs -> Just (last xs)
    stage = fromMaybe cfg.startingStage (lastOf \case PStage n -> Just n; _ -> Nothing)
    seed = fromMaybe seed0 (lastOf \case PSeed n -> Just n; _ -> Nothing)
    group = max 1 cfg.streakGroupSize
    bonusN = lastOf \case PBonus n -> Just n; _ -> Nothing
    streakN = case lastOf (\case PStreak n -> Just n; _ -> Nothing) of
      Just n -> n
      Nothing -> maybe 0 (* group) bonusN
    ranks = Map.fromListWith (\_ new -> new) [ (u, n) | PUpgrade u n <- ps, n >= 1 ]
    comets = Map.fromListWith (\_ new -> new) [ (k, n) | PComet k n <- ps ]
    carried = emptySave
      { streak = streakN
      , bonus = streakN `div` group
      , bolts = fromMaybe 0 (lastOf \case PBolts n -> Just n; _ -> Nothing)
      , hangar = Map.map (\n -> Owned n True) ranks
      , unlockedComets = Set.fromList (Map.keys comets)
      }
    started = step cfg { startingStage = stage } ws (Start seed carried) initialState
    points = fromMaybe 0 (lastOf \case PPoints n -> Just n; _ -> Nothing)
    earned = fromMaybe 0 (lastOf \case PEarned n -> Just n; _ -> Nothing)
    target = fromMaybe ToRound (lastOf \case PPhase t -> Just t; _ -> Nothing)
    spawn = lastOf \case PSpawn s -> Just s; _ -> Nothing
    placed = started
      { lives = case lastOf (\case PLives n -> Just n; _ -> Nothing) of
          Just n -> max 1 (min started.maxLives n)
          Nothing -> started.lives
      , bombs = fromMaybe 0 (lastOf \case PBombs n -> Just n; _ -> Nothing)
      , cometsBought = comets
      , doubleLeft = if PDouble `elem` ps then doubleLongest cfg else 0
      , capsLock = PCaps `elem` ps
      , roundPoints = points
      , roundBolts = earned
      , stageClock = 0
      }
      & withSpawn spawn
    finish st = case target of
      ToRound -> st
      ToBreak -> openBreak st
      ToOutpost -> openBreak st
      ToHangar -> (leaveToStart st) { hangarFrom = Just StartMenu, savedProgress = carried }
      ToOver -> endRound st
      ToWon -> (winRound st { currentStage = stageCount }) { overScreen = WinningScreen }

-- | Puts the wanted Enemy first in the Stage (see "Game.State.Stage"): the Boss
-- by starting the Stage's clock at its length with its Mini-bosses already
-- spawned, a Power Enemy by making it the only plan of the Stage.
withSpawn :: Maybe Spawn -> GameState -> GameState
withSpawn Nothing st = st
withSpawn (Just SpawnBoss) st = st
  { minisSpawned = stageMinisAt st.liveSettings st.currentStage
  , stageClock = lengthAt st
  , extraPlan = []
  , boltPlan = []
  , powerPlan = []
  , cometPlan = []
  }
withSpawn (Just (SpawnPower kind)) st = st
  { powerPlan = [(0, fromMaybe (maybe P.Freeze snd (listToMaybe' st.powerPlan)) kind)]
  , boltPlan = []
  , cometPlan = []
  }
  where listToMaybe' xs = case xs of { x : _ -> Just x; [] -> Nothing }
