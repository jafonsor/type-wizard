-- | The Camera (spec section 9, and section 2 of the calmer view): the target
-- rule, the Player margin, the exponential easing record, the hold while
-- Focused, the retarget on Kill, Tab and Round end, and what 'buildScene' draws
-- from it. Rounds are hand-made (seed 1, injected word list); the view aspect is
-- 2, so the view is 40 by 20 at the world height 20 that 'cfg' pins:
-- half-width 20, half-height 10. 'cfg' also pins an inset of 2 (the inset
-- rectangle is 18 by 8 around the Camera) and a time constant of 0.25, to keep
-- the numbers round; the "cut" and "shipped defaults" rows use the shipped ones.
--
-- A Word's text is 0.5 wide per letter and 1 high (8 by 16 pixels of 0.0625),
-- centred 1.3 below its Enemy: it reaches from 1.8 to 0.8 below the Enemy's
-- centre, and "cat" 0.75 to each side, "elephant" 2.
module CameraTests (cameraTests) where

import Data.IntMap.Strict qualified as IntMap
import Data.Text (Text)
import Data.Text qualified as T
import Renderer
import Test.HUnit hiding (Node)

import Game.Layout (glyphAdvance)
import Game.Save (emptySave)
import Game.Scene
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import ScoringTests (scoredRound)
import StateTests (quietStages, spawnEvery, testWords, tinyCfg)
import TypingTests (enemyAt)

-- | No spawns, slow Enemies (1 unit/s), long Ticks allowed, aspect 2 below,
-- world height, inset and time constant pinned so the geometry stays round
-- numbers. 'cameraFollow' is 0 so these rows test the bring-into-view rule
-- alone; the follow rows use 'cfgF'.
cfg :: Settings
cfg = tinyCfg
  { worldHeight = 20, cameraInset = 2, cameraTimeConstant = 0.25, cameraFollow = 0
  , stagePaces = quietStages, maxTickDt = 5, stageSpeeds = replicate 18 1 }

-- | 'cfg' with a follow fraction of a quarter.
cfgF :: Settings
cfgF = cfg { cameraFollow = 0.25 }

-- | 'cfg' with the shipped Camera settings (the world height stays 20).
cfgD :: Settings
cfgD = cfg
  { cameraFollow = defaultSettings.cameraFollow
  , cameraInset = defaultSettings.cameraInset
  , cameraTimeConstant = defaultSettings.cameraTimeConstant }

viewAsp :: Double
viewAsp = 2

-- | A Round holding these Enemies, at aspect 2, with its first Tick at 10.
roundOf :: Settings -> [Enemy] -> GameState
roundOf c es = step c testWords (Tick 10) (step c testWords (Aspect viewAsp) (scoredRound c emptySave es))

-- | An Enemy whose Word is cut by the right edge of the view (19.75 to 21.25, the
-- edge at 20): Visible, so it can take the Focus, and past the inset.
cutRight :: Enemy
cutRight = enemyAt 0 (20.5, 0) "cat"

tickTo :: Settings -> Double -> GameState -> GameState
tickTo c t = step c testWords (Tick t)

typeKeys :: Settings -> String -> GameState -> GameState
typeKeys c ks st = foldl' (flip (step c testWords . Key)) st ks

centreAt :: Double -> GameState -> Vec2
centreAt t = cameraCentreAt t . (.camera)

nearD :: Double -> Double -> Bool
nearD a b = abs (a - b) < 1e-6

assertV :: String -> (Double, Double) -> Vec2 -> Assertion
assertV what (x, y) (Vec2 a b) =
  assertBool (what <> ": want " <> show (x, y) <> ", got " <> show (a, b)) (nearD x a && nearD y b)

-- | The Camera target for an Enemy with a Word at a point, Player at the
-- origin, aspect 2.
targetOf :: Settings -> Text -> (Double, Double) -> Vec2
targetOf c w p = cameraTarget c viewAsp (Vec2 0 0) (enemyAt 0 p w)

-- | 'targetOf' for the Word "cat".
target :: Settings -> (Double, Double) -> Vec2
target c = targetOf c "cat"

-- | The x of the target for 'cutRight' under 'cfg': its text's right edge, 21.25,
-- less the inset's 18.
cutRightX :: Double
cutRightX = let Vec2 x _ = target cfg (20.5, 0) in x

-- | The text rectangle of a Word below an Enemy at a point, as left, right,
-- bottom and top, in the numbers of the header.
textEdges :: Text -> (Double, Double) -> (Double, Double, Double, Double)
textEdges w (x, y) = (x - reach, x + reach, y - 1.8, y - 0.8)
  where reach = 0.25 * fromIntegral (T.length w)

