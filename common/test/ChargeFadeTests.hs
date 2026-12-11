-- | The Charge bar fades over Enemies (polish round A3): an Enemy body or a
-- Word drawn behind its rectangle takes it to the 'chargeBehindOpacity' setting
-- over 'chargeFade' seconds, and it is opaque when none is.
module ChargeFadeTests (chargeFadeTests) where

import Data.Text qualified as T
import Renderer
import Test.HUnit hiding (Node)

import Game.ChargeVeil (chargeAlpha, chargeBarRect, chargeBehind, veilEase)
import Game.Layout (enemySize, hudViewHeight)
import Game.Save (emptySave)
import Game.Scene (buildScene)
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import ScoringTests (scoredRound)
import StateTests (testWords, tinyCfg)
import TypingTests (enemyAt)

chargeFadeTests :: Test
chargeFadeTests = TestLabel "the Charge bar fades over Enemies" $ TestList [behindRows, easeRows, drawRows]

-- | World units for a HUD unit.
toWorld :: Double
toWorld = defaultSettings.worldHeight / hudViewHeight

-- | The bar's rectangle in the world, as the (resting, centred) Camera shows it:
-- (left, right, bottom, top).
barWorld :: GameState -> (Double, Double, Double, Double)
barWorld st = (l * toWorld, r * toWorld, b * toWorld, t * toWorld)
  where (l, r, b, t) = chargeBarRect st.viewAspect

withEnemies :: [Enemy] -> GameState
withEnemies es = scoredRound tinyCfg emptySave es

-- | An Enemy with a one-letter Word whose body is centred at this world place.
bodyAt :: (Double, Double) -> Enemy
bodyAt p = enemyAt 0 p (T.pack "a")

behindRows :: Test
behindRows = TestLabel "behind" $ TestList
  [ "nothing behind: no Enemy, or Enemies up in the field" ~: do
      chargeBehind (withEnemies []) @?= False
      chargeBehind (withEnemies [bodyAt (0, 10)]) @?= False
  , "an Enemy body behind the bar's rectangle counts, at either edge" ~: do
      let (l, r, b, t) = barWorld (withEnemies [])
          inside p = chargeBehind (withEnemies [bodyAt p])
      inside ((l + r) / 2, (b + t) / 2) @? "in the middle"
      inside (r + enemySize / 2 - 0.05, (b + t) / 2) @? "its body just touching the right end"
      not (inside (r + enemySize / 2 + 0.05, (b + t) / 2)) @? "its body just clear of the right end"
  , "a Word behind the bar counts although the body is clear of it" ~: do
      let (l, r, _, t) = barWorld (withEnemies [])
          x = (l + r) / 2
          clearAbove = bodyAt (x, t + 2)
          -- the body's lower edge 0.1 above the top, its Word (wordOffset below) reaching into the bar
          wordOnly = bodyAt (x, t + enemySize / 2 + 0.1)
      not (chargeBehind (withEnemies [clearAbove])) @? "Word and body above"
      chargeBehind (withEnemies [wordOnly]) @? "Word reaches into the bar"
  , "a lower Word of a list is not behind the bar while the list's top Word is not Visible (it is not drawn)" ~: do
      -- a 4-unit view: the bar covers a good part of it, and the lower Words of a list reach down to it
      let cfg4 = tinyCfg { worldHeight = 4 }
          list y = (bodyAt (0, y)) { enemyWord = T.pack "top"
                                   , enemyMini = Just Mini { mbLater = map T.pack ["aaa", "bbb", "ccc", "ddd"], mbToShow = [], mbDone = 0, mbTotal = 5, mbSpeed = 1, mbSlide = Nothing, mbBoss = False } }
          stAt y = scoredRound cfg4 emptySave [list y]
          hidden = [ y | y <- [3, 3.05 .. 14], let st = stAt y, not (wordVisible st (list y)) ]
          wrong = [ y | y <- hidden, chargeBehind (stAt y) ]
      assertBool "some placements hide the top Word" (not (null hidden))
      assertBool ("no hidden list counts: " <> show (take 3 wrong)) (null wrong)
  , "a lower Word of a list counts once the top Word is Visible" ~: do
      let cfg4 = tinyCfg { worldHeight = 4 }
          e = (bodyAt (0, 0.5)) { enemyWord = T.pack "top"
                                , enemyMini = Just Mini { mbLater = map T.pack ["aaa", "bbb", "ccc", "ddd"], mbToShow = [], mbDone = 0, mbTotal = 5, mbSpeed = 1, mbSlide = Nothing, mbBoss = False } }
          st = scoredRound cfg4 emptySave [e]
      wordVisible st e @? "top Word Visible"
      chargeBehind st @? "behind"
  ]

