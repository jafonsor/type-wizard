module WordsTests (wordsTests) where

import Control.Monad (forM_)
import Data.List (permutations, sort, unfoldr)
import Data.Maybe (isNothing)
import Data.Text qualified as T
import Data.Text (Text)
import System.Random.SplitMix (SMGen, mkSMGen, unseedSMGen)
import Test.HUnit

import Game.Words

-- | Draws n Words of one length in a row with nothing on screen (each Word is
-- "gone" at once).
drawN :: Int -> [Text] -> Bag -> SMGen -> [Text]
drawN n pool bag0 g0 = take n (unfoldr go (bag0, g0))
  where
    go (bag, g) = case drawWord (mkWords pool) 3 [] bag g of
      Nothing -> Nothing
      Just (w, bag', g') -> Just (w, (bag', g'))

-- | One draw of a three-letter Word: the list, the Words on screen (closest
-- Enemy first) and the bag's queue. Gives the Word, the queue left and whether
-- the bag was reshuffled (the generator moved).
draw :: [Text] -> [Text] -> [Text] -> Maybe (Text, [Text], Bool)
draw = drawSeeded 1

drawSeeded :: Int -> [Text] -> [Text] -> [Text] -> Maybe (Text, [Text], Bool)
drawSeeded seed pool onScreen queue =
  fmap (\(w, bag, g') -> (w, bag.bagQueue, unseedSMGen g' /= unseedSMGen g))
       (drawWord (mkWords pool) 3 onScreen (Bag queue []) g)
  where g = mkSMGen (fromIntegral seed)

seeds :: [Int]
seeds = [1 .. 40]

-- | Three Words for each of the letters a, b and c.
abc :: [Text]
abc = ["ant", "apt", "arm", "bat", "bee", "bud", "cat", "cow", "cub"]

pool4 :: [Text]
pool4 = ["ant", "bee", "cat", "dog"]

pool30 :: [Text]
pool30 = [ T.pack ('w' : show n) | n <- enumFromTo 10 39 :: [Int] ]

wordsTests :: Test
wordsTests = TestLabel "words" $ TestList
  [ "mkWords makes buckets by length, drops blanks and repeats" ~: do
      let ws = mkWords ["cat", "", "dog", "cat", "frog"]
      bucket ws 3 @?= ["cat", "dog"]
      bucket ws 4 @?= ["frog"]
      bucket ws 5 @?= []

  , "mkWords keeps the list's order inside a bucket, the first of repeats counting" ~: do
      let ws = mkWords ["dog", "wolf", "cat", "", "bear", "dog", "ant", "wolf", "cat"]
      bucket ws 3 @?= ["dog", "cat", "ant"]
      bucket ws 4 @?= ["wolf", "bear"]

  , "shuffle is a permutation and depends only on the generator" ~: do
      let xs = [1 .. 20 :: Int]
          (a, _) = shuffle (mkSMGen 7) xs
          (b, _) = shuffle (mkSMGen 7) xs
          (c, _) = shuffle (mkSMGen 8) xs
      sort a @?= xs
      a @?= b
      assertBool "another seed shuffles differently" (a /= c)

  , "one bag yields every Word exactly once before any repeats" ~: do
      let ds = drawN 4 pool4 emptyBag (mkSMGen 1)
      sort ds @?= pool4

  , "an empty bag reshuffles and keeps going" ~: do
      let ds = drawN 12 pool4 emptyBag (mkSMGen 2)
      length ds @?= 12
      -- three full bags, each a permutation
      mapM_ (\i -> sort (take 4 (drop (4 * i) ds)) @?= pool4) [0, 1, 2]

  , "the reshuffle keeps the recent draws away from the front of the new bag (n = 4)" ~:
      sequence_
        [ assertBool ("first draw of a new bag repeats one of the last 3, at " <> show i <> " seed " <> show seed) (w `notElem` take 3 (drop (i - 3) ds))
        | seed <- [1 .. 30]
        , let ds = drawN 40 pool4 emptyBag (mkSMGen seed)
        , (i, w) <- zip [0 ..] ds, i >= 4, i `mod` 4 == 0 ]

  , "no Word comes back within recentCap draws (30 Words, any seed)" ~:
      sequence_
        [ assertBool ("repeat within the last " <> show recentCap <> " draws at " <> show i <> " seed " <> show seed) (w `notElem` take recentCap (drop (i - recentCap) ds))
        | seed <- [1 .. 20]
        , let ds = drawN 150 pool30 emptyBag (mkSMGen seed)
        , (i, w) <- zip [0 ..] ds, i >= recentCap ]

  , "a one-Word bucket repeats instead of failing" ~:
      drawN 3 ["one"] emptyBag (mkSMGen 3) @?= ["one", "one", "one"]

  , "an empty bucket draws nothing" ~:
      assertBool "Nothing" (null (drawN 1 [] emptyBag (mkSMGen 3)))

  , "a length with no Words draws nothing" ~:
      assertBool "Nothing" (isNothing (drawWord (mkWords abc) 4 [] emptyBag (mkSMGen 3)))

  , "draws are deterministic for a seed" ~: do
      drawN 30 abc emptyBag (mkSMGen 9) @?= drawN 30 abc emptyBag (mkSMGen 9)
      assertBool "another seed, another sequence" (drawN 30 abc emptyBag (mkSMGen 9) /= drawN 30 abc emptyBag (mkSMGen 10))

  , availableTests, repeatTests, limitTests, bagTests
  ]

