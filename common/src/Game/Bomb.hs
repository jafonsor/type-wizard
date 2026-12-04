-- | Bombs (spec section 14), pure: the Challenge fired with Enter, how fast it
-- has been typed, the blast radius that speed earns and the blast's own
-- record. The state ("Game.State.Bombs") keeps the Challenge and applies the
-- blast; the scene ("Game.Scene.Challenge", "Game.Scene.World") draws them.
--
-- /The Challenge./ @bombWords@ random lowercase Words (10), none twice, each
-- of @bombLettersMin@ to @bombLettersMax@ letters (3 to 8): the length is drawn
-- evenly among those the list has, then a Word of it. They are drawn straight
-- from the list: no start-letter rule, and nothing taken from the Word bags
-- ("Game.State.Core").
--
-- /Speed./ The clock starts at the first key and runs only while the field is
-- being typed on (a window that lost focus holds it). The speed is the correct
-- characters after the first, over five, per minute of that clock: the words
-- per minute of the Challenge so far, 0 until a second character is typed.
--
-- /Radius./ In percent of the Stage's pace ('Game.Settings.stagePaceAt'): at
-- @bombSpeedMin@ or below the radius is @bombRadiusMin@, at @bombSpeedMax@ or
-- above it is @bombRadiusMax@, and between the two it grows linearly.
module Game.Bomb
  ( Challenge (..)
  , Blast (..)
  , newChallenge
  , challengeWord
  , challengeSpeed
  , speedPercent
  , blastRadius
  , blastTime
  , blastShown
  ) where

import Data.Text (Text)
import Data.Text qualified as T
import System.Random.SplitMix (SMGen, nextInteger)

import Game.Settings (Settings (..), stagePaceAt)
import Game.Words (Words, bucket)

-- | A Bomb Challenge on its way.
data Challenge = Challenge
  { bcWords :: [Text] -- ^ all its Words, in order
  , bcDone :: Int -- ^ the Words completed: the current one is this one
  , bcTyped :: Int -- ^ the letters of the current Word typed
  , bcChars :: Int -- ^ the correct characters typed in all
  , bcStarted :: Bool -- ^ the first key was typed: the clock runs
  , bcElapsed :: Double -- ^ seconds of the clock
  }
  deriving stock (Eq, Show)

-- | The last Bomb's blast: when it went off (the Tick clock) and how far it reached.
data Blast = Blast
  { blStart :: Double
  , blRadius :: Double
  }
  deriving stock (Eq, Show)

-- | How long the blast ring is drawn, in seconds (fixed, not a setting).
blastTime :: Double
blastTime = 0.9

-- | Is a blast that began at @blStart@ still drawn at time @t@?
blastShown :: Double -> Blast -> Bool
blastShown t b = t < b.blStart + blastTime

-- | A fresh Challenge: its Words drawn from the list with the generator. Fewer
-- than @bombWords@ when the list does not hold that many distinct Words of the
-- lengths.
newChallenge :: Settings -> Words -> SMGen -> (Challenge, SMGen)
newChallenge cfg ws g0 = (Challenge picked 0 0 0 False 0, g')
  where
    lo = max 1 (min cfg.bombLettersMin cfg.bombLettersMax)
    hi = max cfg.bombLettersMin cfg.bombLettersMax
    lengths = [ n | n <- [lo .. hi], not (null (bucket ws n)) ]
    total = sum [ length (bucket ws n) | n <- lengths ]
    wanted = min (max 0 cfg.bombWords) total
    (picked, g') = go wanted (200 * max 1 wanted :: Int) [] g0
    go k tries acc g
      | k <= 0 || tries <= 0 || null lengths = (reverse acc, g)
      | otherwise =
          let (li, g1) = nextInteger 0 (toInteger (length lengths) - 1) g
              pool = bucket ws (lengths !! fromInteger li)
              (wi, g2) = nextInteger 0 (toInteger (length pool) - 1) g1
              w = T.toLower (pool !! fromInteger wi)
          in if w `elem` acc then go k (tries - 1) acc g2 else go (k - 1) (tries - 1) (w : acc) g2

-- | The Word being typed, if any is left.
challengeWord :: Challenge -> Maybe Text
challengeWord c = case drop c.bcDone c.bcWords of
  w : _ -> Just w
  [] -> Nothing

-- | The words per minute of the Challenge so far (0 until two characters are
-- typed and the clock has moved).
challengeSpeed :: Challenge -> Double
challengeSpeed c
  | c.bcChars < 2 || c.bcElapsed <= 0 = 0
  | otherwise = fromIntegral (c.bcChars - 1) / 5 / (c.bcElapsed / 60)

-- | A speed in words per minute as a percent of the Stage's pace.
speedPercent :: Settings -> Int -> Double -> Double
speedPercent cfg stage speed
  | pace <= 0 = if speed > 0 then 1 / 0 else 0
  | otherwise = 100 * speed / pace
  where pace = stagePaceAt cfg stage

-- | The blast radius, in units, for a speed in words per minute in a Stage.
blastRadius :: Settings -> Int -> Double -> Double
blastRadius cfg stage speed = cfg.bombRadiusMin + (cfg.bombRadiusMax - cfg.bombRadiusMin) * share
  where
    pct = speedPercent cfg stage speed
    lo = cfg.bombSpeedMin
    hi = cfg.bombSpeedMax
    share
      | hi <= lo = if pct >= hi then 1 else 0
      | otherwise = max 0 (min 1 ((pct - lo) / (hi - lo)))
