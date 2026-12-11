-- | The staged URL (ticket 39): each parameter sets its field, values are
-- clamped, invalid ones are ignored, the Enemy named is first, and nothing is
-- saved.
module StagedTests (stagedTests) where

import Data.Map.Strict qualified as Map
import Data.Set qualified as Set
import Data.Text (pack)
import Test.HUnit

import Game.Charge (Charge (..))
import Game.Menu (MenuKind (..))
import Game.Rhythm (Rhythm (..))
import Game.Power qualified as P
import Game.Save (CometKind (..), Save (..), Upgrade (..), emptySave)
import Game.Settings (Settings (..), stageCount)
import Game.Staged
import Game.State
import Data.Text qualified as T
import Game.Words (Words, mkWords)
import StateTests (tinyCfg)

-- | Words of 3 to 14 letters, four for each start letter and length (a Boss
-- draws several, so the test list has to be wide).
wordsOf :: Words
wordsOf = mkWords
  [ T.pack (c : replicate (n - 3) 'a' <> e) | n <- [3 .. 14 :: Int], c <- ['a' .. 'z'], e <- ["aa", "ab", "ba", "bb"] ]

cfg :: Settings
cfg = tinyCfg { hangarLifeRanks = 2, hangarGraceRanks = 3, bombsHeld = 3, cometRanks = 3, stageBossWords = replicate 18 3, startingLives = 3, lifePerRank = 2 }

stage :: String -> GameState
stage q = stagedState cfg wordsOf 99 (parseStaged cfg (pack q))

-- | The state after the first Tick, so the Enemy staged first has spawned.
play1 :: GameState -> GameState
play1 = step cfg wordsOf (Tick 1) . step cfg wordsOf (Tick 0)