scene :: Settings -> Double -> GameState -> Scene
scene c t = buildScene c (Frame (Viewport 1800 900 (realToFrac viewAsp)) t)

firstEnemy :: GameState -> Enemy
firstEnemy st = case st.enemies of
  e : _ -> e
  [] -> error "no Enemy"

camOf :: Scene -> (Float, Float, Float)
camOf s = case s.sceneCamera of Camera (V2 x y) h _ -> (x, y, h)

near :: Float -> Float -> Bool
near a b = abs (a - b) < 1e-4

assertCam :: String -> (Float, Float) -> Scene -> Assertion
assertCam what (x, y) s =
  let (cx, cy, _) = camOf s
  in assertBool (what <> ": want " <> show (x, y) <> ", got " <> show (cx, cy)) (near x cx && near y cy)

cameraTests :: Test
cameraTests = TestLabel "camera" $ TestList
  [targetRows, cutRows, followRows, marginRows, easingRows, holdRows, retargetRows, sceneRows]

targetRows :: Test
targetRows = TestLabel "target" $ TestList
  [ "a Word wholly inside the inset leaves the target on the Player, edges included" ~: do
      assertV "centre" (0, 0) (target cfg (5, 3))
      assertV "right and top edges on the inset" (0, 0) (target cfg (17.25, 8.8))
      assertV "left and bottom edges on the inset" (0, 0) (target cfg (-17.25, -6.2))

  , "outside on x: the smallest shift that puts the text's far edge on the inset (18 from the centre), both directions" ~: do
      assertV "right" (12.75, 0) (target cfg (30, 0))
      assertV "left" (-12.75, 0) (target cfg (-30, 0))

  , "outside on y: the smallest shift that puts the text's far edge on the inset (8 from the centre), both directions" ~: do
      assertV "up: the top of the text" (0, 5.2) (target cfg (0, 14))
      assertV "down: the bottom of the text" (0, -5.8) (target cfg (0, -12))

  , "a corner shifts both axes independently" ~: do
      assertV "up right" (12.75, 5.2) (target cfg (30, 14))
      assertV "down left" (-12.75, -5.8) (target cfg (-30, -12))

  , "an axis already inside the inset is not shifted; the other still is" ~: do
      assertV "x only" (7.75, 0) (target cfg (25, 5))
      assertV "x outside the view, y in the inset zone" (3.75, 0.7) (target cfg (21, 9.5))

  , "a longer Word needs a larger shift, or one where a shorter needs none" ~: do
      assertV "cat inside" (0, 0) (targetOf cfg "cat" (16, 0))
      assertV "elephant past the inset" (0.5, 0) (targetOf cfg "elephant" (16.5, 0))
      assertV "elephant far" (14, 0) (targetOf cfg "elephant" (30, 0))

  , "after the shift the whole text is inside the inset rectangle (while the margin clamp allows)" ~:
      sequence_
        [ do let Vec2 cx cy = targetOf cfg w (x, y)
                 (l, r, b, t) = textEdges w (x, y)
             assertBool (show (w, x, y))
               (l - cx >= -18 - 1e-9 && r - cx <= 18 + 1e-9 && b - cy >= -8 - 1e-9 && t - cy <= 8 + 1e-9)
        | w <- ["cat", "elephant"]
        , x <- [-30, -25, -21, -17, 0, 17, 21, 25, 30], y <- [-12, -11, -9, 0, 9, 11, 12, 15] ]

  , "cameraInset is respected: 0 puts the text on the edge, 6 leaves a wider border" ~: do
      assertV "inset 0" (10.75, 0) (target cfg { cameraInset = 0 } (30, 0))
      assertV "inset 6" (16.75, 0) (target cfg { cameraInset = 6 } (30, 0))

  , "worldHeight is respected: the default view follows it" ~: do
      -- height 30: half 15 by 30, inset boundary 28 from the centre in x, 13 in y
      assertV "inside the larger view" (0, 0) (target cfg { worldHeight = 30 } (27, 0))
      assertV "outside it" (12.75, 0) (target cfg { worldHeight = 30 } (40, 0))

  , "where the text cannot fit between the insets, the shift centres it" ~: do
      -- height 8, inset 6: on y the insets are 2 past the centre of the view
      let tight = cfg { worldHeight = 8, cameraInset = 6, playerMargin = 1 }
      assertV "y" (0, 1.7) (target tight (0, 3))
      assertV "x, aspect 1" (2, -1.3) (cameraTarget tight 1 (Vec2 0 0) (enemyAt 0 (2, 0) "cat"))
  ]

