module WordsTests (wordsTests) where

import Control.Exception (evaluate)
import Control.Monad (forM_)
import Data.List (nub, permutations, sort, unfoldr)
import Data.Maybe (isNothing)
import Data.Map.Strict qualified as Map
import Data.Set qualified as Set
import Data.Text qualified as T
import Data.Text (Text)
import System.Random.SplitMix (SMGen, mkSMGen, nextInteger)
import Test.HUnit

import Game.Words

-- | Draws n Words of one length in a row with nothing on screen (each Word is
-- "gone" at once).
drawN :: Int -> [Text] -> Bag -> SMGen -> [Text]
drawN n pool bag0 g0 = take n (unfoldr go (bag0, g0))
  where
    ws = mkWords pool
    go (bag, g) = case drawWord ws 3 [] bag g of
      Nothing -> Nothing
      Just (w, bag', g') -> Just (w, (bag', g'))

-- | A bag of a list's three-letter Words that holds just these, after these
-- draws (the most recent first).
bagOf :: [Text] -> [Text] -> [Text] -> Bag
bagOf pool inside recent = Bag
  (Map.fromList [ (c, Set.fromList [ w | w <- inside, T.head w == c ]) | c <- nub (map T.head pool) ])
  recent

-- | The three-letter Words left in a bag, sorted.
contents :: [Text] -> Bag -> [Text]
contents pool = Set.toAscList . bagWords (mkWords pool) 3

-- | One draw of a three-letter Word with a seed: the Word and the bag after it.
drawSeeded :: Int -> [Text] -> [Text] -> Bag -> Maybe (Text, Bag)
drawSeeded seed pool onScreen bag =
  fmap (\(w, bag', _) -> (w, bag')) (drawWord (mkWords pool) 3 onScreen bag (mkSMGen (fromIntegral seed)))

-- | The Words drawn over many seeds from one list, screen and bag, one for each
-- seed that drew.
picks :: Int -> [Text] -> [Text] -> Bag -> [Text]
picks n pool onScreen bag = [ w | seed <- [1 .. n], Just (w, _) <- [drawSeeded seed pool onScreen bag] ]

-- | Every Word such a draw can give.
outcomes :: [Text] -> [Text] -> Bag -> [Text]
outcomes pool onScreen bag = sort (nub (picks 200 pool onScreen bag))

times :: Text -> [Text] -> Int
times w = length . filter (== w)

assertBetween :: String -> Int -> Int -> Int -> Assertion
assertBetween what lo hi n =
  assertBool (what <> ": " <> show n <> ", expected " <> show lo <> " to " <> show hi) (n >= lo && n <= hi)

seeds :: [Int]
seeds = [1 .. 40]

-- | Three Words for each of the letters a, b and c.
abc :: [Text]
abc = ["ant", "apt", "arm", "bat", "bee", "bud", "cat", "cow", "cub"]

pool4 :: [Text]
pool4 = ["ant", "bee", "cat", "dog"]

pool30 :: [Text]
pool30 = [ T.pack ('w' : show n) | n <- enumFromTo 10 39 :: [Int] ]

-- | One, two, three and five Words for the letters a to d.
uneven :: [Text]
uneven = ["ant", "bat", "bee", "cat", "cow", "cub", "dam", "den", "dig", "dog", "dry"]

-- | Ten Words for each of the letters a to j.
hundred :: [Text]
hundred = [ T.pack [c, 'o', d] | c <- ['a' .. 'j'], d <- ['a' .. 'j'] ]

