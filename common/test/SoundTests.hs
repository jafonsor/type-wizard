-- | The sound events the step reports (spec "Sound" sections 2 and 4): what a
-- Kill emits and when, that the list is emptied by the next input, and the
-- Bonus-to-pitch function of the Shot fired.
module SoundTests (soundTests) where

import Data.Text qualified as T
import Test.HUnit

import Game.Bomb (Challenge (..), fuseTime)
import Game.Charge (Charge (..))
import Game.Power (Power (..))
import Game.Power qualified as P
import Game.Save (CometKind (..), emptySave)
import Game.Save qualified as Sv
import Game.Settings (Settings (..))
import Game.Sound
import Game.State
import StateTests (handPlaced, testWords, tinyCfg)

cfg :: Settings
cfg = tinyCfg { shotDuration = 0.12 }

-- | A quiet Round holding these Enemies.
roundOf :: [Enemy] -> GameState
roundOf es = handPlaced es (step cfg testWords (Start 1 emptySave) initialState)

head' :: [KillAnim] -> KillAnim
head' = \case { (k : _) -> k; [] -> error "no kill record" }

cat :: Enemy
cat = plainEnemy 0 (Vec2 6 0) "cat" 1

-- | The state after typing the letters.
typed :: String -> GameState -> GameState
typed cs st = foldl' (flip (step cfg testWords . Key)) st cs

-- | What the last key of the Word reported: (kind, delay) in order.
killed :: Enemy -> [(SoundKind, Double)]
killed e = combat (report (typed "cat" (roundOf [e])))

report :: GameState -> [(SoundKind, Double)]
report st = [ (s.soundKind, s.soundDelay) | s <- st.soundOut ]

-- | A Kill's own sounds, without the pickups that follow the Plus Signs.
combat :: [(SoundKind, Double)] -> [(SoundKind, Double)]
combat = filter ((`notElem` [PointsCollected, BoltCollected]) . fst)

mini :: Bool -> Enemy
mini boss = cat { enemyMini = Just Mini { mbLater = [], mbToShow = [], mbDone = 0, mbTotal = 1, mbSpeed = 1, mbSlide = Nothing, mbBoss = boss } }

-- | A Round in its Break holding these Points and Lives (3 at most).
shopWith :: Int -> Int -> GameState
shopWith pts lv = (roundOf []) { stageStatus = InBreak, currentStage = 3, roundPoints = pts, lives = lv, maxLives = 3 }

