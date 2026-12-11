-- | The Charge on the HUD (spec amendment A11): the scrolling lens centred on
-- the Sticky Fill's top, the dimmed gap, the 20-Step strip, the Rhythm's glow,
-- the flying @+N@ and the Bonus counter, and the Payouts and the lens position
-- they read from the state.
module HudTests (hudTests) where

import Data.List (sortOn)
import Data.Text qualified as T
import Renderer
import Test.HUnit hiding (Node)

import Game.Charge (Charge (..), chargeStep, lensEase, stepQuarter)
import Game.Layout (chargeLensHeight, chargeLensOffset, chargeLensPitch, chargeStripOffset, hudMargin, hudViewHeight)
import Game.Rhythm (Payout (..), Rhythm (..), emptyRhythm, fullRhythm, payoutArrival, payoutEnd)
import Game.Save (emptySave)
import Game.Scene (buildScene, hexColour)
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import ScoringTests (scoredRound)
import StateTests (tinyCfg)
import TypingTests (enemyAt, press)

-- | A Round in Stage 1 with one far Enemy whose Word is 30 letters of "a".
base :: GameState
base = scoredRound tinyCfg emptySave [enemyAt 0 (6, 0) (T.replicate 30 (T.pack "a"))]

-- | The state with this Charge and the lens on its Sticky Fill.
withCharge :: Charge -> GameState
withCharge c = base { charge = c, lensAt = c.chSticky }

overlayAt :: Double -> Float -> GameState -> [Node]
overlayAt t asp st = (buildScene defaultSettings (Frame (Viewport 1600 (1600 / asp) asp) t) st).sceneOverlay

overlay :: GameState -> [Node]
overlay = overlayAt 12.5 (16 / 9)

trackColour :: Colour
trackColour = hexColour "#2a3140"

halfH :: Float
halfH = realToFrac hudViewHeight / 2

lensY, stripY :: Float
lensY = negate halfH + realToFrac hudMargin + realToFrac chargeLensOffset
stripY = negate halfH + realToFrac hudMargin + realToFrac chargeStripOffset

-- | How far the halo reaches outside the cell, at most.
reach :: Float
reach = realToFrac defaultSettings.chargeHaloReach

pitch :: Float
pitch = realToFrac chargeLensPitch

near :: Float -> Float -> Bool
near a b = abs (a - b) < 1e-3

-- | The lens's pieces of Steps: squares as tall as a Step on the lens row,
-- (left, right, colour), leftmost first.
pieces :: [Node] -> [(Float, Float, Colour)]
pieces ns = sortOn (\(l, _, _) -> l)
  [ (x - w / 2, x + w / 2, c)
  | Square (Transform (V2 x y) _ (V2 w h)) c <- ns, near y lensY, near h (realToFrac chargeLensHeight) ]

-- | The pieces grouped into the Steps they belong to (pieces of one Step touch,
-- two Steps have a gap): (left, right, colours of its pieces).
cells :: [Node] -> [(Float, Float, [Colour])]
cells = reverse . foldl' add [] . pieces
  where
    add [] (l, r, c) = [(l, r, [c])]
    add (g@(gl, gr, cs) : gs) (l, r, c)
      | l - gr < 0.01 = (gl, max gr r, cs <> [c]) : gs
      | otherwise = (l, r, [c]) : g : gs

-- | The glow: the squares the Rhythm adds to the HUD (those that are not there
-- with an empty Rhythm and no payout), as (left, right, bottom, top, colour),
-- at this time.
glowAt :: Double -> GameState -> [(Float, Float, Float, Float, Colour)]
glowAt t st =
  [ (x - w / 2, x + w / 2, y - h / 2, y + h / 2, c)
  | n@(Square (Transform (V2 x y) _ (V2 w h)) c) <- overlayAt t (16 / 9) st, n `notElem` without ]
  where without = overlayAt t (16 / 9) st { rhythm = emptyRhythm, bonusPayouts = [] }

