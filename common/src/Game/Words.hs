-- | Word selection (better-words spec section 2): the word list as per-length
-- buckets, and one bag per length. Pure: the random picks run on a splitmix
-- generator that the caller threads, so a fixed seed gives a fixed sequence.
--
-- A Word's start letter is its first letter. 'drawWord' picks a Word of one
-- length (the Stage's) by the start letters of the carried Words: those of every
-- Enemy of the Round (of every Stage), Visible or not.
--
-- 1. /Available Letters/ (no carried Word starts with them): a Word of the bag
--    that starts with any of them. This picks letter and Word in one step, so a
--    letter with more Words comes up more often.
-- 2. Otherwise a letter is repeated: of the letters that start exactly one
--    carried Word, the one of the closest Enemy, and a Word of the bag with that
--    letter. A letter with no Word of this length that is free (not carried) is
--    skipped for the next closest. This step is also taken when there are
--    Available Letters but none has a Word of this length.
-- 3. No letter starts more than two carried Words. If no letter can be used, the
--    draw fails with 'Nothing' and the caller owes the spawn. Two equal Words
--    are never carried.
--
-- A capital and its lowercase are one start letter, and the same Word: the
-- carried Words are read in lowercase.
--
-- Nothing but the carried Words records which letters are in use, so a Word
-- whose Enemy is gone releases its letter by itself.
--
-- /The bag./ A length's bag holds the Words of that length that are still to draw:
-- all of them at first. A draw takes one of the bag's Words that fit (one of the
-- letters of the step, free) at random, each with the same chance, and removes
-- it, so a letter gains nothing by having been passed over. The 'recentCap'
-- latest draws (at most the bucket size less one) are left out while another of
-- those Words fits; when only they do, one of them is taken.
--
-- Which letters are used is decided by the length's list, not by the bag. When the
-- bag holds no Word that fits but the list does, the Words of the letters being
-- tried go back into the bag (the carried ones stay out), and the bag's Words of
-- every other letter stay as they were. So a Word returns only after every other
-- Word of its start letter and length has been drawn, or while the rest of them
-- are carried.
module Game.Words
  ( Words
  , mkWords
  , buildSteps
  , bucket
  , Bag (..)
  , fullBag
  , bagWords
  , drawWord
  , startLetter
  , recentCap
  ) where

import Data.Char (toLower)
import Data.Containers.ListUtils (nubOrd)
import Data.Foldable (find)
import Data.IntMap.Strict (IntMap)
import Data.IntMap.Strict qualified as IntMap
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Set (Set)
import Data.Set qualified as Set
import Data.Text (Text)
import Data.Text qualified as T
import System.Random.SplitMix (SMGen, nextInteger)

-- | The word list, as buckets by length.
newtype Words = Words (IntMap Bucket)
  deriving stock (Eq, Show)

-- | The Words of one length, in the list's order, and the same Words by start
-- letter. The second is built on the first draw that needs it and answers "has
-- this letter a free Word?" without walking the bucket, which a spawn that
-- cannot be made asks on every Tick.
data Bucket = Bucket
  { bucketWords :: [Text]
  , bucketByLetter :: Map Char (Set Text)
  }
  deriving stock (Eq, Show)

-- | Builds the buckets. Blank entries and repeated Words are dropped; order
-- inside a bucket is the list's order.
--
-- The list has some 38,000 Words and this runs in the browser, so nothing here
-- may be quadratic: repeats are found through a set, and each bucket is built
-- back to front (appending to its end would walk it once per Word).
mkWords :: [Text] -> Words
mkWords ws = Words (IntMap.map mkBucket byLength)
  where
    unique = nubOrd (filter (not . T.null) ws)
    byLength = IntMap.fromListWith (<>) [ (T.length w, [w]) | w <- reverse unique ]

-- | The work 'mkWords' leaves for later, as thunks to force one after the
-- other: the first groups the list by length, each next builds one length's
-- sets per start letter, which a draw would otherwise build on first use. The
-- page forces them one per tick while the start page is shown, so no Round
-- pays for them. Forcing changes no Word of any draw.
buildSteps :: Words -> [()]
buildSteps (Words m) = (m `seq` ()) : [ Map.size b.bucketByLetter `seq` () | b <- IntMap.elems m ]

mkBucket :: [Text] -> Bucket
mkBucket ws = Bucket ws (Map.map Set.fromList byLetter)
  where byLetter = Map.fromListWith (<>) [ (c, [w]) | w <- reverse ws, Just c <- [startLetter w] ]

