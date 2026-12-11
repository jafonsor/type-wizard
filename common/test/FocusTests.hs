-- | The Focus circle and the star hue (amendment A5): the one range drawn while a
-- Power Enemy with a range or a Comet is Focused, the dimmed other Words and the
-- line to the Player, and the star hue by Charge Step; none of it before a Power
-- with a range or a Comet kind is owned.
module FocusTests (focusTests) where

import Data.Set qualified as Set
import Renderer
import Test.HUnit hiding (Node)

import BoltTests (quiet)
import Game.Charge (Charge (..))
import Game.Comet (Burst (..))
import Game.Power (Power (..), reachAt)
import Game.Reach (Reach (..), emptyReach, hueAtStep, hueColour, reachAdvance)
import Game.Save (Save (..), emptySave)
import Game.Save qualified as Save
import Game.Scene (buildScene)
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import ScoringTests (scoredRound)
import StateTests (testWords)
import TypingTests (enemyAt)

focusTests :: Test
focusTests = TestLabel "focus circle" $ TestList [circleRows, restoreRows, looksRows, hueRows, hiddenRows]

-- | Enemies that stand still, a Sticky Fill that holds and Ticks as long as we like.
still :: Settings
still = quiet { maxTickDt = 60, startingLives = 3, gracePeriod = 2, stageSpeeds = replicate 18 0, chargeHold = 100 }

owning :: Save
owning = emptySave { ownedPowers = Set.fromList [Freeze, PushBack, Restore, DoublePoints] }

-- | A Power Enemy "cat" at a distance.
powerAt :: Power -> Double -> Enemy
powerAt p d = (enemyAt 0 (d, 0) "cat") { enemyPower = Just p }

-- | A Comet "!ab" at a distance.
cometAt :: Double -> Enemy
cometAt d = (enemyAt 0 (d, 0) "!ab") { enemyComet = Just (Comet Save.Shockwave False) }

other :: Enemy
other = enemyAt 1 (0, 9) "dog"

levelled :: Int -> Charge
levelled l = Charge f f 0 where f = fromIntegral (l - 1) + 0.25

round' :: Save -> [Enemy] -> GameState
round' sv es = (scoredRound still sv es) { charge = levelled 4 }

-- | Ticks of this many seconds apart, from a start time.
more :: Int -> GameState -> GameState
more n st = ticks (maybe 0 (+ 0.05) st.lastTime) n st

ticks :: Double -> Int -> GameState -> GameState
ticks from n st = foldl' (\a t -> step still testWords (Tick t) a) st [ from + 0.05 * fromIntegral (i :: Int) | i <- [0 .. n - 1] ]

settle :: GameState -> GameState
settle = ticks 100 40

key :: Char -> GameState -> GameState
key c = step still testWords (Key c)

shown :: GameState -> Double
shown st = st.reachCircles.rcShown

alphaOf :: GameState -> String -> Float
alphaOf s w = first [ a | Text _ _ _ cs <- flat (world s), map fst cs == w, (_, Colour _ _ _ a) <- take 1 (reverse cs) ]

first :: [a] -> a
first (x : _) = x
first [] = error "nothing found"

-- | The thin turned squares of the line from an Enemy to the Player.
lineSquares :: GameState -> [()]
lineSquares s = [ () | Square (Transform _ rot (V2 _ h)) _ <- flat (world s), rot /= 0, h < 0.2 ]

frame :: Double -> Frame
frame = Frame (Viewport 1600 900 (16 / 9))

world :: GameState -> [Node]
world st = (buildScene defaultSettings (frame 20) st).sceneWorld

flat :: [Node] -> [Node]
flat = concatMap go
  where
    go n = case n of
      Group _ ns -> concatMap go ns
      _ -> [n]

squares :: [Node] -> [(Float, Float, Float, Float, Colour)]
squares = concatMap go
  where
    go n = case n of
      Group (Transform (V2 gx gy) _ _) ns -> [ (x + gx, y + gy, w, h, c) | (x, y, w, h, c) <- concatMap go ns ]
      Square (Transform (V2 x y) _ (V2 w h)) c -> [(x, y, w, h, c)]
      _ -> []