-- | The border proper (the first, full-thickness layer of the glow), not its halo.
borderAt :: Double -> GameState -> [(Float, Float, Float, Float, Colour)]
borderAt t st = [ r | r@(l, rr, b, tp, _) <- glowAt t st, near (min (rr - l) (tp - b)) (realToFrac defaultSettings.chargeBorderThickness) ]

glowSumAt :: Double -> GameState -> Float
glowSumAt t st = sum [ a | (_, _, _, _, Colour _ _ _ a) <- glowAt t st ]

-- | The glow's total alpha at the time of 'overlay'.
glowSum :: GameState -> Float
glowSum st = sum [ a | (_, _, _, _, Colour _ _ _ a) <- glowAt 12.5 st ]

texts :: [Node] -> [(String, Transform, Anchor)]
texts ns = [ (map fst cs, tr, a) | Text tr a _ cs <- ns ]

textNamed :: String -> [Node] -> [(Transform, Anchor)]
textNamed s ns = [ (tr, a) | (str, tr, a) <- texts ns, str == s ]

-- | When the +3 of 'paid' lands.
arrival :: Double
arrival = payoutArrival (Payout 12 3 5)

-- | The colour of Step k's quarter of the bar.
stepCol :: Int -> Colour
stepCol k = hexColour (T.pack (cols !! (stepQuarter k - 1)))
  where cols = ["#4aa3ff", "#6fd68a", "#f2b45a", "#ff5c9d"]

dimOf :: Colour -> Colour
dimOf (Colour r g b _) = Colour r g b 0.35

-- | A full Rhythm paid at Tick time 12.0, for Step 5 and +3.
paid :: GameState
paid = (withCharge (Charge 4.5 4.5 0)) { bonus = 5, bonusPayouts = [Payout 12 3 5] }

hudTests :: Test
hudTests = TestLabel "the Charge HUD" $ TestList [lensRows, gapRows, stripRows, glowRows, flyRows, alwaysRows, stateRows]

lensRows :: Test
lensRows = TestLabel "lens" $ TestList
  [ "the fill's top is on the middle mark, whatever the Step (Steps 1 to 20)" ~:
      sequence_
        [ do let st = withCharge (Charge s s 0)
                 lit = [ r | (l, r, c) <- pieces (overlay st), c /= trackColour, l < 0.5, r < 0.5 + pitch ]
             assertBool ("the lit part ends at the middle at " <> show s <> ": " <> show lit) (any (near 0) lit)
        | s <- [0.3, 3.5, 9.99, 10.5, 14.2, 19.99 :: Double] ]
  , "the Steps slide evenly under it: moving the Sticky Fill by d moves every Step by d x pitch, across Step boundaries too" ~:
      sequence_
        [ do let lefts u = [ l | (l, _, _) <- cells (overlay (withCharge (Charge u u 0))) ]
                 d = 0.01 :: Double
                 moved = [ l | l <- lefts (s + d), abs l < 2 * pitch ]
             assertBool ("every Step near the middle at " <> show s <> " was there " <> show d <> " Steps before")
               (not (null moved) && all (\l -> any (near (l + realToFrac d * pitch)) (lefts s)) moved)
        | s <- map ((/ 100) . fromIntegral) [0 :: Int, 7 .. 1990] ]
  , "the lens draws the Steps on either side, a Step wide, nothing past the 20 Steps" ~: do
      let cs = cells (overlay (withCharge (Charge 9.5 9.5 0)))
      assertBool "several Steps" (length cs >= 5)
      assertBool "each is a Step wide, less its gap" (and [ r - l > pitch * 0.8 && r - l <= pitch + 1e-3 | (l, r, _) <- cs, abs l < 2 * pitch ])
      length (cells (overlay (withCharge (Charge 19.9 19.9 0)))) < length cs @? "fewer at the end of the bar"
  ]