wordsTests :: Test
wordsTests = TestLabel "words" $ TestList
  [ "mkWords makes buckets by length, drops blanks and repeats" ~: do
      let ws = mkWords ["cat", "", "dog", "cat", "frog"]
      bucket ws 3 @?= ["cat", "dog"]
      bucket ws 4 @?= ["frog"]
      bucket ws 5 @?= []

  , "buildSteps is one step to group by length and one per length, and forcing them changes no draw" ~: do
      let ws = mkWords ["cat", "", "dog", "frog", "bear", "hippo"]
      length (buildSteps ws) @?= 1 + 3
      length (buildSteps (mkWords [])) @?= 1
      let drawn w = fmap (\(x, _, _) -> x) (drawWord w 3 [] fullBag (mkSMGen 7))
      forced <- evaluate (foldr seq ws (buildSteps ws))
      drawn forced @?= drawn (mkWords ["cat", "", "dog", "frog", "bear", "hippo"])
      forced @?= ws

  , "mkWords keeps the list's order inside a bucket, the first of repeats counting" ~: do
      let ws = mkWords ["dog", "wolf", "cat", "", "bear", "dog", "ant", "wolf", "cat"]
      bucket ws 3 @?= ["dog", "cat", "ant"]
      bucket ws 4 @?= ["wolf", "bear"]

  , "a bag before any draw holds every Word of its length" ~: do
      contents (abc <> ["door"]) fullBag @?= sort abc
      Set.toAscList (bagWords (mkWords (abc <> ["door"])) 4 fullBag) @?= ["door"]

  , "with nothing on screen every Word is drawn once before any repeats, round after round" ~:
      sequence_
        [ sort block @?= sort pool
        | pool <- [pool4, abc, uneven, pool30]
        , seed <- [1 .. 20]
        , let n = length pool
        , block <- chunks n (drawN (4 * n) pool fullBag (mkSMGen seed)) ]

  , "no Word comes back within recentCap draws (30 Words, any seed)" ~:
      sequence_
        [ assertBool ("repeat within the last " <> show recentCap <> " draws at " <> show i <> " seed " <> show seed) (w `notElem` take recentCap (drop (i - recentCap) ds))
        | seed <- [1 .. 20]
        , let ds = drawN 150 pool30 fullBag (mkSMGen seed)
        , (i, w) <- zip [0 ..] ds, i >= recentCap ]

  , "with 4 Words, the first draw after all are drawn is none of the last 3" ~:
      sequence_
        [ assertBool ("repeats one of the last 3, at " <> show i <> " seed " <> show seed) (w `notElem` take 3 (drop (i - 3) ds))
        | seed <- [1 .. 30]
        , let ds = drawN 40 pool4 fullBag (mkSMGen seed)
        , (i, w) <- zip [0 ..] ds, i >= 4, i `mod` 4 == 0 ]

  , "a one-Word bucket repeats instead of failing" ~:
      drawN 3 ["one"] fullBag (mkSMGen 3) @?= ["one", "one", "one"]

  , "an empty bucket draws nothing" ~:
      assertBool "Nothing" (null (drawN 1 [] fullBag (mkSMGen 3)))

  , "a length with no Words draws nothing" ~:
      assertBool "Nothing" (isNothing (drawWord (mkWords abc) 4 [] fullBag (mkSMGen 3)))

  , "draws are deterministic for a seed" ~: do
      drawN 30 abc fullBag (mkSMGen 9) @?= drawN 30 abc fullBag (mkSMGen 9)
      assertBool "another seed, another sequence" (drawN 30 abc fullBag (mkSMGen 9) /= drawN 30 abc fullBag (mkSMGen 10))

  , availableTests, repeatTests, limitTests, bagTests, recentTests
  ]

chunks :: Int -> [a] -> [[a]]
chunks n = takeWhile (not . null) . map (take n) . iterate (drop n)

