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
-- @seed@, @streak@ (the Streak, as data), @bonus@ (the Bonus), @charge@ (the Charge's fill, in
-- Steps, with the Sticky Fill and the HUD's lens on it), @rhythm@ (seconds in the Rhythm), @upgrades@ (Hangar ranks, @maxLife:2,gracePeriod:1@), @bombs@,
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
import Data.Maybe (fromMaybe, listToMaybe, mapMaybe)
import Data.Set qualified as Set
import Data.Text (Text)
import Data.Text qualified as T
import Data.Word (Word64)
import Text.Read (readMaybe)

import Game.Charge (Charge (..), stepCount)
import Game.Hangar (maxRank)
import Game.Menu (MenuKind (..))
import Game.Power (Power, doubleLongest)
import Game.Power qualified as P
import Game.Reach (Reach (..), hueAtStep)
import Game.Rhythm (Rhythm (..))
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
  | PCharge Double
  | PRhythm Double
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
    real :: Text -> Maybe Double
    real = readMaybe . T.unpack
    count hi = fmap (max 0 . min hi) . num
    param (k0, v) = case T.unpack k0 of
      k | k == keyStage -> [ PStage (max 1 (min stageCount n)) | Just n <- [num v] ]
      k | k == keyLives -> [ PLives n | Just n <- [num v], n >= 1 ]
      k | k == keyBolts -> [ PBolts n | Just n <- [count countCeiling v] ]
      k | k == keySeed -> [ PSeed (fromInteger n) | Just n <- [readMaybe (T.unpack v) :: Maybe Integer], n >= 0, n <= toInteger (maxBound :: Word64) ]
      k | k == keyStreak -> [ PStreak n | Just n <- [count countCeiling v] ]
      k | k == keyBonus -> [ PBonus n | Just n <- [count countCeiling v] ]
      k | k == keyCharge -> [ PCharge (max 0 (min (fromIntegral stepCount) x)) | Just x <- [real v] ]
      k | k == keyRhythm -> [ PRhythm (max 0 x) | Just x <- [real v] ]
      k | k == keyUpgrades -> mapMaybe upgrade (T.splitOn (T.pack ",") v)
      k | k == keyBombs -> [ PBombs n | Just n <- [count cfg.bombsHeld v] ]
      k | k == keyComets -> mapMaybe comet (T.splitOn (T.pack ",") v)
      k | k == keyPowers -> [ PDouble | T.toLower v `elem` map T.pack ["double", "doublepoints"] ]
      k | k == keyCaps -> [ PCaps | T.toLower v `elem` map T.pack ["on", "1", "true"] ]
      k | k == keyPoints -> [ PPoints n | Just n <- [count countCeiling v] ]
      k | k == keyEarned -> [ PEarned n | Just n <- [count countCeiling v] ]
      k | k == keyPhase -> [ PPhase t | Just t <- [lookup (T.unpack (T.toLower v)) [ (n, t) | (t, n) <- targetNames ]] ]
      k | k == keySpawn -> [ PSpawn s | Just s <- [spawnOf (T.unpack (T.toLower v))] ]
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
    spawnOf = \case
      "boss" -> Just SpawnBoss
      "power" -> Just (SpawnPower Nothing)
      'p' : 'o' : 'w' : 'e' : 'r' : ':' : name -> SpawnPower . Just <$> find (\p -> powerName p == name) [P.Restore, P.Freeze, P.PushBack, P.DoublePoints]
      _ -> Nothing

-- | The spelling of each parameter's key, shared by 'parseStaged' and
-- 'describeStaged'.
keyStage, keyLives, keyBolts, keySeed, keyStreak, keyBonus, keyCharge, keyRhythm, keyUpgrades, keyBombs, keyComets, keyPowers, keyCaps, keyPoints, keyEarned, keyPhase, keySpawn :: String
keyStage = "stage"
keyLives = "lives"
keyBolts = "bolts"
keySeed = "seed"
keyStreak = "streak"
keyBonus = "bonus"
keyCharge = "charge"
keyRhythm = "rhythm"
keyUpgrades = "upgrades"
keyBombs = "bombs"
keyComets = "comets"
keyPowers = "powers"
keyCaps = "caps"
keyPoints = "points"
keyEarned = "earned"
keyPhase = "phase"
keySpawn = "spawn"

-- | The name of each phase a state can be staged at (the value of @phase@).
targetNames :: [(Target, String)]
targetNames =
  [ (ToRound, "round"), (ToBreak, "break"), (ToHangar, "hangar"), (ToOutpost, "outpost"), (ToOver, "over"), (ToWon, "won") ]

-- | The name of a Power in @spawn=power:name@.
powerName :: Power -> String
powerName = map toLower . show

-- | What was understood, as @key=value@ (the hook's state shows it).
describeStaged :: [Param] -> [Text]
describeStaged = map (T.pack . one)
  where
    kv key value = key <> "=" <> value
    one = \case
      PStage n -> kv keyStage (show n)
      PLives n -> kv keyLives (show n)
      PBolts n -> kv keyBolts (show n)
      PSeed n -> kv keySeed (show n)
      PStreak n -> kv keyStreak (show n)
      PBonus n -> kv keyBonus (show n)
      PCharge x -> kv keyCharge (show x)
      PRhythm x -> kv keyRhythm (show x)
      PUpgrade u n -> kv keyUpgrades (T.unpack (upgradeKey u) <> ":" <> show n)
      PBombs n -> kv keyBombs (show n)
      PComet k n -> kv keyComets (T.unpack (cometKey k) <> ":" <> show n)
      PDouble -> kv keyPowers "double"
      PCaps -> kv keyCaps "on"
      PPoints n -> kv keyPoints (show n)
      PEarned n -> kv keyEarned (show n)
      PPhase t -> kv keyPhase (fromMaybe "round" (lookup t targetNames))
      PSpawn SpawnBoss -> kv keySpawn "boss"
      PSpawn (SpawnPower Nothing) -> kv keySpawn "power"
      PSpawn (SpawnPower (Just p)) -> kv keySpawn ("power:" <> powerName p)

-- | The last value given for each single-valued parameter (a parameter given
-- twice applies last).
data Picks = Picks
  { pickStage, pickLives, pickBolts, pickStreak, pickBonus, pickBombs, pickPoints, pickEarned :: Maybe Int
  , pickCharge, pickRhythm :: Maybe Double
  , pickSeed :: Maybe Word64
  , pickPhase :: Maybe Target
  , pickSpawn :: Maybe Spawn
  }

picked :: [Param] -> Picks
picked ps = Picks
  { pickStage = lastOf \case PStage n -> Just n; _ -> Nothing
  , pickLives = lastOf \case PLives n -> Just n; _ -> Nothing
  , pickBolts = lastOf \case PBolts n -> Just n; _ -> Nothing
  , pickStreak = lastOf \case PStreak n -> Just n; _ -> Nothing
  , pickBonus = lastOf \case PBonus n -> Just n; _ -> Nothing
  , pickCharge = lastOf \case PCharge x -> Just x; _ -> Nothing
  , pickRhythm = lastOf \case PRhythm x -> Just x; _ -> Nothing
  , pickBombs = lastOf \case PBombs n -> Just n; _ -> Nothing
  , pickPoints = lastOf \case PPoints n -> Just n; _ -> Nothing
  , pickEarned = lastOf \case PEarned n -> Just n; _ -> Nothing
  , pickSeed = lastOf \case PSeed n -> Just n; _ -> Nothing
  , pickPhase = lastOf \case PPhase t -> Just t; _ -> Nothing
  , pickSpawn = lastOf \case PSpawn x -> Just x; _ -> Nothing
  }
  where
    lastOf :: (Param -> Maybe a) -> Maybe a
    lastOf f = listToMaybe (reverse (mapMaybe f ps))

-- | The state these parameters stage, with this seed unless @seed@ says one.
-- The Round starts the usual way, at the Stage named, with a carried 'Save'
-- made from the parameters (the page's own is not touched), and is then moved
-- to the phase and given the Lives, Streak, Bonus, Bombs, Comets and so on. Values the game
-- bounds are clamped here too: Lives to the Lives the Round has.
stagedState :: Settings -> Words -> Word64 -> [Param] -> GameState
stagedState cfg ws seed0 ps = (finish placed) { stagedWith = describeStaged ps }
  where
    pk = picked ps
    stage = fromMaybe cfg.startingStage pk.pickStage
    seed = fromMaybe seed0 pk.pickSeed
    ranks = Map.fromListWith (\_ new -> new) [ (u, n) | PUpgrade u n <- ps, n >= 1 ]
    comets = Map.fromListWith (\_ new -> new) [ (k, n) | PComet k n <- ps ]
    carried = emptySave
      { bolts = fromMaybe 0 pk.pickBolts
      , hangar = Map.map (\n -> Owned n True) ranks
      , unlockedComets = Set.fromList (Map.keys comets)
        -- a staged Round is a place to look at things: every Power is owned, as before the Hangar sold them
      , ownedPowers = Set.fromList P.builtPowers
      }
    started = step cfg { startingStage = stage } ws (Start seed carried) initialState
    points = fromMaybe 0 pk.pickPoints
    earned = fromMaybe 0 pk.pickEarned
    target = fromMaybe ToRound pk.pickPhase
    placed = started
      { lives = case pk.pickLives of
          Just n -> max 1 (min started.maxLives n)
          Nothing -> started.lives
      , streak = fromMaybe 0 pk.pickStreak
      , bonus = fromMaybe 0 pk.pickBonus
      , charge = maybe started.charge (\x -> Charge x x 0) pk.pickCharge
      , lensAt = fromMaybe started.lensAt pk.pickCharge
      , reachCircles = started.reachCircles { rcHue = maybe started.reachCircles.rcHue (hueAtStep . (+ 1) . floor) pk.pickCharge }
      , rhythm = maybe started.rhythm (\x -> Rhythm x (Just 0)) pk.pickRhythm
      , bombs = fromMaybe 0 pk.pickBombs
      , cometsBought = comets
      , doubleLeft = if PDouble `elem` ps then doubleLongest cfg else 0
      , capsLock = PCaps `elem` ps
      , roundPoints = points
      , roundBolts = earned
      , stageClock = 0
      }
      & withSpawn pk.pickSpawn
    finish st = case target of
      ToRound -> st
      ToBreak -> openBreak st
      ToOutpost -> openBreak st
      ToHangar -> (leaveToStart st) { hangarFrom = Just StartMenu, savedProgress = carried }
      ToOver -> endRound st
      ToWon -> (winRound st { currentStage = stageCount }) { overScreen = SummaryScreen }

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
  { powerPlan = [(0, fromMaybe (maybe P.Freeze snd (listToMaybe st.powerPlan)) kind)]
  , boltPlan = []
  , cometPlan = []
  }
