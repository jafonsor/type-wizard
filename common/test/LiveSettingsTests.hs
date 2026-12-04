-- | Settings changed during a Round (spec section 17 of the fun-mechanics
-- plan) and the settings panel's pause. As on the page, 'step' is handed the
-- Settings in force with each input, and the Scene is built with those the state
-- then holds. Each rule about when a value takes hold has tests that change it
-- in the middle of a Round and look at both what changes and what does not, and
-- the last test fails if a setting is in none of the rules' lists.
module LiveSettingsTests (liveSettingsTests) where

import Data.List (nub, sort)
import Data.Text (Text)
import Data.Text qualified as T
import Renderer
import Test.HUnit hiding (Node)

import Game.Save (Save (bonus), emptySave)
import Game.Save qualified as Sv
import Game.Scene
import Game.Settings (Field (..), Group (..), Settings (..), defaultSettings, fields, fieldsIn, setColour, setNumber, stageKey)
import Game.Settings qualified as S
import Game.State
import TestSupport (typeNext)
import Game.Words (Words, mkWords)
import SceneTests (lifeMarks)
import ScoringTests (scoredRound)
import StateTests (quietStages, spawnEvery, tinyCfg)
import TypingTests (enemyAt)

-- Rounds -----------------------------------------------------------------------

-- | A Word of each length from 3 to 8 for each start letter, four times over,
-- so a Round can climb to any Stage.
allStages :: Words
allStages = mkWords
  [ T.cons c (T.replicate (n - 2) "a" <> end) | n <- [3 .. 8], c <- ['a' .. 'z'], end <- ["a", "b", "c", "d"] ]

-- | No second spawn for hours, so the hand-placed Enemies are all there are.
base :: Settings
base = tinyCfg
  { stagePaces = quietStages, startingLives = 3, gracePeriod = 10, maxTickDt = 0.5 }

-- | A Round with these Enemies after a first Tick at 10.
roundOf :: Settings -> [Enemy] -> GameState
roundOf c es = tickAt c 10 (scoredRound c emptySave es)

tickAt :: Settings -> Double -> GameState -> GameState
tickAt c t = step c allStages (Tick t)

ticksAt :: Settings -> [Double] -> GameState -> GameState
ticksAt c ts st = foldl' (flip (tickAt c)) st ts

-- | Ticks 0.5 s apart after one time, up to and including another.
every :: Double -> Double -> [Double]
every from to = [ from + 0.5 * fromIntegral i | i <- [1 .. round ((to - from) * 2) :: Int] ]

typed :: Settings -> String -> GameState -> GameState
typed c ks st = foldl' (\s k -> step c allStages (Key k) s) st ks

panel :: Settings -> Bool -> GameState -> GameState
panel c open = step c allStages (SettingsPanel open)

cat, dog :: Enemy
cat = enemyAt 0 (6, 0) "cat"
dog = enemyAt 1 (0, 9) "dog"

sceneAt :: Double -> GameState -> Scene
sceneAt t st = buildScene st.liveSettings (Frame (Viewport 1600 900 (16 / 9)) t) st

-- | A state apart from the settings it was handed, to say that nothing else
-- changed.
but :: GameState -> GameState
but st = st { liveSettings = defaultSettings }

-- | A Scene without its colours: where everything is, and what it says.
shapes :: Scene -> Scene
shapes (Scene view world overlay) = Scene view (map shape world) (map shape overlay)
  where
    shape = \case
      Group t ns -> Group t (map shape ns)
      Square t _ -> Square t blank
      Triangle t _ -> Triangle t blank
      Sprite t sh d _ -> Sprite t sh d blank
      Text t a h cs -> Text t a h [ (c, blank) | (c, _) <- cs ]
    blank = Colour 0 0 0 0

distanceOf :: Int -> GameState -> Double
distanceOf i st = case [ distanceToPlayer st e | e <- st.enemies, e.enemyId == i ] of
  [d] -> d
  _ -> error ("no Enemy " <> show i)

assertNear :: String -> Double -> Double -> Assertion
assertNear what want got = assertBool (what <> ": want " <> show want <> ", got " <> show got) (abs (want - got) < 1e-9)

-- When each setting takes hold --------------------------------------------------

-- | A change of one setting, under its key.
type Change = (Text, Settings -> Settings)

-- | Read on every Tick.
movementChanges :: [Change]
movementChanges =
  [ (stageKey n "Speed", \s -> s { stageSpeeds = replicate 18 4 }) | n <- [1 .. 18] ]
  <> [ ("hitDistance", \s -> s { hitDistance = 2 })
     , ("maxTickDt", \s -> s { maxTickDt = 2 }) ]