stagedTests :: Test
stagedTests = TestLabel "staged" $ TestList
  [ "no parameter: a Round at the Starting Stage, nothing applied" ~: do
      let st = stage "?hook"
      st.phase @?= Running
      st.currentStage @?= 1
      st.stagedWith @?= []

  , "stage, lives, seed, streak, bolts set their fields" ~: do
      let st = stage "?stage=5&lives=2&streak=45&bolts=33"
      st.currentStage @?= 5
      st.lives @?= 2
      st.streak @?= 45
      st.savedProgress.bolts @?= 33
      st.boltsAtStart @?= 33
      (stage "?seed=7").rng @?= (stage "?seed=7").rng
      assertBool "seed changes the game" ((stage "?seed=7").rng /= (stage "?seed=8").rng)
      st.stagedWith @?= map pack ["stage=5", "lives=2", "streak=45", "bolts=33"]

  , "bonus sets the Bonus, apart from the Streak" ~: do
      let st = stage "?bonus=3"
      (st.bonus, st.streak) @?= (3, 0)
      let both = stage "?bonus=3&streak=2"
      (both.bonus, both.streak) @?= (3, 2)

  , "charge sets the fill (in Steps, 0 to 20) with the Sticky Fill and the HUD's lens on it; rhythm fills the Rhythm (seconds)" ~: do
      let st = stage "?charge=7.5&rhythm=3"
      (st.charge.chFill, st.charge.chSticky, st.lensAt) @?= (7.5, 7.5, 7.5)
      st.rhythm.rhFill @?= 3
      (stage "?charge=99").charge.chFill @?= 20
      (stage "?charge=-2").charge.chFill @?= 0
      (stage "?rhythm=-1").rhythm.rhFill @?= 0
      st.stagedWith @?= map pack ["charge=7.5", "rhythm=3.0"]

  , "upgrades are Hangar ranks that count in the Round" ~: do
      let st = stage "?upgrades=maxLife:2,gracePeriod:1"
      Map.toList st.hangarRanks @?= [(MaxLife, 2), (GracePeriod, 1)]
      st.maxLives @?= 3 + 2 * 2
      st.lives @?= st.maxLives
      Map.keys st.savedProgress.hangar @?= [MaxLife, GracePeriod]

  , "bombs, Comets and double Points are owned" ~: do
      let st = stage "?bombs=2&comets=shockwave,freeze:2&powers=double"
      st.bombs @?= 2
      st.cometsBought @?= Map.fromList [(Shockwave, 0), (Freeze, 2)]
      st.savedProgress.unlockedComets @?= Set.fromList [Shockwave, Freeze]
      assertBool "double running" (st.doubleLeft > 0)

  , "caps=on shows the Caps Lock line" ~: do
      (stage "?caps=on").capsLock @?= True
      (stage "?caps=off").capsLock @?= False

  , "points and earned Bolts are the Round's so far" ~: do
      let st = stage "?points=40&earned=12"
      st.roundPoints @?= 40
      st.roundBolts @?= 12

  , "every value is clamped" ~: do
      (stage "?stage=99").currentStage @?= stageCount
      (stage "?stage=-4").currentStage @?= 1
      (stage "?lives=999").lives @?= 3
      (stage "?upgrades=maxLife:9").hangarRanks @?= Map.fromList [(MaxLife, 2)]
      (stage "?upgrades=maxLife:9").stagedWith @?= [pack "upgrades=maxLife:2"]
      (stage "?bombs=50").bombs @?= 3
      (stage "?comets=jackpot:9").cometsBought @?= Map.fromList [(Jackpot, 3)]
      (stage "?bolts=99999999999").savedProgress.bolts @?= 1_000_000_000
      (stage "?streak=-5").streak @?= 0

  , "unknown and invalid parameters are ignored" ~: do
      let st = stage "?hook&stage=abc&lives=0&lives=x&fly=1&phase=moon&spawn=cat&upgrades=nope:1,maxLife&comets=zzz&bombs=&seed=-3&powers=freeze"
      st.stagedWith @?= []
      st.currentStage @?= 1
      st.lives @?= 3
      st.hangarRanks @?= Map.empty

  , "phase=break and outpost: the Break menu, outpost with Points" ~: do
      (stage "?phase=break").stageStatus @?= InBreak
      let o = stage "?phase=outpost&points=50"
      o.stageStatus @?= InBreak
      menuKind o @?= Just BreakMenu
      o.roundPoints @?= 50

  , "a parameter given twice: the later one applies" ~: do
      let st = stage "?stage=2&stage=5&lives=3&lives=2"
      st.currentStage @?= 5
      st.lives @?= 2

  , "phase=hangar: the Hangar on show over the start page, with the ranks" ~: do
      let st = stage "?phase=hangar&bolts=20&upgrades=maxLife:1"
      st.phase @?= Idle
      menuKind st @?= Just HangarMenu
      st.savedProgress.bolts @?= 20
      -- the hook says what was applied, in the Hangar as in a Round
      st.stagedWith @?= map pack ["phase=hangar", "bolts=20", "upgrades=maxLife:1"]

  , "phase=over and won" ~: do
      let o = stage "?phase=over"
      o.phase @?= Over
      menuKind o @?= Just SummaryMenu
      let w = stage "?phase=won&earned=9"
      w.phase @?= Over
      menuKind w @?= Just SummaryMenu
      fmap (.resWon) w.roundResult @?= Just True
      fmap (.resBolts) w.roundResult @?= Just 9
      fmap (.resStage) w.roundResult @?= Just stageCount

  , "spawn=boss: the Boss is the first Enemy" ~: do
      let st = play1 (stage "?stage=3&spawn=boss")
      map isBoss st.enemies @?= [True]
      st.bossSpawned @?= True

  , "spawn=power: a Power Enemy first; spawn=power:freeze names the kind" ~: do
      let st = play1 (stage "?spawn=power")
      assertBool "a Power Enemy" (any ((/= Nothing) . (.enemyPower)) st.enemies)
      map (.enemyPower) (play1 (stage "?spawn=power:freeze")).enemies @?= [Just P.Freeze]
      map (.enemyPower) (play1 (stage "?spawn=power:pushback")).enemies @?= [Just P.PushBack]
      assertBool "without it no Power first" (all ((== Nothing) . (.enemyPower)) (play1 (stage "?stage=1")).enemies)

  , "nothing is written to the page's saved progress: the staged Save is the state's own" ~: do
      -- the staged state never reports a progress change for the page to store
      let st = stage "?stage=7&bolts=5"
          st' = play1 st
      progressChanged st st' @?= False
      -- the progress it holds (what a save would write) has no Furthest Stage or win
      st.savedProgress.furthestStage @?= Nothing
      st.savedProgress.won @?= False
      (stage "?phase=won").savedProgress.won @?= False
      (stage "?phase=won").savedProgress.furthestStage @?= Nothing
      (stage "?bolts=5").savedProgress /= emptySave @?= True
  ]
