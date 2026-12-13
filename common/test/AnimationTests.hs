-- | The Shot and Plus Sign animations (spec sections 6 and 9): the records the
-- step creates and expires, and what the builder evaluates from them at chosen
-- times. Rounds are hand-made (seed 1, injected word list); the Kill is typing
-- "cat" at Tick time 10, so a record starts at 10.
module AnimationTests (animationTests) where

import Data.List (nub, sort)
import Data.Maybe (fromMaybe)
import Renderer
import Test.HUnit hiding (Node)

import Game.Layout (controlsHintText, menuHintText, pieceCount, pieceSize, pieceStart, pieceTravel, piecesTime)
import Game.Save (emptySave)
import Game.Scene
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import ScoringTests (scoredRound)
import StateTests (testWords, tinyCfg)
import TypingTests (enemyAt)

-- | A Round holding the Enemies, with a first Tick at 10 (so 'lastTime' is 10),
-- at this Streak, which sets the Shot's colour, and with the Bonus the old
-- groups of ten gave the Kill that makes it one longer (Streak 9: a Bonus of 1,
-- so the Kill pays 2 Points).
roundAt :: Settings -> Int -> [Enemy] -> GameState
roundAt cfg strk es = step cfg testWords (Tick 10) (scoredRound cfg emptySave es) { streak = strk, bonus = (strk + 1) `div` 10 }

cat :: Enemy
cat = enemyAt 0 (6, 0) "cat"

killed :: Settings -> Int -> GameState
killed cfg strk = foldl' (flip (step cfg testWords . Key)) (roundAt cfg strk [cat]) ("cat" :: String)

oneKill :: GameState
oneKill = killed cfg0 0

-- | The first record of a state.
anim :: GameState -> KillAnim
anim st = case st.killAnims of
  k : _ -> k
  [] -> error "no record"

-- | The first Plus Sign of a record.
firstSign :: KillAnim -> PlusSign
firstSign k = case k.kaSigns of
  p : _ -> p
  [] -> error "no Plus Sign"

-- | The first of these states in which the Round is Over.
firstOver :: [GameState] -> GameState
firstOver states = case [ s | s <- states, s.phase == Over ] of
  s : _ -> s
  [] -> error "the Round should end"

-- | The Scene of a state at a frame time (16:9).
sceneAt :: Settings -> Double -> GameState -> Scene
sceneAt cfg t = buildScene cfg (Frame (Viewport 1600 900 (16 / 9)) t)

-- | The world nodes after the Player, the meter (not drawn behind the winning
-- screen and the Summary) and the Enemies: the animation nodes.
animNodes :: Settings -> Double -> GameState -> [Node]
animNodes cfg t st = drop ((if hudShown st then 4 else 3) + 3 * length st.enemies) (sceneAt cfg t st).sceneWorld

near :: Float -> Float -> Bool
near a b = abs (a - b) < 1e-4

assertNear :: String -> Float -> Float -> Assertion
assertNear what want got = assertBool (what <> ": want " <> show want <> ", got " <> show got) (near want got)

-- | The Plus Signs among the nodes: (position, size, alpha).
signs :: [Node] -> [(V2, Float, Float)]
signs ns = [ (p, sx, a) | Group (Transform p _ (V2 sx _)) (Square _ (Colour _ _ _ a) : _) <- ns ]

-- | The Shots among the nodes: (position, direction, size, colour).
shots :: [Node] -> [(V2, Int, V2, Colour)]
shots ns = [ (p, d, sz, c) | Sprite (Transform p _ sz) ShotArrow d c <- ns ]

-- | The pieces of a destroyed Enemy: the Squares of three game pixels.
pieces :: [Node] -> [(V2, Float, Colour)]
pieces ns = [ (p, w, c) | Square (Transform p 0 (V2 w h)) c <- ns, w == h, w == realToFrac pieceSize ]

-- | The first 'Colour' of a Plus Sign group (its alpha aside).
signColour :: Node -> Maybe Colour
signColour (Group _ (Square _ c : _)) = Just c
signColour _ = Nothing