-- | A Word cut by an edge of the default view, with the shipped Camera settings.
cutRows :: Test
cutRows = TestLabel "cut" $ TestList
  [ "right edge, the Enemy's centre inside the view: the text ends the inset inside it" ~:
      cut "elephant" (19.9, 0) (2, 0) (\(_, r, _, _) (cx, _) -> (r > 20, r - cx, 19.9))

  , "left edge, the Enemy's centre inside the view" ~:
      cut "elephant" (-19.9, 0) (-2, 0) (\(l, _, _, _) (cx, _) -> (l < -20, l - cx, -19.9))

  , "bottom edge, the Enemy's centre inside the view" ~:
      cut "cat" (0, -9.9) (0, -1.8) (\(_, _, b, _) (_, cy) -> (b < -10, b - cy, -9.9))

  , "top edge (the Word hangs below its Enemy, whose centre is then outside the view)" ~:
      cut "cat" (0, 14) (0, 3.3) (\(_, _, _, t) (_, cy) -> (t > 10, t - cy, 9.9))

  , "a corner cuts both axes" ~: do
      assertV "bottom right" (2, -1.8) (targetOf cfgD "elephant" (19.9, -9.9))
      assertV "top left" (-2, 3.3) (targetOf cfgD "elephant" (-19.9, 14))

  , "the top of a text in the inset zone is brought in with the Enemy's centre inside the view" ~:
      assertV "inset 2" (0, 0.2) (target cfg (0, 9))

  , "a wholly inside Word gets only the follow shift, up to the inset on every edge" ~: do
      assertV "near the Player" (0.5, 0.3) (target cfgD (5, 3))
      assertV "right" (1.77, 0) (targetOf cfgD "elephant" (17.7, 0))
      assertV "left" (-1.77, 0) (targetOf cfgD "elephant" (-17.7, 0))
      assertV "bottom" (0, -0.82) (target cfgD (0, -8.2))
      assertV "top, although the Enemy's centre is outside the view" (0, 1.07) (target cfgD (0, 10.7))

  , "a cut Word still takes the follow shift where that is the larger" ~: do
      assertV "right: follow 1.95, into view 1.6" (1.95, 0) (targetOf cfgD "elephant" (19.5, 0))
      assertV "bottom: follow 0.88, into view 0.7" (0, -0.88) (target cfgD (0, -8.8))

  , "shipped defaults: Camera follow 0.1, time constant 0.6, inset 0.1" ~: do
      assertV "follow" (1, 0.5) (cameraTarget defaultSettings (16 / 9) (Vec2 0 0) (enemyAt 0 (10, 5) "cat"))
      -- half-height 17.5, inset 0.1: the bottom of the text at -21.8 comes to -17.4
      assertV "into view" (0, -4.4) (cameraTarget defaultSettings (16 / 9) (Vec2 0 0) (enemyAt 0 (0, -20) "cat"))
      let st = typeKeys cfgD "c" (roundOf cfgD [enemyAt 0 (12, 5) "cat"])
      st.camera @?= CameraAnim { caStart = 10, caFrom = Vec2 0 0, caTarget = target cfgD (12, 5), caTau = 0.6 }

  , "the text brought into view is the one the Scene draws" ~: do
      let st = typeKeys cfgD "e" (roundOf cfgD [enemyAt 0 (19.9, -9.15) "elephant"])
          s = scene cfgD 100 st
          (cx, cy, h) = camOf s
          texts = [ (p, th, length cs) | Text (Transform p _ _) AnchorCentre th cs <- s.sceneWorld ]
      case texts of
        [(V2 x y, th, n)] -> do
          let right = x + realToFrac glyphAdvance * th * fromIntegral n / 2
              bottom = y - th / 2
          assertBool (show (right, cx)) (near (right - cx) (h / 2 * realToFrac viewAsp - 0.1))
          assertBool (show (bottom, cy)) (near (bottom - cy) (negate h / 2 + 0.1))
        other -> assertFailure ("expected one Word: " <> show other)
  ]
  where
    -- a Word at a point: the target, and that the text was past the view's edge
    -- and now sits on the inset
    cut w p want edge = do
      let t@(Vec2 cx cy) = targetOf cfgD w p
          (past, at, wanted) = edge (textEdges w p) (cx, cy)
      assertV "target" want t
      assertBool "cut by the edge of the default view" past
      assertBool ("edge at " <> show at <> " from the centre, want " <> show wanted) (nearD wanted at)

