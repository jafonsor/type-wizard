-- | Bolt Enemies (spec sections 4, 7 and 18): the Stage's marked
-- Enemies, what they award, how the Bolts are kept and shown.
module BoltTests (boltTests, cfg, start, allPowers, rounds, spawnedIn', stageOf, quiet, type', lose) where

import Data.List (nub, sort)
import Data.Set qualified as Set
import Data.Text qualified as T
import Renderer
import Test.HUnit hiding (Node)

import Game.Power (builtPowers)
import Game.Save (Save, emptySave)
import Game.Save qualified as Sv
import Game.Layout (controlsHintText, menuHintText)
import Game.Scene (buildScene)
import Game.Settings (Field (..), Group (..), Settings (..), changes, defaultSettings, encodeSettings, fieldBounds, fields, renderDefaultsFile, savedBoltsSet)
import Game.Settings qualified as S
import Game.State
import Game.Summary (summaryRows)
import ScoringTests (scoredRound)
import StateTests (testWords)
import TestSupport (typeNext)
import TypingTests (enemyAt)

-- | Stage 11 alone, 40 s of it (Waves of 32 / 3 s), 60 words a minute, Words of
-- three letters (the test list has them), two Mini-bosses, a Boss and a 50%
-- extra share; Enemies are too slow to arrive.
cfg :: Settings
cfg = defaultSettings
  { startingLives = 100, gracePeriod = 10, startingStage = 11, stageMinis = replicate 18 2, stageBossWords = replicate 18 2, miniLongerChance = 0
  , stageLengths = replicate 18 40, stagePaces = replicate 18 60
  , stageWordLetters = replicate 18 3, stageSpeeds = replicate 18 0.01
  , stageExtraLetters = replicate 18 50
  , extraLettersMin = 3, extraLettersMax = 3 }

start :: Settings -> Seed -> GameState
start c seed = step c testWords (Start seed allPowers) initialState

-- | A save that owns every Power, as the tests of Power Enemies need.
allPowers :: Save
allPowers = emptySave { Sv.ownedPowers = Set.fromList builtPowers }

-- | The states of a Round of 0.1 s Ticks in which every Enemy is Killed after
-- each step (each state is as the step made it, before the Kill); Enter ends
-- each Break.
rounds :: Settings -> Seed -> [GameState]
rounds c seed = go (start c seed) (0 :: Int)
  where
    go st i = let s = step c testWords (Tick (100 + 0.1 * fromIntegral i)) st
                  emptied = s { enemies = [] }
              in s : go (if s.stageStatus == InBreak then typeNext c testWords emptied else emptied) (i + 1)

-- | What the states of one Stage spawned, in order: each Enemy once.
spawnedIn' :: Int -> [GameState] -> [Enemy]
spawnedIn' stage sts = concat [ [ e | e <- b.enemies, e.enemyId >= a.nextEnemyId ] | (a, b) <- zip sts (drop 1 sts), b.currentStage == stage, a.currentStage == stage ]

-- | The first Stage's states (the Round starts at the Stage and stays in it until the Break).
stageOf :: Settings -> Seed -> [GameState]
stageOf c seed = takeWhile (\s -> s.currentStage == c.startingStage) (rounds c seed)

bolts :: [Enemy] -> Int
bolts es = length (filter (.enemyBolt) es)

-- | The Round is lost at once: the last Life goes to an Enemy at the Player.
lose :: Settings -> GameState -> GameState
lose c st = step c testWords (Tick 1000) st { lives = 1, enemies = [enemyAt 99 (0.5, 0) "dog"], graceStart = Nothing }

-- | A Running Round holding one Bolt Enemy "cat" and ordinary ones after it.
withBolt :: Settings -> Save -> [Enemy] -> GameState
withBolt c sv es = scoredRound c sv es

boltCat :: Int -> (Double, Double) -> Enemy
boltCat i p = (enemyAt i p "cat") { enemyBolt = True }