cfg0 :: Settings
-- | The timings below are those of a Shot of 0.12 s (the default is 0.3, pinned
-- in Main's defaults test).
cfg0 = tinyCfg { shotDuration = 0.12 }

animationTests :: Test
animationTests = TestLabel "animation" $ TestList [recordRows, shotRows, piecesRows, plusRows, perPointRows, staggerRows, expiryRows, roundEndRows, counterRows]

recordRows :: Test
recordRows = TestLabel "records" $ TestList
  [ "a Kill creates one record: Tick-clock start, Player centre to the Enemy's position, durations, Streak after the Kill" ~: do
      length oneKill.killAnims @?= 1
      let k = anim oneKill
      (k.kaStart, k.kaFrom, k.kaTo) @?= (10, Vec2 0 0, Vec2 6 0)
      (k.kaShotDur, k.kaHold, k.kaFly) @?= (0.12, 0.15, 1)
      (k.kaStreak, k.kaPoints, length k.kaSigns) @?= (1, 1, 1)

  , "no Kill, no record; two Kills, two records" ~: do
      (roundAt cfg0 0 [cat]).killAnims @?= []
      let both = foldl' (flip (step cfg0 testWords . Key)) (roundAt cfg0 0 [cat, enemyAt 1 (0, 7) "dog"]) ("catdog" :: String)
      length both.killAnims @?= 2

  , "the record starts at the previous Tick's time, 0 before any Tick" ~: do
      let st = scoredRound cfg0 emptySave [cat]
          k0 = foldl' (flip (step cfg0 testWords . Key)) st ("cat" :: String)
      (anim k0).kaStart @?= 0
      (anim (killed cfg0 0)).kaStart @?= 10

  , "the colour streak is the Streak after the Kill: carried 9 gives 10 and 2 Points" ~: do
      let k = anim (killed cfg0 9)
      (k.kaStreak, k.kaPoints, length k.kaSigns) @?= (10, 2, 2)

  , "the Enemy is gone from the logic at the Kill (typing and Focus never see the Shot)" ~: do
      oneKill.enemies @?= []
      oneKill.focus @?= NoFocus

  , "the step only creates and expires: a Kill changes nothing else beyond its usual effects" ~: do
      let before = roundAt cfg0 0 [cat]
          after = killed cfg0 0
      length after.killAnims - length before.killAnims @?= 1

  , "Start clears the records" ~: do
      (step cfg0 testWords (Start 2 emptySave) oneKill).killAnims @?= []

  , "the sign records are deterministic for a seed and their places use their own generator" ~: do
      (killed cfg0 9).killAnims @?= (killed cfg0 9).killAnims
      (killed cfg0 9).rng @?= (roundAt cfg0 9 [cat]).rng
  ]

shotRows :: Test
shotRows = TestLabel "shot" $ TestList
  [ "at the Kill the Shot is at the Player centre, an image pointing along travel, with the dying Enemy's dart (facing the Player) under it" ~: do
      case animNodes cfg0 10 oneKill of
        [Sprite (Transform (V2 6 0) _ (V2 2.25 2.25)) Dart dd c, Sprite (Transform (V2 sx sy) _ (V2 2.25 2.25)) ShotArrow d col] -> do
          c @?= stageColour cfg0 1
          dd @?= 32 -- the Enemy is at +x, the Player is behind it
          (sx, sy) @?= (0, 0)
          d @?= 0
          col @?= shotColour cfg0 1
        other -> assertFailure (show other)

  , "it points along travel for any direction" ~: do
      let st = foldl' (flip (step cfg0 testWords . Key)) (roundAt cfg0 0 [enemyAt 0 (0, 6) "cat"]) ("cat" :: String)
      case shots (animNodes cfg0 10 st) of
        [(_, d, _, _)] -> d @?= 16
        other -> assertFailure (show other)

  , "midway (0.06 s) the ease-out puts it at 0.75 of the way, not 0.5" ~: do
      case shots (animNodes cfg0 10.06 oneKill) of
        [(V2 x y, _, _, _)] -> assertNear "x" 4.5 x >> assertNear "y" 0 y
        other -> assertFailure (show other)

  , "at 25 percent of the duration it is at 0.4375 of the way (ease-out is quadratic)" ~: do
      case shots (animNodes cfg0 10.03 oneKill) of
        [(V2 x _, _, _, _)] -> assertNear "x" (6 * 0.4375) x
        other -> assertFailure (show other)

  , "it ends at the Enemy: just before the duration it is nearly there, at the duration it is gone with the dying dart" ~: do
      case shots (animNodes cfg0 10.1199 oneKill) of
        [(V2 x _, _, _, _)] -> assertBool "near the Enemy" (x > 5.99)
        other -> assertFailure (show other)
      shots (animNodes cfg0 10.12 oneKill) @?= []
      [ () | Sprite _ Dart _ _ <- animNodes cfg0 10.12 oneKill ] @?= []

  , "the Shot colour is the ramp at the Streak after the Kill: 0, 9, 10 and 100 (11 stops, group 10)" ~: do
      let colourOf strk = case shots (animNodes cfg0 10 (oneKill { killAnims = [(anim oneKill) { kaStreak = strk }] })) of
            [(_, _, _, c)] -> c
            other -> error (show other)
      colourOf 0 @?= hexColour defaultSettings.shotStartColour
      colourOf 9 @?= hexColour defaultSettings.shotStartColour
      colourOf 10 @?= shotColour cfg0 10
      assertBool "stop 1 differs from the start" (colourOf 10 /= colourOf 9)
      colourOf 100 @?= hexColour defaultSettings.shotEndColour
      colourOf 250 @?= hexColour defaultSettings.shotEndColour

  , "the Shot colour at a carried Streak of 9: the Kill makes it 10, so the Shot is already stop 1" ~: do
      case shots (animNodes cfg0 10 (killed cfg0 9)) of
        [(_, _, _, c)] -> c @?= shotColour cfg0 10
        other -> assertFailure (show other)

  , "the duration is the Round's setting" ~: do
      let st = killed cfg0 { shotDuration = 0.5 } 0
      case shots (animNodes cfg0 10.25 st) of
        [(V2 x _, _, _, _)] -> assertNear "x" 4.5 x
        other -> assertFailure (show other)

  , "before the record's start the Shot waits at the Player" ~: do
      case shots (animNodes cfg0 9 oneKill) of
        [(V2 x _, _, _, _)] -> assertNear "x" 0 x
        other -> assertFailure (show other)
  ]

piecesRows :: Test
piecesRows = TestLabel "pieces" $ TestList
  [ "a destroyed Enemy breaks into six pieces for 0.7 s from the Shot's arrival, none before" ~: do
      (pieceCount, piecesTime) @?= (6, 0.7)
      length (pieces (animNodes cfg0 10 oneKill)) @?= 0
      length (pieces (animNodes cfg0 10.1199 oneKill)) @?= 0
      length (pieces (animNodes cfg0 10.12 oneKill)) @?= 6
      length (pieces (animNodes cfg0 10.8 oneKill)) @?= 6
      length (pieces (animNodes cfg0 10.8199 oneKill)) @?= 6
      length (pieces (animNodes cfg0 10.82 oneKill)) @?= 0

  , "the pieces fly out from the Enemy's place, evenly round it, and fade in the Stage's colour" ~: do
      let Colour sr sg sb _ = stageColour cfg0 1
          at' t = pieces (animNodes cfg0 t oneKill)
          dist (V2 x y, _, _) = sqrt ((x - 6) ^ (2 :: Int) + y ^ (2 :: Int))
      sequence_ [ assertNear "starts at pieceStart" (realToFrac pieceStart) (dist q) | q <- at' 10.12 ]
      sequence_ [ assertNear "halfway" (realToFrac (pieceStart + pieceTravel / 2)) (dist q) | q <- at' 10.47 ]
      sequence_ [ c @?= Colour sr sg sb 0.8 | (_, _, c) <- at' 10.12 ]
      sequence_ [ assertNear "half faded" 0.4 a | (_, _, Colour _ _ _ a) <- at' 10.47 ]
      -- six directions, 60 degrees apart
      let angles = sort [ atan2 y (x - 6) | (V2 x y, _, _) <- at' 10.12 ]
          gaps = zipWith (-) (drop 1 angles) angles
      sequence_ [ assertNear "60 degrees" (pi / 3) g | g <- gaps ]

  , "nothing spins: the pieces' angle in the world is the same at every moment (they only move out)" ~: do
      let dir t = sort [ round (atan2 y (x - 6) * 100) :: Int | (V2 x y, _, _) <- pieces (animNodes cfg0 t oneKill) ]
      dir 10.12 @?= dir 10.3
      dir 10.12 @?= dir 10.7

  , "the record lasts until the pieces are gone even with no Plus Signs left to fly" ~: do
      let k = (anim oneKill) { kaSigns = [] }
      killAnimEnd k @?= shotArrival k + piecesTime
  ]

-- | One "cat" Kill at Streak 9 (2 Points, 2 signs).
two :: GameState
two = killed cfg0 9

plusRows :: Test
plusRows = TestLabel "plus signs" $ TestList
  [ "no Plus Signs while the Shot flies" ~: do
      signs (animNodes cfg0 10 two) @?= []
      signs (animNodes cfg0 10.1199 two) @?= []

  , "they appear when the Shot arrives, one per Point (1 + Bonus), each a Group of two Squares" ~: do
      let ns = animNodes cfg0 10.12 two
      length (signs ns) @?= 2
      length [ () | Group _ [Square _ _, Square _ _] <- ns ] @?= 2
      length (signs (animNodes cfg0 10.12 oneKill)) @?= 1

  , "they start inside the spread radius around the Enemy, 0.5 units, in the Shot colour, opaque" ~: do
      let ns = animNodes cfg0 10.12 two
      sequence_ [ do assertBool "inside the radius" ((x - 6) ^ (2 :: Int) + y ^ (2 :: Int) <= 0.6 ^ (2 :: Int) + 1e-4)
                     assertNear "size" 0.5 s
                     assertNear "alpha" 1 a
                | (V2 x y, s, a) <- signs ns ]
      mapM_ (\n -> signColour n @?= Just (shotColour cfg0 10)) [ g | g@(Group {}) <- ns ]

  , "the offsets are the record's, deterministic for the seed, and not all alike" ~: do
      let ks = (anim (killed cfg0 399)).kaSigns
          offs = map (.psOffset) ks
      length ks @?= 41
      case offs of
        off : _ -> assertBool "spread over several places" (length (filter (/= off) offs) > 20)
        [] -> assertFailure "no Plus Sign"
      (anim (killed cfg0 399)).kaSigns @?= ks
      assertBool "a zero radius puts all on the Enemy" (all ((== Vec2 0 0) . (.psOffset)) (anim (killed cfg0 { plusSpreadRadius = 0 } 399)).kaSigns)

  , "hold: until 0.15 s after arrival every sign stays where it started" ~: do
      let at0 = signs (animNodes cfg0 10.12 two)
          atHold = signs (animNodes cfg0 10.2699 two)
      map (\(p, _, _) -> p) atHold @?= map (\(p, _, _) -> p) at0

  , "fly: quadratic ease-in from the start position to the Player after the sign's own delay" ~: do
      -- the second sign, which waits one gap after the first
      let k = anim two
          p = k.kaSigns !! 1
          t0 = signFlyStart k p
          Vec2 ox oy = p.psOffset
          startX = 6 + ox
          startY = oy
          pos t = [ q | (q, _, _) <- take 1 (drop 1 (signs (animNodes cfg0 t two))) ]
      assertBool "it has a delay of its own" (p.psDelay > 0)
      case pos (t0 + 0.5) of
        [V2 x y] -> do
          -- halfway through the flight the ease-in has covered a quarter
          assertNear "x" (realToFrac (startX * 0.75)) x
          assertNear "y" (realToFrac (startY * 0.75)) y
        other -> assertFailure (show other)
      case pos (t0 + 0.2) of
        [V2 x _] -> assertNear "x at 20 percent" (realToFrac (startX * (1 - 0.04))) x
        other -> assertFailure (show other)

  , "scale and fade: full until the last 0.15 s, then 0.3 times and transparent at the end" ~: do
      let k = anim two
          p = firstSign k
          e = signEnd k p
          sg t = take 1 [ (s, a) | (_, s, a) <- signs (animNodes cfg0 t two) ]
      sg (e - 0.2) @?= [(0.5, 1)]
      case sg (e - 0.075) of
        [(s, a)] -> assertNear "scale" (0.5 * 0.65) s >> assertNear "alpha" 0.5 a
        other -> assertFailure (show other)
      case sg (e - 0.0001) of
        [(s, a)] -> assertBool "nearly 0.3x" (abs (s - 0.15) < 1e-3) >> assertBool "nearly transparent" (a < 1e-2)
        other -> assertFailure (show other)

  , "removed on reaching the Player: gone at the sign's end, all gone at the record's end" ~: do
      let k = anim two
      signs (animNodes cfg0 (killAnimEnd k) two) @?= []
      assertBool "one sign gone before the other can be" (killAnimEnd k >= signEnd k (firstSign k))

  , "the fly time is the Round's setting" ~: do
      let st = killed cfg0 { plusFlyDuration = 2 } 9
          k = anim st
          p = firstSign k
      assertBool "ends 2 s after its start" (abs (signEnd k p - signFlyStart k p - 2) < 1e-9)

  , "at the Player: the last instants of the flight are at the Player, up to the final frame" ~: do
      let k = anim two
          p = firstSign k
      case [ q | (q, _, _) <- take 1 (signs (animNodes cfg0 (signEnd k p - 1e-6) two)) ] of
        [V2 x y] -> assertBool "at the Player" (abs x < 1e-2 && abs y < 1e-2)
        other -> assertFailure (show other)
  ]

perPointRows :: Test
perPointRows = TestLabel "one sign per Point" $ TestList
  [ "Bonus 40 (Streak 400) pays 41 Points and draws all 41 signs" ~: do
      let st = killed cfg0 399
      st.roundPoints @?= 41
      (anim st).kaPoints @?= 41
      length (anim st).kaSigns @?= 41
      length (signs (animNodes cfg0 (shotArrival (anim st)) st)) @?= 41

  , "there is one sign per Point at every Streak" ~: do
      mapM_ (\(strk, n) -> length (anim (killed cfg0 strk)).kaSigns @?= n) ([(0, 1), (9, 2), (19, 3), (28, 3), (29, 4), (999, 101)] :: [(Int, Int)])

  , "the default timings are fly 1.0 s and hold 0.15 s" ~: do
      defaultSettings.plusFlyDuration @?= 1
      defaultSettings.plusHold @?= 0.15
      let k = anim (killed defaultSettings 399)
      (k.kaFly, k.kaHold) @?= (1, 0.15)
      assertBool "each sign lives hold + delay + fly after arrival" (all (\p -> abs (signEnd k p - (shotArrival k + 0.15 + p.psDelay + 1)) < 1e-9) k.kaSigns)
  ]

assertNears :: String -> [Double] -> [Double] -> Assertion
assertNears what want got =
  assertBool (what <> ": want " <> show want <> ", got " <> show got)
    (length want == length got && and (zipWith (\a b -> abs (a - b) < 1e-9) want got))

-- | The delays of the first Kill's signs, in creation order.
delays :: GameState -> [Double]
delays st = map (.psDelay) (anim st).kaSigns

-- | The Streak to carry in so that the Kill pays @n@ Points (group size 10).
streakFor :: Int -> Int
streakFor n = max 0 (10 * (n - 1) - 1)

-- | A Kill of @n@ signs under these rules.
signsOf :: Settings -> Int -> GameState
signsOf cfg n = killed cfg (streakFor n)

-- | The delays of @n@ signs a gap apart.
apart :: Double -> Int -> [Double]
apart gap n = [ gap * fromIntegral i | i <- [0 .. n - 1] ]

-- | A gap and a cap that binary fractions hold exactly: five signs take the cap.
quarter :: Settings
quarter = cfg0 { plusStagger = 0.25, plusStaggerMax = 1 }

-- | Which of the drawn signs have left the place they appeared at, at time @t@.
departed :: Settings -> Double -> GameState -> [Bool]
departed cfg t st = zipWith moved (places (shotArrival (anim st))) (places t)
  where
    places u = [ p | (p, _, _) <- signs (animNodes cfg u st) ]
    moved (V2 ax ay) (V2 bx bY) = not (near ax bx && near ay bY)

-- | The Plus Signs leave one by one (game-improvements spec section 6).
staggerRows :: Test
staggerRows = TestLabel "stagger" $ TestList
  [ "by default the signs leave in creation order, 0.08 s apart, the first as the hold ends" ~: do
      let st = signsOf cfg0 4
          k = anim st
      assertNears "delays" [0, 0.08, 0.16, 0.24] (delays st)
      assertNears "leaving" [10.27, 10.35, 10.43, 10.51] (map (signFlyStart k) k.kaSigns)

  , "on screen each sign stays at its place until its turn, then flies" ~: do
      let st = signsOf cfg0 4
      departed cfg0 10.2699 st @?= [False, False, False, False]
      departed cfg0 10.31 st @?= [True, False, False, False]
      departed cfg0 10.39 st @?= [True, True, False, False]
      departed cfg0 10.47 st @?= [True, True, True, False]
      departed cfg0 10.55 st @?= [True, True, True, True]

  , "the gap is the Round's plusStagger" ~: do
      assertNears "0.3 apart" (apart 0.3 4) (delays (signsOf cfg0 { plusStagger = 0.3 } 4))
      assertNears "0.01 apart" (apart 0.01 4) (delays (signsOf cfg0 { plusStagger = 0.01 } 4))

  , "a single sign leaves at once, whatever the gap and the cap" ~:
      sequence_
        [ do let st = signsOf cfg0 { plusStagger = gap, plusStaggerMax = cap } 1
                 k = anim st
             delays st @?= [0]
             map (signFlyStart k) k.kaSigns @?= [shotArrival k + k.kaHold]
        | (gap, cap) <- [(0.08, 1.5), (0.5, 5), (0.5, 0), (0, 5), (0, 0)] ]

  , "within the cap the gap is plusStagger, never stretched to fill the cap" ~: do
      assertNears "four signs end 0.25 s short of the cap" (apart 0.25 4) (delays (signsOf quarter 4))
      assertNears "five signs under a cap of 1.1" (apart 0.25 5) (delays (signsOf quarter { plusStaggerMax = 1.1 } 5))
      assertNears "two signs" [0, 0.25] (delays (signsOf quarter 2))

  , "at the boundary, (n - 1) gaps equal to the cap, the gap is still plusStagger and the last leaves at the cap" ~: do
      assertNears "five signs" [0, 0.25, 0.5, 0.75, 1] (delays (signsOf quarter 5))
      assertNears "two signs, a cap of one gap" [0, 0.25] (delays (signsOf quarter { plusStaggerMax = 0.25 } 2))

  , "past the cap the gaps squeeze evenly, so the last leaves exactly at the cap" ~: do
      assertNears "one past the boundary" [0, 0.2, 0.4, 0.6, 0.8, 1] (delays (signsOf quarter 6))
      assertNears "eleven" (apart 0.1 11) (delays (signsOf quarter 11))
      assertNears "two signs, a cap under one gap" [0, 0.1] (delays (signsOf quarter { plusStaggerMax = 0.1 } 2))

  , "at the defaults 19 signs keep 0.08 s and from 20 they squeeze into 1.5 s (Streak 399: 41 signs)" ~: do
      assertNears "19" (apart 0.08 19) (delays (signsOf cfg0 19))
      assertNears "20" (apart (1.5 / 19) 20) (delays (signsOf cfg0 20))
      assertNears "41" (apart 0.0375 41) (delays (signsOf cfg0 41))
      assertNears "101" (apart 0.015 101) (delays (signsOf cfg0 101))

  , "a gap of 0 or a cap of 0 sends all the signs together" ~: do
      delays (signsOf cfg0 { plusStagger = 0 } 4) @?= [0, 0, 0, 0]
      delays (signsOf cfg0 { plusStaggerMax = 0 } 4) @?= [0, 0, 0, 0]

  , "the places stay random and do not depend on the gap or the cap" ~: do
      let offs cfg = map (.psOffset) (anim (signsOf cfg 41)).kaSigns
      offs cfg0 { plusStagger = 0.5, plusStaggerMax = 5 } @?= offs cfg0
      offs cfg0 { plusStagger = 0 } @?= offs cfg0
      assertBool "spread over the disc" (length (nub (offs cfg0)) > 20)

  , "each Kill has its own turns, counted from its own signs" ~: do
      let st = secondKillAt 10.05
      length st.killAnims @?= 2
      sequence_ [ assertNears "delays" [0, 0.08] (map (.psDelay) k.kaSigns) | k <- st.killAnims ]

  , "the delays are fixed at the Kill from the settings then in force: later settings change nothing" ~: do
      let kill cfg = foldl' (flip (step cfg testWords . Key)) (roundAt cfg (streakFor 4) [cat]) ("cat" :: String)
          atKill = cfg0 { plusStagger = 0.2, plusStaggerMax = 5 }
          other = cfg0 { plusStagger = 0.5, plusStaggerMax = 0.1 }
          st = kill atKill
          end = 10.12 + 0.15 + 0.6 + 1
      assertNears "the gap" (apart 0.2 4) (delays st)
      assertNears "the cap" (apart 0.05 4) (delays (kill cfg0 { plusStaggerMax = 0.15 }))
      assertNears "end" [end] [killAnimEnd (anim st)]
      -- the builder and the expiry read the record, not the settings they are given
      mapM_ (\t -> do signs (animNodes other t st) @?= signs (animNodes atKill t st)
                      pointsLine other t st @?= pointsLine atKill t st) [10.5, 11.5, 11.8]
      length (step other testWords (Tick (end - 0.001)) st).killAnims @?= 1
      (step other testWords (Tick (end + 0.001)) st).killAnims @?= []

  , "the Points Counter rises a gap apart, as each sign in turn reaches the Player" ~: do
      let st = signsOf cfg0 4
      sequence_
        [ (pointsLine cfg0 (e - 0.001) st, pointsLine cfg0 (e + 0.001) st) @?= (pts (n - 1), pts n)
        | (n, e) <- zip [1 ..] [11.27, 11.35, 11.43, 11.51] ]

  , "with 41 signs the Points land over the 1.5 s from 11.27" ~: do
      let st = signsOf cfg0 41
      pointsLine cfg0 11.269 st @?= "Points 0"
      pointsLine cfg0 11.271 st @?= "Points 1"
      pointsLine cfg0 (11.27 + 0.75 + 0.001) st @?= "Points 21"
      pointsLine cfg0 12.769 st @?= "Points 40"
      pointsLine cfg0 12.771 st @?= "Points 41"

  , "the record is held until the last sign to leave has landed" ~: do
      let held st t = length (step cfg0 testWords (Tick t) st).killAnims
      (held (signsOf cfg0 4) 11.509, held (signsOf cfg0 4) 11.511) @?= (1, 0)
      (held (signsOf cfg0 41) 12.769, held (signsOf cfg0 41) 12.771) @?= (1, 0)

  , "signs still waiting for their turn at Round end leave and finish behind the Summary" ~: do
      let cfg = cfg0 { startingLives = 1, gracePeriod = 10, plusHold = 1, plusFlyDuration = 2, plusStagger = 0.5, plusStaggerMax = 5 }
          st0 = foldl' (flip (step cfg testWords . Key)) (roundAt cfg (streakFor 4) [cat, enemyAt 1 (0, 2.4) "dog"]) ("cat" :: String)
          ticks = scanl (\s i -> step cfg testWords (Tick (10 + 0.1 * i)) s) st0 [1 .. 60]
      case filter ((== Over) . (.phase)) ticks of
        over : _ -> do
          assertBool "Over before the third sign's turn at 12.12" (fromMaybe 0 over.lastTime < 12)
          assertNears "turns" (apart 0.5 4) (delays over)
          departed cfg 12 over @?= [True, True, False, False]
          departed cfg 12.7 over @?= [True, True, True, True]
          length (step cfg testWords (Tick 14.619) over).killAnims @?= 1
          (step cfg testWords (Tick 14.621) over).killAnims @?= []
        [] -> assertFailure "the Round should end"
  ]

expiryRows :: Test
expiryRows = TestLabel "expiry" $ TestList
  [ "a Tick before the end keeps the record, a Tick at the end drops it" ~: do
      let e = killAnimEnd (anim two)
      length (step cfg0 testWords (Tick (e - 0.001)) two).killAnims @?= 1
      length (step cfg0 testWords (Tick e) two).killAnims @?= 0

  , "the end is the last sign's end: arrival + hold + its delay + fly" ~: do
      let k = anim two
      killAnimEnd k @?= signEnd k (last k.kaSigns)
      assertNears "the second of two signs, one gap after the first" [10 + 0.12 + 0.15 + 0.08 + 1] [killAnimEnd k]

  , "records expire while paused (Ticks still come) and the state is otherwise only moved as before" ~: do
      let p = step cfg0 testWords Blur two
          e = killAnimEnd (anim two)
      (step cfg0 testWords (Tick (e + 1)) p).killAnims @?= []
      (step cfg0 testWords (Tick (e + 1)) p).paused @?= True

  , "records of different Kills expire separately" ~: do
      let st = foldl' (flip (step cfg0 testWords . Key)) (roundAt cfg0 0 [cat, enemyAt 1 (0, 7) "dog"]) ("cat" :: String)
          st2 = foldl' (flip (step cfg0 testWords . Key)) (step cfg0 testWords (Tick 10.3) st) ("dog" :: String)
          e1 = killAnimEnd (anim st2)
      length st2.killAnims @?= 2
      map (.kaStart) (step cfg0 testWords (Tick e1) st2).killAnims @?= [10.3]

  , "buildScene is pure: the same state and frame give the same Scene, and building does not change the state" ~: do
      let sc t = buildScene cfg0 (Frame (Viewport 1600 900 (16 / 9)) t) two
      sc 10.3 @?= sc 10.3
      sc 10.3 /= sc 10.4 @? "the Scene depends on the frame time"

  , "the Scene holds no times: it is only nodes (positions, scales, colours)" ~: do
      -- the same evaluated Scene for two states that differ only in an unrelated clock field
      let a = buildScene cfg0 (Frame (Viewport 1600 900 (16 / 9)) 10.3) two
          b = buildScene cfg0 (Frame (Viewport 1600 900 (16 / 9)) 10.3) two { lastTime = Just 99 }
      a @?= b
  ]

-- | Round end with animations in flight: 1 Life, a Kill, then a parked Enemy
-- ends the Round while the Plus Signs are still flying.
roundEndRows :: Test
roundEndRows = TestLabel "round end" $ TestList
  [ "animations survive the Round end and finish behind the Summary; Over expires and does nothing else" ~: do
      let cfg = cfg0 { startingLives = 1, gracePeriod = 10, plusFlyDuration = 2, plusHold = 1 }
          dog = enemyAt 1 (0, 2.4) "dog"
          st0 = foldl' (flip (step cfg testWords . Key)) (roundAt cfg 9 [cat, dog]) ("cat" :: String)
          ticks = scanl (\s i -> step cfg testWords (Tick (10 + 0.1 * i)) s) st0 [1 .. 60]
          over = firstOver ticks
          k = anim over
      over.enemies @?= []
      length over.killAnims @?= 1
      assertBool "still flying when Over" (killAnimEnd k > over.roundTime + 10 - 1)
      -- the Plus Signs are drawn behind the Summary at the frame time
      let tOver = maybe 0 id over.lastTime
      assertBool "signs on show when the Round ends" (length (signs (animNodes cfg tOver over)) == 2)
      -- later Ticks change nothing but the records
      let later = step cfg testWords (Tick (tOver + 0.5)) over
      later { killAnims = [], hitAt = Nothing, lastTime = Nothing } @?= over { killAnims = [], hitAt = Nothing, lastTime = Nothing, soundOut = [] }
      length later.killAnims @?= 1
      let done = step cfg testWords (Tick (killAnimEnd k)) over
      done.killAnims @?= []
      done { killAnims = over.killAnims, hitAt = over.hitAt, lastTime = over.lastTime } @?= over { soundOut = [] }
      signs (animNodes cfg (killAnimEnd k) over) @?= []

  , "a record keeps finishing in Over after the Summary shows: an Over Tick moves lastTime on (the ship turns on the Summary) and expires" ~: do
      let cfg = cfg0 { startingLives = 1, gracePeriod = 10, plusFlyDuration = 2 }
          st0 = foldl' (flip (step cfg testWords . Key)) (roundAt cfg 0 [cat, enemyAt 1 (0, 2.4) "dog"]) ("cat" :: String)
          over = firstOver (scanl (\s i -> step cfg testWords (Tick (10 + 0.1 * i)) s) st0 [1 .. 60])
      let later = step cfg testWords (Tick 500) over
      later.lastTime @?= Just 500
      later.killAnims @?= []
  ]

-- | A node and what it holds, Groups opened.
flat :: Node -> [Node]
flat n@(Group _ ns) = n : concatMap flat ns
flat n = [n]

-- | The overlay's text lines at a frame time.
hudLines :: Settings -> Double -> GameState -> [String]
hudLines cfg t st = [ s | Text _ _ _ cs <- (sceneAt cfg t st).sceneOverlay, let s = map fst cs, s /= controlsHintText, s /= menuHintText ]

-- | The HUD's "Points N" line (the Points Counter) at a frame time.
pointsLine :: Settings -> Double -> GameState -> String
pointsLine cfg t st = case dropWhile (/= "Points") (hudLines cfg t st) of
  _ : n : _ -> "Points " <> n
  _ -> ""

pts :: Int -> String
pts n = "Points " <> show n

-- | The line just before and exactly at each of these sign ends (soonest
-- first) goes from n - 1 to n.
assertCountsUp :: GameState -> [Double] -> Assertion
assertCountsUp st ends = do
  assertBool "distinct ends" (and (zipWith (\a b -> b - a > 1e-6) ends (drop 1 ends)))
  sequence_
    [ (pointsLine cfg0 (e - 1e-9) st, pointsLine cfg0 e st) @?= (pts (n - 1), pts n)
    | (n, e) <- zip [1 ..] ends ]

signEnds :: GameState -> [Double]
signEnds st = sort [ signEnd k p | k <- st.killAnims, p <- k.kaSigns ]

-- | One Kill at Streak 34: 4 Points, 4 signs.
fourSigns :: GameState
fourSigns = killed cfg0 34

-- | Two "cat" Enemies at Streak 9; the first is killed at Tick 10 (2 Points)
-- and the second after a Tick at the given time (2 more).
secondKillAt :: Double -> GameState
secondKillAt t = typeCat (step cfg0 testWords (Tick t) (typeCat (roundAt cfg0 9 [cat, enemyAt 1 (0, 6) "cat"])))
  where typeCat st = foldl' (flip (step cfg0 testWords . Key)) st ("cat" :: String)

-- | The Points Counter (game-improvements spec section 6, second half), read
-- from the HUD of the built Scene.
counterRows :: Test
counterRows = TestLabel "points counter" $ TestList
  [ "from the Kill until the Shot arrives the line has not moved, though roundPoints has" ~: do
      let k = anim fourSigns
      (fourSigns.roundPoints, length k.kaSigns) @?= (4, 4)
      mapM_ (\t -> pointsLine cfg0 t fourSigns @?= "Points 0") [k.kaStart, shotArrival k - 1e-3, shotArrival k]

  , "mid-flight, with every sign on its way, nothing has been added yet" ~: do
      let k = anim fourSigns
          t = shotArrival k + k.kaHold + 0.5
      activePlusSigns t fourSigns @?= 4
      pointsLine cfg0 t fourSigns @?= "Points 0"

  , "it rises by one exactly as each sign ends: not just before, already at its end" ~:
      assertCountsUp fourSigns (signEnds fourSigns)

  , "after the last sign the line is roundPoints, with the record still held or expired" ~: do
      let end = killAnimEnd (anim fourSigns)
          expired = step cfg0 testWords (Tick end) fourSigns
      pointsLine cfg0 end fourSigns @?= "Points 4"
      pointsLine cfg0 (end + 5) fourSigns @?= "Points 4"
      expired.killAnims @?= []
      pointsLine cfg0 end expired @?= "Points 4"

  , "several Kills overlapping: each sign of either Kill is pending until its own end" ~: do
      let st = secondKillAt 10.05
      (length st.killAnims, st.roundPoints, length (signEnds st)) @?= (2, 4, 4)
      pointsLine cfg0 10.06 st @?= "Points 0"
      assertCountsUp st (signEnds st)

  , "a later Kill defers only its own Points; landed ones stay counted" ~: do
      -- the first Kill's signs end by 11.35, the second's (killed at 10.5) from 11.77
      let st = secondKillAt 10.5
      length st.killAnims @?= 2
      pointsLine cfg0 10.5 st @?= "Points 0"
      pointsLine cfg0 11.6 st @?= "Points 2"
      pointsLine cfg0 12 st @?= "Points 4"
      -- a Kill after the first record has expired leaves the line where it was
      let late = secondKillAt 11.6
      (length late.killAnims, late.roundPoints) @?= (1, 4)
      pointsLine cfg0 11.6 late @?= "Points 2"

  , "at Round end the line is the true roundPoints at once, signs still flying; the Summary too" ~: do
      let cfg = cfg0 { startingLives = 1, gracePeriod = 10, plusFlyDuration = 2, plusHold = 1 }
          st0 = foldl' (flip (step cfg testWords . Key)) (roundAt cfg 9 [cat, enemyAt 1 (0, 2.4) "dog"]) ("cat" :: String)
          ticks = scanl (\s i -> step cfg testWords (Tick (10 + 0.1 * i)) s) st0 [1 .. 60]
      case span ((== Running) . (.phase)) ticks of
        (running@(_ : _), over : _) -> do
          let before = last running
              tOver = fromMaybe 0 over.lastTime
          over.phase @?= Over
          pointsLine cfg (fromMaybe 0 before.lastTime) before @?= "Points 0"
          activePlusSigns tOver over @?= 2
          length (signs (animNodes cfg tOver over)) @?= 2
          -- the Summary says the true Points at once, in place of the HUD
          assertBool "Points on the Summary" ("Points: 2" `elem` [ map fst cs | Text _ _ _ cs <- concatMap flat (sceneAt cfg tOver over).sceneOverlay ])
          hudLines cfg tOver over @?= []
          fmap (.resPoints) over.roundResult @?= Just 2
        _ -> assertFailure "the Round should run, then end"

  , "only the Points line is deferred: the Streak line is immediate" ~: do
      let st = killed cfg0 9
          k = anim st
          -- the Group after the Player: the Lives
          meterAt t s = take 1 (drop 3 (sceneAt cfg0 t s).sceneWorld)
      hudLines cfg0 k.kaStart st @?= ["Points", "0", "Stage 1", "Charge", "Bonus 1", "Streak 10", "0", "Menu"]
      -- the same with the signs pending as with none
      mapM_ (\t -> meterAt t st @?= meterAt t st { killAnims = [] }) [k.kaStart, shotArrival k, k.kaStart + 0.5]
  ]
