-- | The game clock (ticket 38): game time is real time times a speed, a long
-- frame is cut into Ticks of at most 1/30 s, and a Round plays out the same at
-- any speed.
module ClockTests (clockTests) where

import Data.Text (pack)
import Test.HUnit

import Game.Clock
import Game.Save (emptySave)
import Game.State
import StateTests (killClosest, testWords, tinyCfg)

near :: String -> Double -> Double -> Assertion
near what want got = assertBool (what <> ": wanted " <> show want <> ", got " <> show got) (abs (want - got) < 1e-9)

-- | The Ticks of the frames at these real times from a clock at this speed.
frames :: Double -> [Double] -> [[Double]]
frames speed = go (newClock speed)
  where
    go _ [] = []
    go c (t : ts) = let (xs, c') = advance t c in xs : go c' ts

-- | The Ticks of the frames after the first (which only anchors the clock).
after :: Double -> [Double] -> [Double]
after speed = concat . drop 1 . frames speed

lastOf :: [Double] -> Double
lastOf = foldl' (\_ x -> x) 0

clockTests :: Test
clockTests = TestLabel "clock" $ TestList
  [ "the first frame is one Tick at its real time" ~:
      fst (advance 5 (newClock 7)) @?= [5]

  , "game time is real time times the speed" ~: do
      -- at speed 3 a real 0.01 s is a game 0.03 s: one slice
      let t = lastOf (after 3 [10, 10.01])
      near "game time" 10.03 t

  , "the scale is applied once (a real second at speed 2 is two game seconds)" ~: do
      let ts = concat (frames 2 [10, 10.5, 11])
      near "last Tick" 12 (last ts)

  , "speed below 1 slows the game" ~: do
      let t = lastOf (after 0.5 [10, 10.02])
      near "game time" 10.01 t

  , "a speed outside (0, 100] or not a number is 1" ~: do
      mapM_ (\s -> validSpeed s @?= 1) [0, -3, 100.5, 1 / 0, 0 / 0, -1 / 0]
      validSpeed 100 @?= 100
      validSpeed 0.25 @?= 0.25
      clockSpeed (newClock 0) @?= 1
      clockSpeed (setSpeed (-2) (newClock 5)) @?= 1

  , "the start speed comes from ?speed= in the query string" ~: do
      speedFromSearch (pack "?hook&speed=20") @?= 20
      speedFromSearch (pack "?speed=0.5") @?= 0.5
      speedFromSearch (pack "?hook") @?= 1
      speedFromSearch (pack "?speed=abc") @?= 1
      speedFromSearch (pack "?speed=0") @?= 1
      speedFromSearch (pack "?speed=500") @?= 1
      speedFromSearch (pack "?speed=NaN") @?= 1

  , "the deployed build (no Settings page) ignores ?speed=, the local build reads it" ~: do
      speedFor False (pack "?hook&speed=20") @?= 1
      speedFor True (pack "?hook&speed=20") @?= 20

  , "changing the speed does not jump the clock" ~: do
      let c0 = snd (advance 10 (newClock 1))
          (a, c1) = advance 10.01 c0
          (b, _) = advance 10.02 (setSpeed 50 c1)
      near "before" 10.01 (last a)
      -- the next 0.01 s real is 0.5 s game, from where the game was
      near "after" 10.51 (last b)
      -- and back down: continues from the game time, not from real time
      let (d, _) = advance 10.03 (setSpeed 1 (snd (advance 10.02 (setSpeed 50 c1))))
      near "slowed" 10.52 (last d)

  , "a frame of at most 1/30 s is one Tick" ~: do
      let xs = after 1 [10, 10 + 1 / 30]
      length xs @?= 1

  , "a longer frame is cut into equal slices of at most 1/30 s" ~: do
      -- 0.5 s of game time: 15 slices of 1/30
      let xs = after 1 [10, 10.5]
          gaps = zipWith (-) xs (10 : xs)
      length xs @?= 15
      mapM_ (near "slice" (1 / 30)) gaps
      -- 0.05 s: two slices of 0.025, not one of 1/30 and a rest
      let ys = after 1 [10, 10.05]
      length ys @?= 2
      mapM_ (near "slice" 0.025) (zipWith (-) ys (10 : ys))

  , "at most 200 slices a frame: the game clock falls behind" ~: do
      let xs = after 100 [10, 11]
      length xs @?= maxSlices
      near "last Tick" (10 + 200 / 30) (last xs)
      mapM_ (near "slice" (1 / 30)) (zipWith (-) xs (10 : xs))
      -- the next frame goes on from there
      let c = snd (advance 11 (snd (advance 10 (newClock 100))))
          t = lastOf (fst (advance 11.0001 c))
      near "next" (10 + 200 / 30 + 0.01) t

  , "a Round replayed at speed 1 and at speed 50 (sliced) ends in the same state" ~: do
      let cfg = tinyCfg
          start = step cfg testWords (Start 7 emptySave) initialState
          tickAt st t = step cfg testWords (Tick t) st
          -- speed 1: Ticks at 1/30, a Kill after every 25th
          slow = foldl' (\st i -> let st' = tickAt st (100 + fromIntegral (i :: Int) / 30)
                                  in if i `mod` 25 == 0 then killClosest cfg testWords 'a' st' else st')
                   (tickAt start 100) [1 .. 300]
          -- speed 50: real frames of 1/60 s are 25 Ticks each
          fast = go (newClock 50) (tickAt start 100) [ 100 + fromIntegral (i :: Int) / 60 | i <- [0 .. 12] ] (0 :: Int)
          go _ st [] _ = st
          go c st (t : ts) n =
            let (xs, c') = advance t c
                st' = foldl' tickAt st (if n == 0 then drop 1 xs else xs)
            in go c' (if n == 0 then st' else killClosest cfg testWords 'a' st') ts (n + 1)
          word e = (e.enemyId, e.enemyWord)
      near "round time" slow.roundTime fast.roundTime
      map word fast.enemies @?= map word slow.enemies
      totalSpawned fast @?= totalSpawned slow
      assertBool "something happened" (totalSpawned slow > 3)
  ]