gapRows :: Test
gapRows = TestLabel "gap" $ TestList
  [ "the gap between the fill and the Sticky Fill is the Step's colour dimmed, the rest of the bar dark" ~: do
      -- fill 9.7, Sticky Fill 11: Step 10 lit to 0.7 then dim, Step 11 all dim, Step 12 dark
      let cs = cells (overlay (withCharge (Charge 9.7 11 0)))
          colsOf i = [ c | (l, _, c) <- cs, near l (fromIntegral (i - 11) * pitch) ]
      colsOf (9 :: Int) @?= [[stepCol 10, dimOf (stepCol 10)]]
      colsOf 10 @?= [[dimOf (stepCol 11)]]
      colsOf 11 @?= [[trackColour]]
  ]

stripRows :: Test
stripRows = TestLabel "strip" $ TestList
  [ "a thin strip of the 20 Steps: lit up to the fill, dim up to the Sticky Fill, dark beyond" ~: do
      let sq = sortOn (\(x, _, _) -> x) [ (x, w, c) | Square (Transform (V2 x y) _ (V2 w _)) c <- overlay (withCharge (Charge 6.7 11 0)), near y stripY ]
          cols = [ c | (_, _, c) <- sq ]
      length sq @?= 20
      cols @?= [ stepCol k | k <- [1 .. 7] ] <> [ dimOf (stepCol k) | k <- [8 .. 11] ] <> replicate 9 trackColour
  , "the strip is as wide as the lens's Steps are tall, centred, and the label \"Charge\" is left of it on its row" ~: do
      let sq = [ (x, w) | Square (Transform (V2 x y) _ (V2 w _)) _ <- overlay base, near y stripY ]
          left = minimum [ x - w / 2 | (x, w) <- sq ]
          right = maximum [ x + w / 2 | (x, w) <- sq ]
      near (left + right) 0 @? "centred"
      case textNamed "Charge" (overlay base) of
        [(Transform (V2 x y) _ _, AnchorRight)] -> (x < left && near y stripY) @? "label left of the strip, on its row"
        other -> assertFailure ("one right-anchored Charge label expected: " <> show (map snd other))
  ]