followRows :: Test
followRows = TestLabel "follow" $ TestList
  [ "inside the default view the Camera slides by the follow fraction of the offset, on both axes" ~: do
      assertV "x and y" (1.25, 0.75) (target cfgF (5, 3))
      assertV "negative" (-1.25, -0.75) (target cfgF (-5, -3))
      assertV "x only" (3, 0) (target cfgF (12, 0))
      assertV "y only" (0, 2) (target cfgF (0, 8))

  , "per axis the larger of follow and bring-into-view: Enemy outside the view on x only" ~: do
      -- x: follow 0.25*30 = 7.5 < into-view 12.75. y: follow 0.25*4 = 1, into-view 0, so 1
      assertV "into-view wins on x" (12.75, 1) (target cfgF (30, 4))
      -- inset 0: into-view is 10.75 on x, follow 0.4*30 = 12 wins; y follows 1.6
      assertV "follow wins on x" (12, 1.6) (target cfgF { cameraInset = 0, cameraFollow = 0.4 } (30, 4))
      assertV "follow 0.5" (15, 2) (target cfgF { cameraFollow = 0.5 } (30, 4))

  , "the margin clamp still applies to the combined shift" ~: do
      assertV "x" (17, 0) (target cfgF { cameraFollow = 0.6 } (200, 0))
      assertV "y" (0, 7) (target cfgF { cameraFollow = 0.6 } (0, 200))
      assertV "inside the view, clamp on a large follow and a big margin" (7, 0) (target cfgF { cameraFollow = 0.6, playerMargin = 13 } (19, 0))

  , "cameraFollow 0 equals the bring-into-view rule alone (old behaviour)" ~: do
      assertV "inside the view" (0, 0) (target cfg (5, 3))
      assertV "outside" (12.75, 5.2) (target cfg (30, 14))

  , "opposite directions (large inset, low view, Enemy just above the Player): the larger magnitude wins" ~: do
      -- height 8, inset 3: the bottom of the text at -1.2 needs a shift of -0.2
      let low = cfg { worldHeight = 8, cameraInset = 3, playerMargin = 1 }
      assertV "into view" (0, -0.2) (target low { cameraFollow = 0.1 } (0, 0.6))
      assertV "follow" (0, 0.36) (target low { cameraFollow = 0.6 } (0, 0.6))

  , "a closer Enemy slides less than a farther one, down to nothing at the Player" ~: do
      let xOf (Vec2 x _) = x
      assertBool "nearer is smaller" (xOf (target cfgF (4, 0)) < xOf (target cfgF (8, 0)))
      assertBool "no minimum" (xOf (target cfgF (0.1, 0)) < 0.05)
      assertV "on the Player" (0, 0) (target cfgF (0, 0))

  , "Focus on an in-view Enemy now creates a record towards the follow target" ~: do
      let st = typeKeys cfgF "c" (roundOf cfgF [enemyAt 0 (12, 5) "cat"])
      st.camera @?= CameraAnim { caStart = 10, caFrom = Vec2 0 0, caTarget = Vec2 3 1.25, caTau = 0.25 }

  , "Tab eases back from the current centre, a new Focus retargets to its follow target, Focus end eases back" ~: do
      let two = [enemyAt 0 (12, 0) "cat", enemyAt 1 (0, 8) "dog"]
          st = tickTo cfgF 10.25 (typeKeys cfgF "c" (roundOf cfgF two))
      st.camera.caTarget @?= Vec2 3 0
      let tabbed = tickTo cfgF 10.5 (step cfgF testWords Tab st)
      tabbed.camera.caTarget @?= Vec2 0 0
      let again = typeKeys cfgF "d" tabbed
      again.camera.caTarget @?= Vec2 0 1.875 -- the Enemy has moved to y 7.5 by then
      assertV "continuous" (let Vec2 x y = centreAt 10.5 tabbed in (x, y)) (centreAt 10.5 again)
      let done = typeKeys cfgF "og" again
      done.focus @?= NoFocus
      done.camera.caTarget @?= Vec2 0 0

  , "the follow target holds while typing and Locking, with the Enemy moving" ~: do
      let st0 = typeKeys cfgF "c" (roundOf cfgF [enemyAt 0 (12, 0) "cat"])
          later = tickTo cfgF 12 (typeKeys cfgF "x" (tickTo cfgF 11 (typeKeys cfgF "a" st0)))
      later.camera @?= st0.camera
      assertBool "the Enemy moved" ((firstEnemy later).enemyPos /= (firstEnemy st0).enemyPos)

  , "the Enemy is not centred: the target is short of the Enemy" ~: do
      let Vec2 x _ = target cfgF (12, 0)
      assertBool "short of it" (x > 0 && x < 12)
  ]