-- | Read on every frame: each setting of the Colours group, edited as the page
-- edits it.
paintChanges :: [Change]
paintChanges = [ (f.fieldKey, other f) | f <- fieldsIn Colours ]
  where
    other f = case f.fieldSpec of
      S.Colour c -> setColour c "#010203"
      S.Num n -> setNumber n 0.9

-- | The view: the height is read on every frame and at every key and spawn; it
-- and the other four are read when the Camera is given somewhere to go.
cameraChanges :: [Change]
cameraChanges =
  [ ("worldHeight", \s -> s { worldHeight = 40 })
  , ("cameraTimeConstant", \s -> s { cameraTimeConstant = 2 })
  , ("cameraInset", \s -> s { cameraInset = 2 })
  , ("playerMargin", \s -> s { playerMargin = 23 })
  , ("cameraFollow", \s -> s { cameraFollow = 0.5 }) ]

-- | Read when Focus begins, for the Cursor.
cursorChanges :: [Change]
cursorChanges =
  [ ("cursorSnapTime", \s -> s { cursorSnapTime = 1 })
  , ("cursorSnapScale", \s -> s { cursorSnapScale = 4 })
  , ("cursorPulseAmount", \s -> s { cursorPulseAmount = 0.5 })
  , ("cursorPulsePeriod", \s -> s { cursorPulsePeriod = 2.7 }) ]

-- | Read at a Kill, for its Shot and Plus Signs.
killChanges :: [Change]
killChanges =
  [ ("shotDuration", \s -> s { shotDuration = 2 })
  , ("plusFlyDuration", \s -> s { plusFlyDuration = 3 })
  , ("plusHold", \s -> s { plusHold = 2 })
  , ("plusStagger", \s -> s { plusStagger = 0.5 })
  , ("plusStaggerMax", \s -> s { plusStaggerMax = 0.05 })
  , ("plusSpreadRadius", \s -> s { plusSpreadRadius = 3 }) ]

-- | Read at a spawn; each has its own tests below ('spawnRows').
spawnKeys :: [Text]
spawnKeys =
  ["breather", "wavePaceStart", "wavePaceEnd", "extraLettersMin", "extraLettersMax"]
  <> [ stageKey n c | n <- [1 .. 18], c <- ["Pace", "Length", "Letters", "Extra"] ]
  <> miniKeys

-- | The Mini-boss settings, whose rules (when each takes hold) are tested in
-- "MiniBossTests".
miniKeys :: [Text]
miniKeys =
  ["miniHitDistance", "bossHitDistance", "miniBossWords", "miniLongerChance", "miniLongerMax", "miniApproach", "miniPushback"]
  <> [ stageKey n c | n <- [1 .. 18], c <- ["Minis", "Boss"] ]

-- | The Trader Outpost's settings, read at the purchase ("OutpostTests").
outpostKeys :: [Text]
outpostKeys = ["lifePerRank", "outpostLifeRanks", "gracePerRank", "outpostGraceRanks", "slowerPerRank", "outpostSlowerRanks", "pointsPerRank", "outpostPointsRanks", "upgradeRankPrice", "upgradeRankStep", "restorePrice", "restoreStep", "bombPrice", "bombStep"]

-- | The Hangar's settings, read at the purchase, and the maximum also at each input
-- (a lowered maximum cuts the saved ranks) and at @Start@ (the ranks that count) ("HangarTests").
hangarKeys :: [Text]
hangarKeys = ["hangarLifeRanks", "hangarGraceRanks", "hangarSlowerRanks", "hangarPointsRanks", "hangarPrice1", "hangarPrice2", "hangarPrice3"]

-- | The Bolt Enemies' settings ("BoltTests"): the number is read when a Stage starts,
-- and the saved Bolts are never read by the Round.
boltKeys :: [Text]
boltKeys = ["boltEnemies", "savedBolts"]

-- | The Charge's settings, read at every Tick and every correct letter
-- ("ChargeTests"): nothing is made from them.
chargeKeys :: [Text]
chargeKeys = ["chargeLevelSize", "chargeDrain1", "chargeDrain2", "chargeDrain3", "chargeDrain4", "chargeHold", "chargeSlide"]

-- | The Power Enemies' settings ("PowerTests"): the number is read when a Stage
-- starts, the times, reaches and distance at the Kill.
powerKeys :: [Text]
powerKeys = ["powerEnemies", "doubleSeconds1", "doubleSeconds2", "doubleSeconds3", "doubleSeconds4", "reach1", "reach2", "reach3", "reach4", "freezeSeconds", "pushDistance"]