availableTests :: Test
availableTests = TestLabel "Available Letters" $ TestList
  [ "any of the bag's Words with an Available Letter may be drawn, and no other" ~: do
      outcomes abc ["ant"] (bagOf abc ["apt", "cat", "bee", "bat"] []) @?= ["bat", "bee", "cat"]
      outcomes abc [] (bagOf abc ["cub", "ant", "bee"] []) @?= ["ant", "bee", "cub"]

  , "the Word drawn leaves the bag and every other stays" ~:
      forM_ seeds \seed ->
        case drawSeeded seed abc ["ant"] (bagOf abc ["apt", "cat", "bee", "bat"] []) of
          Just (w, bag) -> sort (w : contents abc bag) @?= ["apt", "bat", "bee", "cat"]
          Nothing -> assertFailure "should draw"

  , "each fitting Word has the same chance, so a letter with more Words comes up more often" ~: do
      let pool = [ T.pack ['a', 'a', c] | c <- "abcdefghi" ] <> ["bee"]
          drawn = picks 2000 pool [] fullBag
      -- 200 each of 2000; a pick by letter would give "bee" about 1000
      forM_ pool \w -> assertBetween (T.unpack w) 140 260 (times w drawn)

  , "the chance counts the bag's Words, not the list's" ~: do
      let pool = [ T.pack ['a', 'a', c] | c <- "abcdefghi" ] <> ["bat", "bee", "bud"]
          drawn = picks 2000 pool [] (bagOf pool ["aaa", "bat", "bee", "bud"] [])
      forM_ ["aaa", "bat", "bee", "bud"] \w -> assertBetween (T.unpack w) 420 580 (times w drawn)

  , "a letter passed over while used comes back no more often than its share once free" ~: do
      -- "axle" holds a for 20 draws; the bag then has 80 Words, 10 of them with a
      let ws = mkWords hundred
          afterHeld seed = go (20 :: Int) fullBag (mkSMGen seed)
          go 0 bag g = drawWord ws 3 [] bag g
          go n bag g = drawWord ws 3 ["axle"] bag g >>= \(_, bag', g') -> go (n - 1) bag' g'
          firsts = [ T.head w | seed <- [1 .. 1000], Just (w, _, _) <- [afterHeld seed] ]
      length firsts @?= 1000
      assertBetween "a-Words drawn of 1000 (its share is 125)" 80 175 (length (filter (== 'a') firsts))

  , "a Word of another length on screen takes its letter too" ~:
      outcomes abc ["bear"] (bagOf abc ["bat", "bee", "cat"] []) @?= ["cat"]
  ]

repeatTests :: Test
repeatTests = TestLabel "repeating a letter" $ TestList
  [ "with no Available Letter, the letter of the closest Enemy is repeated (any order of the three)" ~: do
      let expected = [('a', ["apt", "arm"]), ('b', ["bat", "bud"]), ('c', ["cow", "cub"])]
      forM_ (permutations ["ant", "bee", "cat"]) \onScreen ->
        case onScreen of
          closest : _ -> Just (outcomes abc onScreen fullBag) @?= lookup (T.head closest) expected
          [] -> assertFailure "three Words"

  , "a letter already repeated is passed by, wherever its two Words are" ~: do
      outcomes abc ["cat", "cow", "bee", "ant"] fullBag @?= ["bat", "bud"]
      outcomes abc ["cat", "bee", "cow", "ant"] fullBag @?= ["bat", "bud"]
      outcomes abc ["cat", "ant", "bee", "cow"] fullBag @?= ["apt", "arm"]

  , "a letter whose only Word of this length is on screen is skipped for the next closest" ~:
      outcomes ["ant", "apt", "bat", "bee", "cat"] ["cat", "bee", "ant"] fullBag @?= ["bat"]

  , "a letter with no Word of this length at all is skipped for the next closest" ~:
      outcomes abc ["door", "bee", "ant", "cat"] fullBag @?= ["bat", "bud"]

  , "Available Letters without a Word of this length lead to the repeat" ~:
      -- d to z are available but the list has no such Word
      outcomes abc ["bee", "ant", "cat"] fullBag @?= ["bat", "bud"]

  , "Words of every length count towards a letter's two" ~: do
      outcomes abc ["bear", "bush", "cart", "ant"] fullBag @?= ["cat", "cow", "cub"]
      outcomes abc ["cart", "ant", "bee"] fullBag @?= ["cat", "cow", "cub"]

  , "a Word on screen is never drawn again while it is there" ~:
      outcomes abc ["ant", "bee", "cat"] fullBag @?= ["apt", "arm"]
  ]

limitTests :: Test
limitTests = TestLabel "the limit" $ TestList
  [ "no letter starts more than two Words: nothing is drawn, though Words are left" ~: do
      let full = ["ant", "apt", "bat", "bee", "cat", "cow"]
      forM_ [fullBag, bagOf abc [] [], bagOf abc ["arm", "bud", "cub"] []] \bag ->
        outcomes abc full bag @?= []

  , "two Words of any length use a letter up" ~:
      outcomes abc ["ants", "apple", "bat", "bee", "cat", "cow"] fullBag @?= []

  , "when every Word of the length is on screen the draw fails" ~:
      outcomes ["ant", "bee"] ["ant", "bee"] fullBag @?= []

  , "letters used once whose Words of the length are all on screen leave nothing to draw" ~:
      outcomes ["ant", "bee"] ["ant", "bee"] (bagOf ["ant", "bee"] [] []) @?= []

  , "one letter left to repeat is enough" ~:
      outcomes abc ["ant", "apt", "bat", "bee", "cat"] fullBag @?= ["cow", "cub"]
  ]