type' :: Settings -> String -> GameState -> GameState
type' c cs st = foldl' (flip (step c testWords . Key)) st cs

quiet :: Settings
quiet = cfg { startingStage = 1, stageExtraLetters = replicate 18 0, stageMinis = replicate 18 0, stageLengths = replicate 18 86400, stagePaces = replicate 18 20, stageSpeeds = replicate 18 1 }

boltTests :: Test
boltTests = TestLabel "bolt enemies" $ TestList [markRows, awardRows, nutRows, savedRows, summaryRows', settingRows]

markRows :: Test
markRows = TestLabel "the marked Enemies" $ TestList
  [ "a Stage has 4 Bolt Enemies at the defaults, whatever the seed" ~:
      sequence_ [ bolts (spawnedIn' 11 (stageOf cfg seed)) @?= 4 | seed <- [1 .. 12] ]

  , "the number is the setting's (0, 1, 7) and each Stage of a Round has its full number" ~: do
      sequence_ [ bolts (spawnedIn' 11 (stageOf cfg { boltEnemies = n } 3)) @?= n | n <- [0, 1, 7] ]
      let sts = take 9000 (rounds cfg { startingStage = 3 } 5)
      map (\s -> bolts (spawnedIn' s sts)) ([3, 4, 5] :: [Int]) @?= [4, 4, 4]

  , "a Bolt Enemy takes the place of an ordinary spawn: the Words, places and number of spawns are those of a Stage without any" ~: do
      let strip e = (e.enemyId, e.enemyWord, e.enemyPos, e.enemyMini == Nothing)
          withB = spawnedIn' 11 (stageOf cfg 4)
          without = spawnedIn' 11 (stageOf cfg { boltEnemies = 0 } 4)
      map strip withB @?= map strip without
      assertBool "and some are marked" (bolts withB == 4)

  , "never a Mini-boss, a Boss or an Extra Enemy" ~: do
      let sts = stageOf cfg 6
          spawned = spawnedIn' 11 sts
      assertBool "the Stage has Mini-bosses and a Boss" (length [ () | e <- spawned, isMini e ] >= 3)
      [ e.enemyId | e <- spawned, isMini e, e.enemyBolt ] @?= []
      assertBool "and Extra Enemies" (sum (fmap (const 1) (extrasOf sts)) > 0)
      -- an Extra Enemy that comes due while a Bolt Enemy is due is not the one marked
      let s1 = step cfg testWords (Tick 100) ((start cfg 2) { boltPlan = [] })
          s2 = s1 { enemies = [], boltPlan = [0], extraPlan = [(0, 3)], sinceSpawn = 0, spawnWait = 50 }
          s3 = step cfg testWords (Tick 100.1) s2
      (map (.enemyBolt) s3.enemies, s3.boltPlan) @?= ([False], [0])

  , "the moments are in the Wave time, soonest first, and the plan is made when the Stage starts" ~: do
      let plan = (start cfg 1).boltPlan
      length plan @?= 4
      plan @?= sort plan
      assertBool "in the Waves" (all (\t -> t >= 0 && t < 32) plan)
      assertBool "random" (length (nub [ (start cfg seed).boltPlan | seed <- [1 .. 5] ]) > 1)

  , "planning leaves the Round's generator alone, so a seed's Words are the same with or without Bolt Enemies" ~:
      (start cfg 9).rng @?= (start cfg { boltEnemies = 0 } 9).rng

  , "the next Stage plans its own when it starts" ~: do
      let c = cfg { maxTickDt = 60 }
          over = typeNext c testWords (step c testWords (Tick 102) (step c testWords (Tick 100.5) ((start c 1) { enemies = [], stageClock = 1000, bossSpawned = True })))
      over.currentStage @?= 12
      length over.boltPlan @?= 4
  ]
  where extrasOf = map (.extrasSpawned) . take 1 . reverse

awardRows :: Test
awardRows = TestLabel "what a Bolt Enemy awards" $ TestList
  [ "it awards Bolts and no Points; the Kill and the Streak count as any Kill's" ~: do
      let st = type' quiet "cat" (withBolt quiet emptySave [boltCat 0 (6, 0)])
      (st.roundBolts, st.roundPoints, st.kills, st.streak) @?= (1, 0, 1, 1)

  , "it awards what it would have given in Points: 1 plus the Bonus" ~: do
      let st = type' quiet "cat" ((withBolt quiet emptySave [boltCat 0 (6, 0)]) { bonus = 3 })
      (st.roundBolts, st.roundPoints) @?= (4, 0)

  , "More Points count, and the Bolts have a remainder of their own: five awards of 1.2 pay 6 Bolts" ~: do
      let one i = boltCat i (6 + fromIntegral i * 0.5, 0)
          st0 = (withBolt quiet emptySave (map one [0 .. 4])) { pointsRanks = 1 }
          sts = scanl (\s _ -> type' quiet "cat" s) st0 [1 .. 5 :: Int]
      map (.roundBolts) sts @?= [0, 1, 2, 3, 4, 6]
      map (.boltsRemainder) sts @?= [0, 1 / 5, 2 / 5, 3 / 5, 4 / 5, 0]
      (last sts).roundPoints @?= 0
      (last sts).pointsRemainder @?= 0

  , "Points and Bolts keep separate remainders" ~: do
      let st0 = (withBolt quiet emptySave [enemyAt 0 (6, 0) "cat", boltCat 1 (7, 0)]) { pointsRanks = 1 }
          st = type' quiet "cat" (type' quiet "cat" st0)
      (st.roundPoints, st.roundBolts, st.pointsRemainder, st.boltsRemainder) @?= (1, 1, 1 / 5, 1 / 5)

  , "a Typo does not take its mark away" ~: do
      let st0 = withBolt quiet emptySave [boltCat 0 (6, 0)]
          typo = type' quiet "cx" st0
      (map (.enemyBolt) typo.enemies, typo.typos) @?= ([True], 1)
      let done = type' quiet "at" typo
      (done.roundBolts, done.roundPoints, done.enemies) @?= (1, 0, [])

  , "an ordinary Enemy still awards Points and no Bolts" ~: do
      let st = type' quiet "cat" (withBolt quiet emptySave [enemyAt 0 (6, 0) "cat"])
      (st.roundBolts, st.roundPoints) @?= (0, 1)
  ]

nutRows :: Test
nutRows = TestLabel "hex nuts" $ TestList
  [ "one hex nut per whole Bolt, and no Plus Sign" ~: do
      let st = type' quiet "cat" ((withBolt quiet emptySave [boltCat 0 (6, 0)]) { bonus = 3 })
          ks = st.killAnims
      (map (.kaBolt) ks, map (length . (.kaSigns)) ks, map (.kaPoints) ks) @?= ([True], [4], [4])
      (activePlusSigns (maybe 0 id st.lastTime + 1) st, activeNuts (maybe 0 id st.lastTime + 1) st) @?= (0, 4)

  , "a Bolt that is a fraction pays no nut" ~: do
      let c = quiet { pointsPerRank = -50 }
          st = type' c "cat" ((withBolt c emptySave [boltCat 0 (6, 0)]) { pointsRanks = 1 })
      (st.roundBolts, map (length . (.kaSigns)) st.killAnims, st.boltsRemainder) @?= (0, [0], 1 / 2)

  , "the HUD's Bolt count starts at the saved Bolts and follows the nuts: it rises as each lands" ~: do
      let st = type' quiet "cat" ((withBolt quiet emptySave { Sv.bolts = 40 } [boltCat 0 (6, 0)]) { bonus = 3 })
          k = case st.killAnims of { a : _ -> a; [] -> error "a Kill" }
          at' t = boltLine (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) t) st)
          landed = map at' [shotArrival k - 0.01, signEnd k (k.kaSigns !! 0) + 0.001, signEnd k (k.kaSigns !! 3) + 0.001]
      landed @?= (["40", "41", "44"] :: [String])
      -- the Points Counter is not touched by hex nuts
      pointsLine (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) (shotArrival k + 0.01)) st) @?= "0"

  , "the Bolt Enemy shows a hex nut above its dart, the ordinary one does not" ~: do
      let nodesFor es = length (flatNodes (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) 20) (withBolt quiet emptySave es)).sceneWorld)
      assertBool "more nodes with the nut" (nodesFor [boltCat 0 (6, 0)] > nodesFor [enemyAt 0 (6, 0) "cat"])
  ]
  where
    -- the HUD's lines in order: Points, the Points Counter, ..., the Bolt count, Menu
    boltLine sc = last (takeWhile (/= "Menu") (strs sc))
    pointsLine sc = case dropWhile (/= "Points") (strs sc) of
      _ : n : _ -> n
      _ -> ""
    strs sc = [ s | Text _ _ _ cs <- concatMap flatten sc.sceneOverlay, let s = map fst cs, s /= controlsHintText, s /= menuHintText ]
    flatNodes = concatMap flatten
    flatten n = case n of
      Group _ ns -> concatMap flatten ns
      _ -> [n]

savedRows :: Test
savedRows = TestLabel "saved the moment they are earned" $ TestList
  [ "a Kill of a Bolt Enemy changes the saved progress, and it holds the Bolts the Round started with and those earned" ~: do
      let st0 = (withBolt quiet emptySave { Sv.bolts = 10 } [boltCat 0 (6, 0)]) { bonus = 3 }
          st = type' quiet "cat" st0
      progressChanged st0 st @?= True
      (progressSave st emptySave { Sv.bolts = 10 }).bolts @?= 14
      st.boltsAtStart @?= 10

  , "what the page keeps, Kill after Kill, then losing, then leaving, is all there" ~: do
      let st0 = withBolt quiet emptySave { Sv.bolts = 10 } [boltCat 0 (6, 0), boltCat 1 (7, 0), enemyAt 2 (8, 0) "cat"]
          killed = scanl (\s _ -> type' quiet "cat" s) st0 [1 .. 3 :: Int]
          lost = lose quiet (last killed)
          left = leaveToStart lost
          route = killed <> [lost, left]
          page sv (a, b) = if progressChanged a b then progressSave b sv else sv
          saves = scanl page emptySave { Sv.bolts = 10 } (zip route (drop 1 route))
      map (.bolts) saves @?= [10, 11, 12, 12, 12, 12]
      (last saves).bolts @?= 12

  , "a lost Round's Bolts are kept; leaving by Escape keeps them too" ~: do
      let st = type' quiet "cat" (withBolt quiet emptySave { Sv.bolts = 5 } [boltCat 0 (6, 0)])
          out = foldl' (flip (step quiet testWords)) st [Escape, Key 'q', Key 'u', Key 'i', Key 't']
          page sv (a, b) = if progressChanged a b then progressSave b sv else sv
      (out.phase, progressChanged st out) @?= (Idle, False)
      (page emptySave { Sv.bolts = 5 } (withBolt quiet emptySave { Sv.bolts = 5 } [boltCat 0 (6, 0)], st)).bolts @?= 6

  , "the saved Bolts are not lowered by saving (a shortcut may have raised them)" ~: do
      let st = type' quiet "cat" (withBolt quiet emptySave { Sv.bolts = 1 } [boltCat 0 (6, 0)])
      (progressSave st emptySave { Sv.bolts = 500 }).bolts @?= 500
  ]

summaryRows' :: Test
summaryRows' = TestLabel "the Round Summary" $ TestList
  [ "the Summary shows the Bolts earned, second after the Points" ~: do
      let st = lose quiet (type' quiet "cat" ((withBolt quiet emptySave [boltCat 0 (6, 0)]) { bonus = 3 }))
      fmap (.resBolts) st.roundResult @?= Just 4
      fmap (take 2 . map (\(k, _, v) -> (k, v)) . summaryRows) st.roundResult @?= Just [("points", "0"), ("bolts", "4")]
      let sc = buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) 20) st
      assertBool "drawn" ("Bolts: 4" `elem` [ map fst cs | Text _ _ _ cs <- concatMap flat sc.sceneOverlay ])
  ]
  where flat n = case n of { Group _ ns -> concatMap flat ns; _ -> [n] }

fieldOf :: T.Text -> Field
fieldOf key = case [ x | x <- fields, x.fieldKey == key ] of
  f : _ -> f
  [] -> error ("no field " <> T.unpack key)

settingRows :: Test
settingRows = TestLabel "settings" $ TestList
  [ "Bolt Enemies per Stage: 4 by default, 0 to 100, in the defaults file" ~: do
      let f = fieldOf "boltEnemies"
      (defaultSettings.boltEnemies, f.fieldGroup) @?= (4, Spawning)
      case f.fieldSpec of
        S.Num n -> fieldBounds n defaultSettings @?= (0, 100)
        S.Colour _ -> assertFailure "a number"
      assertBool "in the file" ("boltEnemies" `T.isInfixOf` renderDefaultsFile defaultSettings)

  , "the number is read when a Stage starts: a change mid-Stage leaves the plan, the next Stage has the new number" ~: do
      let st = start cfg 1
          mid = step cfg { boltEnemies = 9 } testWords (Tick 100) st
      length mid.boltPlan + bolts mid.enemies @?= 4
      let c = cfg { boltEnemies = 9, maxTickDt = 60 }
          over = typeNext c testWords (step c testWords (Tick 102) (step c testWords (Tick 100.5) (mid { enemies = [], stageClock = 1000, bossSpawned = True })))
      length over.boltPlan @?= 9

  , "the saved Bolts are a testing shortcut: 0 by default, 0 to a billion, kept out of the defaults file" ~: do
      let f = fieldOf "savedBolts"
      (defaultSettings.savedBolts, f.fieldGroup, f.fieldInDefaultsFile) @?= (0, Testing, False)
      case f.fieldSpec of
        S.Num n -> fieldBounds n defaultSettings @?= (0, 1000000000)
        S.Colour _ -> assertFailure "a number"
      assertBool "not in the file" (not ("savedBolts" `T.isInfixOf` renderDefaultsFile defaultSettings))
      encodeSettings defaultSettings { savedBolts = 50 } @?= "{\"savedBolts\":50}"
      map (.changeKey) (changes defaultSettings { savedBolts = 50 }) @?= ["savedBolts"]

  , "an edit that takes the saved Bolts above 0 sets the saved progress; 0, no change and a reset do not" ~: do
      let d = defaultSettings
      (savedBoltsSet d d { savedBolts = 500 }, savedBoltsSet d { savedBolts = 500 } d { savedBolts = 70 }) @?= (Just 500, Just 70)
      (savedBoltsSet d { savedBolts = 500 } d, savedBoltsSet d d, savedBoltsSet d { savedBolts = 5 } d { savedBolts = 5 }) @?= (Nothing, Nothing, Nothing)
      Sv.withBolts 500 emptySave { Sv.won = True } @?= emptySave { Sv.won = True, Sv.bolts = 500 }
      (Sv.withBolts (-4) emptySave).bolts @?= 0
      (Sv.withBolts 5000000000 emptySave).bolts @?= Sv.countCeiling

  , "the Round does not read the saved Bolts setting" ~:
      (start cfg 1) @?= (start cfg { savedBolts = 999 } 1) { liveSettings = cfg }
  ]
