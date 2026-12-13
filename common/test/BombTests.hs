{-# LANGUAGE NoOverloadedLists #-}
{-# LANGUAGE NoMonadComprehensions #-}
-- | Bombs (spec sections 7, 9, 14, 16 and 17): buying at the Trader
-- Outpost, firing with Enter, the paused field and the Challenge, what a Typo
-- does, how the Challenge counts, the range circle and the blast, what a blast
-- pays, the HUD's Bomb places, the Break's six cards and the settings.
module BombTests (bombTests) where

import Data.Char (isAsciiLower)
import Data.List (isInfixOf, isSuffixOf, nub)
import Data.Text qualified as T
import Renderer
import Data.Map.Strict qualified as Map
import Data.Set qualified as Set
import Test.HUnit hiding (Node)

import BoltTests (quiet)
import Game.Bomb (Blast (..), Challenge (..), Typo (..), fuseTime, newChallenge, progressStep)
import Game.Charge (Charge (..))
import Game.Comet (otherKey)
import Game.Rhythm (Rhythm (..), emptyRhythm)
import Game.Layout (hudViewHeight)
import Game.Menu
import Game.Outpost (Item (..), Stock (..), WhyNot (..), price, verdict)
import Game.Power (Power (..))
import Game.Save (emptySave)
import Game.Scene
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import ScoringTests (scoredRound)
import StateTests (testWords)
import TestSupport (placedRect)
import System.Random.SplitMix (mkSMGen)
import Data.Text (Text)
import Game.Words (Words, mkWords)
import TypingTests (enemyAt)

bombTests :: Test
bombTests = TestLabel "bombs" $ TestList [buyRows, fireRows, holdRows, typoRows, countRows, rangeRows, blastRows, hudRows, cardRows, settingRows]

-- Setup ----------------------------------------------------------------------------

-- | Stage 1 in which nothing spawns, 20 words per minute of pace (so 50% of it is
-- 10 and 150% is 30), a long longest Tick, and Challenge Words of 3 or 4 letters.
cfg :: Settings
cfg = quiet { maxTickDt = 60, startingLives = 3, gracePeriod = 2, bombLettersMin = 3, bombLettersMax = 4 }

-- | A list with 25 Words of each length from 3 to 8.
richWords :: Words
richWords = mkWords
  [ T.pack (take n (cycle [a, b])) | n <- [3 .. 8], a <- ['a' .. 'e'], b <- ['f' .. 'j'] ]

-- | The first of a list that has one.
top :: [a] -> a
top (x : _) = x
top [] = error "top: empty"

wordsOf :: Words
wordsOf = testWords

step' :: Input -> GameState -> GameState
step' = step cfg wordsOf

tick :: Double -> GameState -> GameState
tick t = step' (Tick t)

-- | A Round holding these Enemies and these Bombs, after a first Tick (the clock at 100).
armed :: Int -> [Enemy] -> GameState
armed n es = tick 100 (scoredRound cfg emptySave es) { bombs = n }

-- | An Enemy on the Player's right at this distance, with a Word of its own.
foe :: Int -> Double -> Enemy
foe i d = enemyAt i (d, 0) (T.pack ((["cat", "dog", "dig", "dug", "dag", "dgg", "dhh"] ++ repeat "dkk") !! i))

-- | The Words of the Challenge on.
wordsNow :: GameState -> [Text]
wordsNow st = maybe [] (.bcWords) st.challenge

-- | Types every letter of every Word of the Challenge, a Tick of @gap@ seconds
-- before each (the first does not count: the clock starts at the first key), so
-- the speed is 12 / gap words per minute.
typeAll :: Double -> GameState -> GameState
typeAll gap st0 = go (100 :: Double) st0 (concatMap T.unpack (wordsNow st0))
  where
    go _ st [] = st
    go t st (c : cs) = go (t + gap) (step' (Key c) (tick (t + gap) st)) cs

-- | A letter that is not the one the Challenge expects.
wrongKey :: GameState -> Char
wrongKey st = case st.challenge >>= \c -> T.uncons (T.drop c.bcTyped (T.concat (drop c.bcDone c.bcWords))) of
  Just (c, _) | c == 'q' -> 'w'
  _ -> 'q'

assertNear :: String -> Double -> Double -> Assertion
assertNear what want got = assertBool (what <> ": wanted " <> show want <> ", got " <> show got) (abs (want - got) < 1e-4)

-- | What the field holds still while a Challenge is typed.
held :: GameState -> (Double, Double, Maybe Double, Maybe Double, Charge, Double, [Enemy], Double)
held st = (st.stageClock, st.roundTime, st.graceStart, graceRemaining st, st.charge, st.doubleLeft, st.enemies, st.sinceSpawn)

-- Buying ----------------------------------------------------------------------------

stockWith :: Int -> Int -> Int -> Stock
stockWith points bombsHeld' bought = Stock points 3 3 0 0 0 0 0 bombsHeld' bought Set.empty Map.empty Set.empty 0

-- | A Round in its Break holding this many Points.
inBreak :: Int -> GameState
inBreak pts = (armed 0 []) { stageStatus = InBreak, currentStage = 3, roundPoints = pts }

typeWord :: String -> GameState -> GameState
typeWord cs st = foldl' (flip step') st (map Key cs)

buyRows :: Test
buyRows = TestLabel "buying" $ TestList
  [ "a Bomb costs 25 Points plus 15 for each one bought this Round" ~: do
      [ price cfg (stockWith 0 0 n) Bomb | n <- [0 .. 3] ] @?= [25, 40, 55, 70]

  , "at most two are held: the card says so and the word does nothing" ~: do
      verdict cfg (stockWith 100 1 1) Bomb @?= Nothing
      verdict cfg (stockWith 100 2 2) Bomb @?= Just HoldingMax
      verdict cfg (stockWith 10 0 0) Bomb @?= Just NotEnoughPoints
      let st = typeWord "bomb" (typeWord "bomb" (inBreak 200))
      (st.bombs, st.pointsSpent, st.bombsBought) @?= (2, 65, 2)
      let again = typeWord "bomb" st
      (again.bombs, again.pointsSpent) @?= (2, 65)
      assertBool "held 2/2" ("held 2/2" `elem` strings (overlay st))

  , "the price follows the Bombs bought, not the Bombs held: a fired Bomb leaves room, and the next costs more" ~: do
      let st = typeWord "bomb" ((inBreak 200) { bombs = 0, bombsBought = 1, pointsSpent = 25 })
      (st.bombs, st.pointsSpent) @?= (1, 25 + 40)

  , "a click anywhere on the Bomb card buys it" ~: do
      let r = cardRect Bomb
          (px, py) = placeUnit BreakMenu 1.6 (r.rectX + 1, r.rectY - 2)
          fx = 0.5 + px / (hudViewHeight * 1.6)
          fy = 0.5 - py / hudViewHeight
          st = step' (Press fx fy) (inBreak 100) { viewAspect = 1.6 }
      (st.bombs, st.pointsSpent) @?= (1, 25)

  , "the unused Bombs end with the Round" ~: do
      let st = (armed 2 [foe 0 6]) { bombsBought = 2 }
      (step' (Start 3 emptySave) st).bombs @?= 0
      (foldl' (flip step') st [Escape, Key 'q', Key 'u', Key 'i', Key 't']).bombs @?= 0
      (step' (Start 3 emptySave) st).bombsBought @?= 0

  , "the card shows the Bombs held and the price" ~: do
      let ss = strings (overlay (inBreak 100))
      mapM_ (\w -> assertBool w (w `elem` ss)) ["[bomb]", "Bomb held 0/2", "25 Points"]
      assertBool "held" ("Bomb held 1/2" `elem` strings (overlay (typeWord "bomb" (inBreak 100))))
  ]

-- Firing ----------------------------------------------------------------------------

fireRows :: Test
fireRows = TestLabel "firing" $ TestList
  [ "Enter with a Bomb held and an Enemy on the field spends the Bomb and starts a Challenge" ~: do
      let st = step' Enter (armed 2 [foe 0 6])
      st.bombs @?= 1
      assertBool "a Challenge" (st.challenge /= Nothing)

  , "no Bomb, or no Enemy, or not in a Stage in play: Enter does nothing" ~: do
      let noBomb = armed 0 [foe 0 6]
          noEnemy = armed 2 []
          breaking = (armed 2 [foe 0 6]) { stageStatus = InBreak }
          cleared = (armed 2 [foe 0 6]) { stageStatus = Cleared 0.5 }
      mapM_ (\s -> step' Enter s @?= s) ([noBomb, noEnemy, breaking, cleared] :: [GameState])
      let idle = step' Escape (armed 2 [foe 0 6])
      step' Enter idle @?= idle

  , "Focus ends as with Tab, with no Typo" ~: do
      let typing = step' (Key 'c') (armed 1 [foe 0 6])
          fired = step' Enter typing
      assertBool "was focused" (typing.focus /= NoFocus)
      fired.focus @?= NoFocus
      (fired.typos, fired.wrongKeys, fired.streak) @?= (typing.typos, typing.wrongKeys, typing.streak)

  , "the Challenge has 10 lowercase Words of 3 to 4 letters here, none twice" ~: do
      let ws = wordsNow (step' Enter (armed 1 [foe 0 6]))
      length ws @?= 10
      length (nub ws) @?= 10
      assertBool "lowercase letters" (all (T.all isAsciiLower) ws)
      assertBool "lengths" (all (\w -> T.length w `elem` [3, 4]) ws)

  , "with the default letters Words are 3 to 8 letters, and every length turns up" ~: do
      let c cf seed = fst (newChallenge cf richWords (mkSMGen seed))
          lens = concat [ map T.length (c defaultSettings s).bcWords | s <- [1 .. 20] ]
      assertBool "within" (all (\n -> n >= 3 && n <= 8) lens)
      length (nub lens) @?= 6
      -- 10 Words, none twice, whatever the seed
      assertBool "none twice" (and [ length (nub (c defaultSettings s).bcWords) == 10 | s <- [1 .. 20] ])
      -- and different seeds give different sets
      assertBool "not always the same" (length (nub [ (c defaultSettings s).bcWords | s <- [1 .. 20] ]) > 15)

  , "the Words of the Challenge take nothing from the bags or the generator of the spawns" ~: do
      let before = armed 1 [foe 0 6]
          after = typeAll 0.3 (step' Enter before)
      (after.bags, after.rng) @?= (before.bags, before.rng)

  , "a Challenge Word shows no start-letter rule: two may share a first letter" ~: do
      let seeds = [ wordsNow (step' Enter ((armed 1 [foe 0 6]) { animRng = Rng (mkSMGen s) })) | s <- [1 .. 20] ]
          letters ws = map T.head ws
      assertBool "some repeat" (any (\ws -> length (nub (letters ws)) < length ws) seeds)
  ]

-- The pause -------------------------------------------------------------------------

holdRows :: Test
holdRows = TestLabel "the paused field" $ TestList
  [ "movement, spawning, the Stage's clock, the Round's, the Grace Period, the Charge and every timer hold" ~: do
      let base = (armed 1 [ (foe 0 9) { enemyFrozen = 5 }, foe 1 12 ])
                   { graceStart = Just 0, graceLength = 5, doubleLeft = 7, charge = Charge 1.5 1.6 0, stageClock = 10 }
          fired = step' Enter base
          later = tick 101 (tick 100.5 fired)
      held later @?= held fired
      later.lastTime @?= Just 101
      assertBool "the Grace Period is still running" (graceActive later)

  , "Tab and Enter do nothing, and nor does a press on the Menu control" ~: do
      let fired = (step' Enter (armed 2 [foe 0 6])) { soundOut = [] }
          control = (0.5 + menuControlRect.rectX / (hudViewHeight * fired.viewAspect), 0.5 - menuControlRect.rectY / hudViewHeight)
      step' Tab fired @?= fired
      step' Enter fired @?= fired
      step' (uncurry Press control) fired @?= fired
      step' Click fired @?= fired

  , "Escape opens the pause menu, whose quit leaves the Round" ~: do
      let fired = step' Enter (armed 2 [foe 0 6])
          out = foldl' (flip step') fired [Escape, Key 'q', Key 'u', Key 'i', Key 't']
      (out.phase, out.challenge) @?= (Idle, Nothing)

  , "losing window focus holds the Challenge and its clock; the next key only resumes" ~: do
      let fired = step' Enter (armed 1 [foe 0 6])
          c0 = case wordsNow fired of w : _ -> T.head w; [] -> 'x'
          started = tick 101 (step' (Key c0) (tick 100 fired))
          elapsed s = maybe (-1) (.bcElapsed) s.challenge
      assertNear "one second" 1 (elapsed started)
      let away = tick 200 (tick 150 (step' Blur started))
      away.paused @?= True
      assertNear "held" 1 (elapsed away)
      let back = step' (Key 'q') (step' Focus away)
      back.paused @?= False
      (back.challenge, back.wrongKeys, back.typos) @?= (away.challenge, away.wrongKeys, away.typos)
      assertNear "runs again" 2 (elapsed (tick 201 back))
  ]

-- A Typo ----------------------------------------------------------------------------

-- | Enemies at 4.9, 5 and 5.1 units, with the Round's Streak at 7.
typoRound :: GameState
typoRound = (step' Enter (armed 1 [foe 0 4.9, foe 1 5, foe 2 5.1]) { streak = 7 }) { soundOut = [] }

-- | The Typo's beat gone by: a Tick 0.7 s later (the beat is 0.6 s).
beat :: GameState -> GameState
beat = tick 100.7

-- | A Round whose range has grown (eight quick letters), then a wrong key at the clock 100.8.
grown :: GameState
grown = step' (Key (wrongKey s)) s
  where
    fired = step' Enter (armed 1 [foe 0 4.9, foe 1 5, foe 2 5.1, foe 3 9])
    s = tick 100.8 (foldl' (\st (t, c) -> step' (Key c) (tick t st)) fired (zip [100.05, 100.1 ..] (take 8 (concatMap T.unpack (wordsNow fired)))))

-- | The nodes of the Challenge's current Word: its place and the colour of each letter.
currentWord :: GameState -> [(V2, [Colour])]
currentWord st = [ (p, cs) | (w, p, cs) <- laidOut, w == cur ]
  where
    cur = maybe "" (T.unpack . top . (\c -> drop c.bcDone c.bcWords)) st.challenge
    laidOut = go (V2 0 0) (V2 1 1) (overlay st)
    go o s = concatMap (node o s)
    node (V2 ox oy) (V2 sx sy) (Group (Transform (V2 gx gy) _ (V2 kx ky)) ns) = go (V2 (ox + sx * gx) (oy + sy * gy)) (V2 (sx * kx) (sy * ky)) ns
    node (V2 ox oy) (V2 sx sy) (Text (Transform (V2 x y) _ _) _ _ cs) = [(map fst cs, V2 (ox + sx * x) (oy + sy * y), map snd cs)]
    node _ _ _ = []

-- | The Challenge on (a failure of the test when there is none).
chal :: GameState -> Challenge
chal st = case st.challenge of
  Just c -> c
  Nothing -> error "no Challenge on"

typoRows :: Test
typoRows = TestLabel "a Typo" $ TestList
  [ "a Typo in a Challenge starts a 0.6 s beat: the Challenge stays, no blast yet, the Streak, Rhythm and Bonus clear at the key" ~: do
      let st = step' (Key (wrongKey typoRound)) ((typoRound) { streak = 25, bonus = 2, rhythm = Rhythm 3 (Just 1) })
      assertBool "Challenge stays" (st.challenge /= Nothing)
      st.blast @?= Nothing
      map (.enemyId) st.enemies @?= [0, 1, 2]
      (st.streak, st.bonus, st.rhythm, st.typos) @?= (0, 0, emptyRhythm, 1)
      st.charge @?= typoRound.charge
      fmap ((.tyTime) <$>) (fmap (.bcTypo) st.challenge) @?= Just (Just 0)
      -- 0.5 s on it is still going, 0.6 s on it goes off
      assertBool "still on at 0.5 s" ((tick 100.5 st).challenge /= Nothing)
      (tick 100.6 st).challenge @?= Nothing

  , "keys are ignored during the beat: a right key, a wrong key, Enter, Tab and a press change nothing" ~: do
      let st = tick 100.2 (step' (Key (wrongKey typoRound)) typoRound)
          right = maybe 'a' (\c -> T.index (top (drop c.bcDone c.bcWords)) c.bcTyped) st.challenge
      assertBool "the beat is on" (st.challenge /= Nothing)
      mapM_ (\i -> step' i st @?= st) [Key right, Key (wrongKey st), Enter, Tab, Key ' ']
      (step' (Key right) st).wrongKeys @?= st.wrongKeys

  , "the blast fires at the lowest range, from the radius drawn at that moment, which has eased down" ~: do
      let wrong = grown
          c0 = chal wrong
          mid = tick 100.9 wrong
          c1 = chal mid
          done = tick 101.5 mid
      assertBool ("the range had grown, drawn " <> show c0.bcDrawn) (c0.bcDrawn > 6)
      assertBool "easing down during the beat" (c1.bcDrawn < c0.bcDrawn && c1.bcDrawn >= 5)
      case done.blast of
        Just b -> do
          assertNear "lowest" 5 b.blRadius
          assertBool "starts from the eased radius" (b.blFrom < c0.bcDrawn && b.blFrom >= 5 && b.blFrom <= c1.bcDrawn)
        Nothing -> assertFailure "no blast"

  , "the bar eases down too: its fill and Sticky Fill fall towards the first Step during the beat" ~: do
      let c0 = chal grown
          c1 = chal (tick 100.9 grown)
      assertBool "sticky was high" (c0.bcShown.chSticky > 1.5)
      assertBool "sticky falls, not jumps" (c1.bcShown.chSticky < c0.bcShown.chSticky && c1.bcShown.chSticky > 0.5)

  , "the Word shakes and flashes red, the expected letter is red, the wrong key shows briefly" ~: do
      let before = typoRound
          st = step' (Key (wrongKey typoRound)) typoRound
          red (Colour r g b _) = r > 0.8 && g < 0.4 && b < 0.4
          at t = tick t st
          lettersAt t = [ cs | (_, cs) <- currentWord (at t) ]
          xs t = [ x | (V2 x _, _) <- currentWord (at t) ]
          x0 = [ x | (V2 x _, _) <- currentWord before ]
      assertBool "no red before" (all (not . any red) [ cs | (_, cs) <- currentWord before ])
      assertBool "the Word is drawn during the beat" (not (null (lettersAt 100.1)))
      assertBool "expected letter red at 0.1 s" (all (red . top) (lettersAt 100.1))
      assertBool "flash: some instant has the whole Word red, another does not" $
        any (all red) (concatMap lettersAt [100.01, 100.06 .. 100.55]) && any (not . all red) (concatMap lettersAt [100.01, 100.06 .. 100.55])
      assertBool "shakes: the Word moves" (any (\t -> xs t /= x0) [100.05, 100.1 .. 100.5])
      let wrongShown t = wrongKey st `elem` concat [ s | (s, _) <- texts (overlay (at t)), length s == 1 ]
      assertBool "wrong key shown early" (wrongShown 100.1)
      assertBool "wrong key gone before the end" (not (wrongShown 100.55))

  , "a wrong first key sets the Bomb off at once at the lowest range" ~: do
      let st = beat (step' (Key (wrongKey typoRound)) typoRound)
      st.challenge @?= Nothing
      fmap (.blRadius) st.blast @?= Just 5
      map (.enemyId) st.enemies @?= [2]

  , "a wrong key in the middle does the same, and the Words typed before it kept their Streak steps until it clears the Streak" ~: do
      let first = T.unpack (top (wordsNow typoRound))
          mid = foldl' (flip step') typoRound (map Key first)
          st = beat (step' (Key (wrongKey mid)) mid)
      mid.streak @?= 8
      (st.streak, st.typos, st.wrongKeys) @?= (0, 1, 1)
      st.challenge @?= Nothing
      fmap (.blRadius) st.blast @?= Just 5

  , "the Typo counts for Accuracy and clears the Streak, Rhythm, Bonus and run first" ~: do
      let st = beat (step' (Key (wrongKey typoRound)) ((typoRound) { streak = 25, bonus = 2, rhythm = Rhythm 3 (Just 1), runKills = 25, longestStreak = 25 }))
      (st.streak, st.bonus, st.rhythm, st.runKills, st.longestStreak) @?= (0, 0, emptyRhythm, 0, 25)
      assertBool "accuracy below 100" (accuracy st < 100)
      -- the Enemies it removed pay the Bonus as cleared: 1 Point each
      st.roundPoints @?= 2

  , "a capital letter is a Typo, a symbol or other non-letter key is a Typo too, a modifier key alone is ignored" ~: do
      let c = case wordsNow typoRound of w : _ -> T.head w; [] -> 'x'
          cap = beat (step' (Key (succ' c)) typoRound)
          succ' x = if x == 'a' then 'A' else toEnum (fromEnum x - 32)
      cap.challenge @?= Nothing
      mapM_ (\k -> do
        let st = beat (step' (Key k) typoRound)
        (st.challenge, st.typos, fmap (.blRadius) st.blast) @?= (Nothing, 1, Just 5))
        ['!', '/', otherKey]
      step' (Key ' ') typoRound @?= typoRound
  ]

-- Counting --------------------------------------------------------------------------

-- | A Challenge typed through, with its Enemies out of range (at 40 units).
clean :: Double -> GameState
clean gap = typeAll gap (step' Enter ((armed 1 [foe 0 40]) { streak = 5, bonus = 2, charge = Charge 1.5 1.5 0 }))

countRows :: Test
countRows = TestLabel "counting" $ TestList
  [ "each completed Word adds 1 to the Streak and the Longest Streak; no Points, no Kill, no Charge, and the Bonus and Rhythm stay" ~: do
      let start = (armed 1 [foe 0 40]) { streak = 5, bonus = 2, charge = Charge 1.5 1.5 0 }
          fired = step' Enter start
          firstWord = T.unpack (top (wordsNow fired))
          one = foldl' (flip step') fired (map Key firstWord)
      (one.streak, one.runKills, one.longestStreak) @?= (6, 1, 1)
      let st = clean 0.3
      (st.streak, st.runKills, st.longestStreak) @?= (15, 10, 10)
      (st.roundPoints, st.kills, st.charge, st.roundBolts) @?= (0, 0, Charge 1.5 1.5 0, 0)
      (st.bonus, st.rhythm) @?= (2, emptyRhythm)
      st.challenge @?= Nothing

  , "the Words count for Accuracy and words per minute, and the clock of the Round holds" ~: do
      let fired = step' Enter ((armed 1 [foe 0 40]) { roundTime = 30, firstKeyAt = Just 0, correctKeys = 10, wrongKeys = 10 })
          chars = length (concatMap T.unpack (wordsNow fired))
          st = typeAll 0.3 fired
      st.correctKeys @?= 10 + chars
      st.wrongKeys @?= 10
      st.roundTime @?= 30
      assertNear "the time the Challenge took" (0.3 * fromIntegral (chars - 1)) st.bombTime
      assertNear "words per minute count the Challenge's time" (fromIntegral (10 + chars) / 5 / ((30 + st.bombTime) / 60)) (wpm st)

  , "the first Keystroke of a Round may be a Challenge letter: the time counts from it" ~: do
      let st = clean 0.3
          chars = length (concatMap T.unpack (wordsNow (step' Enter (armed 1 [foe 0 40]))))
      assertNear "wpm" (fromIntegral chars / 5 / (st.bombTime / 60)) (wpm st)
      assertBool "above 0" (wpm st > 0)

  , "a Challenge changing the Streak changes nothing the save holds" ~: do
      let old = step' Enter (armed 1 [foe 0 40])
          new = foldl' (flip step') old (map Key (T.unpack (top (wordsNow old))))
      progressChanged old new @?= False
      progressChanged old old @?= False
  ]

-- The range -------------------------------------------------------------------------

-- | The Challenge's characters in all.
totalChars :: GameState -> Int
totalChars = sum . map T.length . wordsNow

-- | Types the Challenge through, a Tick of 0.1 s at a time, one character every
-- @gap@ seconds, until it is set off.
typeAtGap :: Double -> GameState -> GameState
typeAtGap gap st0 = go (100 :: Double) st0 (concatMap T.unpack (wordsNow st0))
  where
    go t st [] = if st.challenge == Nothing then st else tick (t + 30) st
    go t st (c : cs)
      | st.challenge == Nothing = st
      | otherwise =
          let ticks = max 1 (round (gap / 0.1)) :: Int
              t' = t + 0.1 * fromIntegral ticks
              moved = foldl' (\s k -> if s.challenge == Nothing then s else tick (t + 0.1 * fromIntegral k) s) st [1 .. ticks]
          in go t' (if moved.challenge == Nothing then moved else step' (Key c) moved) cs

rangeRows :: Test
rangeRows = TestLabel "the range" $ TestList
  [ "the fuse lasts the time the Words take at 150% of the Stage's pace (20 wpm here)" ~: do
      let fired = step' Enter (armed 1 [foe 0 40])
          c = maybe (error "no Challenge") id fired.challenge
      -- 30 wpm is 150 characters a minute: 0.4 s a character
      assertNear "fuse" (0.4 * fromIntegral (totalChars fired)) (fuseTime cfg 1 c)
      assertNear "later Stage, faster pace, shorter fuse" (0.4 * fromIntegral (totalChars fired) / 2) (fuseTime cfg { stagePaces = replicate 18 40 } 1 c)

  , "the fuse burns at a fixed pace from the start, with no key, and sets the Bomb off at the lowest range when it arrives" ~: do
      let fired = step' Enter (armed 1 [foe 0 4.9, foe 1 40])
          total = totalChars fired
          mid = tick (100 + 0.4 * fromIntegral total - 1) fired
      assertNear "burnt" (0.4 * fromIntegral total - 1) (maybe (-1) (.bcFuse) mid.challenge)
      let out = tick (100 + 0.4 * fromIntegral total + 0.01) mid
      out.challenge @?= Nothing
      assertNear "the lowest range" 5 (maybe (-1) (.blRadius) out.blast)
      length out.enemies @?= 1

  , "the fuse does not burn through a Typo beat, and a window away holds it" ~: do
      let s = step' (Key (wrongKey typoRound)) typoRound
          burnt c = maybe (-1) (.bcFuse) c.challenge
      assertNear "held in the beat" (burnt s) (burnt (tick 100.3 s))
      let fired = step' Enter (armed 1 [foe 0 40])
          away = tick 140 (tick 130 (step' Blur (tick 101 fired)))
      assertNear "held" (burnt (tick 101 fired)) (burnt away)

  , "the range is the share of characters typed right, over the 20 Steps: the more typed, the larger" ~: do
      let fired = step' Enter (armed 1 [foe 0 40])
          total = totalChars fired
          at n = progressStep (maybe (error "none") id (typedFor 0.05 n fired).challenge)
      at 0 @?= 1
      at 1 @?= 1
      at (total - 1) @?= 19
      at (total `div` 2) @?= 1 + (total `div` 2) * 19 `div` total
      assertBool "never falls" (and [ at n <= at (n + 1) | n <- [0 .. total - 2] ])

  , "typing at the top speed or above earns the highest range, and a lower speed earns a lower one" ~: do
      let radius gap = maybe (-1) (.blRadius) (typeAtGap gap (step' Enter (armed 1 [foe 0 40]))).blast
      -- the top speed is 0.4 s a character
      assertNear "faster" 26.5 (radius 0.3)
      assertBool "just right" (radius 0.4 > 24)
      let half = radius 0.8
          fifth = radius 2
      assertBool ("half the speed is about half the range: " <> show half) (abs (half - (5 + 21.5 * 9 / 19)) < 2.5)
      assertBool ("a fifth of the speed is a little more than the lowest: " <> show fifth) (abs (fifth - (5 + 21.5 * 3 / 19)) < 2.5)
      assertBool "ordered" (fifth < half && half < 26.5)

  , "a Typo sets it off at the lowest range, which is lower than the first Word typed right earns" ~: do
      let fired = step' Enter (armed 1 [foe 0 40])
          firstWord = T.unpack (top (wordsNow fired))
          one = typedFor 0.05 (length firstWord) fired
          typo = tick 101 (step' (Key (wrongKey one)) one)
      assertBool "the first Word earned more than the lowest" (maybe 0 progressStep one.challenge > 1)
      assertNear "the lowest" 5 (maybe (-1) (.blRadius) typo.blast)

  , "the range circle is drawn on the paused field, round the Player, at the radius the characters typed so far earn" ~: do
      let fired = step' Enter (armed 1 [foe 0 40])
          ring st = [ realToFrac (sqrt (x * x + y * y)) :: Double | (V2 x y, _, c) <- worldSquares st, isRing c ]
      -- before any key: the lowest range
      assertBool "ring" (not (null (ring fired)))
      assertNear "lowest" 5 (top (ring fired))
      assertBool "all round the Player at one radius" (all (\r -> abs (r - top (ring fired)) < 1e-3) (ring fired))
      let few = shown (settled (typedFor 0.1 4 fired))
          many = shown (settled (typedFor 0.1 12 fired))
      assertBool ("grows with the characters typed: " <> show (few, many)) (many > few + 3)
      let st = settled (typedFor 0.1 12 fired)
          step12 = maybe 1 progressStep st.challenge
      assertBool "the Step radius of the characters typed" (abs (5 + 21.5 * fromIntegral (step12 - 1) / 19 - shown st) < 0.01)

  , "the lowest and the highest radius are drawn faintly, the current one bright" ~: do
      let fired = step' Enter (armed 1 [foe 0 40])
          radii p = [ realToFrac (sqrt (x * x + y * y)) :: Double | (V2 x y, _, c@(Colour _ _ _ a)) <- worldSquares fired, ringColour c, p a ]
          near r rs = any (\x -> abs (x - r) < 1e-3) rs
          faint a = a > 0.1 && a < 0.5
      assertBool "faint lowest" (near 5 (radii faint))
      assertBool "faint highest" (near 26.5 (radii faint))
      assertBool "bright current" (near 5 (radii (> 0.5)))
      assertBool "no bright one at the highest" (not (near 26.5 (radii (> 0.5))))
      assertBool "the current one's area is tinted" (not (null (radii (\a -> a > 0 && a <= 0.1))))

  , "the range is 5 at 0 or 1 letters, and grows from the first letters" ~: do
      let fired = step' Enter (armed 1 [foe 0 40])
      assertNear "no key" 5 (shown (tick 101 fired))
      assertNear "one letter" 5 (shown (settled (typedFor 0.1 1 fired)))
      assertBool "many letters" (shown (settled (typedFor 0.1 12 fired)) > 8)

  , "the bar has 20 cells for the lagged and live range, and the live wpm replaces the old line" ~: do
      let fired = step' Enter (armed 1 [foe 0 40])
          st = typedFor 0.3 7 fired
          cells s = [ c | (_, V2 w h, c) <- overlaySquares s, isBarCell c, h > 0.3 * w ]
          lit s = length [ () | c@(Colour _ _ _ a) <- cells s, ringColour c, a > 0.7 ]
      length (cells st) @?= 20
      assertBool "bright cells follow the live range" (lit st >= 3)
      assertBool "the old line is gone" (not (any ("of the Stage's pace" `isInfixOf`) (strings (overlay st))))
      assertBool "the live wpm number" (any (" wpm" `isSuffixOf`) (strings (overlay st)))
      -- the speed falls: the live range drops at once, the paler lagged one stays for the hold
      let later = tick (100 + 7 * 0.3 + 5) st
          pale s = length [ () | c@(Colour _ _ _ a) <- cells s, ringColour c, a > 0.2, a < 0.7 ]
      assertBool "paler cells above the fall" (pale (tick (100 + 7 * 0.3 + 0.5) st) >= 0 && lit later <= lit st)

  , "the drawn radius eases and never jumps: a rise, then a fall that lags by the hold and the slide" ~: do
      let fired = step' Enter (armed 1 [foe 0 40])
          st = typedFor 0.05 4 fired
          t0 = 100 + 4 * 0.05
          radii = [ shown (tick (t0 + d) st) | d <- [0.02, 0.04 .. 0.6] ]
      assertBool "not there at once" (shown st < 26.5 - 1)
      assertBool "rises" (and (zipWith (<=) radii (drop 1 radii)) && last radii > shown st)
      assertBool "no jump between frames" (and (zipWith (\x y -> y - x < 4) (shown st : radii) radii))
      -- the range never falls as time passes with no key
      let afterWait d = shown (foldl' (\s k -> tick (t0 + k) s) st [0.1, 0.2 .. d])
      assertBool "never falls" (and [ afterWait d <= afterWait (d + 0.1) + 1e-6 | d <- [0.1, 0.2 .. 3] ])

  , "a window away holds the clock and the range" ~: do
      let fired = step' Enter (armed 1 [foe 0 40])
      let c0 = case wordsNow fired of w : _ -> T.head w; [] -> 'x'
          started = tick 101 (step' (Key c0) (tick 100 fired))
          away = tick 200 (tick 150 (step' Blur started))
      assertNear "held" (shown started) (shown away)
      assertNear "the clock" 1 (maybe (-1) (.bcElapsed) away.challenge)

  , "the blast reaches the highest radius at the last key, and starts from the radius drawn then" ~: do
      let fired = step' Enter ((armed 1 [foe 0 20]) { streak = 5 })
          cs = concatMap T.unpack (wordsNow fired)
          n = length cs
          beforeLast = typedFor 0.3 (n - 1) fired
          tLast = 100 + 0.3 * fromIntegral (n - 1) + 0.95
          drawnThen = shown (tick tLast beforeLast)
          lastKey = step' (Key (last cs)) (tick tLast beforeLast)
          t0 = maybe 0 (.blStart) lastKey.blast
          ringAtStart = case [ realToFrac (sqrt (x * x + y * y)) :: Double | (V2 x y, _, c) <- worldSquaresAt t0 lastKey, isRing c ] of
            [] -> -1
            rs -> sum rs / fromIntegral (length rs)
      -- every character typed in time: the highest Step
      assertNear "the blast is the highest radius" 26.5 (maybe (-1) (.blRadius) lastKey.blast)
      assertNear "the ring starts from the radius drawn" drawnThen ringAtStart

  , "no circle without a Challenge" ~: do
      assertBool "none" (null [ () | (_, _, c) <- worldSquares (armed 1 [foe 0 6]), isRing c ])
  ]

-- | The shown radius of the circle: the mean distance of its bright squares.
shown :: GameState -> Double
shown st = case [ realToFrac (sqrt (x * x + y * y)) :: Double | (V2 x y, _, c) <- worldSquares st, isRing c ] of
  [] -> -1
  rs -> sum rs / fromIntegral (length rs)

-- | Types this many letters of the Challenge, a Tick of @gap@ before each, starting at 100.
typedFor :: Double -> Int -> GameState -> GameState
typedFor gap n st0 = foldl' (\s (t, c) -> step' (Key c) (tick t s)) st0 (zip [100 + gap, 100 + 2 * gap ..] (take n (concatMap T.unpack (wordsNow st0))))

-- | The state a moment on, the circle having eased most of the way (within the hold).
settled :: GameState -> GameState
settled st = foldl' (\s d -> tick (maybe 0 id s.lastTime + d) s) st (replicate 8 0.1)

-- | The overlay's squares, with the offsets of groups at scale 1 added.
overlaySquares :: GameState -> [(V2, V2, Colour)]
overlaySquares st = concatMap (go (V2 0 0)) (overlay st)
  where
    go (V2 ox oy) n = case n of
      Group (Transform (V2 gx gy) _ _) ns -> concatMap (go (V2 (ox + gx) (oy + gy))) ns
      Square (Transform (V2 x y) _ sz) c -> [(V2 (ox + x) (oy + y), sz, c)]
      _ -> []

-- | A cell of the range bar: the Bomb orange lit or paler, or the dark track.
isBarCell :: Colour -> Bool
isBarCell c@(Colour r g b _) = ringColour c || (r, g, b) == (let Colour r0 g0 b0 _ = hexColour "#2a3140" in (r0, g0, b0))

-- | The Bomb orange, at any alpha.
ringColour :: Colour -> Bool
ringColour (Colour r g b _) = let Colour r0 g0 b0 _ = hexColour "#ff9a3c" in (r, g, b) == (r0, g0, b0)

-- | Is this the colour of the range circle's squares (the Bomb orange, opaque: the tint under it is faint)?
isRing :: Colour -> Bool
isRing (Colour r g b a) = let Colour r0 g0 b0 _ = hexColour "#ff9a3c" in (r, g, b) == (r0, g0, b0) && a > 0.5

-- | The world's squares at the frame, with the offsets of groups at scale 1 added.
worldSquares :: GameState -> [(V2, V2, Colour)]
worldSquares st = concatMap (go (V2 0 0)) (buildScene defaultSettings frame st).sceneWorld
  where
    go (V2 ox oy) n = case n of
      Group (Transform (V2 gx gy) _ _) ns -> concatMap (go (V2 (ox + gx) (oy + gy))) ns
      Square (Transform (V2 x y) _ sz) c -> [(V2 (ox + x) (oy + y), sz, c)]
      _ -> []

frame :: Frame
frame = Frame (Viewport 1600 900 (16 / 9)) 20

overlay :: GameState -> [Node]
overlay = (.sceneOverlay) . buildScene defaultSettings frame

texts :: [Node] -> [(String, V2)]
texts = concatMap go
  where
    go (Group _ ns) = texts ns
    go (Text (Transform p _ _) _ _ cs) = [(map fst cs, p)]
    go _ = []

strings :: [Node] -> [String]
strings = map fst . texts

-- The blast -------------------------------------------------------------------------

-- | Fires and types through at a speed, with these Enemies, the Round's Streak at 5 and its Bonus at 1.
blasted :: Double -> [Enemy] -> GameState
blasted gap es = typeAll gap (step' Enter ((armed 1 es) { streak = 5, bonus = 1 }))

blastRows :: Test
blastRows = TestLabel "the blast" $ TestList
  [ "it removes every ordinary Enemy whose centre is within the radius, the edge counting, on screen or not" ~: do
      -- at a Typo the radius is 5
      let es = [foe 0 4.99, foe 1 5, foe 2 5.01, enemyAt 3 (0, -24) "off"]
          st = beat (step' (Key (wrongKey typoRound')) typoRound')
          typoRound' = step' Enter (armed 1 es)
      map (.enemyId) st.enemies @?= [2, 3]
      -- at the largest radius: 24 units below is off the screen (17.5 high) and still reached
      let big = blasted 0.1 [foe 0 20, enemyAt 1 (0, -24) "off", foe 2 27]
      map (.enemyId) big.enemies @?= [2]

  , "a bombed Enemy pays 1 plus the Bonus, and is not a Kill" ~: do
      let st = blasted 0.1 [foe 0 6, foe 1 7, foe 2 8]
      st.streak @?= 15
      st.roundPoints @?= 6
      (st.kills, st.longestStreak, st.runKills) @?= (0, 10, 10)
      st.enemies @?= []
      -- no Streak step for the blast itself
      let none = blasted 0.1 [foe 0 50]
      none.streak @?= 15
      map (.enemyId) none.enemies @?= [0]

  , "it pays like a Kill otherwise: More Points ranks, double Points and the fractions carried" ~: do
      let go = typeAll 0.1 . step' Enter
          ranked = go ((armed 1 [foe 0 6, foe 1 7, foe 2 8, foe 3 9, foe 4 10]) { streak = 5, bonus = 1, pointsRanks = 1 })
      -- the Bonus is 1, so each pays 2 x 1.2 = 2.4: five pay 12
      (ranked.roundPoints, ranked.pointsRemainder) @?= (12, 0)
      let doubled = go ((armed 1 [foe 0 3]) { streak = 5, bonus = 1, doubleLeft = 5 })
      doubled.roundPoints @?= 4
      let partial = go ((armed 1 [foe 0 6, foe 1 7]) { streak = 5, bonus = 1, pointsRanks = 1 })
      -- 2.4 then 2.4 more: 2 Points and 0.4 kept, then 2 more and 0.8 kept
      (partial.roundPoints, partial.pointsRemainder) @?= (4, 4 / 5)

  , "the Plus Signs fly for each whole Point" ~: do
      let st = blasted 0.1 [foe 0 6, foe 1 7]
      length st.killAnims @?= 2
      sum (map (.kaPoints) st.killAnims) @?= 4

  , "a Bolt Enemy gives nothing, a Power Enemy no Power" ~: do
      let bolt = (foe 0 6) { enemyBolt = True }
          st = blasted 0.1 [bolt]
      (st.roundPoints, st.roundBolts, st.boltsRemainder, st.enemies) @?= (0, 0, 0, [])
      let power p = (foe 0 6) { enemyPower = Just p }
          dbl = blasted 0.1 [power DoublePoints]
      dbl.doubleLeft @?= 0
      let hurt = (armed 1 [power Restore]) { lives = 1, maxLives = 3, streak = 5 }
      (typeAll 0.1 (step' Enter hurt)).lives @?= 1
      let frozen = typeAll 0.1 (step' Enter ((armed 1 [power Freeze, foe 1 3]) { streak = 5 }))
      frozen.enemies @?= []

  , "Mini-bosses and Bosses lose a Word, paid like a removed Enemy, and a last Word removes them" ~: do
      let mini i d = (foe i d) { enemyMini = Just Mini { mbLater = ["uvw"], mbToShow = [], mbDone = 0, mbTotal = 2, mbSpeed = 1, mbSlide = Nothing, mbBoss = False } }
          boss i d = (mini i d) { enemyMini = fmap (\m -> m { mbBoss = True }) (mini i d).enemyMini }
          st = blasted 0.1 [mini 0 3, boss 1 4, foe 2 5]
      map (.enemyId) st.enemies @?= [0, 1]
      map (.enemyWord) st.enemies @?= ["uvw", "uvw"]
      map (fmap (.mbDone) . (.enemyMini)) st.enemies @?= [Just 1, Just 1]
      assertBool "both slide back" (all (maybe False (\m -> m.mbSlide /= Nothing) . (.enemyMini)) st.enemies)
      st.roundPoints @?= 6
      let last' = (mini 0 3) { enemyMini = Just Mini { mbLater = [], mbToShow = [], mbDone = 1, mbTotal = 2, mbSpeed = 1, mbSlide = Nothing, mbBoss = False } }
          st2 = blasted 0.1 [last']
      (map (.enemyId) st2.enemies, st2.roundPoints) @?= ([], 2)

  , "play resumes at once: the next Tick moves what is left" ~: do
      let st = blasted 0.1 [foe 0 6, foe 1 30, enemyAt 2 (0, 40) "dig"]
          now = maybe 0 id st.lastTime
          later = tick (now + 1) st
          xOf s = [ e.enemyPos.vx | e <- s.enemies, e.enemyId == 1 ]
      st.challenge @?= Nothing
      map (.enemyId) st.enemies @?= [1, 2]
      xOf st @?= [30]
      xOf later @?= [29]
      assertBool "the clocks run" (later.stageClock > st.stageClock)

  , "the blast is a ring that grows and goes" ~: do
      let st = blasted 0.1 [foe 0 6]
          t0 = maybe 0 (.blStart) st.blast
          ringsAt dt = length [ () | (_, _, c) <- worldSquaresAt (t0 + dt) st, isOrange c ]
          isOrange (Colour r g b _) = let Colour r0 g0 b0 _ = hexColour "#ff9a3c" in (r, g, b) == (r0, g0, b0)
      assertBool "shown" (ringsAt 0.1 > 0)
      ringsAt 5 @?= 0
      (tick (t0 + 5) st).blast @?= Nothing
  ]

worldSquaresAt :: Double -> GameState -> [(V2, V2, Colour)]
worldSquaresAt t st = concatMap (go (V2 0 0)) (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) t) st).sceneWorld
  where
    go (V2 ox oy) n = case n of
      Group (Transform (V2 gx gy) _ _) ns -> concatMap (go (V2 (ox + gx) (oy + gy))) ns
      Square (Transform (V2 x y) _ sz) c -> [(V2 (ox + x) (oy + y), sz, c)]
      _ -> []

-- The HUD and the screen ------------------------------------------------------------

hudRows :: Test
hudRows = TestLabel "the HUD and the Challenge screen" $ TestList
  [ "the Bomb places are at the top left with \"Enter\" while one is held" ~: do
      let none = overlay (armed 0 [foe 0 6])
          one = overlay (armed 1 [foe 0 6])
          two = overlay (armed 2 [foe 0 6])
          orange sc = length [ () | (_, _, c) <- sqs sc, c == hexColour "#ff9a3c" ]
          sqs = concatMap go
          go (Group _ ns) = sqs ns
          go (Square (Transform p _ sz) c) = [(p, sz, c)]
          go _ = []
      assertBool "no Enter without a Bomb" ("Enter" `notElem` strings none)
      assertBool "Enter with one" ("Enter" `elem` strings one)
      orange none @?= 0
      assertBool "a Bomb drawn" (orange one > 0)
      orange two @?= 2 * orange one
      -- under the Bolt count, at the top left
      let place = [ p | ("Enter", p) <- texts one ]
          bolts = [ p | ("0", p) <- texts one ]
      case (place, bolts) of
        (V2 px py : _, V2 bx bY : _) -> assertBool "top left, under the Bolt count" (px < 0 && py < bY && bx < 0)
        _ -> assertFailure "no Enter or Bolts"

  , "there is a place for each Bomb that can be held, an outline where it is empty" ~: do
      let outline sc = length [ () | (_, _, c) <- squaresOf sc, c == hexColour "#7d8590" ]
          withCfg c n = (buildScene c frame ((armed n [foe 0 6]) { liveSettings = c })).sceneOverlay
          -- the Menu control's frame has the same grey, so count from the full row
          full = outline (overlay (armed 2 [foe 0 6]))
          empty n = outline (overlay (armed n [foe 0 6])) - full
      assertBool "an empty place drawn" (empty 1 > 0)
      empty 0 @?= 2 * empty 1
      outline (withCfg cfg { bombsHeld = 1 } 1) @?= full
      outline (withCfg cfg { bombsHeld = 3 } 1) - full @?= 2 * empty 1

  , "a Break leaves the Points, the Bolts and the Bomb places out" ~: do
      let ss = strings (overlay (inBreak 50))
      assertBool "the small Points word under the ship" ("Points" `elem` ss)
      assertBool "no Points line" ("Points 50" `notElem` ss)

  , "during a Challenge the HUD gives way to its screen: the title, the Words in two rows, a Typo note" ~: do
      let st = step' Enter (armed 1 [foe 0 6])
          ss = strings (overlay st)
          ws = map T.unpack (wordsNow st)
      mapM_ (\w -> assertBool w (w `elem` ss)) (["Bomb Challenge", "Type before the fuse arrives: a Typo sets it off at the lowest range", "0 wpm"] <> ws)
      assertBool "no Points" ("Points" `notElem` ss)
      assertBool "no Menu control" ("Menu" `notElem` ss)
      let ys = nub [ y | (t, V2 _ y) <- texts (overlay st), t `elem` ws ]
      length ys @?= 2
      assertBool "above the Player" (all (> 2) ys)
      let perRow = [ length [ () | (t, V2 _ y') <- texts (overlay st), t `elem` ws, y' == y ] | y <- ys ]
      perRow @?= [5, 5]

  , "the current Word is marked and its typed letters take the typed colour" ~: do
      let st = step' Enter (armed 1 [foe 0 6])
          w = T.unpack (top (wordsNow st))
          typed = step' (Key (top w)) st
          coloursOf s = [ map snd cs | Text _ _ _ cs <- flatten' (overlay s), map fst cs == w ]
          flatten' = concatMap (\n -> case n of Group _ ns -> flatten' ns; x -> [x])
      case (coloursOf st, coloursOf typed) of
        (c0 : _, c1 : _) -> do
          assertBool "the first letter changes" (top c0 /= top c1)
          assertBool "the rest do not" (drop 1 c0 == drop 1 c1)
        _ -> assertFailure "no current Word"
      -- a Word done is drawn dimmer
      let done = foldl' (flip step') st (map Key w)
      assertBool "done differs" (coloursOf done /= coloursOf typed)

  , "the words per minute and the range show under the Player" ~: do
      let fired = step' Enter (armed 1 [foe 0 40])
          st = foldl' (\s (t, c) -> step' (Key c) (tick t s)) fired (zip [100.4, 100.8 ..] (take 4 (T.unpack (top (wordsNow fired)))))
          ss = strings (overlay st)
      assertBool ("wpm in " <> show ss) (any (\s -> " wpm" `isSuffix` s && s /= "0 wpm") ss)
  ]
  where isSuffix a b = reverse a == take (length a) (reverse b)

-- The cards -------------------------------------------------------------------------

squaresOf :: [Node] -> [(V2, V2, Colour)]
squaresOf = concatMap go
  where
    go (Group _ ns) = squaresOf ns
    go (Square (Transform p _ sz) c) = [(p, sz, c)]
    go _ = []

-- | A card as the Break draws it at an aspect: its place on the screen, in HUD units.
placed :: Double -> Rect -> Rect
placed = placedRect BreakMenu

-- | The ship and its Lives (and the room the old Streak Meter took), which the HUD does not scale (HUD units).
shipFootprint :: Rect
shipFootprint = Rect 0.75 (-0.25) 8.5 3.3

overlaps :: Rect -> Rect -> Bool
overlaps a b = abs (a.rectX - b.rectX) < (a.rectW + b.rectW) / 2 && abs (a.rectY - b.rectY) < (a.rectH + b.rectH) / 2

aspects :: [Double]
aspects = [16 / 9, 1.6, 1, 0.75, 0.5, 21 / 9, 3]

cardRows :: Test
cardRows = TestLabel "the Break's cards" $ TestList
  [ "thirteen cards, each word starting differently from the others and from next (the first two letters, as extra Power Enemies share one with hull and drag)" ~: do
      length ([minBound .. maxBound] :: [Item]) @?= 13
      let ws = map itemWord breakItems
      length (nub (map (T.take 2) ws)) @?= length ws
      "bomb" `elem` ws @?= True

  , "no two cards touch and none touches the ship, at the default and narrow windows" ~: do
      sequence_
        [ do
            let rs = map (placed asp . cardRect) [minBound .. maxBound]
            assertBool ("cards overlap at " <> show asp) (and [ not (overlaps a b) | (i, a) <- zip [0 :: Int ..] rs, (j, b) <- zip [0 ..] rs, i < j ])
            assertBool ("a card touches the ship at " <> show asp) (not (any (overlaps shipFootprint) rs))
            -- inside the window, and under the Stage line and Menu control at the top
            let halfW = asp * hudViewHeight / 2
            assertBool ("inside at " <> show asp) (all (\r -> abs r.rectX + r.rectW / 2 <= halfW + 1e-9) rs)
            assertBool ("under the Stage line at " <> show asp) (all (\r -> r.rectY + r.rectH / 2 <= 10.5) rs)
        | asp <- aspects ]

  , "what the Break writes inside the ring stays clear of the ship too" ~: do
      sequence_
        [ do
            let boxes = [ placed asp (Rect breakInfoX breakLivesY 6 1), placed asp (Rect breakInfoX breakPointsY 6 1)
                        , placed asp (Rect 0 breakHintY 20 1), placed asp (Rect breakNextX breakNextY 6 2) ]
            assertBool ("inside the ring, clear of the ship at " <> show asp) (not (any (overlaps shipFootprint) boxes))
        | asp <- aspects ]

  , "the cards are drawn where the geometry says: the word of each card on its place" ~: do
      sequence_
        [ do
            let st = (inBreak 100) { viewAspect = asp }
                sc = buildScene defaultSettings (Frame (Viewport 1600 900 (realToFrac asp)) 20) st
                ts = textsAt (V2 0 0) (V2 1 1) sc.sceneOverlay
            sequence_
              [ case [ p | (t, p) <- ts, t == "[" ++ T.unpack (cardWord item) ++ "]" ] of
                  V2 x y : _ -> do
                    let c = cardRect item
                        k = menuScale BreakMenu asp
                        (cx, cy) = placeUnit BreakMenu asp (c.rectX, c.rectY)
                        -- the word is drawn in its slot, scaled about the slot's place
                        (ex, ey) = (cx + k * ((cardItem item).itemX - c.rectX), cy + k * ((cardItem item).itemY - c.rectY))
                    assertNear ("x of " <> show item) ex (realToFrac x)
                    assertNear ("y of " <> show item) ey (realToFrac y)
                  [] -> assertFailure ("no word " <> show item)
              | item <- [minBound .. maxBound], item `notElem` [HealItem, ChillItem, PushItem, DoubleItem] ]
        | asp <- [16 / 9, 0.5] ]

  , "a click on each card's screen place buys it, at the default and a narrow window" ~: do
      sequence_
        [ do
            let st = (inBreak 100) { viewAspect = asp }
                r = placed asp (cardRect Bomb)
                st' = step' (Press (0.5 + r.rectX / (hudViewHeight * asp)) (0.5 - r.rectY / hudViewHeight)) st
            (asp, st'.bombs) @?= (asp, 1)
        | asp <- aspects ]
  ]

-- | Every text of the nodes with its place on the screen, groups' offsets and scales applied.
textsAt :: V2 -> V2 -> [Node] -> [(String, V2)]
textsAt (V2 ox oy) (V2 sx sy) = concatMap go
  where
    go (Group (Transform (V2 gx gy) _ (V2 kx ky)) ns) = textsAt (V2 (ox + sx * gx) (oy + sy * gy)) (V2 (sx * kx) (sy * ky)) ns
    go (Text (Transform (V2 x y) _ _) _ _ cs) = [(map fst cs, V2 (ox + sx * x) (oy + sy * y))]
    go _ = []

-- Settings --------------------------------------------------------------------------

settingRows :: Test
settingRows = TestLabel "settings" $ TestList
  [ "the defaults are those of spec section 17" ~: do
      (defaultSettings.bombsHeld, defaultSettings.bombWords, defaultSettings.bombLettersMin, defaultSettings.bombLettersMax)
        @?= (2, 10, 3, 8)
      (defaultSettings.bombRadiusMin, defaultSettings.bombRadiusMax, defaultSettings.bombSpeedMax)
        @?= (5, 26.5, 150)
      (defaultSettings.bombPrice, defaultSettings.bombStep) @?= (25, 15)

  , "the price and the number held are read at the purchase" ~: do
      let c = cfg { bombPrice = 7, bombStep = 3, bombsHeld = 3 }
          step2 = step c wordsOf
          buy = foldl' (flip step2) ((inBreak 100) { liveSettings = c }) (map Key "bomb")
          buy3 = foldl' (\s _ -> foldl' (flip step2) s (map Key "bomb")) ((inBreak 100) { liveSettings = c }) ([1 .. 4] :: [Int])
      (buy.bombs, buy.pointsSpent) @?= (1, 7)
      (buy3.bombs, buy3.pointsSpent) @?= (3, 7 + 10 + 13)

  , "the number of Words and their letters are read when the Bomb is fired" ~: do
      let c = cfg { bombWords = 4, bombLettersMin = 5, bombLettersMax = 5 }
          ws = wordsNow (step c wordsOf Enter (armed 1 [foe 0 6]))
      length ws @?= 4
      assertBool "five letters" (all ((== 5) . T.length) ws)
      -- the two ends swap when set the wrong way round
      let swapped = wordsNow (step cfg { bombLettersMin = 4, bombLettersMax = 3 } wordsOf Enter (armed 1 [foe 0 6]))
      assertBool "within" (all (\w -> T.length w `elem` [3, 4]) swapped)

  , "the radius ends and the fuse's speed are read at the blast" ~: do
      let c = cfg { bombRadiusMin = 2, bombRadiusMax = 40, bombSpeedMax = 300 }
          step2 = step c wordsOf
          fired = step2 Enter (armed 1 [foe 0 6])
          cs = concatMap T.unpack (wordsNow fired)
          done = foldl' (\s (t, k) -> step2 (Key k) (step2 (Tick t) s)) fired (zip [100.1, 100.2 ..] cs)
      assertNear "highest" 40 (maybe 0 (.blRadius) done.blast)
      assertNear "a Typo uses the lowest" 2 (maybe 0 (.blRadius) (step c wordsOf (Tick 100.7) (step c wordsOf (Key (wrongKey typoRound)) typoRound)).blast)
  ]
