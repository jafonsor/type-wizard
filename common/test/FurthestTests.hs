-- | The Furthest Stage and the win in the saved progress (spec sections 16 and
-- 18): written the moment a Stage is reached and the moment the Round is won,
-- and shown on the start page and the Round Summary, never before the first
-- Round.
module FurthestTests (furthestTests) where

import Test.HUnit

import Game.Save (Save (..), emptySave)
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import TestSupport (typeNext)
import Game.Summary (furthestRow)
import StateTests (clearAndContinue, testWords)

-- | Short Stages of three-letter Words, to climb in a test.
cfg :: Settings
cfg = defaultSettings
  { startingLives = 100, gracePeriod = 10
  , stageLengths = replicate 18 9, stageWordLetters = replicate 18 3, stageExtraLetters = replicate 18 0
  , stageMinis = replicate 18 0, stageBossWords = replicate 18 1, miniLongerChance = 0 }

-- | The Round of 0.1 s Ticks with every Enemy Killed after each, from a Start
-- with this save: the states (before them, the one Start made).
rounds :: Settings -> Save -> [GameState]
rounds c sv = go first (0 :: Int)
  where
    first = step c testWords (Start 1 sv) initialState
    go st i = let s = step c testWords (Tick (100 + 0.1 * fromIntegral i)) st
              in s : go (emptyAndContinue s) (i + 1)
    -- every Enemy gone, and each Break ended with Enter
    emptyAndContinue s
      | s.stageStatus == InBreak = typeNext c testWords s { enemies = [] }
      | otherwise = s { enemies = [] }

-- | The saves the page stores along a Round: 'progressSave' the moment
-- 'progressChanged' says so, as 'Frontend.Game' does.
stored :: Save -> [GameState] -> [Save]
stored sv0 sts = scanl (\sv (old, new) -> if progressChanged old new then progressSave new sv else sv) sv0 (zip (initialState : sts) sts)

