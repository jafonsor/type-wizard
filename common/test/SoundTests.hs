-- | The sound events the step reports (spec "Sound" sections 2 and 4): what a
-- Kill emits and when, that the list is emptied by the next input, and the
-- Bonus-to-pitch function of the Shot fired.
module SoundTests (soundTests) where

import Test.HUnit

import Game.Power (Power (..))
import Game.Save (CometKind (..), emptySave)
import Game.Settings (Settings (..))
import Game.Sound
import Game.State
import StateTests (handPlaced, testWords, tinyCfg)

cfg :: Settings
cfg = tinyCfg { shotDuration = 0.12 }

-- | A quiet Round holding these Enemies.
roundOf :: [Enemy] -> GameState
roundOf es = handPlaced es (step cfg testWords (Start 1 emptySave) initialState)

cat :: Enemy
cat = plainEnemy 0 (Vec2 6 0) "cat" 1

-- | The state after typing the letters.
typed :: String -> GameState -> GameState
typed cs st = foldl' (flip (step cfg testWords . Key)) st cs

-- | What the last key of the Word reported: (kind, delay) in order.
killed :: Enemy -> [(SoundKind, Double)]
killed e = report (typed "cat" (roundOf [e]))

report :: GameState -> [(SoundKind, Double)]
report st = [ (s.soundKind, s.soundDelay) | s <- st.soundOut ]

mini :: Bool -> Enemy
mini boss = cat { enemyMini = Just Mini { mbLater = [], mbToShow = [], mbDone = 0, mbTotal = 1, mbSpeed = 1, mbSlide = Nothing, mbBoss = boss } }

soundTests :: Test
soundTests = TestLabel "sound" $ TestList
  [ "a Kill emits Shot fired at once, then the Impact and the explosion at the Shot's flight time" ~:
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
      map fst (killed cat { enemyComet = Just (Comet Shockwave False) }) @?= [ShotFired, ImpactComet, EnemyExplosion]
      map fst (killed cat { enemyBolt = True }) @?= [ShotFired, ImpactBolt, EnemyExplosion]
      map fst (killed cat { enemyPower = Just Restore }) @?= [ShotFired, ImpactPower, EnemyExplosion]

  , "the Shot fired carries p of the Bonus at the Kill; the other events carry 0" ~: do
      let st = typed "cat" (roundOf [cat]) { bonus = 30 }
      map (.soundParam) st.soundOut @?= [0.5, 0, 0]

  , "the inputs of one batch keep the sounds of all of them" ~: do
      let st = stepBatch cfg testWords (map Key "cat" <> [Tick 11, Escape]) (roundOf [cat])
      length st.soundOut @?= 3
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
  ]