glowRows :: Test
glowRows = TestLabel "glow" $ TestList
  [ "no glow with an empty Rhythm; it grows with the Rhythm's fill" ~: do
      let at f = glowSum (((withCharge (Charge 4.5 4.5 0)) { rhythm = Rhythm f (Just 0) }))
      at 0 @?= 0
      assertBool "a little" (at 1 > 0)
      assertBool "more" (at 3 > at 1)
      assertBool "most just before full" (at 5.9 > at 3)
  , "a glow stalls (dimmer) when the Player has stopped typing for longer than the gap" ~: do
      let st = (withCharge (Charge 4.5 4.5 0)) { rhythm = Rhythm 3 (Just 0), roundTime = 0.5 }
      assertBool "stalled is dimmer" (glowSum (st { roundTime = 5 }) < glowSum (st))
  , "a full Rhythm flashes: the glow is at its brightest just after a payout, then falls back with the Rhythm" ~: do
      let st = (withCharge (Charge 4.5 4.5 0)) { rhythm = Rhythm 0 (Just 12), bonusPayouts = [Payout 12 3 5], bonus = 3 }
          gAt t = glowSumAt t st
      assertBool "flash beats the nearly full Rhythm" (gAt 12.1 > glowSum (((withCharge (Charge 4.5 4.5 0)) { rhythm = Rhythm 5.9 (Just 0) })))
      gAt 12.5 > 0 @? "still a glow of the flash at 0.5 s"
      gAt 12.1 > gAt 12.5 @? "falling"
      gAt 14 @?= 0
  , "the glow and the full-Rhythm flash stay within the halo's reach of the current Step's own cell, at Steps 1, 10 and 20, even with the lens still sliding" ~:
      sequence_
        [ do let st = (withCharge (Charge s s 0)) { lensAt = s - slide, rhythm = rh, bonusPayouts = po, bonus = 3 }
                 probe = realToFrac slide * pitch
                 cell = [ (l, r) | (l, r, _) <- cells (overlayAt t (16 / 9) st), l <= probe, probe <= r ]
                 rects = glowAt t st
             assertBool (what <> ": a glow is drawn") (not (null rects))
             case cell of
               [(l, r)] -> assertBool (what <> ": inside the cell " <> show (l, r) <> " but " <> show rects)
                             (and [ gl >= l - reach - 1e-4 && gr <= r + reach + 1e-4 && gb >= lensY - realToFrac chargeLensHeight / 2 - reach - 1e-4 && gt <= lensY + realToFrac chargeLensHeight / 2 + reach + 1e-4 | (gl, gr, gb, gt, _) <- rects ])
               other -> assertFailure (what <> ": one cell expected at the mark: " <> show other)
        | (stepNo, s) <- ([(1, 0.5), (10, 9.5), (20, 19.5)] :: [(Int, Double)])
        , slide <- ([0, 0.3] :: [Double])
        , (what0, rh, po, t) <- [ ("full Rhythm", Rhythm (fullRhythm defaultSettings) (Just 0), [], 12.5), ("flash", Rhythm 0 (Just 12), [Payout 12 3 5], 12.1) ]
        , let what = what0 <> " at Step " <> show stepNo <> ", slide " <> show slide ]
  , "the glow is a border round the current Step: a full Rhythm draws it at over 75% alpha at the throb's peak, and nothing fills the middle of the cell" ~: do
      let st = (withCharge (Charge 9.5 9.5 0)) { rhythm = Rhythm (fullRhythm defaultSettings) (Just 0) }
          rects = glowAt 12 st
      assertBool "a bright border" (maximum [ a | (_, _, _, _, Colour _ _ _ a) <- rects ] > 0.75)
      assertBool "a frame is thin" (and [ r - l < 0.3 || t - b < 0.3 | (l, r, b, t, _) <- rects ])
  , "the border throbs: a full Rhythm's glow at the peak and at the trough of the wave differ, and repeat every period" ~: do
      let st = (withCharge (Charge 9.5 9.5 0)) { rhythm = Rhythm (fullRhythm defaultSettings) (Just 0) }
          period = defaultSettings.chargeThrobPeriod
          peak = glowSumAt 12 st
          trough = glowSumAt (12 + period / 2) st
      assertBool ("the trough is dimmer than the peak " <> show (trough, peak)) (trough > 0 && trough < peak * 0.7)
      near peak (glowSumAt (12 + period) st) @? "the same one period on"
  , "chargeThrobPeak is the top of the wave: 0.5 halves the peak of the border's alpha, the default 1 is the full one" ~: do
      let st = (withCharge (Charge 9.5 9.5 0)) { rhythm = Rhythm (fullRhythm defaultSettings) (Just 0) }
          sceneWith pk s = (buildScene defaultSettings { chargeThrobPeak = pk } (Frame (Viewport 1600 900 (16 / 9)) 12) s).sceneOverlay
          peakWith pk = maximum [ a | n@(Square _ (Colour _ _ _ a)) <- sceneWith pk st, n `notElem` sceneWith pk st { rhythm = emptyRhythm } ]
      defaultSettings.chargeThrobPeak @?= 1
      assertBool "the half peak is dimmer" (peakWith 0.5 < 0.6 * peakWith 1)
  , "the peak of the throb is brighter at a higher fill, and the border's thickness does not change" ~: do
      let at f = (withCharge (Charge 9.5 9.5 0)) { rhythm = Rhythm f (Just 0) }
          full = fullRhythm defaultSettings
          peakOf f = maximum [ a | tt <- [12, 12.1 .. 13.5], (_, _, _, _, Colour _ _ _ a) <- glowAt tt (at f) ]
          thick f = maximum [ min (r - l) (t - b) | (l, r, b, t, _) <- borderAt 12 (at f) ]
      assertBool "brighter" (peakOf (full * 0.8) > peakOf (full * 0.3))
      near (thick (full * 0.99)) (thick (full * 0.3)) @? "same thickness"
      near (thick (full * 0.3)) (realToFrac defaultSettings.chargeBorderThickness) @? "the setting's thickness"
  , "the border is the Rhythm's progress: clockwise from the top-left corner, empty at 0, a quarter, a half, the whole ring at a full Rhythm" ~: do
      let full = fullRhythm defaultSettings
          st f = (withCharge (Charge 9.5 9.5 0)) { rhythm = Rhythm (f * full) (Just 0) }
          th = realToFrac defaultSettings.chargeBorderThickness
          cell = (minimum [ l | (l, _, _, _, _) <- borderAt 12 (st 1) ], maximum [ r | (_, r, _, _, _) <- borderAt 12 (st 1) ])
          w = snd cell - fst cell
          vh = realToFrac chargeLensHeight - 2 * th
          perim = 2 * w + 2 * vh
          covered f = sum [ max (r - l) (t - b) | (l, r, b, t, _) <- borderAt 12 (st f) ]
          top = lensY + realToFrac chargeLensHeight / 2
      borderAt 12 (st 0) @?= []
      near (covered 0.25) (0.25 * perim) @? ("a quarter " <> show (covered 0.25, perim))
      near (covered 0.5) (0.5 * perim) @? ("a half " <> show (covered 0.5, perim))
      near (covered 1) perim @? "the whole ring"
      -- a quarter of the perimeter is less than the top side: only the top, from the left corner
      let q = borderAt 12 (st 0.2)
      length q @?= 1
      case q of
        [(l, r, b, t, _)] -> do
          near l (fst cell) @? "starts at the left corner"
          (r < snd cell) @? "stops short of the right corner"
          near t top @? "on the top side"
          near (t - b) th @? "border thick"
        _ -> assertFailure "one rect"
      -- a half: top and right sides whole, the bottom side half-way, from the right
      let h = borderAt 12 (st (realToFrac ((w + vh + w / 2) / perim)))
      near (minimum [ l | (l, _, b, _, _) <- h, near b (lensY - realToFrac chargeLensHeight / 2) ] ) (snd cell - w / 2) @? "the bottom side runs from the right corner"
  , "the halo spills outside the Step's cell, onto the neighbours and above and below the lens, in the Step's lightened colour" ~: do
      let st = (withCharge (Charge 9.5 9.5 0)) { rhythm = Rhythm (fullRhythm defaultSettings) (Just 0) }
          rects = glowAt 12 st
          cell = [ (l, r) | (l, r, _) <- cells (overlay st), l <= 0, 0 <= r ]
          top = lensY + realToFrac chargeLensHeight / 2
      case cell of
        [(l, r)] -> do
          assertBool "left" (minimum [ gl | (gl, _, _, _, _) <- rects ] < l - 0.05)
          assertBool "right" (maximum [ gr | (_, gr, _, _, _) <- rects ] > r + 0.05)
          assertBool "above" (maximum [ gt | (_, _, _, gt, _) <- rects ] > top + 0.05)
          assertBool "below" (minimum [ gb | (_, _, gb, _, _) <- rects ] < lensY - realToFrac chargeLensHeight / 2 - 0.05)
        other -> assertFailure ("one cell expected at the mark: " <> show other)
  ]