soundTests :: Test
soundTests = TestLabel "sound" $ TestList
  [ "a Kill's Plus Sign reaches the counter at its own time: one Points collected per sign" ~: do
      let st = typed "cat" (roundOf [cat])
          a = head' st.killAnims
      length a.kaSigns @?= 1
      [ (s.soundKind, s.soundDelay) | s <- st.soundOut, s.soundKind == PointsCollected ]
        @?= [ (PointsCollected, signEnd a p - a.kaStart) | p <- a.kaSigns ]

  , "a Bolt Enemy's nuts sound as Bolt collected, not Points collected" ~: do
      let st = typed "cat" (roundOf [cat { enemyBolt = True }])
          kinds = map (.soundKind) st.soundOut
      assertBool "bolt" (BoltCollected `elem` kinds)
      assertBool "no points" (PointsCollected `notElem` kinds)

  , "the Charge Step up sounds the new Step on a rise only, the highest of a jump" ~: do
      stepUp 3 4 @?= Just (SoundEvent ChargeStepUp 4 0)
      stepUp 3 9 @?= Just (SoundEvent ChargeStepUp 9 0)
      stepUp 4 4 @?= Nothing
      stepUp 9 3 @?= Nothing

  , "a correct letter that fills the Charge into the next Step sounds it; a fall is silent" ~: do
      let near = (roundOf [cat]) { charge = Charge 0.99 0.99 0 }
          up = typed "c" near
      [ s | s <- up.soundOut, s.soundKind == ChargeStepUp ] @?= [SoundEvent ChargeStepUp 2 0]
      let low = typed "c" (roundOf [cat])
      assertBool "same Step" (ChargeStepUp `notElem` map (.soundKind) low.soundOut)
      -- a Typo drops the fill, not the Sticky Fill: still no sound
      assertBool "no fall sound" (ChargeStepUp `notElem` map (.soundKind) (typed "cx" near).soundOut)

  , "a Typo sounds the Typo at once, with Bonus lost when it clears a Bonus above 0" ~: do
      report (typed "cx" (roundOf [cat])) @?= [(Typo, 0)]
      report (typed "cx" (roundOf [cat]) { bonus = 30 }) @?= [(Typo, 0), (BonusLost, 0)]
      map (.soundParam) (typed "cx" (roundOf [cat])).soundOut @?= [0]

  , "a further wrong letter while Locked repeats the Typo at half gain, with no Bonus lost" ~: do
      let locked = typed "cx" (roundOf [cat])
          again = typed "y" locked
      [ (s.soundKind, s.soundParam, s.soundDelay) | s <- again.soundOut ] @?= [(Typo, 1, 0)]

  , "a Hit sounds Player Hit, the last Life's too" ~: do
      let hit lv = step cfg testWords (Tick 1000) (roundOf [plainEnemy 0 (Vec2 0.5 0) "dog" 1]) { lives = lv, maxLives = 3, graceStart = Nothing }
      map (.soundKind) (hit 2).soundOut @?= [PlayerHit]
      assertBool "last Life" (PlayerHit `elem` map (.soundKind) (hit 1).soundOut)

  , "a Restore Power's Kill sounds Life restored when a Life is empty, not when full" ~: do
      let restore lv = typed "cat" (roundOf [cat { enemyPower = Just Restore }]) { lives = lv, maxLives = 3 }
      assertBool "filled" (LifeRestored `elem` map (.soundKind) (restore 1).soundOut)
      assertBool "wasted" (LifeRestored `notElem` map (.soundKind) (restore 3).soundOut)

  , "a Kill emits Shot fired at once, then the Impact and the explosion at the Shot's flight time" ~:
      killed cat @?= [(ShotFired, 0), (ImpactOrdinary, 0.12), (EnemyExplosion, 0.12)]

  , "the Shot's delay is the duration the Kill's record fixed, not a later setting" ~: do
      let st = typed "cat" (roundOf [cat])
      map (.kaShotDur) st.killAnims @?= [0.12]

  , "nothing is reported before the last letter" ~:
      report (typed "ca" (roundOf [cat])) @?= []

  , "one input later soundOut is empty again" ~: do
      let st = typed "cat" (roundOf [cat])
      report (step cfg testWords (Tick 11) st) @?= []
      report (typed "z" st) @?= []

  , "a Mini-boss's Word that is not its last is an armour hit: no explosion" ~: do
      let m = cat { enemyMini = Just Mini { mbLater = ["dog"], mbToShow = [], mbDone = 0, mbTotal = 2, mbSpeed = 1, mbSlide = Nothing, mbBoss = False } }
      killed m @?= [(ShotFired, 0), (ImpactArmour, 0.12)]

  , "a Mini-boss's last Word is a kill with the explosion" ~:
      killed (mini False) @?= [(ShotFired, 0), (ImpactMiniKill, 0.12), (EnemyExplosion, 0.12)]

  , "a Boss's Word that is not its last is an armour hit" ~: do
      let b = (mini True) { enemyMini = Just Mini { mbLater = ["dog"], mbToShow = [], mbDone = 0, mbTotal = 2, mbSpeed = 1, mbSlide = Nothing, mbBoss = True } }
      killed b @?= [(ShotFired, 0), (ImpactArmour, 0.12)]

  , "a Comet, a Bolt Enemy and a Power Enemy each have their Impact" ~: do
      map fst (killed cat { enemyComet = Just (Comet Shockwave False) }) @?= [ShotFired, ImpactComet, EnemyExplosion, CometShockwave]
      map fst (killed cat { enemyBolt = True }) @?= [ShotFired, ImpactBolt, EnemyExplosion]
      map fst (killed cat { enemyPower = Just Restore }) @?= [ShotFired, ImpactPower, EnemyExplosion, PowerPicked]

  , "the Shot fired carries p of the Bonus at the Kill; the other events carry 0" ~: do
      let st = typed "cat" (roundOf [cat]) { bonus = 30 }
      [ s.soundParam | s <- st.soundOut, s.soundKind `notElem` [PointsCollected, BoltCollected] ] @?= [0.5, 0, 0]

  , "the inputs of one batch keep the sounds of all of them" ~: do
      let st = stepBatch cfg testWords (map Key "cat" <> [Tick 11, Escape]) (roundOf [cat])
      length (filter ((/= PointsCollected) . (.soundKind)) st.soundOut) @?= 3
      report (stepBatch cfg testWords [Tick 12] st) @?= []

  , "p is 0 at no Bonus, 1/2 at 30, 100/130 at 100 and stays below 1" ~: do
      (shotParam 0, shotParam 30, shotParam 100) @?= (0, 0.5, 100 / 130)
      assertBool "below 1" (shotParam 1000000 < 1)
      assertBool "negative Bonus reads as none" (shotParam (-5) == 0)
  
  , "a paused Round emits no sounds from any input, and the key that wakes it none" ~: do
      let frozen = step cfg testWords Blur (roundOf [cat])
      frozen.paused @?= True
      mapM_ (\i -> report (step cfg testWords i frozen) @?= [])
        [Tick 11, Key 'c', Tab, Click, Space True, Focus]
      report (typed "cat" frozen) @?= []

  , "the key click is muted while a Round is paused or sped up, not in play or on the start page" ~: do
      let live = roundOf [cat]
      keyClickMuted live @?= False
      keyClickMuted (step cfg testWords Blur live) @?= True
      keyClickMuted (step cfg testWords (Space True) live) @?= True
      keyClickMuted (step cfg testWords (Space False) (step cfg testWords (Space True) live)) @?= False
      keyClickMuted (step cfg testWords (SettingsPanel True) live) @?= True
      keyClickMuted initialState @?= False

  , "a Comet's effect sounds at its Impact (the Shot's arrival), by kind" ~: do
      let comet k = killed cat { enemyComet = Just (Comet k False) }
      comet Shockwave @?= [(ShotFired, 0), (ImpactComet, 0.12), (EnemyExplosion, 0.12), (CometShockwave, 0.12)]
      map fst (comet Sv.Freeze) @?= [ShotFired, ImpactComet, EnemyExplosion, CometFreeze]
      map fst (comet Jackpot) @?= [ShotFired, ImpactComet, EnemyExplosion, CometJackpot]
      -- a Comet that a Typo spoiled does nothing
      map fst (killed cat { enemyComet = Just (Comet Sv.Freeze True) }) @?= [ShotFired, ImpactComet, EnemyExplosion]

  , "a Power Enemy's Kill sounds Power picked up after the trill, the Power's kind as the param" ~: do
      let picked p = [ (s.soundParam, s.soundDelay) | s <- (typed "cat" (roundOf [cat { enemyPower = Just p }])).soundOut, s.soundKind == PowerPicked ]
      picked Restore @?= [(0, 0.12 + powerNoteDelay)]
      map (map fst . picked) [DoublePoints, P.Freeze, PushBack] @?= [[1], [2], [3]]
      assertBool "after the trill" (powerNoteDelay >= 0.2)
      assertBool "none for an ordinary Kill" (PowerPicked `notElem` map fst (killed cat))

  , "Life restored comes with the Power's note at the Shot's arrival, not at the key" ~: do
      let st = typed "cat" (roundOf [cat { enemyPower = Just Restore }]) { lives = 1, maxLives = 3 }
      [ s.soundDelay | s <- st.soundOut, s.soundKind == LifeRestored ] @?= [0.12 + powerNoteDelay]

  , "Upgrade bought sounds when the purchase's Shot arrives" ~: do
      let st = typed "hull" (shopWith 100 2)
      [ (s.soundKind, s.soundDelay) | s <- st.soundOut ] @?= [(UpgradeBought, 0.12)]

  , "Cannot buy sounds at once on a word typed that cannot be bought" ~: do
      let poor = typed "hull" (shopWith 15 2)
      [ (s.soundKind, s.soundDelay) | s <- poor.soundOut ] @?= [(CannotBuy, 0)]
      map (.soundKind) (typed "repair" (shopWith 500 3)).soundOut @?= [CannotBuy]

  , "a menu word completed sounds Menu word confirmed, once, at the last letter" ~: do
      report (typed "sett" initialState) @?= []
      report (typed "settings" initialState) @?= [(MenuConfirmed, 0)]
      map (.soundKind) (typed "next" (shopWith 0 3)).soundOut @?= [MenuConfirmed]

  , "the Settings menu's own words keep their sample, with no Menu word confirmed" ~: do
      let menu = typed "settings" initialState
      report (typed "louder" menu) @?= []
      report (typed "sound" menu) @?= []
  
  , "the Bomb fired sounds at the Enter, and nothing else yet" ~: do
      report fired @?= [(BombFired, 0)]
      report (fire (armedRound { bombs = 1, enemies = [] })) @?= []

  , "the fuse ticks every 0.25 s at first and faster as it burns" ~: do
      let ts = fuseTickTimes fired
      assertBool ("ticks: " <> show (take 3 ts)) (length ts >= 4)
      near "the first tick at 0.25 s" 0.25 (first0 ts)
      let gaps = zipWith (-) (drop 1 ts) ts
      assertBool ("gaps shrink: " <> show gaps) (last gaps < 0.8 * first0 gaps && maximum gaps < first0 gaps + 0.02)
      assertBool "never faster than 0.1 s" (all (>= 0.1 - 0.02) gaps)

  , "no fuse tick before a quarter second, none on a paused or typo beat" ~: do
      report (step bombCfg testWords (Tick (fireTime + 0.2)) fired) @?= []
      let beat = step bombCfg testWords (Key (wrongOf fired)) fired
      [ k | (k, _) <- report (step bombCfg testWords (Tick (fireTime + 0.3)) beat) ] @?= []

  , "a wrong letter in the Bomb Challenge sounds the Typo at once" ~: do
      report (step bombCfg testWords (Key (wrongOf fired)) fired) @?= [(Typo, 0)]

  , "fuseTickCount: 0 at the start, one at 0.25 s, never goes down, tick rate speeds up" ~: do
      fuseTickCount 20 0 @?= 0
      fuseTickCount 20 0.24 @?= 0
      fuseTickCount 20 0.26 @?= 1
      assertBool "monotone" (and [ fuseTickCount 20 a <= fuseTickCount 20 (a + 0.01) | a <- [0, 0.01 .. 19.9] ])
      assertBool "faster later" (fuseTickCount 20 20 - fuseTickCount 20 19 > fuseTickCount 20 1 - fuseTickCount 20 0)

  , "the Bomb explosion sounds at the blast with the range Step, from the whole Challenge typed" ~: do
      let done = typeChallenge fired
      [ (k, d) | (k, d) <- report done, k == BombExplosion ] @?= [(BombExplosion, 0)]
      [ s.soundParam | s <- done.soundOut, s.soundKind == BombExplosion ] @?= [20]

  , "the Bomb explosion at the fuse's end carries the Step reached, at a Typo the lowest" ~: do
      let burnt = step bombCfg testWords (Tick (fireTime + 100000)) fired
      [ s.soundParam | s <- burnt.soundOut, s.soundKind == BombExplosion ] @?= [1]
      let beat = step bombCfg testWords (Key (wrongOf fired)) fired
          after = step bombCfg testWords (Tick (fireTime + 1)) beat
      [ s.soundParam | s <- after.soundOut, s.soundKind == BombExplosion ] @?= [1]
      assertBool "no explosion before the beat ends" (BombExplosion `notElem` map fst (report beat))

  , "Enemies killed by the Bomb are silent: only the explosion sounds" ~: do
      let done = typeChallenge fired
      map fst (report done) `shouldNotContainAny` [ShotFired, ImpactOrdinary, EnemyExplosion]

  , "a Boss entering sounds Boss spawn, once, and an ordinary Enemy spawning does not" ~: do
      let late = (roundOf []) { liveSettings = bossCfg, stageClock = 100, bossSpawned = False, spawnWait = 0, sinceSpawn = 1000, lastTime = Just 100 }
          boss = step bossCfg testWords (Tick 100.1) late
      assertBool "a Boss is on the field" (any isBoss boss.enemies)
      [ k | (k, _) <- report boss ] @?= [BossSpawn]
      let calm = (roundOf []) { liveSettings = bossCfg { stageLengths = replicate 18 86400 }, spawnWait = 0, sinceSpawn = 1000, lastTime = Just 100 }
          ordinary = step bossCfg { stageLengths = replicate 18 86400 } testWords (Tick 100.1) calm
      assertBool "an Enemy came" (not (null ordinary.enemies))
      report ordinary @?= []
      report (step bossCfg testWords (Tick 100.2) boss) @?= []

  , "the Break opening sounds Stage cleared and Break start, together, once" ~: do
      let cleared = (roundOf []) { liveSettings = bossCfg, bossSpawned = True, stageStatus = Cleared 0, lastTime = Just 100 }
          early = step bossCfg testWords (Tick 100.5) cleared
          opened = step bossCfg testWords (Tick 102) early
      opened.stageStatus @?= InBreak
      report early @?= []
      [ k | (k, _) <- report opened ] @?= [StageCleared, BreakStart]
      report (step bossCfg testWords (Tick 103) opened) @?= []

  , "winning the Round sounds Round won, losing it Round lost; leaving sounds neither" ~: do
      let final = (roundOf []) { liveSettings = bossCfg, currentStage = 18, bossSpawned = True, lastTime = Just 100 }
          won = step bossCfg testWords (Tick 100.1) final
      won.phase @?= Over
      [ k | (k, _) <- report won ] @?= [RoundWon]
      let doomed = (roundOf [cat { enemyPos = Vec2 0.1 0 }]) { lives = 1, lastTime = Just 100 }
          lost = step cfg testWords (Tick 100.1) doomed
      lost.phase @?= Over
      assertBool "round lost" (RoundLost `elem` map fst (report lost))
      assertBool "no round won" (RoundWon `notElem` map fst (report lost))
      report (step cfg testWords Escape (roundOf [])) @?= []

  , "the Speed-up whoosh sounds once when Space engages, nothing on release or while held" ~: do
      let live = roundOf [cat]
          down = step cfg testWords (Space True) live
      report down @?= [(SpeedUpEngage, 0)]
      report (step cfg testWords (Space True) down) @?= []
      report (step cfg testWords (Space False) down) @?= []
      report (step cfg testWords (Space True) (shopWith 0 3)) @?= []
      report (step cfg testWords (Space True) (live { challenge = Nothing, paused = True })) @?= []
  ]