-- | The Bombs' settings, read at the purchase (the price, the number held), at the
-- firing (the Words) and at the blast (the radius and the speeds) ("BombTests").
bombKeys :: [Text]
bombKeys = ["bombsHeld", "bombWords", "bombLettersMin", "bombLettersMax", "bombRadiusMin", "bombRadiusMax", "bombSpeedMin", "bombSpeedMax"]

-- | The Comets' settings: the number a Stage plans at its start, the symbols and the
-- speed at the spawn and the Tick, the reach and the push at the Kill, the prices and
-- the ranks at the purchase and the unlock ("CometTests").
cometKeys :: [Text]
cometKeys = ["cometsPerStage", "cometSpeed", "cometSymbolsMin", "cometSymbolsMax", "cometReach1", "cometReach2", "cometReach3", "cometReach4", "shockwavePush", "shockwaveStep", "freezeCometSeconds", "freezeCometStep", "jackpotSeconds", "jackpotStep", "cometRanks", "cometKindPrice", "cometRankPrice", "cometRankStep", "cometUnlockPrice"]

-- | Those with a rule of their own: the group size, the Grace Period, and the
-- two that wait for the next Round.
otherKeys :: [Text]
otherKeys = ["streakGroupSize", "gracePeriod", "startingLives", "startingStage"]

liveSettingsTests :: Test
liveSettingsTests = TestLabel "live settings" $ TestList
  [ movementRows, paintRows, cameraRows, cursorRows, killRows, groupRows, graceRows, nextRoundRows, spawnRows, burstRows
  , panelRows, coverageRows ]

movementRows :: Test
movementRows = TestLabel "at once: movement and time" $ TestList
  [ "a Stage's speed: the next Tick moves the Enemies at the new speed, from where they are" ~: do
      let st = tickAt base 10.5 (roundOf base [cat, dog])
          fast = base { stageSpeeds = replicate 18 4 }
          keyed = typed fast "z" st
      assertNear "at speed 1" 5.5 (distanceOf 0 st)
      -- an input that is no Tick moves nothing
      keyed.enemies @?= st.enemies
      let next = tickAt fast 11 st
      assertNear "at speed 4" 3.5 (distanceOf 0 next)
      assertNear "the other too" 6.5 (distanceOf 1 next)
      (map (.enemyId) next.enemies, map (.enemyWord) next.enemies) @?= ([0, 1], ["cat", "dog"])

  , "hitDistance: an Enemy parked at the old distance moves on to the new one" ~: do
      let st = tickAt base 10.5 (roundOf base [enemyAt 0 (1.1, 0) "cat"])
          near = base { hitDistance = 0.5 }
      assertNear "parked at 1.1" 1.1 (distanceOf 0 st)
      assertNear "moves on" 0.6 (distanceOf 0 (tickAt near 11 st))
      assertNear "parks at 0.5" 0.5 (distanceOf 0 (tickAt near 11.5 (tickAt near 11 st)))

  , "maxTickDt: the next Tick is clamped to the new value; the time already counted stays" ~: do
      let st = tickAt base 11 (roundOf base [cat])
          longer = base { maxTickDt = 2 }
          next = tickAt longer 14 st
      assertNear "clamped to 0.5" 0.5 st.roundTime
      assertNear "clamped to 2" 2.5 next.roundTime
      assertNear "and moved for as long" 3.5 (distanceOf 0 next)
  ]

-- | A Round that draws every colour: Enemies of the six Stages, one of them
-- Locked with typed letters, a Kill in flight (the dying square, the Shot and,
-- later, the Plus Signs), the Streak Meter with its fill and Bonus, and the HUD.
colourful :: GameState
colourful = typed base "dox" (tickAt base 10.05 killed)
  where
    es = [ (enemyAt (i - 1) (3 * fromIntegral i, 4) w) { enemyStage = s }
         | (i, s, w) <- zip3 [1 :: Int ..] [1, 4 .. 16] ["cat", "dog", "elk", "fox", "gnu", "hen"] ]
    start = tickAt base 10 (scoredRound base emptySave { Sv.streak = 52 } es)
    killed = typed base "cat" start

