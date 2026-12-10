-- | Comets (spec sections 5 and 13), pure: which kinds are built, the symbols a
-- Comet's Word is made of, what the Charge Level and the ranks make of its
-- effect, the draw of the kinds a Stage's Comets are, and the burst that shows
-- an effect's reach after the Kill. The state ("Game.State.Stage",
-- "Game.State.Spawn", "Game.State.Score") applies these; the scene
-- ("Game.Scene.World", "Game.Scene.Hull") draws them.
--
-- /Symbols./ A Comet's Word is 'cometSymbolsMin' to 'cometSymbolsMax' (3 to 5)
-- symbols, each drawn at random from ``! % ( ) + , - . / : = ? _``, the ones every
-- sampled layout types without AltGr or Option. They are Keystrokes like
-- letters ('isKeystroke'), count as letters for the Streak, words per minute,
-- Accuracy and the Charge, and the first one follows the start-letter rules of
-- "Game.Words" (no symbol starts more than two carried Words).
--
-- /Kinds./ Only 'builtComets' are drawn and sold. A Stage's Comets are the bought
-- kinds in shuffled sets that run on across Stages ('drawCometKinds'), so each
-- kind comes up evenly.
module Game.Comet
  ( builtComets
  , cometSymbols
  , isCometSymbol
  , isKeystroke
  , otherKey
  , drawCometWord
  , drawCometKinds
  , cometReachAt
  , cometReachLongest
  , shockwavePushAt
  , freezeCometAt
  , freezeCometLongest
  , jackpotAt
  , jackpotLongest
  , Burst (..)
  , burstTime
  , burstShown
  ) where

import Data.Char (isAsciiLower, isAsciiUpper)
import Data.List (sortOn)
import Data.Map.Strict qualified as Map
import Data.Text (Text)
import Data.Text qualified as T
import System.Random.SplitMix (SMGen, nextDouble, nextInteger)

import Game.Enemy (Vec2)
import Game.Save (CometKind (..))
import Game.Settings (Settings (..))
import Game.Words (startLetter)

-- | The Comet kinds there are to draw and sell: all three.
builtComets :: [CometKind]
builtComets = [Shockwave, Freeze, Jackpot]

-- | The symbols of a Comet's Word (spec section 5).
cometSymbols :: String
cometSymbols = "!%()+,-./:=?_"

isCometSymbol :: Char -> Bool
isCometSymbol = (`elem` cometSymbols)

-- | A character the game reads as a Keystroke in a Round: a letter, or a Comet symbol.
isKeystroke :: Char -> Bool
isKeystroke c = isAsciiLower c || isAsciiUpper c || isCometSymbol c

-- | What the key shim reports for a printable key that is neither a letter nor a
-- Comet symbol (a digit, a space, a quote): no Keystroke in the field, a Typo in
-- a Bomb Challenge (spec section 14). A modifier key alone is @Key ' '@ and is
-- ignored there.
otherKey :: Char
otherKey = '\0'