circleRows :: Test
circleRows = TestLabel "the circle" $ TestList
  [ "it appears at the first correct letter, not before: not with nothing typed, not on a wrong first letter" ~: do
      let st = round' owning [powerAt Freeze 6]
      shown (settle st) @?= 0
      shown (settle (key 'x' st)) @?= 0
      shown (settle (key 'c' st)) @?= 1
      shown (key 'c' st) @?= 0 -- it is the Ticks that draw it in

  , "it is round the Player for a Power and round the Comet, which it follows, for a Comet" ~: do
      let p = settle (key 'c' (round' owning [powerAt PushBack 6]))
      p.reachCircles.rcCentre @?= p.playerPos
      let c0 = settle (key '!' (round' owning [cometAt 9]))
          moved = c0 { enemies = [ e { enemyPos = Vec2 5 5 } | e <- c0.enemies ] }
          c1 = more 40 moved
      c0.reachCircles.rcCentre @?= Vec2 9 0
      c1.reachCircles.rcCentre @?= Vec2 5 5

  , "its radius follows the Charge Step of the Sticky Fill: the reach of the Power, and of the Comet" ~: do
      let at k c es = settle (key c ((round' owning es) { charge = Charge (fromIntegral (k - 1) + 0.3) (fromIntegral (k - 1) + 0.3) 0 }))
          radius k c es = (at k c es).reachCircles.rcRadius
      radius 1 'c' [powerAt Freeze 6] @?= reachAt still 1
      radius 12 'c' [powerAt Freeze 6] @?= reachAt still 12
      radius 20 'c' [powerAt DoublePoints 6] @?= reachAt still 20
      assertBool "the Comet's own, shorter reach" (radius 20 '!' [cometAt 9] < reachAt still 20 && radius 20 '!' [cometAt 9] > radius 1 '!' [cometAt 9])
      -- the fill below the Sticky Fill does not matter: the Step is the Sticky Fill's
      let gap = settle (key 'c' ((round' owning [powerAt Freeze 6]) { charge = Charge 2.3 7.3 0 }))
      gap.reachCircles.rcRadius @?= reachAt still 8

  , "it resizes smoothly when the Step changes, and never jumps" ~: do
      let st = settle (key 'c' ((round' owning [powerAt Freeze 6]) { charge = Charge 0.3 0.3 0 }))
          up = st { charge = Charge 15.3 15.3 0 }
          r1 = (more 1 up).reachCircles.rcRadius
          r2 = (more 3 up).reachCircles.rcRadius
          r40 = (more 60 up).reachCircles.rcRadius
      assertBool "between, rising" (r1 >= st.reachCircles.rcRadius && r1 < r2 && r2 < r40)
      assertBool "settles on the new reach" (abs (r40 - reachAt still 16) < 1e-6)

  , "a Typo fades it out in about 0.3 s, and a Tab the same" ~: do
      let st = settle (key 'c' (round' owning [powerAt Freeze 6]))
          typo = key 'x' st
          tab = step still testWords Tab st
      mapM_ (\s -> do
               assertBool "going out" (shown (more 3 s) < 1 && shown (more 3 s) > 0)
               shown (more 8 s) @?= 0) [typo, tab]

  , "after a Tab it returns with the Focus; after a Lock a spoiled Power does not (the Typo took it)" ~: do
      let st = settle (key 'c' (round' owning [powerAt Freeze 6]))
          tab = more 20 (step still testWords Tab st)
      shown tab @?= 0
      shown (more 20 (key 'c' tab)) @?= 1
      let locked = more 20 (key 'x' st)
      locked.focus @?= Locked 0 1
      shown (more 20 (key 'a' locked)) @?= 0

  , "a Comet a Typo spoiled shows none" ~: do
      let st = settle (key 'x' (key '!' (round' owning [cometAt 9])))
      shown (more 20 (key 'a' st)) @?= 0

  , "a Kill turns it into the ring burst: the circle is gone at once and one burst has its reach, round the Player" ~: do
      let st = settle (key 'c' (round' owning [powerAt Freeze 6]))
          killed = key 't' (key 'a' st)
      killed.kills @?= 1
      shown killed @?= 0
      map (\b -> (b.buKind, b.buRadius, b.buCentre)) killed.bursts @?= [(Save.Freeze, reachAt still 4, killed.playerPos)]
      let comet = key 'b' (key 'a' (settle (key '!' (round' owning [cometAt 9]))))
      (shown comet, length comet.bursts) @?= (0, 1)

  , "a Hit keeps it, a new Focus moves it" ~: do
      let st = settle (key 'c' (round' owning [powerAt Freeze 6, (enemyAt 2 (3, 3) "hat") { enemyPower = Just PushBack }]))
      st.reachCircles.rcCentre @?= st.playerPos
      let swap = more 40 (key 'h' (step still testWords Tab st))
      shown swap @?= 1
  ]

restoreRows :: Test
restoreRows = TestLabel "Restore a Life" $ TestList
  [ "no circle for it; its icon pulses and the empty Life slot glows while it is Focused" ~: do
      let base = (round' owning [powerAt Restore 6]) { lives = 2, maxLives = 3 }
          foc = settle (key 'c' base)
          idle = settle base
      shown foc @?= 0
      let scene st t = squares (buildScene defaultSettings (frame t) st).sceneWorld
          biggest st = maximum [ w | (_, _, w, _, Colour r g b _) <- scene st 20.35, (r, g, b) == (0xff / 255, 0x5c / 255, 0x7a / 255), w < 1 ]
          lifeSquares st = length [ () | (_, _, w, _, Colour 1 1 1 a) <- scene st 20.35, w > 0.5, a > 0 ]
      assertBool "icon pixels bigger" (biggest foc > biggest idle)
      assertBool "the glow square is drawn" (lifeSquares foc > lifeSquares idle)
      -- a Typo ends it
      let typo = key 'x' (key 'c' base)
      lifeSquares typo @?= lifeSquares idle
  ]

looksRows :: Test
looksRows = TestLabel "looks" $ TestList
  [ "the Focused Word at full brightness, the others at 70% while the Player types" ~: do
      let st = settle (key 'c' (round' owning [powerAt Freeze 6, other]))
          idle = settle (round' owning [powerAt Freeze 6, other])
      alphaOf st "dog" @?= 0.7 * alphaOf idle "dog"
      alphaOf st "cat" @?= alphaOf idle "cat"
      -- the setting otherWordsPercent
      let half = first [ a | Text _ _ _ cs <- flat (buildScene defaultSettings { otherWordsPercent = 50 } (frame 20) st).sceneWorld, map fst cs == "dog", (_, Colour _ _ _ a) <- take 1 (reverse cs) ]
      half @?= 0.5 * alphaOf idle "dog"
      -- with nothing Focused none is dimmed
      alphaOf (settle (step still testWords Tab st)) "dog" @?= alphaOf idle "dog"

  , "a thin line joins the Focused Enemy to the Player, and only then" ~: do
      let lines' = lineSquares
          st = settle (key 'c' (round' owning [(powerAt Freeze 6) { enemyPos = Vec2 6 6 }]))
      length (lines' st) @?= 1
      length (lines' (settle (round' owning [(powerAt Freeze 6) { enemyPos = Vec2 6 6 }]))) @?= 0
  ]

hueRows :: Test
hueRows = TestLabel "star hue" $ TestList
  [ "the stars are cool at Step 1 and warm at Step 20, following the Step with or without a Power Enemy alive" ~: do
      let stars s = [ c | (_, _, _, _, c) <- take 20 (squares [world s !! 1]) ]
          at k = more 200 ((round' owning []) { charge = Charge (fromIntegral (k - 1) + 0.3) (fromIntegral (k - 1) + 0.3) 0 })
          Colour lr _ lb _ = first (stars (at 1))
          Colour hr _ hb _ = first (stars (at 20))
      assertBool "blue over red low" (lb > lr)
      assertBool "red over blue high" (hr > hb)

  , "it eases in about 2 s and never overshoots or flickers" ~: do
      let go r _ = reachAdvance defaultSettings 0.05 Nothing 20 r
          track = scanl go emptyReach [1 .. 60 :: Int]
          hues = map (.rcHue) track
      assertBool "rises all the way, never past the goal" (and (zipWith (<=) hues (drop 1 hues)) && all (<= hueAtStep 20) hues)
      assertBool "mostly there at 2 s, not at once" ((hues !! 40) > 0.9 * hueAtStep 20 && (hues !! 1) < 0.2)
      assertBool "no frame moves it much" (and (zipWith (\a b -> b - a < 0.1) hues (drop 1 hues)))
      let held = scanl go (last track) [1 .. 10 :: Int]
      assertBool "settled at its goal, moving by less than a hundredth a frame" (all (\r -> abs (r.rcHue - hueAtStep 20) < 0.01) held && and (zipWith (\a b -> abs (a.rcHue - b.rcHue) < 0.002) held (drop 1 held)))

  , "the setting starHueEase sets the time to settle: twice as long, about half as far at 1 s" ~: do
      let run c n = (iterate (reachAdvance c 0.05 Nothing 20) emptyReach) !! n
          slow = defaultSettings { starHueEase = 4 }
      assertBool "default: well on at 1 s" ((run defaultSettings 20).rcHue > 0.7 * hueAtStep 20)
      assertBool "4 s: not as far" ((run slow 20).rcHue < 0.6 * hueAtStep 20)

  , "the setting rangeFade sets how long the circle takes to go out" ~: do
      let shownAfter c = (iterate (reachAdvance c 0.05 Nothing 20) (Reach 1 5 (Vec2 0 0) 0) !! 6).rcShown
      assertBool "default 0.3 s: gone after 0.3 s" (shownAfter defaultSettings < 0.01)
      assertBool "0.6 s: half left after 0.3 s" (abs (shownAfter defaultSettings { rangeFade = 0.6 } - 0.5) < 0.01)

  , "the circle takes the hue of the stars" ~: do
      let st = settle (key 'c' ((round' owning [powerAt Freeze 6]) { charge = Charge 19.3 19.3 0 }))
          Colour hr hg hb _ = hueColour st.reachCircles.rcHue
          ring = [ c | (_, _, w, _, c@(Colour r g b _)) <- squares (world st), w < 0.2, w > 0.05, abs (r - hr) < 1e-4, abs (g - hg) < 1e-4, abs (b - hb) < 1e-4 ]
      assertBool "ring squares of that colour" (length ring > 20)
  ]

hiddenRows :: Test
hiddenRows = TestLabel "hidden until owned" $ TestList
  [ "with no Power or Comet owned none of it shows: no circle, no line, no dimming, the stars of the settings" ~: do
      let none = emptySave
          st = settle (key 'c' (round' none [powerAt Freeze 6, other]))
          idle = settle (round' none [powerAt Freeze 6, other])
      shown st @?= 0
      rangeShown st @?= False
      let stars s = [ c | (_, _, _, _, c) <- squares [world s !! 1] ]
          high = more 200 ((round' none []) { charge = Charge 19.3 19.3 0 })
      stars high @?= stars (round' none [])
      length (lineSquares st) @?= 0
      alphaOf st "dog" @?= alphaOf idle "dog"

  , "Restore alone (no range) gives no circle, line or star hue; a Comet kind alone gives them" ~: do
      let restoreOnly = emptySave { ownedPowers = Set.fromList [Restore, DoublePoints] }
      rangeShown (round' restoreOnly []) @?= False
      rangeShown (round' emptySave { unlockedComets = Set.fromList [Save.Jackpot] } []) @?= True
      rangeShown (round' emptySave { ownedPowers = Set.fromList [PushBack] } []) @?= True
  ]