-- The Bomb, the Round flow ---------------------------------------------------------

-- | The rules of the Bomb tests: a long longest Tick and Words of 3 or 4 letters.
bombCfg :: Settings
bombCfg = cfg { maxTickDt = 60, startingLives = 3, gracePeriod = 2, bombLettersMin = 3, bombLettersMax = 4 }

-- | The rules where a Stage's length is over at once and its Boss has one Word.
bossCfg :: Settings
bossCfg = cfg { stageLengths = replicate 18 1, stageMinis = replicate 18 0, stageBossWords = replicate 18 1, miniLongerChance = 0, maxTickDt = 60 }

-- | A Round holding an Enemy and a Bomb, after a first Tick (the clock at 100).
armedRound :: GameState
armedRound = step bombCfg testWords (Tick 100) (roundOf [cat { enemyPos = Vec2 6 0 }]) { bombs = 1, liveSettings = bombCfg }

fireTime :: Double
fireTime = 100

fire :: GameState -> GameState
fire = step bombCfg testWords Enter

-- | The Bomb just fired with its Challenge on.
fired :: GameState
fired = fire armedRound

-- | A letter the Challenge does not expect.
wrongOf :: GameState -> Char
wrongOf st = case st.challenge of
  Just c | (x : _) <- drop c.bcTyped (T.unpack (T.concat (drop c.bcDone c.bcWords))), x == 'q' -> 'w'
  _ -> 'q'

