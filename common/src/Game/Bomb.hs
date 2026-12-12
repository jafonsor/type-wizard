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
-- /The fuse./ A fuse starts burning when the Bomb is fired and runs at a fixed
-- pace towards the first Word: it lasts the time the Words take to type at
-- @bombSpeedMax@ percent of the Stage's pace ('fuseTime'). When it arrives the
-- Bomb goes off at the range reached so far.
--
-- /Range./ The range is the share of the Challenge's characters typed right
-- ('progressStep'), over the 20 Charge Steps: Step 1 is the lowest radius and
-- Step 20 (every character typed before the fuse arrives) the highest. So the
-- highest range asks for the top speed, a lower one a lower speed, and a Typo
-- sets the Bomb off at the lowest range, whatever the speed. The range is a bar
-- like the Charge's: the Step is the fill (with no drain), so a rise shows at once,
-- and a fall holds for the Sticky Fill's hold, then slides down with its easing
-- and rate. The radius drawn ('bcDrawn') eases to the lagged Step's radius and never
-- jumps. The blast uses the lagged Step's radius and starts from the radius drawn.
module Game.Bomb
  ( Challenge (..)
  , Typo (..)
  , typoTime
  , typoStart
  , typoAdvance
  , Blast (..)
  , newChallenge
  , challengeWord
  , challengeSpeed
  , fuseTime
  , fuseLeft
  , blastTime
  , blastShown
  , shownRadius
  , progressStep
  , radiusStep
  , stepRadius
  , stepFill
  , shownSet
  , shownAdvance
  ) where

import Data.Text (Text)
import Data.Text qualified as T
import System.Random.SplitMix (SMGen, nextInteger)

import Game.Charge (Charge (..), ChargeRules (..), chargeAdvance, chargeRules, chargeSet, chargeStep, emptyCharge, lensEase, stepCount, stepLerp)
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
  , bcFuse :: Double -- ^ seconds the fuse has burned
  , bcShown :: Charge -- ^ the range as a bar of the 20 Steps: the speed's Step is the fill, the lagged Step the Sticky Fill
  , bcDrawn :: Double -- ^ the radius drawn, in units: it eases towards the lagged Step's radius
  , bcTypo :: Maybe Typo -- ^ a wrong key was typed: the beat before the blast is running
  }
  deriving stock (Eq, Show)

-- | The Typo beat of a Challenge: the wrong key and the seconds since it was typed.
data Typo = Typo
  { tyKey :: Char
  , tyTime :: Double
  }
  deriving stock (Eq, Show)

-- | How long the Typo beat lasts, in seconds (fixed, not a setting): the Word
-- shakes and flashes, the range eases to the lowest, then the blast goes off.
typoTime :: Double
typoTime = 0.6

-- | The last Bomb's blast: when it went off (the Tick clock) and how far it reached.
data Blast = Blast
  { blStart :: Double
  , blRadius :: Double
  , blFrom :: Double -- ^ the radius that was drawn when it went off: the ring starts here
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
newChallenge cfg ws g0 = (Challenge picked 0 0 0 False 0 0 (chargeSet (stepFill 1) emptyCharge) lowest Nothing, g')
  where
    lowest = cfg.bombRadiusMin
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

-- | How long the fuse burns, in seconds: the time the Challenge's characters
-- take at @bombSpeedMax@ percent of the Stage's pace, in words per minute.
fuseTime :: Settings -> Int -> Challenge -> Double
fuseTime cfg stage c
  | wpm <= 0 = 1e9
  | otherwise = fromIntegral total / 5 / (wpm / 60)
  where
    wpm = stagePaceAt cfg stage * cfg.bombSpeedMax / 100
    total = sum (map T.length c.bcWords)

-- | The share of the fuse still to burn, 1 to 0.
fuseLeft :: Settings -> Int -> Challenge -> Double
fuseLeft cfg stage c = max 0 (min 1 (1 - c.bcFuse / fuseTime cfg stage c))

-- | The Charge Step the characters typed right so far reach, 1 to 20: their share
-- of all the Challenge's characters spread over the 20 Steps (Step 20 only when
-- all are typed).
progressStep :: Challenge -> Int
progressStep c = max 1 (min stepCount (1 + floor (share * fromIntegral (stepCount - 1) + 1e-9)))
  where
    total = sum (map T.length c.bcWords)
    share = if total <= 0 then 0 else fromIntegral c.bcChars / fromIntegral total :: Double

-- | The radius of a Step, in units: Step 1 is the lowest, Step 20 the highest.
stepRadius :: Settings -> Int -> Double
stepRadius cfg = stepLerp cfg.bombRadiusMin cfg.bombRadiusMax

-- | The Step whose radius is nearest this one (1 when the range has no spread):
-- the inverse of 'stepRadius', for the sound of a blast.
radiusStep :: Settings -> Double -> Int
radiusStep cfg r
  | cfg.bombRadiusMax <= cfg.bombRadiusMin = 1
  | otherwise = max 1 (min stepCount (1 + round ((r - cfg.bombRadiusMin) / (cfg.bombRadiusMax - cfg.bombRadiusMin) * fromIntegral (stepCount - 1))))

-- | The bar's fill for a Step: the middle of its cell.
stepFill :: Int -> Double
stepFill k = fromIntegral k - 0.5

-- | The radius of the lagged Step (the Sticky Fill's), in units: what the circle
-- eases towards and what the blast uses.
shownRadius :: Settings -> Challenge -> Double
shownRadius cfg c = stepRadius cfg (chargeStep c.bcShown)

-- | The bar's fill follows the characters typed so far (a rise shows at once).
shownSet :: Challenge -> Challenge
shownSet c = c { bcShown = chargeSet (stepFill (progressStep c)) c.bcShown }

-- | The bar after this many seconds of the Challenge's clock: the Charge's hold
-- and slide, with no drain; the drawn radius eases towards the lagged Step's.
shownAdvance :: Settings -> Double -> Challenge -> Challenge
shownAdvance cfg dt c = c' { bcDrawn = lensEase dt (shownRadius cfg c') c.bcDrawn }
  where
    rules = (chargeRules cfg) { crDrains = replicate stepCount 0 }
    c' = c { bcShown = chargeAdvance rules dt c.bcShown }

-- | A wrong key typed: the beat begins. The Challenge stays (and its clock holds)
-- while the Word shakes, the bar and the circle ease down and keys are ignored.
typoStart :: Char -> Challenge -> Challenge
typoStart k c = c { bcTypo = Just (Typo k 0) }

-- | The beat after this many seconds: the bar's fill and Sticky Fill ease down to
-- the first Step (as the HUD's lens eases), so the Step ladder walks down and the
-- drawn radius eases after it. Returns the Challenge and whether the beat is over.
typoAdvance :: Settings -> Double -> Challenge -> (Challenge, Bool)
typoAdvance cfg dt c = case c.bcTypo of
  Nothing -> (c, False)
  Just (Typo k t) ->
    let low = stepFill 1
        sh = c.bcShown
        shown' = sh { chFill = lensEase dt low sh.chFill, chSticky = max (lensEase dt low sh.chFill) (lensEase dt low sh.chSticky) }
        c' = c { bcTypo = Just (Typo k (t + max 0 dt)), bcShown = shown' }
    in (c' { bcDrawn = lensEase dt (shownRadius cfg c') c.bcDrawn }, t + max 0 dt >= typoTime - 1e-9)