flyRows :: Test
flyRows = TestLabel "+N and the Bonus counter" $ TestList
  [ "the +N leaves the lens's middle and reaches the Bonus counter by the arrival, then is gone" ~: do
      let xAt t = [ x | (Transform (V2 x _) _ _, _) <- textNamed "+3" (overlayAt t (16 / 9) paid) ]
          counterX = case textNamed "Bonus 2" (overlayAt 12.1 (16 / 9) paid) of
            [(Transform (V2 x _) _ _, _)] -> x
            _ -> 0
      xAt 11.99 @?= []
      case (xAt 12.03, xAt 12.3, xAt (arrival - 0.01)) of
        ([a], [b], [c]) -> do
          assertBool "starts near the middle" (abs a < 1)
          assertBool "on the way" (b < a && b > c)
          assertBool "ends at the counter" (abs (c - counterX) < 1.5 && counterX < 0)
        other -> assertFailure ("one +3 at each time expected: " <> show other)
      xAt (arrival + 0.01) @?= []
  , "the Bonus counter reads the Bonus less the +N still flying, and rises when it arrives" ~: do
      let counter t = [ s | (s, _, _) <- texts (overlayAt t (16 / 9) paid), take 5 s == "Bonus" ]
      counter 12.1 @?= ["Bonus 2"]
      counter (arrival - 0.01) @?= ["Bonus 2"]
      counter (arrival + 0.01) @?= ["Bonus 5"]
  , "the counter is left of the lens, on its row" ~: case textNamed "Bonus 2" (overlay paid { bonusPayouts = [Payout 12 3 5] }) of
      [(Transform (V2 x y) _ _, AnchorRight)] -> (x < negate (3 * pitch) && near y lensY) @? "left of the lens, on its row"
      other -> assertFailure ("one right-anchored counter expected: " <> show (length other))
  ]