availableTests :: Test
availableTests = TestLabel "Available Letters" $ TestList
  [ "the Word drawn is the next in the bag with an Available Letter, whichever letter that is" ~: do
      draw abc ["ant"] ["apt", "cat", "bee", "bat"] @?= Just ("cat", ["apt", "bee", "bat"], False)
      draw abc ["ant"] ["apt", "bee", "cat", "bat"] @?= Just ("bee", ["apt", "cat", "bat"], False)
      draw abc ["cow"] ["cat", "bee", "apt"] @?= Just ("bee", ["cat", "apt"], False)

  , "the Words passed over stay in the bag, in order" ~:
      draw abc ["ant"] ["apt", "arm", "cat", "ant", "bee"]
        @?= Just ("cat", ["apt", "arm", "ant", "bee"], False)

  , "with nothing on screen the first Word of the bag is drawn" ~:
      draw abc [] ["cub", "ant", "bee"] @?= Just ("cub", ["ant", "bee"], False)

  , "a letter with more Words comes up more often (the pick is by Word, not by letter)" ~: do
      let pool = [ T.pack ['a', 'a', c] | c <- "abcdefghi" ] <> ["bee"]
          firsts = [ w | seed <- [1 .. 400], w <- drawN 1 pool emptyBag (mkSMGen seed) ]
          share = length (filter (T.isPrefixOf "a") firsts)
      -- 9 Words of 10 start with a (360 of 400); a pick by letter would give about 200
      assertBool ("a-Words drawn " <> show share <> " times of 400") (share > 320 && share < 390)

  , "a Word of another length on screen takes its letter too" ~:
      draw abc ["bear"] ["bat", "bee", "cat"] @?= Just ("cat", ["bat", "bee"], False)
  ]

repeatTests :: Test
repeatTests = TestLabel "repeating a letter" $ TestList
  [ "with no Available Letter, the letter of the closest Enemy is repeated (any order of the three)" ~: do
      let queue = ["apt", "bat", "cow", "arm", "bud", "cub"]
          expected = [('a', "apt"), ('b', "bat"), ('c', "cow")]
      forM_ (permutations ["ant", "bee", "cat"]) \onScreen ->
        case onScreen of
          closest : _ -> fmap (\(w, _, reshuffled) -> (Just w, reshuffled)) (draw abc onScreen queue)
            @?= Just (lookup (T.head closest) expected, False)
          [] -> assertFailure "three Words"

  , "a letter already repeated is passed by, wherever its two Words are" ~: do
      let queue = ["cub", "apt", "bat"]
      draw abc ["cat", "cow", "bee", "ant"] queue @?= Just ("bat", ["cub", "apt"], False)
      draw abc ["cat", "bee", "cow", "ant"] queue @?= Just ("bat", ["cub", "apt"], False)
      draw abc ["cat", "ant", "bee", "cow"] queue @?= Just ("apt", ["cub", "bat"], False)

  , "a letter whose only Word of this length is on screen is skipped for the next closest" ~: do
      let pool = ["ant", "apt", "bat", "bee", "cat"]
      -- b is the second closest; a, the third, has a Word first in the bag
      draw pool ["cat", "bee", "ant"] ["apt", "bat"] @?= Just ("bat", ["apt"], False)

  , "a letter with no Word of this length at all is skipped for the next closest" ~:
      draw abc ["door", "bee", "ant", "cat"] ["apt", "bat", "cow"] @?= Just ("bat", ["apt", "cow"], False)

  , "Available Letters without a Word of this length lead to the repeat, with no reshuffle" ~:
      -- d to z are available but the list has no such Word
      draw abc ["bee", "ant", "cat"] ["apt", "bat"] @?= Just ("bat", ["apt"], False)

  , "Words of every length count towards a letter's two" ~: do
      draw abc ["bear", "bush", "cart", "ant"] ["bat", "apt", "cow"] @?= Just ("cow", ["bat", "apt"], False)
      draw abc ["cart", "ant", "bee"] ["apt", "bat", "cow"] @?= Just ("cow", ["apt", "bat"], False)

  , "a Word on screen is never drawn again while it is there" ~: do
      draw abc ["ant", "bee", "cat"] ["ant", "apt"] @?= Just ("apt", ["ant"], False)
      forM_ seeds \seed ->
        fmap (\(w, _, _) -> w `elem` ["apt", "arm"]) (drawSeeded seed abc ["ant", "bee", "cat"] []) @?= Just True
  ]