paintRows :: Test
paintRows = TestLabel "at once: colours" $ TestList
  [ "the Round used here shows the dying square, the Shot, a Lock and the meter" ~: do
      colourful.focus @?= Locked 1 2
      length colourful.killAnims @?= 1
      assertBool "Plus Signs to come" (activePlusSigns 10.4 colourful > 0)

  , "every Colours setting repaints the field at the next Tick, and moves and renames nothing" ~:
      sequence_
        [ do
            let changed = change base
                before = tickAt base 10.06 colourful
                after = tickAt changed 10.06 colourful
                -- while the Shot flies, and while the Plus Signs are on show
                at t = (sceneAt t before, sceneAt t after)
            assertBool (T.unpack key <> " repaints") (any (uncurry (/=) . at) [10.06, 10.3])
            sequence_ [ shapes (snd (at t)) @?= shapes (fst (at t)) | t <- [10.06, 10.3] ]
            but after @?= but before
        | (key, change) <- paintChanges ]

  , "a paused Round is repainted too, by the Ticks that go on" ~: do
      let open = panel base True colourful
          changed = base { backgroundColour = "#102030" }
          after = tickAt changed 10.07 open
      [ c | Square _ c <- take 1 (sceneAt 10.07 after).sceneWorld ] @?= [hexColour "#102030"]
      after.enemies @?= open.enemies
  ]

-- | A Round with an Enemy far enough right that the Camera's slide towards it
-- depends on each Camera setting, and one above the Player. The view is pinned
-- to 26 units, so that the Enemy is cut by its edge.
wide :: Settings
wide = base { worldHeight = 26, cameraFollow = 0, cameraInset = 0.1, playerMargin = 3, cameraTimeConstant = 0.6 }

far :: Enemy
far = enemyAt 0 (23.5, 0) "cat"

cameraRows :: Test
cameraRows = TestLabel "view and Camera" $ TestList
  [ "each Camera setting leaves a slide already running as it is, whatever is typed after" ~:
      sequence_
        [ do
            let sliding = typed wide "c" (roundOf wide [far, dog])
                changed = change wide
                later = typed changed "a" (tickAt changed 10.2 sliding)
            assertBool (T.unpack key <> ": a slide is running") (sliding.camera.caTarget /= Vec2 0 0)
            later.camera @?= sliding.camera
            cameraCentreAt 10.4 later.camera @?= cameraCentreAt 10.4 sliding.camera
        | (key, change) <- cameraChanges ]

  , "the next slide back reads the new time constant, and the next slide out every Camera setting" ~:
      sequence_
        [ do
            let sliding = tickAt wide 10.2 (typed wide "c" (roundOf wide [far, dog]))
                changed = change wide
                back = step changed allStages Tab (tickAt changed 10.3 sliding)
                again = typed changed "c" (tickAt changed 30 back)
            back.camera.caTau @?= changed.cameraTimeConstant
            back.camera.caTarget @?= Vec2 0 0
            e <- case again.enemies of
              e : _ -> pure e
              [] -> assertFailure "no Enemy"
            again.focus @?= Focused 0 1
            again.camera.caTarget @?= cameraTarget changed again.viewAspect again.playerPos e
            again.camera.caTau @?= changed.cameraTimeConstant
            assertBool (T.unpack key <> " makes a difference to the slide")
              ((again.camera.caTarget, again.camera.caTau)
                 /= (cameraTarget wide again.viewAspect again.playerPos e, wide.cameraTimeConstant))
        | (key, change) <- cameraChanges ]

  , "worldHeight: the view follows at the next frame and the HUD keeps its size; the Enemies and the slide stay" ~: do
      let st = tickAt wide 10.2 (typed wide "c" (roundOf wide [far, dog]))
          tall = wide { worldHeight = 40 }
          next = tickAt tall 10.2 st
      (sceneAt 10.2 st).sceneCamera.cameraWorldHeight @?= 26
      (sceneAt 10.2 next).sceneCamera.cameraWorldHeight @?= 40
      (sceneAt 10.2 st).sceneCamera.cameraOverlayHeight @?= 26
      (sceneAt 10.2 next).sceneCamera.cameraOverlayHeight @?= 26
      (sceneAt 10.2 next).sceneCamera.cameraCentre @?= (sceneAt 10.2 st).sceneCamera.cameraCentre
      (sceneAt 10.2 next).sceneOverlay @?= (sceneAt 10.2 st).sceneOverlay
      next.enemies @?= st.enemies
      next.camera @?= st.camera

  , "worldHeight: which Words are Visible is judged by the new height at once" ~: do
      let below = enemyAt 0 (0, -15) "cat"
          st = roundOf wide [below]
          tall = wide { worldHeight = 40 }
      (typed wide "c" st).focus @?= NoFocus
      (typed tall "c" st).focus @?= Focused 0 1
  ]