bagTests :: Test
bagTests = TestLabel "the bag" $ TestList
  [ "a bag with a Word that fits is drawn from as it is" ~:
      forM_ seeds \seed ->
        fmap (\(w, bag) -> (w, contents abc bag)) (drawSeeded seed abc ["ant"] (bagOf abc ["apt", "cat"] []))
          @?= Just ("cat", ["apt"])

  , "with no Word that fits, the Words of every letter tried go back, and no other's" ~:
      forM_ seeds \seed ->
        -- b is used twice; a and c are available and the bag has none of theirs
        case drawSeeded seed abc ["bat", "bee"] (bagOf abc ["bud"] []) of
          Just (w, bag) -> do
            assertBool ("an Available Letter: " <> T.unpack w) (T.head w /= 'b')
            sort (w : contents abc bag) @?= ["ant", "apt", "arm", "bud", "cat", "cow", "cub"]
          Nothing -> assertFailure "should draw"

  , "in the repeat step only the letter tried goes back, without its Word on screen" ~:
      forM_ seeds \seed ->
        case drawSeeded seed abc ["ant", "bee", "cat"] (bagOf abc ["bud", "cow"] []) of
          Just (w, bag) -> do
            assertBool ("a Word of a: " <> T.unpack w) (w `elem` ["apt", "arm"])
            sort (w : contents abc bag) @?= ["apt", "arm", "bud", "cow"]
          Nothing -> assertFailure "should draw"

  , "the list, not the bag, decides the step: no Available Letter's Word in the bag means a refill, not a repeat" ~:
      forM_ seeds \seed ->
        fmap (\(w, bag) -> (w, contents ["ant", "apt", "bee"] bag))
             (drawSeeded seed ["ant", "apt", "bee"] ["ant"] (bagOf ["ant", "apt", "bee"] ["apt"] []))
          @?= Just ("bee", ["apt"])

  , "no Word of the closest letter in the bag means a refill, not the next closest letter" ~: do
      let pool = ["ant", "apt", "bat", "bee"]
      forM_ seeds \seed ->
        fmap (\(w, bag) -> (w, contents pool bag)) (drawSeeded seed pool ["ant", "bee"] (bagOf pool ["bat"] []))
          @?= Just ("apt", ["bat"])

  , "a skipped letter is not refilled" ~: do
      let pool = ["ant", "apt", "bat", "bee", "cat"]
      fmap (\(w, bag) -> (w, contents pool bag)) (drawSeeded 1 pool ["cat", "ant", "bee"] (bagOf pool ["apt"] []))
        @?= Just ("apt", [])

  , "a refill leaves each Word in the bag once, under its own letter" ~:
      sequence_
        [ do
            assertBool "own letter" (and [ T.head w == c | (c, inside) <- Map.toList bag.bagLetters, w <- Set.toList inside ])
            sum (map Set.size (Map.elems bag.bagLetters)) @?= length (nub (concatMap Set.toList (Map.elems bag.bagLetters)))
        | seed <- [1 .. 10], (_, _, _, bag) <- play seed ]

  , "Words go back only for a letter with none left that fits, never one on screen" ~:
      sequence_
        [ do
            let before' = contents uneven before
                new = [ w | w <- contents uneven bag, w `notElem` before' ]
                back = new <> [ drawn | drawn `notElem` before' ]
            forM_ back \w -> do
              assertBool ("seed " <> show seed <> ": " <> T.unpack w <> " went back while on screen") (w `notElem` onScreen)
              assertEqual ("seed " <> show seed <> ": " <> T.unpack w <> " went back while the bag had a Word of its letter that fits")
                [] [ v | v <- before', T.head v == T.head w, v `notElem` onScreen ]
            assertBool "the drawn Word is gone" (drawn `notElem` contents uneven bag)
            assertBool "nothing else leaves" (all (`elem` (drawn : contents uneven bag)) before')
        | seed <- [1 .. 30], (before, onScreen, drawn, bag) <- play seed ]

  , "each letter's Words are all drawn before one of them returns, whatever else is held back" ~:
      sequence_
        [ do
            let drawn = lettersHeld seed
            forM_ "abcd" \c -> do
              let own = [ w | w <- uneven, T.head w == c ]
                  mine = filter ((== c) . T.head) drawn
                  whole = [ block | block <- chunks (length own) mine, length block == length own ]
              assertBool ("seed " <> show seed <> ": " <> [c] <> " drawn often enough") (length whole >= 3)
              forM_ whole \block -> sort block @?= own
        | seed <- [1 .. 30] ]
  ]

-- | 300 draws from 'uneven' with a random screen of its Words, no letter on it
-- more than twice: each draw's bag before, the screen, the Word and the bag
-- after.
play :: Int -> [(Bag, [Text], Text, Bag)]
play seed = go (300 :: Int) [] fullBag (mkSMGen (fromIntegral seed))
  where
    ws = mkWords uneven
    go 0 _ _ _ = []
    go n screen bag g =
      let (i, g1) = nextInteger 0 (toInteger (length screen)) g
          -- a Kill before most draws, of any Enemy
          kept = [ w | (j, w) <- zip [0 ..] screen, j /= i ]
      in case drawWord ws 3 kept bag g1 of
           Nothing -> go (n - 1) (drop 1 kept) bag g1
           Just (w, bag', g2) -> (bag, kept, w, bag') : go (n - 1) (kept <> [w]) bag' g2

-- | 400 Words drawn from 'uneven' while random letters are held by four-letter
-- Words on screen (each drawn Word is "gone" at once).
lettersHeld :: Int -> [Text]
lettersHeld seed = go (400 :: Int) fullBag (mkSMGen (fromIntegral seed))
  where
    ws = mkWords uneven
    go 0 _ _ = []
    go n bag g =
      let (mask, g1) = nextInteger 0 14 g -- never all four
          held = concat [ [T.pack (c : "aaa"), T.pack (c : "bbb")] | (k, c) <- zip [0 :: Int ..] "abcd", odd (mask `div` (2 ^ k)) ]
      in case drawWord ws 3 held bag g1 of
           Nothing -> go (n - 1) bag g1
           Just (w, bag', g2) -> w : go (n - 1) bag' g2

recentTests :: Test
recentTests = TestLabel "the latest draws" $ TestList
  [ "are left out while another Word fits" ~:
      outcomes pool4 [] (bagOf pool4 pool4 ["bee", "cat"]) @?= ["ant", "dog"]

  , "are left out whatever their letter" ~:
      outcomes pool4 ["ant"] (bagOf pool4 ["bee", "cat"] ["bee"]) @?= ["cat"]

  , "are drawn when only they fit, any of them" ~: do
      outcomes pool4 [] (bagOf pool4 ["bee", "cat"] ["cat", "bee"]) @?= ["bee", "cat"]
      outcomes pool4 ["ant", "cat"] (bagOf pool4 ["bee"] ["bee"]) @?= ["bee"]

  , "do not make the bag refill while it holds them" ~:
      fmap (\(w, bag) -> (w, contents pool4 bag)) (drawSeeded 1 pool4 [] (bagOf pool4 ["bee"] ["bee"]))
        @?= Just ("bee", [])

  , "are the ten latest and no more" ~: do
      let eleven = take 11 pool30
      outcomes pool30 [] (bagOf pool30 eleven eleven) @?= drop 10 eleven

  , "are at most the length's Word count less one" ~: do
      outcomes ["ant", "bee"] [] (bagOf ["ant", "bee"] ["ant", "bee"] ["bee", "ant"]) @?= ["ant"]
      outcomes ["ant"] [] (bagOf ["ant"] ["ant"] ["ant"]) @?= ["ant"]

  , "are kept in the bag, the newest first, ten at most" ~: do
      let ten = take 10 pool30
      fmap (\(w, bag) -> bag.bagRecent == w : take 9 ten) (drawSeeded 1 pool30 [] (Bag Map.empty ten)) @?= Just True
  ]