furthestTests :: Test
furthestTests = TestLabel "furthest stage" $ TestList
  [ "nothing is saved before the first Round: an Idle state leaves the Furthest Stage empty" ~: do
      (progressSave initialState emptySave).furthestStage @?= Nothing
      (progressSave initialState emptySave).won @?= False

  , "a Round's start saves the Stage it starts in" ~: do
      let st = step cfg testWords (Start 1 emptySave) initialState
      progressChanged initialState st @?= True
      (progressSave st emptySave).furthestStage @?= Just 1

  , "the Furthest Stage is saved the moment a Stage is reached, climbing from Stage 1 to 3" ~: do
      let sts = takeWhile ((<= 3) . (.currentStage)) (rounds cfg emptySave)
          saves = drop 1 (stored emptySave sts)
          pairs = [ (s.currentStage, sv.furthestStage) | (s, sv) <- zip sts saves ]
      -- in every state the save holds exactly the Stage the Round has reached
      [ p | p@(stage, furthest) <- pairs, furthest /= Just stage ] @?= []
      map snd pairs @?= map Just (map fst pairs)
      (last pairs) @?= (3, Just 3)

  , "a Stage reached or a Round start or end is a change to save; a plain Tick is not" ~: do
      let sts = takeWhile ((<= 2) . (.currentStage)) (rounds cfg emptySave)
          pairs = zip sts (drop 1 sts)
      [ progressChanged a b | (a, b) <- pairs, a.currentStage /= b.currentStage ] @?= [True]
      assertBool "plain Ticks" (not (or [ progressChanged a b | (a, b) <- pairs, a.currentStage == b.currentStage ]))
      sequence_ [ progressChanged a a { phase = Over } @?= True | a <- take 1 sts ]

  , "a Round that stops short of the saved Stage leaves it" ~: do
      let before = emptySave { furthestStage = Just 7, bolts = 5 }
          sts = take 30 (rounds cfg before)
      (last (stored before sts)).furthestStage @?= Just 7
      map (.furthestStage) (stored before sts) @?= replicate 31 (Just 7)

  , "a Round that goes further than the saved Stage raises it" ~: do
      let before = emptySave { furthestStage = Just 1 }
          sts = takeWhile ((<= 2) . (.currentStage)) (rounds cfg before)
      (last (stored before sts)).furthestStage @?= Just 2

  , "the win is saved the moment the Round is won, and not before" ~: do
      let c = cfg { startingStage = 18 }
          -- the Boss is typed out: a Round is won only by killing the Stage 18 Boss
          typed' = scanl (\s i -> clearAndContinue c testWords (step c testWords (Tick (100 + 0.1 * fromIntegral i)) s)) (step c testWords (Start 1 emptySave) initialState) [0 .. 199 :: Int]
          sts = takeWhile ((/= Over) . (.phase)) typed'
          ended = typed' !! length sts
      ended.phase @?= Over
      map (.won) (stored emptySave (sts <> [ended])) @?= replicate (length sts + 1) False <> [True]
      let final = last (stored emptySave (sts <> [ended]))
      (final.furthestStage, final.won) @?= (Just 18, True)

  , "a Round lost saves its Stage and no win" ~: do
      let c = cfg { startingLives = 1 }
          st = step c testWords (Tick 100) (step c testWords (Start 1 emptySave) initialState)
          over = step c testWords (Tick 100.1) st { enemies = [plainEnemy 0 (Vec2 1 0) "cat" 4] }
      over.phase @?= Over
      progressChanged st over @?= True
      let sv = progressSave over emptySave
      (sv.furthestStage, sv.won) @?= (Just 1, False)

  , "the Starting Stage shortcut never raises the Furthest Stage: dying in the Stage it starts in leaves it, reaching the next raises it" ~: do
      let c = cfg { startingLives = 1, startingStage = 5 }
          before = emptySave { furthestStage = Just 2 }
          st = step c testWords (Tick 100) (step c testWords (Start 1 before) initialState)
          over = step c testWords (Tick 100.1) st { enemies = [plainEnemy 0 (Vec2 1 0) "cat" 4] }
      st.currentStage @?= 5
      over.phase @?= Over
      (progressSave st before).furthestStage @?= Just 2
      (progressSave over before).furthestStage @?= Just 2
      -- a Round that keeps clearing: it stays at 2 through Stage 5 and is 6 on reaching Stage 6
      let c' = cfg { startingStage = 5 }
          sts = takeWhile ((<= 6) . (.currentStage)) (rounds c' before)
          pairs = zip sts (drop 1 (stored before sts))
      [ sv.furthestStage | (s, sv) <- pairs, s.currentStage == 5 ] @?= replicate (length [ () | (s, _) <- pairs, s.currentStage == 5 ]) (Just 2)
      (last pairs) `seq` (snd (last pairs)).furthestStage @?= Just 6
      -- no saved Furthest Stage stays none
      (progressSave st emptySave).furthestStage @?= Nothing

  , "a win stays saved through later Rounds that are lost" ~: do
      let c = cfg { startingLives = 1, startingStage = 4 }
          st = step c testWords (Tick 100) (step c testWords (Start 1 emptySave) initialState)
          over = step c testWords (Tick 100.1) st { enemies = [plainEnemy 0 (Vec2 1 0) "cat" 4] }
          sv = progressSave over emptySave { won = True, furthestStage = Just 18 }
      (sv.furthestStage, sv.won) @?= (Just 18, True)

  , "the Furthest Stage row: nothing before the first Round, the Stage number, and the win in place of it" ~: do
      furthestRow emptySave @?= Nothing
      furthestRow emptySave { furthestStage = Just 7 } @?= Just ("furthest", "Furthest Stage", "7")
      furthestRow emptySave { furthestStage = Just 18, won = True } @?= Just ("furthest", "Furthest Stage", "Won")
      furthestRow emptySave { won = True } @?= Just ("furthest", "Furthest Stage", "Won")
  ]