-- | The start letter of a Word ('Nothing' for an empty one): its first
-- letter, lowercased, because a capital and its lowercase are one start
-- letter (spec section 5). A Mini-boss's Words start with a capital.
startLetter :: Text -> Maybe Char
startLetter = fmap (toLower . fst) . T.uncons

lookupBucket :: Words -> Int -> Bucket
lookupBucket (Words m) n = IntMap.findWithDefault (mkBucket []) n m

-- | The Words of one length (empty when there are none).
bucket :: Words -> Int -> [Text]
bucket ws n = (lookupBucket ws n).bucketWords

-- | A length's bag: the Words still to draw, by start letter, and the latest draws
-- (most recent first). A letter with no entry has all its Words still to draw.
data Bag = Bag { bagLetters :: Map Char (Set Text), bagRecent :: [Text] }
  deriving stock (Eq, Show)

-- | The bag before any draw: every Word of its length.
fullBag :: Bag
fullBag = Bag Map.empty []

-- | A letter's Words in a bag, given the bucket's Words of that letter.
held :: Bag -> Char -> Set Text -> Set Text
held bag c listed = Map.findWithDefault listed c bag.bagLetters

-- | The Words still in a bag of one length.
bagWords :: Words -> Int -> Bag -> Set Text
bagWords ws len bag = Set.unions (Map.mapWithKey (held bag) (lookupBucket ws len).bucketByLetter)

-- | How many of the latest draws are left out while another Word fits.
recentCap :: Int
recentCap = 10

-- | Draws a Word of one length. Arguments: the word list, the length, the
-- carried Words with /the closest Enemy's first/ (a tie in the distance: the
-- earlier spawn first), that length's bag and the generator. A
-- failed draw takes nothing from either.
drawWord :: Words -> Int -> [Text] -> Bag -> SMGen -> Maybe (Text, Bag, SMGen)
drawWord ws len carried bag g = do
  -- The first step that has a Word in the length's list decides the letters; the
  -- bag only decides which of their Words it is.
  letters <- find (any hasFreeWord) (available : map Set.singleton repeatable)
  let tried = Map.toList (Map.restrictKeys pool.bucketByLetter letters)
      fitting b = [ (c, held b c listed `Set.difference` shown) | (c, listed) <- tried ]
      -- The bag to draw from: refilled for these letters if none of its Words fit.
      source
        | all (Set.null . snd) (fitting bag) = foldl' refill bag tried
        | otherwise = bag
      unguarded = [ (c, fits `Set.difference` guarded) | (c, fits) <- fitting source ]
      choices
        | all (Set.null . snd) unguarded = fitting source
        | otherwise = unguarded
      (i, g') = nextInteger 0 (toInteger (sum (map (Set.size . snd) choices)) - 1) g
  (c, w) <- wordAt (fromInteger i) choices
  let rest = Set.delete w (held source c (listedWith c))
  pure (w, Bag (Map.insert c rest source.bagLetters) (take recentCap (w : source.bagRecent)), g')
  where
    pool = lookupBucket ws len
    listedWith c = Map.findWithDefault Set.empty c pool.bucketByLetter
    -- two Words differing only in case are the same Word (a list's Words
    -- carry a capital)
    shown = Set.fromList (map T.toLower carried)
    shownLetters = [ c | w <- carried, Just c <- [startLetter w] ]
    uses = Map.fromListWith (+) [ (c, 1 :: Int) | c <- shownLetters ]
    available = Map.keysSet pool.bucketByLetter `Set.difference` Map.keysSet uses
    repeatable = [ c | c <- shownLetters, Map.lookup c uses == Just 1 ]
    hasFreeWord c = any (`Set.notMember` shown) (Set.toList (listedWith c))
    -- At most 'recentCap', and at most the bucket size less one.
    guarded = Set.fromList (take (length (take recentCap (drop 1 pool.bucketWords))) bag.bagRecent)
    -- Puts a letter's free Words back into the bag.
    refill b (c, listed) =
      b { bagLetters = Map.insert c (held b c listed `Set.union` (listed `Set.difference` shown)) b.bagLetters }

-- | The i-th Word (from 0) of the letters' Words taken one letter after another.
wordAt :: Int -> [(Char, Set Text)] -> Maybe (Char, Text)
wordAt _ [] = Nothing
wordAt i ((c, ws) : more)
  | i < Set.size ws = Just (c, Set.elemAt i ws)
  | otherwise = wordAt (i - Set.size ws) more