-- | A Comet's Word, given the Words carried (the closest Enemy's first): its
-- length is drawn evenly from the settings' range, its first symbol follows the
-- start-letter rules (a symbol that starts no carried Word, else the closest
-- carried one that starts exactly one, never a third) and the others are free.
-- 'Nothing' when no symbol can start it, or only a Word that is carried already.
drawCometWord :: Settings -> [Text] -> SMGen -> Maybe (Text, SMGen)
drawCometWord cfg carried g0 = do
  first <- pick
  let (rest, g3) = symbols (n - 1) g2
      w = T.pack (first : rest)
  if T.toLower w `elem` map T.toLower carried then Nothing else Just (w, g3)
  where
    lo = max 1 (min cfg.cometSymbolsMin cfg.cometSymbolsMax)
    hi = max 1 (max cfg.cometSymbolsMin cfg.cometSymbolsMax)
    (a, g1) = nextInteger 0 (toInteger (hi - lo)) g0
    n = lo + fromInteger a
    uses = Map.fromListWith (+) [ (c, 1 :: Int) | w <- carried, Just c <- [startLetter w] ]
    free = [ c | c <- cometSymbols, Map.notMember c uses ]
    repeatable = [ c | w <- carried, Just c <- [startLetter w], isCometSymbol c, Map.lookup c uses == Just 1 ]
    (u, g2) = nextInteger 0 (toInteger (max 1 (length free)) - 1) g1
    pick = case free of
      [] -> case repeatable of
        c : _ -> Just c
        [] -> Nothing
      _ -> Just (free !! fromInteger u)
    symbols :: Int -> SMGen -> (String, SMGen)
    symbols k g
      | k <= 0 = ([], g)
      | otherwise =
          let (i, g') = nextInteger 0 (toInteger (length cometSymbols) - 1) g
              (more, g'') = symbols (k - 1) g'
          in (cometSymbols !! fromInteger i : more, g'')

-- | The kinds of a Stage's next @n@ Comets: the bought kinds in shuffled sets,
-- running on from what is left of the set in use (kinds no longer bought are
-- dropped from it). No kind bought, none drawn. Returns the kinds and the set left.
drawCometKinds :: [CometKind] -> Int -> [CometKind] -> SMGen -> ([CometKind], [CometKind])
drawCometKinds bought n bag0 g0 = go n (filter (`elem` bought) bag0) g0
  where
    go k bag g
      | k <= 0 || null bought = ([], bag)
      | otherwise = case bag of
          [] -> let (set, g') = shuffle bought g in go k set g'
          p : rest -> let (more, bag') = go (k - 1) rest g in (p : more, bag')
    shuffle xs g = (map snd (sortOn fst keyed), g')
      where
        (keys, g') = foldr (\_ (acc, gg) -> let (u, g1) = nextDouble gg in (u : acc, g1)) ([], g) xs
        keyed = zip keys xs

-- | How far from where a Comet is killed its effect reaches at a Charge Level (1
-- to 4; others clamp), in units.
cometReachAt :: Settings -> Int -> Double
cometReachAt cfg level = max 0 $ case max 1 (min 4 level) of
  1 -> cfg.cometReach1
  2 -> cfg.cometReach2
  3 -> cfg.cometReach3
  _ -> cfg.cometReach4

-- | The longest of the four reaches.
cometReachLongest :: Settings -> Double
cometReachLongest cfg = maximum [ cometReachAt cfg l | l <- [1 .. 4] ]

-- | How far a Shockwave Comet pushes with this many ranks, in units.
shockwavePushAt :: Settings -> Int -> Double
shockwavePushAt cfg ranks = max 0 (cfg.shockwavePush + cfg.shockwaveStep * fromIntegral ranks)

-- | How many seconds a Freeze Comet stops each Enemy in its reach with this many
-- ranks of Freeze, and the longest it can be (all the ranks a Round buys).
freezeCometAt :: Settings -> Int -> Double
freezeCometAt cfg ranks = max 0 (cfg.freezeCometSeconds + cfg.freezeCometStep * fromIntegral ranks)

freezeCometLongest :: Settings -> Double
freezeCometLongest cfg = freezeCometAt cfg cfg.cometRanks

-- | How many seconds a Jackpot Comet doubles what each Enemy in its reach awards
-- with this many ranks of Jackpot, and the longest it can be.
jackpotAt :: Settings -> Int -> Double
jackpotAt cfg ranks = max 0 (cfg.jackpotSeconds + cfg.jackpotStep * fromIntegral ranks)

jackpotLongest :: Settings -> Double
jackpotLongest cfg = jackpotAt cfg cfg.cometRanks

-- | The burst that shows the reach of a Comet's effect once it is fired: when
-- (the Tick clock), where, how far and of which kind.
data Burst = Burst
  { buStart :: Double
  , buCentre :: Vec2
  , buRadius :: Double
  , buKind :: CometKind
  }
  deriving stock (Eq, Show)

-- | How long a burst is drawn, in seconds (spec section 15; fixed, not a setting).
burstTime :: Double
burstTime = 1.5

-- | Is a burst that began at 'buStart' still drawn at time @t@?
burstShown :: Double -> Burst -> Bool
burstShown t b = t < b.buStart + burstTime