cursorRows :: Test
cursorRows = TestLabel "the Cursor" $ TestList
  [ "each Cursor setting leaves the Cursor on show as it is" ~:
      sequence_
        [ do
            let focused = typed base "c" (roundOf base [cat, dog])
                changed = change base
                later = typed changed "a" (tickAt changed 10 focused)
            later.cursor @?= focused.cursor
            sequence_ [ sceneAt t later @?= sceneAt t focused { focus = later.focus, correctKeys = later.correctKeys }
                      | t <- [10.05, 10.4, 11.9] ]
            assertBool (T.unpack key <> ": there is a Cursor") (focused.cursor /= Nothing)
        | (key, change) <- cursorChanges ]

  , "and the next Focus takes the new value" ~:
      sequence_
        [ do
            let focused = typed base "c" (roundOf base [cat, dog])
                changed = change base
                moved = typed changed "d" (step changed allStages Tab focused)
                fresh = typed changed "d" (roundOf changed [cat, dog])
            moved.cursor @?= fresh.cursor
            assertBool (T.unpack key <> " is in the record")
              (fmap shapeOf moved.cursor /= fmap shapeOf (typed base "d" (roundOf base [cat, dog])).cursor)
        | (key, change) <- cursorChanges ]
  ]
  where
    shapeOf c = (c.cuSnapTime, c.cuSnapScale, c.cuPulseAmount, c.cuPulsePeriod)

-- | A Round carrying a Streak of 39, so that a Kill pays 5 Points and has 5
-- Plus Signs.
streaked :: Settings -> [Enemy] -> GameState
streaked c es = tickAt c 10 (scoredRound c emptySave { Sv.streak = 39 } es)

killRows :: Test
killRows = TestLabel "Shots and Plus Signs" $ TestList
  [ "each Shot and Plus Sign setting leaves those already out as they are" ~:
      sequence_
        [ do
            let killed = typed base "cat" (streaked base [cat, dog])
                changed = change base
                before = tickAt base 10.1 killed
                after = tickAt changed 10.1 killed
            (key, after.killAnims) @?= (key, killed.killAnims)
            sequence_ [ sceneAt t after @?= sceneAt t before | t <- [10.1, 10.2, 10.5, 11, 11.4] ]
        | (key, change) <- killChanges ]

  , "and the next Kill takes the new value" ~:
      sequence_
        [ do
            let changed = change base
                first = typed base "cat" (streaked base [cat, dog])
                second = typed changed "dog" (tickAt changed 10.1 first)
                -- the same two Kills with the new value from the start of the Round
                fresh = typed changed "dog" (tickAt changed 10.1 (typed changed "cat" (streaked changed [cat, dog])))
                unchanged = typed base "dog" (tickAt base 10.1 first)
            take 1 second.killAnims @?= first.killAnims
            drop 1 second.killAnims @?= drop 1 fresh.killAnims
            assertBool (T.unpack key <> " is in the record") (drop 1 second.killAnims /= drop 1 unchanged.killAnims)
        | (key, change) <- killChanges ]
  ]