-- | Types every letter of the Challenge.
typeChallenge :: GameState -> GameState
typeChallenge st0 = go st0 (T.unpack (T.concat (maybe [] (.bcWords) st0.challenge)))
  where
    go st [] = st
    go st (c : cs) = go (step bombCfg testWords (Key c) st) cs

-- | The seconds after the Bomb fired at which a fuse tick sounded, over small Ticks until a second from the blast.
fuseTickTimes :: GameState -> [Double]
fuseTickTimes st0 = go st0 (fireTime + 0.01)
  where
    total = maybe 1 (fuseTime bombCfg st0.currentStage) st0.challenge
    go st t
      | t - fireTime > total - 0.05 || st.challenge == Nothing = []
      | otherwise =
          let st' = step bombCfg testWords (Tick t) st
          in [ t - fireTime | s <- st'.soundOut, s.soundKind == BombFuseTick ] <> go st' (t + 0.01)

near :: String -> Double -> Double -> Assertion
near msg want got = assertBool (msg <> ": want " <> show want <> ", got " <> show got) (abs (want - got) < 0.02)

shouldNotContainAny :: [SoundKind] -> [SoundKind] -> Assertion
shouldNotContainAny got bad = assertBool ("unexpected " <> show (filter (`elem` bad) got)) (not (any (`elem` bad) got))

first0 :: [Double] -> Double
first0 = \case { (x : _) -> x; [] -> -1 }