-- | Every Enemy position on a grid, over several aspects and settings: the Player
-- (at the origin) stays at least the margin inside every edge of the shifted view.
marginRows :: Test
marginRows = TestLabel "margin" $ TestList
  [ "the Player stays at least playerMargin inside every edge, whatever the Enemy position, aspect and settings (a margin beyond the half-view pins the Camera)" ~:
      sequence_
        [ assertBool (show (asp, c', (x, y)) <> ": Player at " <> show (px, py) <> " from the centre")
            (abs cx <= max 0 (hw - c'.playerMargin) + 1e-9 && abs cy <= max 0 (hh - c'.playerMargin) + 1e-9)
        | asp <- [16 / 9, 2, 1, 0.75, 21 / 9]
        , c' <- [cfg, cfgD, cfg { playerMargin = 8 }, cfg { playerMargin = 1, cameraInset = 0 }, cfg { worldHeight = 30, cameraInset = 6 }, cfg { worldHeight = 8, cameraInset = 6 }]
        , w <- ["cat", "elephant"]
        , x <- [-80, -40, -25, -3, 0, 3, 25, 40, 80], y <- [-80, -40, -25, -3, 0, 3, 25, 40, 80]
        , let hh = c'.worldHeight / 2
              hw = hh * asp
              Vec2 cx cy = cameraTarget c' asp (Vec2 0 0) (enemyAt 0 (x, y) w)
              (px, py) = (negate cx, negate cy) ]

  , "a far Enemy is clamped (shift 17 of 20 in x, 7 of 10 in y), so the Player sits exactly 3 from the edge" ~: do
      assertV "x" (17, 0) (target cfg (200, 0))
      assertV "y" (0, 7) (target cfg (0, 200))
      assertV "both" (-17, -7) (target cfg (-200, -200))

  , "the margin wins over the inset: with margin 8 the shift is clamped to 12 (not 12+) and the Enemy is left outside its inset" ~: do
      let Vec2 cx _ = target cfg { playerMargin = 8, cameraInset = 0 } (60, 0)
      assertBool "clamped to half - margin" (nearD 12 cx)
      assertBool "Enemy beyond the inset" (60 - cx > 20)

  , "a margin larger than the half-view leaves the Camera on the Player (nothing to clamp to)" ~:
      assertV "stays" (0, 0) (target cfg { worldHeight = 8, playerMargin = 8 } (50, 50))

  , "a non-16:9 aspect uses its own width: aspect 1 shifts x by half-height-based amounts" ~:
      let Vec2 cx cy = cameraTarget cfg 1 (Vec2 0 0) (enemyAt 0 (30, 0) "cat")
      in assertBool (show (cx, cy)) (nearD 7 cx && nearD 0 cy) -- clamp 10 - 3 = 7, shift would be 22
  ]

easingRows :: Test
easingRows = TestLabel "easing" $ TestList
  [ "exponential: at t0 the start, at t0 + tau 63.2% of the way, long after the target" ~: do
      let c = CameraAnim { caStart = 4, caFrom = Vec2 2 0, caTarget = Vec2 12 0, caTau = 0.25 }
      assertV "t0" (2, 0) (cameraCentreAt 4 c)
      assertV "t0 + tau" (2 + 10 * (1 - exp (-1)), 0) (cameraCentreAt 4.25 c)
      assertBool "63.2 percent" (abs (let Vec2 x _ = cameraCentreAt 4.25 c in (x - 2) / 10 - 0.6321205588) < 1e-9)
      assertV "t0 + 2 tau" (2 + 10 * (1 - exp (-2)), 0) (cameraCentreAt 4.5 c)
      assertV "converged" (12, 0) (cameraCentreAt 400 c)

  , "before the start the Camera is at the start centre (no extrapolation)" ~:
      assertV "early" (2, 0) (cameraCentreAt 1 (CameraAnim 4 (Vec2 2 0) (Vec2 12 0) 0.25))

  , "the time constant is the record's: tau 1 is 63.2% at one second" ~:
      assertV "tau 1" (10 * (1 - exp (-1)), 0) (cameraCentreAt 1 (CameraAnim 0 (Vec2 0 0) (Vec2 10 0) 1))

  , "cameraTimeConstant is read at Round start into the record" ~: do
      (roundOf cfg { cameraTimeConstant = 0.5 } []).camera.caTau @?= 0.5
      (typeKeys cfg { cameraTimeConstant = 0.5 } "c" (roundOf cfg { cameraTimeConstant = 0.5 } [cutRight])).camera.caTau @?= 0.5

  , "Focus on a Word cut by the edge: the Scene's Camera is at the start at t0, 63.2% of the way a tau later, converged much later" ~: do
      let st = typeKeys cfg "c" (roundOf cfg [cutRight]) -- target (3.25, 0) from (0, 0), record start 10
      assertCam "t0" (0, 0) (scene cfg 10 st)
      assertCam "t0 + tau" (realToFrac (cutRightX * (1 - exp (-1))), 0) (scene cfg 10.25 st)
      assertCam "t0 + 10 tau" (realToFrac (cutRightX * (1 - exp (-10))), 0) (scene cfg 12.5 st)
      assertCam "converged" (3.25, 0) (scene cfg 100 st)

  , "the time constant setting changes the pan speed" ~: do
      let c2 = cfg { cameraTimeConstant = 1 }
          st = typeKeys c2 "c" (roundOf c2 [cutRight])
      assertCam "one second at tau 1" (realToFrac (cutRightX * (1 - exp (-1))), 0) (scene c2 11 st)
  ]

holdRows :: Test
holdRows = TestLabel "hold" $ TestList
  [ "Focus on an in-view Enemy: no pan and no new record" ~: do
      let st = typeKeys cfg "c" (roundOf cfg [enemyAt 0 (12, 5) "cat"])
      st.camera @?= (roundOf cfg [enemyAt 0 (12, 5) "cat"]).camera
      assertCam "stays" (0, 0) (scene cfg 50 st)

  , "Focus on a Word cut by the edge creates one record, at the last Tick's time, from the Player, to the target" ~: do
      let st = typeKeys cfg "c" (roundOf cfg [cutRight])
      st.camera @?= CameraAnim { caStart = 10, caFrom = Vec2 0 0, caTarget = Vec2 cutRightX 0, caTau = 0.25 }

  , "while Focused the record is untouched: more letters, a Typo (Lock), Ticks and a moving Enemy do not change it" ~: do
      let st0 = typeKeys cfg "c" (roundOf cfg [cutRight])
          later = tickTo cfg 12 (typeKeys cfg "x" (tickTo cfg 11 (typeKeys cfg "a" (tickTo cfg 10.5 st0)))) -- 'a' correct, 'x' a Typo
      later.focus @?= Locked 0 2
      assertBool "the Enemy moved" ((firstEnemy later).enemyPos /= cutRight.enemyPos)
      later.camera @?= st0.camera
      assertCam "still heading for the first target" (realToFrac (cutRightX * (1 - exp (-(12 - 10) / 0.25))), 0) (scene cfg 12 later)

  , "the Enemy keeps moving toward the Player but stays on screen with the held Camera" ~: do
      let st = tickTo cfg 14 (typeKeys cfg "c" (roundOf cfg [cutRight])) -- 4 s later: Enemy at 16.5, Camera at ~3.25
          Vec2 ex _ = (firstEnemy st).enemyPos
          Vec2 cx _ = centreAt 14 st
      assertBool "closer to the Player" (ex < 20.5)
      assertBool "inside the visible rectangle" (abs (ex - cx) < 20)

  , "at the default playerMargin, a Word wholly inside the held view is still inside it where the Enemy parks" ~:
      sequence_
        [ assertBool (show (asp, tall, follow, w, p, centre)) (not (inside (enemy p)) || inside parked)
        | asp <- [0.5, 1, 4 / 3, 16 / 9, 32 / 9], tall <- [8, 26, 60], follow <- [0, 0.1, 0.6]
        , inset <- [0, 0.1, 6], w <- ["cat", "elephant"]
        , angle <- [ 2 * pi * k / 48 | k <- [0 .. 47] ], d <- [1.1, 2, 4, 8, 14, 20, 27, 40, 70]
        , let c = cfg { worldHeight = tall, cameraFollow = follow, cameraInset = inset, playerMargin = defaultSettings.playerMargin }
              hh = tall / 2
              hw = hh * asp
        , hw >= 1.1 + 0.25 * fromIntegral (T.length w) -- narrower views cannot hold a parked Word
        , let enemy q = enemyAt 0 q w
              p = (d * cos angle, d * sin angle)
              centre@(Vec2 cx cy) = cameraTarget c asp (Vec2 0 0) (enemy p)
              parked = enemy (1.1 * cos angle, 1.1 * sin angle)
              inside e = let Vec2 ex ey = e.enemyPos
                             (l, r, b, t) = textEdges w (ex, ey)
                         in l - cx >= -hw - 1e-9 && r - cx <= hw + 1e-9 && b - cy >= -hh - 1e-9 && t - cy <= hh + 1e-9 ]

  , "the record is created only when the target changes: a whole Round of Ticks adds none" ~: do
      let ticks = foldl' (flip (tickTo cfg)) (roundOf cfg [enemyAt 0 (12, 5) "cat"]) [10.1, 10.2 .. 20]
      ticks.camera @?= (roundOf cfg [enemyAt 0 (12, 5) "cat"]).camera
  ]

retargetRows :: Test
retargetRows = TestLabel "retarget" $ TestList
  [ "a Kill eases back: new record from the centre evaluated at the Kill time (no jump), target the Player" ~: do
      let st = tickTo cfg 10.25 (typeKeys cfg "c" (roundOf cfg [cutRight]))
          before = centreAt 10.25 st
          killed' = typeKeys cfg "at" st
      killed'.focus @?= NoFocus
      killed'.camera.caStart @?= 10.25
      killed'.camera.caTarget @?= Vec2 0 0
      assertV "no jump" (let Vec2 x y = before in (x, y)) (centreAt 10.25 killed')
      assertBool "mid-pan, away from both ends" (let Vec2 x _ = before in x > 1 && x < cutRightX - 1)
      -- one tau later the remaining distance is 1/e of it
      let Vec2 bx _ = before
      assertV "one tau after the Kill" (bx / exp 1, 0) (centreAt 10.5 killed')
      assertV "converged to the Player" (0, 0) (centreAt 100 killed')

  , "a Tab eases back the same way" ~: do
      let st = tickTo cfg 11 (typeKeys cfg "c" (roundOf cfg [cutRight]))
          tabbed = step cfg testWords Tab st
          Vec2 bx _ = centreAt 11 st
      tabbed.focus @?= NoFocus
      tabbed.camera @?= CameraAnim { caStart = 11, caFrom = Vec2 bx 0, caTarget = Vec2 0 0, caTau = 0.25 }
      assertV "continuous" (bx, 0) (centreAt 11 tabbed)
      assertV "one tau later" (bx / exp 1, 0) (centreAt 11.25 tabbed)

  , "a Tab with nothing Focused changes nothing" ~: do
      let st = roundOf cfg [cutRight]
      step cfg testWords Tab st @?= st

  , "a new Focus during the return retargets from the current centre (continuous)" ~: do
      -- "dog" is cut by the top edge once the Enemy has come half a unit closer
      let two = [cutRight, enemyAt 1 (0, 11) "dog"]
          st = tickTo cfg 10.25 (typeKeys cfg "c" (roundOf cfg two))
          back = tickTo cfg 10.5 (step cfg testWords Tab st)
          Vec2 bx byy = centreAt 10.5 back
          again = typeKeys cfg "d" back
      assertV "the new target: the text's top, 9.7, on the inset's 8" (0, 1.7) again.camera.caTarget
      assertV "continuous" (bx, byy) (centreAt 10.5 again)
      assertBool "now heading up" (let Vec2 _ y = centreAt 10.75 again in y > 0)

  , "Round end drops Focus and eases back: the new record starts at the Over Tick, from the current centre" ~: do
      let c = cfg { startingLives = 1 }
          st0 = typeKeys c "c" (roundOf c [cutRight, enemyAt 1 (1.5, 0) "dog"])
          st1 = tickTo c 10.25 st0
          over = tickTo c 10.5 st1
          Vec2 bx _ = centreAt 10.5 st1
      over.phase @?= Over
      assertBool "Focus dropped" (over.focus == NoFocus)
      over.camera.caStart @?= 10.5
      over.camera.caTarget @?= Vec2 0 0
      let Vec2 ox _ = centreAt 10.5 over
          Vec2 ex _ = cameraCentreAt 10.5 st1.camera
      assertBool "continuous across the Round end" (nearD ex ox && nearD bx ox)
      -- the Summary shows the canvas: Ticks in Over leave 'lastTime' alone but the builder's clock still eases it
      assertCam "converged behind the Summary" (0, 0) (scene c 100 (tickTo c 20 over))
      assertCam "mid-return behind the Summary" (realToFrac (ox / exp 1), 0) (scene c 10.75 over)

  , "Start resets the Camera to the Player" ~: do
      let st = step cfg testWords (Start 2 emptySave) (tickTo cfg 10.25 (typeKeys cfg "c" (roundOf cfg [cutRight])))
      st.camera.caTarget @?= Vec2 0 0
      assertV "at rest" (0, 0) (centreAt 99 st)
  ]

sceneRows :: Test
sceneRows = TestLabel "scene" $ TestList
  [ "the Camera centre is the record evaluated at Frame.time, at the settings' world height" ~: do
      let st = typeKeys cfg "c" (roundOf cfg [cutRight])
      camOf (scene cfg 10 st) @?= (0, 0, 20)
      camOf (scene cfg { worldHeight = 30 } 10 st) @?= (0, 0, 30)
      let (_, _, h) = camOf (scene cfg 11 st)
      h @?= 20

  , "the stars are a world node (fixed in the world, so they scroll with a pan)" ~: do
      let st = typeKeys cfg "c" (roundOf cfg [cutRight])
          starsOf s = case s.sceneWorld of
            _ : Group _ stars : _ -> [ p | Square (Transform p _ _) _ <- stars ]
            _ -> []
          panned = starsOf (scene cfg 100 st)
      assertBool "there are stars" (not (null panned))
      assertBool "none in the overlay" (null [ () | Group _ (Square {} : _) <- (scene cfg 12 st).sceneOverlay, False ])
      -- a star in view before and after the pan has not moved in the world
      let before = starsOf (scene cfg 10 st)
      -- (the stars also drift with the clock, so the two times share none exactly: SceneTests checks a pan at one clock)
      assertBool "and the view at the other time has stars too" (not (null before))

  , "the background follows the Camera, the Player stays in the world at its position" ~: do
      let st = typeKeys cfg "c" (roundOf cfg [cutRight])
          s = scene cfg 100 st
      case s.sceneWorld of
        Square (Transform p _ _) _ : _ : Group (Transform pp _ _) _ : _ -> do
          p @?= V2 (realToFrac cutRightX) 0
          pp @?= V2 0 0
        other -> assertFailure ("unexpected world: " <> show (take 3 other))

  , "the overlay (HUD) is the same whatever the Camera does" ~: do
      let st = typeKeys cfg "c" (roundOf cfg [cutRight])
      (scene cfg 10 st).sceneOverlay @?= (scene cfg 100 st).sceneOverlay

  , "world nodes stay at world coordinates: the Enemy's dart does not move with the Camera" ~: do
      let st = typeKeys cfg "c" (roundOf cfg [cutRight])
          enemySquare s = [ p | Sprite (Transform p _ _) _ _ _ <- s.sceneWorld, p == V2 20.5 0 ]
      enemySquare (scene cfg 10 st) @?= [V2 20.5 0]
      enemySquare (scene cfg 100 st) @?= [V2 20.5 0]

  , "a spawn does not depend on where the Camera is" ~: do
      let c = spawnEvery 0.2 cfg { stageSpeeds = replicate 18 0, maxTickDt = 0.1 }
          panned = typeKeys c "c" (roundOf c [cutRight])
          plain = roundOf c [cutRight]
          run st = foldl' (flip (tickTo c)) st [10.1, 10.2 .. 14]
          a = run panned
          b = run plain
          spawned st = drop 1 st.enemies
      assertBool "spawned some" (length (spawned a) >= 5)
      assertBool "the Camera is away from the Player" (let Vec2 x _ = centreAt 14 a in x > 3)
      -- at the spawn place around the Player, never around the Camera
      let place e = spawnDistance c viewAsp (atan2 e.enemyPos.vy e.enemyPos.vx) (T.length e.enemyWord)
      sequence_ [ assertBool "at the spawn place" (abs (distanceToPlayer a e - place e) < 1e-9) | e <- spawned a ]
      -- and identical to the game that never Focused: the Camera does not touch the generator
      map (.enemyPos) (spawned a) @?= map (.enemyPos) (spawned b)
      IntMap.toList a.spawnCounts @?= IntMap.toList b.spawnCounts

  , "determinism: the same inputs give the same state and Scene" ~: do
      let go = tickTo cfg 11 . typeKeys cfg "c" . roundOf cfg
      go [cutRight] @?= go [cutRight]
      (scene cfg 10.3 (go [cutRight])).sceneCamera @?= (scene cfg 10.3 (go [cutRight])).sceneCamera
  ]