groupRows :: Test
groupRows = TestLabel "streakGroupSize" $ TestList
  [ "the Points already earned stay; the Bonus shown follows at once; the next Kill pays by the new size" ~: do
      let first = typed base "cat" (streaked base [cat, dog])
          small = base { streakGroupSize = 4 }
          read' = tickAt small 20 first
          second = typed small "dog" read'
      (first.roundPoints, streakBonus first) @?= (5, 4)
      (read'.roundPoints, read'.streak, streakBonus read') @?= (5, 40, 10)
      meterViewAt read' 20 @?= MeterView 0 False 40 4 (Just (LabelView 10 1 1))
      (second.roundPoints - first.roundPoints, streakBonus second) @?= (1 + 41 `div` 4, 10)
      (progressSave second emptySave).bonus @?= 10

  , "the Shots, Plus Signs and Streak Meter animation already out keep their place on the colour ramp and their fill" ~: do
      let killed = typed base "cat" (streaked base [cat, dog])
          small = base { streakGroupSize = 4 }
          before = tickAt base 10.02 killed
          after = tickAt small 10.02 killed
      assertBool "the meter is animating" (killed.meterAnim /= Nothing)
      after.killAnims @?= killed.killAnims
      after.meterAnim @?= killed.meterAnim
      -- the meter, the Shot and the signs, while their records last (the meter's for 0.4 s)
      sequence_ [ (sceneAt t after).sceneWorld @?= (sceneAt t before).sceneWorld | t <- [10.02, 10.1, 10.2, 10.35] ]
      assertBool "the colour would differ by the new size" (shotColour small 40 /= shotColour base 40)

  , "a Typo's fade keeps the colour and Bonus it started with" ~: do
      let typo = typed base "dx" (streaked base [cat, dog])
          small = base { streakGroupSize = 4 }
      meterViewAt (tickAt small 10.1 typo) 10.1 @?= meterViewAt (tickAt base 10.1 typo) 10.1
  ]

graceRows :: Test
graceRows = TestLabel "gracePeriod" $ TestList
  [ "a Grace Period already running keeps its length; the next Hit's takes the new one" ~: do
      let hit = roundOf base [enemyAt 0 (1.1, 0) "cat"]
          short = base { gracePeriod = 1 }
          later = ticksAt short (every 10 19.5) hit
          again = tickAt short 20 later
      (hit.lives, graceRemaining hit) @?= (2, Just 10)
      -- long past the new length: still the first Grace, and no second Hit
      (later.lives, graceActive later, graceRemaining later) @?= (2, True, Just 0.5)
      (again.lives, again.graceStart, again.graceLength, graceRemaining again) @?= (1, Just 10, 1, Just 1)
      (ticksAt short (every 20 21) again).phase @?= Over

  , "a longer Grace Period does not stretch the one running" ~: do
      let short = base { gracePeriod = 1 }
          hit = roundOf short [enemyAt 0 (1.1, 0) "cat"]
          long = base { gracePeriod = 60 }
          again = ticksAt long (every 10 11) hit
      graceRemaining (tickAt long 10.5 hit) @?= Just 0.5
      (again.lives, graceRemaining again) @?= (1, Just 60)

  , "the blink goes on to the end of the running Grace Period" ~: do
      let hit = roundOf base [enemyAt 0 (1.1, 0) "cat"]
          none = base { gracePeriod = 0 }
          later = tickAt none 10.5 hit { enemies = [] }
      graceActive later @?= True
      playerAlphaAt later 10.15 @?= playerAlphaAt hit 10.15
  ]

nextRoundRows :: Test
nextRoundRows = TestLabel "next Round" $ TestList
  [ "startingLives: the running Round keeps its Lives, its maximum and its HUD, raised or lowered" ~:
      sequence_
        [ do
            let hit = roundOf base [enemyAt 0 (1.1, 0) "cat"]
                changed = base { startingLives = n }
                before = tickAt base 10.5 hit
                after = tickAt changed 10.5 hit
            (after.lives, after.maxLives) @?= (2, 3)
            -- three squares still, two of them white
            sceneAt 10.5 after @?= sceneAt 10.5 before
            lifeMarks (sceneAt 11 after) @?= 3
        | n <- [1, 7] ]

  , "startingLives: a Hit in the running Round still takes one Life, and the next Round has the new number" ~: do
      let changed = base { startingLives = 1, gracePeriod = 1 }
          hit = roundOf base { gracePeriod = 1 } [enemyAt 0 (1.1, 0) "cat"]
          again = ticksAt changed (every 10 11) hit
          over = ticksAt changed (every 11 12) again
          next = step changed allStages (Start 2 emptySave) over
      (again.phase, again.lives, again.maxLives) @?= (Running, 1, 3)
      over.phase @?= Over
      (next.lives, next.maxLives) @?= (1, 1)
      lifeMarks (sceneAt 0 next) @?= 1

  , "startingStage: the running Round stays in its Stage; the next one starts at the new value" ~: do
      let c = spawnEvery 1 base { startingStage = 1 }
          st = tickAt c 10 (step c allStages (Start 1 emptySave) initialState)
          changed = c { startingStage = 4 }
          later = ticksAt changed (every 10 12) st
          next = step changed allStages (Start 2 emptySave) later
      (st.currentStage, later.currentStage) @?= (1, 1)
      map (.enemyStage) later.enemies @?= [1, 1, 1]
      next.currentStage @?= 4
      map (.enemyStage) (tickAt changed 20 next).enemies @?= [4]
  ]

-- Spawning ----------------------------------------------------------------------

-- | A Round's start under these rules, with its first Enemy spawned at 10.
spawning :: Settings -> GameState
spawning c = tickAt c 10 (step c allStages (Start 3 emptySave) initialState)

-- | A spawn a second, in Stage 1.
counting :: Settings
counting = spawnEvery 1 base

-- | The Stages of the Enemies in spawn order.
stagesOf :: GameState -> [Int]
stagesOf = map (.enemyStage) . (.enemies)

-- | A spawn every 2 s.
steady :: Settings
steady = spawnEvery 2 base

spawnRows :: Test
spawnRows = TestLabel "from the next spawn" $ TestList
  [ "a Stage's pace: the wait for the next spawn was made at the last one, so a change takes hold from the spawn after" ~: do
      let st = ticksAt steady (every 10 11.5) (spawning steady)
          slow = spawnEvery 5 base
          later = ticksAt slow (every 11.5 12.5) st
      totalSpawned st @?= 1
      assertNear "the wait made at the first spawn" 2 st.spawnWait
      -- due at 12 as it was
      totalSpawned later @?= 2
      assertNear "the wait made at the second, from the new pace" 5 later.spawnWait
      map totalSpawned (drop 1 (scanl (flip (tickAt slow)) later [13, 13.5 .. 16.5])) @?= replicate 8 2
      totalSpawned (tickAt slow 17.5 (ticksAt slow [13, 13.5 .. 17] later)) @?= 3

  , "the Wave shares: read at the spawn that makes the wait" ~: do
      let st = ticksAt steady (every 10 11.5) (spawning steady)
          later = ticksAt steady { wavePaceStart = 200, wavePaceEnd = 200 } (every 11.5 12.5) st
      assertNear "the wait at double the pace" 1 later.spawnWait

  , "a Stage's Word letters: the next Enemy has Words of the new length" ~: do
      let st = ticksAt steady (every 10 11.5) (spawning steady)
          longer = steady { stageWordLetters = 4 : drop 1 steady.stageWordLetters }
          later = ticksAt longer (every 11.5 12.5) st
      map (T.length . (.enemyWord)) later.enemies @?= [3, 4]

  , "a Stage's length: a shorter one that the clock has passed brings the Boss, and the Break follows the Boss and an empty field" ~: do
      let st = ticksAt steady (every 10 13) (spawning steady)
          short = steady { stageLengths = 2 : drop 1 steady.stageLengths, stageBossWords = replicate 18 1, miniLongerChance = 0 }
          held = ticksAt short (every 13 16) st
          cleared = tickAt short 16.5 held { enemies = [] }
          opened = ticksAt short [17, 17.5] cleared
          entered = typeNext short allStages opened
          next = tickAt short 18 entered
      (st.currentStage, held.currentStage, held.bossSpawned) @?= (1, 1, True)
      assertBool "Enemies of Stage 1 stay while they live" (not (null held.enemies))
      (cleared.stageStatus, opened.stageStatus) @?= (Cleared 0, InBreak)
      (next.currentStage, stagesOf next) @?= (2, [2])
      assertNear "its clock starts again" 0 entered.stageClock

  , "worldHeight and cameraFollow place the next Enemy; those out stay on their way" ~:
      sequence_
        [ do
            let st = spawning counting
                changed = change counting
                next = ticksAt changed (every 10 11) st
                kept = ticksAt counting (every 10 11) st
            case (next.enemies, kept.enemies) of
              ([a, b], [a', b']) -> do
                a @?= a'
                let angle = atan2 b.enemyPos.vy b.enemyPos.vx
                    place c = spawnDistance c next.viewAspect angle (T.length b.enemyWord)
                assertNear (key <> ": the new place") (place changed) (distanceToPlayer next b)
                assertBool (key <> " moves the place") (abs (place changed - place counting) > 0.5)
                b.enemyWord @?= b'.enemyWord
              other -> assertFailure ("two Enemies each: " <> show other)
        | (key, change) <-
            [ ("worldHeight", \s -> s { worldHeight = 40 })
            , ("cameraFollow", \s -> s { cameraFollow = 0.8 }) ] ]
  ]

-- | The totals spawned after each of the Ticks.
totalsOver :: Settings -> [Double] -> GameState -> [Int]
totalsOver c ts st = map totalSpawned (drop 1 (scanl (flip (tickAt c)) st ts))

burstRows :: Test
burstRows = TestLabel "no burst" $ TestList
  [ "a faster pace releases nothing at once: the wait made at the last spawn runs out, and one Enemy then keeps the new pace" ~: do
      let c = spawnEvery 10 base
          st = ticksAt c (every 10 14) (spawning c)
          quick = spawnEvery 0.25 base
      totalSpawned st @?= 1
      totalsOver quick (every 14 19.5) st @?= replicate 11 1
      totalsOver quick [20, 20.5, 21] (ticksAt quick (every 14 19.5) st) @?= [2, 4, 6]

  , "after a long pause with the panel open, whatever was typed there: nothing spawns while paused, and the wait goes on after" ~: do
      let c = spawnEvery 10 base
          st = ticksAt c (every 10 16) (spawning c)
          open = panel c True st
          -- as a field is typed in: other paces on the way to the last
          typing = [ spawnEvery x base | x <- [0.5, 0.1, 1] ]
          (waited, t0) = foldl' (\(s, t) cfg -> (ticksAt cfg (every t (t + 60)) s, t + 60)) (open, 16) typing
          short = spawnEvery 1 base
          resumed = typed short "q" (panel short False waited)
      (totalSpawned waited, waited.sinceSpawn) @?= (1, 6)
      resumed.paused @?= False
      -- four more seconds of the wait made at the first spawn, then the new pace
      totalsOver short (every t0 (t0 + 6)) resumed @?= [1, 1, 1, 1, 1, 1, 1, 2, 2, 3, 3, 4]
  ]

-- The panel ---------------------------------------------------------------------

panelRows :: Test
panelRows = TestLabel "settings panel" $ TestList
  [ "opening it pauses the Round and changes nothing else" ~: do
      let st = typed base "c" (roundOf base [cat, dog])
          open = panel base True st
      (open.paused, open.panelOpen) @?= (True, True)
      open { paused = False, panelOpen = False } @?= st
      let later = ticksAt base (every 10 100) open
      (later.enemies, later.roundTime, later.sinceSpawn, later.lives, totalSpawned later)
        @?= (st.enemies, st.roundTime, st.sinceSpawn, st.lives, totalSpawned st)
      sceneAt 100 later @?= sceneAt 100 st

  , "while it is open no key, Tab or click reaches the game or resumes it, whatever the window does" ~: do
      let st = typed base "c" (roundOf base [cat, dog])
          open = panel base True st
      sequence_
        [ step base allStages i open @?= open
        | i <- [Key 'a', Key 'x', Key 'd', Key ' ', Tab, Click] ]
      let blurred = foldl' (flip (step base allStages)) open [Blur, Click, Focus, Key 'a', Tab, Click]
      blurred @?= open

  , "closing it does not resume; the next key resumes and is swallowed, and the one after counts" ~: do
      let st = typed base "c" (roundOf base [cat, dog])
          closed = panel base False (panel base True st)
      (closed.paused, closed.panelOpen) @?= (True, False)
      (tickAt base 50 closed).enemies @?= st.enemies
      sequence_
        [ do
            let woken = step base allStages i closed
            woken @?= closed { paused = False }
        | i <- [Key 'a', Key 'x', Key ' ', Tab, Click] ]
      let woken = typed base "a" closed
          next = typed base "a" woken
      (next.focus, next.correctKeys) @?= (Focused 0 2, st.correctKeys + 1)

  , "a window that lost its focus with the panel open resumes only once it has the focus back" ~: do
      let open = panel base True (roundOf base [cat])
          blurred = panel base False (step base allStages Blur open)
      (step base allStages Click blurred).paused @?= True
      let back = step base allStages Focus blurred
      back.paused @?= True
      (step base allStages Click back).paused @?= False

  , "opening it on a Round already paused by blur, and closing it, leaves it paused" ~: do
      let blurred = step base allStages Blur (roundOf base [cat])
          after = panel base False (panel base True (step base allStages Focus blurred))
      (after.paused, after.windowFocused) @?= (True, True)

  , "in Over it does not pause or change the Round Summary, and typing in it does nothing" ~: do
      let c = base { startingLives = 1 }
          over = roundOf c [enemyAt 0 (1.1, 0) "cat"]
          open = panel c True over
      over.phase @?= Over
      open @?= over { panelOpen = True }
      sequence_ [ step c allStages i open @?= open | i <- [Key 'x', Tab, Click] ]
      panel c False open @?= over

  , "a Round that starts while it is open starts paused and spawns nothing until it is closed and resumed" ~: do
      let c = base { startingLives = 1 }
          over = panel c True (roundOf c [enemyAt 0 (1.1, 0) "cat"])
          again = ticksAt c [20, 25] (step c allStages (Start 2 emptySave) over)
      (again.phase, again.paused, again.panelOpen, totalSpawned again) @?= (Running, True, True, 0)
      let resumed = tickAt c 25.1 (typed c "q" (panel c False again))
      (resumed.paused, totalSpawned resumed) @?= (False, 1)

  , "a Start that comes with the panel closed is not paused" ~: do
      let st = step base allStages (Start 1 emptySave) initialState
      (st.paused, st.panelOpen) @?= (False, False)
  ]

coverageRows :: Test
coverageRows = TestLabel "coverage" $ TestList
  [ "every setting is in the list of one of the rules above" ~:
      sort (nub (map fst (movementChanges <> paintChanges <> cameraChanges <> cursorChanges <> killChanges)
                   <> spawnKeys <> outpostKeys <> hangarKeys <> boltKeys <> powerKeys <> bombKeys <> cometKeys <> chargeKeys <> otherKeys))
        @?= sort (map (.fieldKey) fields)
  ]