limitTests :: Test
limitTests = TestLabel "the limit" $ TestList
  [ "no letter starts more than two Words: nothing is drawn, though Words are left" ~: do
      let full = ["ant", "apt", "bat", "bee", "cat", "cow"]
      forM_ [[], ["arm", "bud", "cub"], abc] \queue -> draw abc full queue @?= Nothing

  , "two Words of any length use a letter up" ~:
      draw abc ["ants", "apple", "bat", "bee", "cat", "cow"] abc @?= Nothing

  , "when every Word of the length is on screen the draw fails" ~:
      draw ["ant", "bee"] ["ant", "bee"] ["ant", "bee"] @?= Nothing

  , "letters used once whose Words of the length are all on screen leave nothing to draw" ~:
      draw ["ant", "bee"] ["ant", "bee"] [] @?= Nothing

  , "one letter left to repeat is enough" ~:
      fmap (\(w, _, _) -> w) (draw abc ["ant", "apt", "bat", "bee", "cat"] ["arm", "bud", "cub"]) @?= Just "cub"
  ]

bagTests :: Test
bagTests = TestLabel "the bag" $ TestList
  [ "a queue with no eligible Word is reshuffled from the whole list when the list has one" ~:
      forM_ seeds \seed ->
        case drawSeeded seed ["ant", "ape", "bee", "cat"] ["ape"] ["ant"] of
          Just (w, queue, reshuffled) -> do
            assertBool ("an Available Letter: " <> T.unpack w) (w `elem` ["bee", "cat"])
            sort (w : queue) @?= ["ant", "ape", "bee", "cat"]
            reshuffled @?= True
          Nothing -> assertFailure "should draw"

  , "the list, not the queue, decides the step: no Available Letter's Word in the queue means a reshuffle, not a repeat" ~:
      forM_ seeds \seed ->
        fmap (\(w, _, reshuffled) -> (w, reshuffled)) (drawSeeded seed ["ant", "apt", "bee"] ["ant"] ["apt"])
          @?= Just ("bee", True)

  , "no Word of the closest letter in the queue means a reshuffle, not the next closest letter" ~:
      forM_ seeds \seed ->
        fmap (\(w, _, reshuffled) -> (w, reshuffled)) (drawSeeded seed ["ant", "apt", "bee", "bat"] ["ant", "bee"] ["bat"])
          @?= Just ("apt", True)

  , "a skipped letter does not cause a reshuffle" ~:
      draw ["ant", "apt", "bee", "bat", "cat"] ["cat", "ant", "bee"] ["apt"] @?= Just ("apt", [], False)

  , "the reshuffle moves the recent draws to the back" ~:
      forM_ seeds \seed ->
        case drawWord (mkWords pool4) 3 [] (Bag [] ["bee", "cat"]) (mkSMGen (fromIntegral seed)) of
          Just (w, bag, _) -> do
            assertBool "not a recent one" (w `elem` ["ant", "dog"])
            sort (drop 1 bag.bagQueue) @?= ["bee", "cat"]
            bag.bagRecent @?= [w, "bee", "cat"]
          Nothing -> assertFailure "should draw"

  , "a recent draw is still taken when only it fits (the guard is best effort)" ~:
      fmap (\(w, _, _) -> w) (drawWord (mkWords ["ant", "bee"]) 3 ["ant"] (Bag [] ["bee"]) (mkSMGen 4)) @?= Just "bee"

  , "an exhausted bag whose rest is on screen reshuffles to find a free Word" ~:
      case draw pool4 ["ant"] ["ant"] of
        Just (w, _, _) -> assertBool "not the one on screen" (w /= "ant")
        Nothing -> assertFailure "should draw"
  ]