-- | The veil after Ticks of this length with something behind the whole time.
easeRows :: Test
easeRows = TestLabel "ease" $ TestList
  [ "the veil goes from 0 to 1 over chargeFade while something is behind, and back" ~: do
      let cfg = defaultSettings
          up = scanl (\v _ -> veilEase cfg 0.05 True v) 0 [1 .. 4 :: Int]
          down = scanl (\v _ -> veilEase cfg 0.05 False v) 1 [1 .. 4 :: Int]
      defaultSettings.chargeFade @?= 0.2
      defaultSettings.chargeBehindOpacity @?= 35
      assertBool ("rises evenly in 0.2 s: " <> show up) (and (zipWith (\a b -> abs (b - a - 0.25) < 1e-9) up (drop 1 up)))
      assertBool ("falls evenly in 0.2 s: " <> show down) (and (zipWith (\a b -> abs (a - b - 0.25) < 1e-9) down (drop 1 down)))
      veilEase cfg 5 True 0 @?= 1
      veilEase cfg 5 False 1 @?= 0
  , "chargeFade 0 is at once" ~: do
      veilEase defaultSettings { chargeFade = 0 } 0.001 True 0 @?= 1
  , "a Tick of a Round in play moves the state's veil: up behind an Enemy, down once it is gone" ~: do
      let (l, r, b, t) = barWorld st0
          st0 = withEnemies [bodyAt (0, 10)]
          behind = st0 { enemies = [bodyAt ((l + r) / 2, (b + t) / 2)] }
          tick n = step tinyCfg testWords (Tick n)
          s1 = tick 100.05 (tick 100 behind)
          s2 = tick 100.1 s1
          gone = tick 100.15 s2 { enemies = [] }
      assertBool ("a quarter after 0.05 s: " <> show s1.chargeVeil) (abs (s1.chargeVeil - 0.25) < 1e-9)
      assertBool "half after 0.1 s" (abs (s2.chargeVeil - 0.5) < 1e-9)
      assertBool "falling once clear" (abs (gone.chargeVeil - 0.25) < 1e-9)
  , "an Enemy at the edge, in and out of the rectangle each frame, never makes the bar jump" ~: do
      let (_, r, b, t) = barWorld st0
          st0 = withEnemies []
          edge = bodyAt (r + enemySize / 2 - 0.01, (b + t) / 2)
          frames = take 40 (iterate (+ 0.016) 100)
          go (st, acc) (n, i) = let st' = step tinyCfg testWords (Tick n) st { enemies = [ edge | even (i :: Int) ] }
                                in (st', st'.chargeVeil : acc)
          veils = snd (foldl go (step tinyCfg testWords (Tick 99.984) st0, []) (zip frames [0 ..]))
      assertBool ("the veil stays within 0.1 of its start: " <> show (maximum veils)) (maximum veils < 0.1)
  ]

-- | What the veil does to what is drawn.
drawRows :: Test
drawRows = TestLabel "draw" $ TestList
  [ "veil 0 draws the bar opaque, veil 1 at chargeBehindOpacity, the setting sets it" ~: do
      chargeAlpha defaultSettings 0 @?= 1
      chargeAlpha defaultSettings 1 @?= 0.35
      chargeAlpha defaultSettings { chargeBehindOpacity = 60 } 1 @?= 0.6
      assertBool "in between" (let a = chargeAlpha defaultSettings 0.5 in a > 0.35 && a < 1)
  , "the strip, the lens, the Bonus counter and the Streak line are at that opacity, nothing else of the HUD" ~: do
      let st = (withEnemies [bodyAt (0, 10)]) { bonus = 4, streak = 7 }
          at v cfg = (buildScene cfg (Frame (Viewport 1600 900 (16 / 9)) 12.5) st { chargeVeil = v }).sceneOverlay
          alphas ns = [ a | n <- ns, a <- nodeAlphas n ]
          texts ns = [ (map fst cs, [ a | (_, Colour _ _ _ a) <- cs ]) | Text _ _ _ cs <- ns ]
          clear = at 0 defaultSettings
          veiled = at 1 defaultSettings
          scaled = zipWith (\a b -> abs (b - a * 0.35) < 1e-5) (alphas clear) (alphas veiled)
          same = [ n | (n, c) <- zip veiled clear, n == c ]
      length (alphas clear) @?= length (alphas veiled)
      assertBool "Streak line fades" (lookup "Streak 7" (texts veiled) == fmap (map (* 0.35)) (lookup "Streak 7" (texts clear)))
      assertBool "Bonus counter fades" (lookup "Bonus 4" (texts veiled) == fmap (map (* 0.35)) (lookup "Bonus 4" (texts clear)))
      assertBool "the Stage's line does not" (lookup "Stage 1" (texts veiled) == lookup "Stage 1" (texts clear))
      assertBool "the Points do not" (any (\(s, _) -> s == "Points") (texts veiled) && lookup "Points" (texts veiled) == lookup "Points" (texts clear))
      assertBool "some squares are scaled and some are not" (or scaled && not (and scaled) && not (null same))
  ]

-- | The alphas of a node's own colours.
nodeAlphas :: Node -> [Float]
nodeAlphas n = case n of
  Group _ ns -> concatMap nodeAlphas ns
  Square _ (Colour _ _ _ a) -> [a]
  Triangle _ (Colour _ _ _ a) -> [a]
  Sprite _ _ _ (Colour _ _ _ a) -> [a]
  Text _ _ _ cs -> [ a | (_, Colour _ _ _ a) <- cs ]
