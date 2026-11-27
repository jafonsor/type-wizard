-- | Word selection (better-words spec section 2): the word list as per-length
-- buckets, and one shuffled bag per Tier. Pure: the shuffle runs on a splitmix
-- generator that the caller threads, so a fixed seed gives a fixed sequence.
--
-- A Word's start letter is its first letter. 'drawWord' picks a Word of the
-- Tier's length by the start letters of the Words on screen (of every Tier):
--
-- 1. /Available Letters/ (no Word on screen starts with them): the next Word in
--    the bag that starts with any of them. This picks letter and Word in one
--    step, so a letter with more Words comes up more often.
-- 2. Otherwise a letter is repeated: of the letters that start exactly one Word
--    on screen, the one of the closest Enemy, and the next Word in the bag with
--    that letter. A letter with no Word of this length off screen is skipped for
--    the next closest. This step is also taken when there are Available Letters
--    but none has a Word of this length.
-- 3. No letter starts more than two Words on screen. If no letter can be used,
--    the draw fails with 'Nothing' and the caller owes the spawn. Two equal
--    Words are never on screen.
--
-- Nothing but the Words on screen records which letters are in use, so a Word
-- that leaves the screen releases its letter by itself.
--
-- /The bag./ The Words passed over stay in the queue, in order. When the queue
-- holds no Word for the letters being tried but the Tier's list does, the whole
-- bucket is reshuffled. The reshuffle moves the 'recentCap' most recent draws
-- (at most the bucket size less one) to the back, so a Word is not drawn again
-- right away (best effort: a draw may still reach them when only they fit).
module Game.Words
  ( Words
  , mkWords
  , bucket
  , Bag (..)
  , emptyBag
  , drawWord
  , startLetter
  , shuffle
  , recentCap
  ) where

import Data.Containers.ListUtils (nubOrd)
import Data.Foldable (find)
import Data.IntMap.Strict (IntMap)
import Data.IntMap.Strict qualified as IntMap
import Data.List (mapAccumL, partition, sortOn)
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Set (Set)
import Data.Set qualified as Set
import Data.Text (Text)
import Data.Text qualified as T
import System.Random.SplitMix (SMGen, nextWord64)

-- | The word list, as buckets by length (the Tier).
newtype Words = Words (IntMap Bucket)
  deriving stock (Eq, Show)

-- | The Words of one length, in the list's order, and the same Words by start
-- letter. The second is built on the first draw that needs it and answers "has
-- this letter a Word off screen?" without walking the bucket, which a spawn that
-- cannot be made asks on every Tick.
data Bucket = Bucket
  { bucketWords :: [Text]
  , bucketByLetter :: Map Char [Text]
  }
  deriving stock (Eq, Show)

-- | Builds the buckets. Blank entries and repeated Words are dropped; order
-- inside a bucket is the list's order.
--
-- The list has some 24,000 Words and this runs in the browser, so nothing here
-- may be quadratic: repeats are found through a set, and each bucket is built
-- back to front (appending to its end would walk it once per Word).
mkWords :: [Text] -> Words
mkWords ws = Words (IntMap.map mkBucket byLength)
  where
    unique = nubOrd (filter (not . T.null) ws)
    byLength = IntMap.fromListWith (<>) [ (T.length w, [w]) | w <- reverse unique ]

mkBucket :: [Text] -> Bucket
mkBucket ws = Bucket ws (Map.fromListWith (<>) [ (c, [w]) | w <- reverse ws, Just c <- [startLetter w] ])

-- | The first letter of a Word ('Nothing' for an empty one).
startLetter :: Text -> Maybe Char
startLetter = fmap fst . T.uncons

lookupBucket :: Words -> Int -> Bucket
lookupBucket (Words m) n = IntMap.findWithDefault (mkBucket []) n m

-- | The Words of one length (empty when there are none).
bucket :: Words -> Int -> [Text]
bucket ws n = (lookupBucket ws n).bucketWords

-- | The Words still to draw, in order, and the latest draws (most recent first).
data Bag = Bag { bagQueue :: [Text], bagRecent :: [Text] }
  deriving stock (Eq, Show)

emptyBag :: Bag
emptyBag = Bag [] []

-- | How many recent draws a reshuffle keeps away from the front.
recentCap :: Int
recentCap = 10

-- | A shuffle that depends only on the generator: each item gets a random key
-- and the list is sorted by key.
shuffle :: SMGen -> [a] -> ([a], SMGen)
shuffle g xs = (map snd (sortOn fst keyed), g')
  where
    (g', keyed) = mapAccumL (\gen x -> let (k, gen') = nextWord64 gen in (gen', (k, x))) g xs

-- | Draws a Word of one length. Arguments: the word list, the length (the
-- Tier), the Words on screen with /the closest Enemy's first/ (a tie in the
-- distance: the earlier spawn first), that Tier's bag and the generator. The
-- generator moves only when the bag is reshuffled.
drawWord :: Words -> Int -> [Text] -> Bag -> SMGen -> Maybe (Text, Bag, SMGen)
drawWord ws len onScreen bag g = do
  -- The first step that has a Word in the Tier's list decides the letters; the
  -- bag only decides which of their Words comes next.
  letters <- find (any hasWordOffScreen) (available : map Set.singleton repeatable)
  case takeNext letters bag of
    Just (w, bag') -> Just (w, bag', g)
    Nothing ->
      let (full, g') = refill pool.bucketWords bag g
      in (\(w, bag') -> (w, bag', g')) <$> takeNext letters full
  where
    pool = lookupBucket ws len
    shown = Set.fromList onScreen
    shownLetters = [ c | w <- onScreen, Just c <- [startLetter w] ]
    uses = Map.fromListWith (+) [ (c, 1 :: Int) | c <- shownLetters ]
    available = Map.keysSet pool.bucketByLetter `Set.difference` Map.keysSet uses
    repeatable = [ c | c <- shownLetters, Map.lookup c uses == Just 1 ]
    hasWordOffScreen c = any (`Set.notMember` shown) (Map.findWithDefault [] c pool.bucketByLetter)
    -- The first Word of the queue with one of the letters, off screen.
    takeNext :: Set Char -> Bag -> Maybe (Text, Bag)
    takeNext letters b = case break fits b.bagQueue of
      (passed, w : rest) -> Just (w, Bag (passed <> rest) (take recentCap (w : b.bagRecent)))
      (_, []) -> Nothing
      where
        fits w = any (`Set.member` letters) (startLetter w) && w `Set.notMember` shown

-- | A new shuffled bag of the whole bucket, the recent draws at the back.
refill :: [Text] -> Bag -> SMGen -> (Bag, SMGen)
refill pool bag g = (Bag (fresh <> recent) bag.bagRecent, g')
  where
    (shuffled, g') = shuffle g pool
    guarded = take (min recentCap (length pool - 1)) bag.bagRecent
    (recent, fresh) = partition (`elem` guarded) shuffled