alwaysRows :: Test
alwaysRows = TestLabel "shown with no Power" $ TestList
  [ "with no Power owned the bar, glow, Bonus counter and Streak line show from the first Round" ~: do
      let st = base { rhythm = Rhythm 2 (Just 0), streak = 4, bonus = 7 }
          ns = overlay st
      length [ () | (str, _, _) <- texts ns, str `elem` ["Charge", "Bonus 7", "Streak 4"] ] @?= 3
      length [ () | Square (Transform (V2 _ y) _ _) _ <- ns, near y stripY ] @?= 20
      assertBool "lens cells" (length (cells ns) > 2)
      assertBool "glow" (glowSum st > 0)
  ]

stateRows :: Test
stateRows = TestLabel "state" $ TestList
  [ "a full Rhythm records its payout at the Tick clock; a Typo clears the bonusPayouts with the Bonus" ~: do
      let st0 = press (Tick 100) base { charge = Charge 4.5 4.5 0 }
          typed = foldl' (\s i -> press (Key 'a') s { roundTime = fromIntegral (i :: Int) }) st0 [0 .. 6]
          early = foldl' (\s i -> press (Key 'a') s { roundTime = fromIntegral (i :: Int) }) st0 [0 .. 5]
      typed.bonus > 0 @? "paid"
      typed.bonusPayouts @?= [Payout 100 typed.bonus (chargeStep typed.charge)]
      early.bonusPayouts @?= []
      (press (Key 'x') typed).bonusPayouts @?= []
      (press (Key 'x') typed).bonus @?= 0
  , "a payout is dropped after its arrival and the second it lingers" ~: do
      let st = (press (Tick 100) base) { bonusPayouts = [Payout 100 2 3] }
      (press (Tick (payoutEnd (Payout 100 2 3) - 0.05)) st).bonusPayouts @?= [Payout 100 2 3]
      (press (Tick (payoutEnd (Payout 100 2 3) + 0.05)) st).bonusPayouts @?= []
  , "lensEase: it stays on a target it is on, never overshoots, moves toward it with the time and settles" ~: do
      lensEase 0.1 5 5 @?= 5
      lensEase 0 7 3 @?= 3
      let up = scanl (\l _ -> lensEase 0.05 10 l) 0 [1 .. 60 :: Int]
          down = scanl (\l _ -> lensEase 0.05 0 l) 10 [1 .. 60 :: Int]
      assertBool "rises, never past it" (and (zipWith (<=) up (drop 1 up)) && all (<= 10) up)
      assertBool "falls, never past it" (and (zipWith (>=) down (drop 1 down)) && all (>= 0) down)
      assertBool "settled in 3 s" (last up > 9.99 && last down < 0.01)
      assertBool "a long step is the same as many short ones" (abs (lensEase 1 10 0 - last (scanl (\l _ -> lensEase 0.1 10 l) 0 [1 .. 10 :: Int])) < 1e-9)
  , "the Tick eases the lens toward the Sticky Fill's top; a letter that lifts the Sticky Fill does not move it at once" ~: do
      let st0 = press (Tick 100) base { charge = Charge 3 3 0, lensAt = 0 }
          st1 = press (Tick 100.05) st0
          st2 = press (Key 'a') st1
      assertBool "moved toward 3, not onto it" (st1.lensAt > 0 && st1.lensAt < 3)
      st2.lensAt @?= st1.lensAt
  ]
