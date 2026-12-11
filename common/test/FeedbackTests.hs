-- | Hit feedback (spec section 9): the records the step creates and
-- expires and what the builder shows at chosen times. Rounds are hand-made
-- (seed 1, injected word list). Hit rounds start with a Tick at 100 (so the
-- Hit's record time is 100) and use Grace 0.5 s; the other rounds start with a
-- Tick at 10.
module FeedbackTests (feedbackTests) where

import Data.Maybe (isJust, isNothing)
import Renderer
import Test.HUnit hiding (Node)

import Game.Save (emptySave)
import Game.Scene
import Game.Settings (Settings (..))
import Game.State
import ScoringTests (scoredRound)
import StateTests (handPlaced, testWords, quietStages, tinyCfg)
import TypingTests (enemyAt)

-- Rounds -----------------------------------------------------------------------

hitCfg :: Settings
hitCfg = tinyCfg { stagePaces = quietStages, gracePeriod = 0.5, startingLives = 3, maxTickDt = 60 }

-- | A Round with these Enemies after a first Tick at 100.
hitRound :: Settings -> [Enemy] -> GameState
hitRound c es = step c testWords (Tick 100)
  (handPlaced es (step c testWords (Start 1 emptySave) initialState))

touch :: Int -> Enemy
touch i = enemyAt i (1.1, 0) "cat"

-- | The state after Ticks at these times.
ticksAt :: Settings -> [Double] -> GameState -> GameState
ticksAt c ts st = foldl' (\s t -> step c testWords (Tick t) s) st ts

-- | One Hit at 100, then the Enemy gone (so there is no re-Hit).
oneHit :: GameState
oneHit = (hitRound hitCfg [touch 0]) { enemies = [] }

-- Rounds with a Streak ---------------------------------------------------------------------

meterCfg :: Settings
meterCfg = tinyCfg { stagePaces = quietStages, startingLives = 100, gracePeriod = 10, maxTickDt = 60, streakGroupSize = 10 }

-- | A Round after a Tick at 10 carrying this Streak and holding these Enemies.
meterRound :: Int -> [Enemy] -> GameState
meterRound strk es = step meterCfg testWords (Tick 10) (scoredRound meterCfg emptySave es) { streak = strk }

cat :: Enemy
cat = enemyAt 0 (6, 0) "cat"

typeKeys :: String -> GameState -> GameState
typeKeys cs st = foldl' (flip (step meterCfg testWords . Key)) st cs

-- Queries over the built scene ---------------------------------------------------

sceneAt :: Settings -> Double -> GameState -> Scene
sceneAt c t = buildScene c (Frame (Viewport 1600 900 (16 / 9)) t)

-- | The Player's alpha at a time (the third world node).
playerAlpha :: Settings -> GameState -> Double -> Float
playerAlpha c st t = case (sceneAt c t st).sceneWorld of
  _ : _ : Group _ (Sprite _ _ _ (Colour _ _ _ a) : _) : _ -> a
  other -> error ("no Player: " <> show (length other))

-- | The red overlay's alpha (0 when there is no overlay node).
flash :: Settings -> GameState -> Double -> Float
flash c st t = case [ a | Square _ (Colour 1 0 0 a) <- (sceneAt c t st).sceneOverlay ] of
  [a] -> a
  [] -> 0
  _ -> error "two overlays"

assertNear :: String -> Float -> Float -> Assertion
assertNear what want got = assertBool (what <> ": want " <> show want <> ", got " <> show got) (abs (want - got) < 1e-4)

feedbackTests :: Test
feedbackTests = TestLabel "feedback" $ TestList [blinkRows, flashRows, lifeRows]

blinkRows :: Test
blinkRows = TestLabel "blink" $ TestList
  [ "a Hit creates the record at the Tick clock" ~: do
      (hitRound hitCfg [touch 0]).hitAt @?= Just 100
      (hitRound hitCfg []).hitAt @?= Nothing

  , "the Player alternates 1.0 / 0.25 every 0.1 s for the whole Grace Period (full first)" ~: do
      let st = hitRound hitCfg [touch 0]
      graceActive st @?= True
      sequence_
        [ assertNear ("t=100+" <> show off) (if even i then 1 else 0.25) (playerAlpha hitCfg st (100 + off))
        | i <- (enumFromTo 0 4 :: [Int]), let off = 0.1 * fromIntegral i + 0.05 ]

  , "the Player is full opacity (and the blink is over) once the Grace Period ends" ~: do
      let st = ticksAt hitCfg [100.25, 100.75] oneHit
      graceActive st @?= False
      mapM_ (\t -> assertNear (show t) 1 (playerAlpha hitCfg st t)) [100.75, 100.85, 100.95, 101.5]

  , "before any Hit the Player is full opacity" ~:
      assertNear "alpha" 1 (playerAlpha hitCfg (hitRound hitCfg []) 100.15)

  , "only the Player's alpha changes (colour is the Player colour)" ~:
      case (sceneAt hitCfg 100.15 (hitRound hitCfg [touch 0])).sceneWorld of
        _ : _ : Group _ (Sprite _ _ _ (Colour r g b _) : _) : _ -> Colour r g b 1 @?= hexColour tinyCfg.playerColour
        _ -> assertFailure "no Player"

  , "a parked Enemy re-Hitting restarts the blink at each Grace Period" ~: do
      let st = ticksAt hitCfg [100.5] (hitRound hitCfg [touch 0])
      st.hitAt @?= Just 100.5
      assertNear "full at re-Hit" 1 (playerAlpha hitCfg st 100.52)
      assertNear "dim after 0.1" 0.25 (playerAlpha hitCfg st 100.62)
  ]

flashRows :: Test
flashRows = TestLabel "flash" $ TestList
  [ "the red overlay is 30% at the Hit, decays linearly and is gone at +0.3 s" ~: do
      let st = hitRound hitCfg [touch 0]
      assertNear "t0" 0.3 (flash hitCfg st 100)
      assertNear "+0.075" 0.225 (flash hitCfg st 100.075)
      assertNear "+0.15" 0.15 (flash hitCfg st 100.15)
      assertNear "+0.3" 0 (flash hitCfg st 100.3)
      assertNear "+0.4" 0 (flash hitCfg st 100.4)

  , "the overlay is a screen-fixed square covering the view (world height and aspect)" ~:
      case [ (p, sz) | Square (Transform p _ sz) (Colour 1 0 0 _) <- (sceneAt hitCfg 100.1 (hitRound hitCfg [touch 0])).sceneOverlay ] of
        [(V2 0 0, V2 w h)] -> assertBool ("covers: " <> show (w, h)) (h >= 20 && w >= 20 * 16 / 9)
        other -> assertFailure ("overlay: " <> show other)

  , "no overlay node outside the flash" ~: do
      length [ () | Square _ (Colour 1 0 0 _) <- (sceneAt hitCfg 100.5 oneHit).sceneOverlay ] @?= 0
      length [ () | Square _ (Colour 1 0 0 _) <- (sceneAt hitCfg 100 (hitRound hitCfg [])).sceneOverlay ] @?= 0

  , "a re-Hit restarts the overlay, also during an old flash" ~: do
      let c = hitCfg { gracePeriod = 0.25 }
          st = ticksAt c [100.25] (hitRound c [touch 0])
      st.hitAt @?= Just 100.25
      assertNear "restarts at 0.3 (the old one would be 0.05)" 0.3 (flash c st 100.25)
      assertNear "decays from there" 0.15 (flash c st 100.4)

  , "the Hit that ends the Round flashes behind the Summary; the blink is gone" ~: do
      let c = hitCfg { startingLives = 1 }
          st = hitRound c [touch 0]
      st.phase @?= Over
      st.hitAt @?= Just 100
      assertNear "flash" 0.15 (flash c st 100.15)
      assertNear "no blink" 1 (playerAlpha c st 100.15)
      let later = ticksAt c [100.2] st
      isJust later.hitAt @? "still finishing at 100.2"
      assertNear "mid" 0.1 (flash c later 100.2)
      isNothing (ticksAt c [100.2, 100.35] st).hitAt @? "expired after +0.3"

  , "the record expires once Grace and flash are over and does not come back" ~: do
      isJust oneHit.hitAt @? "present at the Hit"
      isJust (ticksAt hitCfg [100.3] oneHit).hitAt @? "Grace still running"
      isNothing (ticksAt hitCfg [100.3, 100.6] oneHit).hitAt @? "gone after the Grace Period"
      let many = ticksAt hitCfg [ 101 + 0.25 * fromIntegral i | i <- (enumFromTo 0 400 :: [Int]) ] oneHit
      isNothing many.hitAt @? "still gone after 400 Ticks"

  , "a short Grace keeps the record until the flash is over" ~: do
      let c = hitCfg { gracePeriod = 0.1 }
          st = (hitRound c [touch 0]) { enemies = [] }
      isJust (ticksAt c [100.2] st).hitAt @? "flash still running"
      isNothing (ticksAt c [100.2, 100.31] st).hitAt @? "flash over"

  , "the builder is pure: the same input gives the same Scene" ~: do
      let st = hitRound hitCfg [touch 0]
      sceneAt hitCfg 100.17 st @?= sceneAt hitCfg 100.17 st
  ]

lifeRows :: Test
lifeRows = TestLabel "purity" $ TestList
  [ "the builder is pure: the same input gives the same Scene" ~: do
      let st = typeKeys "cat" (meterRound 9 [cat])
      sceneAt meterCfg 10.07 st @?= sceneAt meterCfg 10.07 st

  , "Start clears every record" ~: do
      let st = typeKeys "cat" (meterRound 9 [cat])
          fresh = step meterCfg testWords (Start 2 emptySave) st
      fresh.hitAt @?= Nothing
  ]
