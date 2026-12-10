-- | The Charge (spec sections 11 and 16): its fill, drain, Sticky Fill
-- and Charge Level, when it is held still and emptied, its settings and its bar
-- on the HUD.
module ChargeTests (chargeTests) where

import Data.List (nub, sort)
import Data.Text qualified as T
import Renderer
import Test.HUnit hiding (Node)

import Game.Charge
import Game.Save (emptySave)
import Game.Scene (buildScene, hexColour)
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import ScoringTests (scoredRound)
import StateTests (testWords, tinyCfg)
import TestSupport (typeNext)
import TypingTests (enemyAt)

near :: String -> Double -> Double -> Assertion
near what want got = assertBool (what <> ": wanted " <> show want <> ", got " <> show got) (abs (want - got) < 1e-6)

-- | The rules of Stage 1 at the defaults: pace 20, so a Level holds 6 letters.
rules1 :: ChargeRules
rules1 = chargeRules defaultSettings 1

-- | A drain that is the same in every quarter, a hold of 5 s and a slide of 0.6
-- Levels a second, so that the slide can be followed by hand.
flat :: ChargeRules
flat = ChargeRules { crLetter = 0.25, crDrains = replicate 4 0.1, crHold = 5, crSlide = 0.6 }

-- | A bar with the fill and the Sticky Fill together, the hold not begun.
filled :: Double -> Charge
filled f = Charge f f 0

-- | A Round of Stage 1 (pace 20) with one Enemy "cat" in reach, one Tick at 10 done.
cfg :: Settings
cfg = tinyCfg { maxTickDt = 1 }

round1 :: GameState
round1 = step cfg testWords (Tick 10) (scoredRound cfg emptySave [enemyAt 0 (6, 0) "cat"])

keys :: String -> GameState -> GameState
keys ks st = foldl' (flip (step cfg testWords . Key)) st ks

tickTo :: Double -> GameState -> GameState
tickTo t = step cfg testWords (Tick t)

-- | The letters typed on Enemies fill the Charge by a letter each: a Level of
-- Stage 1 is 6 letters.
letter :: Double
letter = 1 / 6

chargeTests :: Test
chargeTests = TestLabel "charge" $ TestList [fillRows, drainRows, stickyRows, levelRows, stateRows, settingRows, hudRows]

fillRows :: Test
fillRows = TestLabel "filling and the size of a Level" $ TestList
  [ "a Level holds 0.3 x the Stage's pace in letters: at pace 20, six letters are a Level" ~: do
      near "a letter" letter rules1.crLetter
      near "six letters" 1 (chFill (iterate (chargeAdd rules1) emptyCharge !! 6))
  , "a new Stage's pace changes what a letter adds (Stage 2 is at pace 27)" ~:
      near "a letter at Stage 2" (1 / (0.3 * 27)) (chargeRules defaultSettings 2).crLetter
  , "the Sticky Fill rises with the fill, and the bar stops at four Levels" ~: do
      let c = chargeAdd rules1 (chargeAdd rules1 emptyCharge)
      near "fill" (2 * letter) c.chFill
      near "sticky" (2 * letter) c.chSticky
      let full = iterate (chargeAdd rules1) emptyCharge !! 30
      (full.chFill, full.chSticky) @?= (4, 4)
  ]

drainRows :: Test
drainRows = TestLabel "draining by quarter" $ TestList [perQuarter, TestList others]
  where
   perQuarter = TestList
    [ ("the " <> show q <> "th quarter drains at " <> show m <> " x pace / 12 letters a second") ~: do
      let c = chargeAdvance rules1 1 (filled (fromIntegral q - 0.5))
      near "fill after a second" (fromIntegral q - 0.5 - m / 3.6) c.chFill
    | (q, m) <- [(1 :: Int, 0.4), (2, 0.65), (3, 0.9), (4, 1.15)] ]
   others =
    [ "a fill crossing into a lower quarter drains at the new rate from there (0.05 Levels at 0.9, then 0.8 s at 0.65)" ~:
      near "fill" (2 - 0.8 * 0.65 / 3.6) (chargeAdvance rules1 1 (filled 2.05)).chFill
    , "many short steps make the same as one long one" ~:
      sequence_
        [ near "fill" (chargeAdvance rules1 6 c).chFill (iterate (chargeAdvance rules1 0.1) c !! 60).chFill
        | c <- [filled 3.7, filled 1.2, Charge 2.5 3 0.4] ]
    , "an empty bar stays empty" ~: chargeAdvance rules1 5 emptyCharge @?= emptyCharge
    , "the bar never drains below empty" ~: (chargeAdvance rules1 100 (filled 0.5)).chFill @?= 0
    ]

stickyRows :: Test
stickyRows = TestLabel "the Sticky Fill" $ TestList
  [ "it holds for the hold time once the fill is below it" ~: do
      let at t = chargeAdvance flat t (filled 2)
      near "fill after 3 s" 1.7 (at 3).chFill
      near "held at 3 s" 2 (at 3).chSticky
      near "held just before 5 s" 2 (at 4.999).chSticky
  , "then it slides, at the drain plus a speed that eases in over 0.3 s up to the slide speed" ~: do
      let at t = chargeAdvance flat t (filled 2)
          gap t = (at t).chSticky - (at t).chFill
      near "gap when the hold ends" 0.5 (gap 5)
      near "gap 0.3 s later (0.09 closed)" 0.41 (gap 5.3)
      near "gap 0.6 s later (0.27 closed)" 0.23 (gap 5.6)
      near "gap 0.9 s later (0.45 closed)" 0.05 (gap 5.9)
      near "the sticky is down by drain and slide" (2 - 0.1 * 0.9 - 0.45) (at 5.9).chSticky
  , "when the two meet, it goes on with the fill, with no second hold" ~: do
      let at t = chargeAdvance flat t (filled 2)
      near "met" (at 6.5).chFill (at 6.5).chSticky
      near "still together" (at 8).chFill (at 8).chSticky
  , "at the defaults the slide's ease is what keeps it from meeting at once (gap 0.1111, 0.09 closed at 0.3 s)" ~: do
      let c = chargeAdvance rules1 1.3 (filled 0.5)
      near "fill" (0.5 - 1.3 / 9) c.chFill
      near "sticky" (0.5 - 1.3 / 9 + (1 / 9 - 0.09)) c.chSticky
      let met = chargeAdvance rules1 1.4 (filled 0.5)
      near "met by 1.4 s" met.chFill met.chSticky
  , "a letter that lifts the fill to the Sticky Fill starts the hold afresh" ~: do
      let c = chargeAdvance rules1 0.9 (filled 2)
          c' = chargeAdd rules1 c
      assertBool "the letter reached it" (c'.chFill >= 2)
      near "the Sticky Fill is the fill" c'.chFill c'.chSticky
      near "held again for 0.9 s" c'.chSticky (chargeAdvance rules1 0.9 c').chSticky
  , "a letter that leaves the fill below the Sticky Fill keeps its hold running" ~: do
      let c = chargeAdvance rules1 0.5 (Charge 1 2 0)
          c' = chargeAdd rules1 c
      near "sticky" 2 c'.chSticky
      near "held for 0.5 s so far" 0.5 c'.chBelow
  ]

levelRows :: Test
levelRows = TestLabel "the Charge Level" $ TestList [bySticky, TestList rest]
  where
   bySticky = TestList
    [ ("the Sticky Fill " <> show s <> " is Level " <> show l) ~: chargeLevel (Charge 0 s 0) @?= l
    | (s, l) <- [(0, 1), (0.999, 1), (1, 2), (1.5, 2), (2, 3), (2.99, 3), (3, 4), (4, 4)] ]
   rest =
    [ "it is read from the Sticky Fill, not the fill" ~: chargeLevel (Charge 0.2 2.5 0.5) @?= 3
    , "an empty bar is Level 1" ~: chargeLevel emptyCharge @?= 1
    ]

-- | A state in the Break with a charge in it, and its enemies gone.
inBreak :: GameState
inBreak = round1 { enemies = [], stageStatus = InBreak, charge = Charge 2.5 2.7 0.4 }

stateRows :: Test
stateRows = TestLabel "in a Round" $ TestList
  [ "each correct letter typed on an Enemy fills the bar by one letter; the Sticky Fill goes with it" ~: do
      let st = keys "ca" round1
      near "fill" (2 * letter) st.charge.chFill
      near "sticky" (2 * letter) st.charge.chSticky
  , "a Typo costs nothing beyond the letter not filling it, and Locked letters fill when right" ~: do
      let st = keys "cx" round1
      near "typo" letter st.charge.chFill
      near "typo, sticky" letter st.charge.chSticky
      st.wrongKeys @?= 1
      let locked = keys "xx" st
      near "still locked" letter locked.charge.chFill
      near "then the right one" (2 * letter) (keys "a" locked).charge.chFill
  , "a letter that starts no Word fills nothing" ~: (keys "z" round1).charge @?= emptyCharge
  , "a Kill's last letter fills it too" ~: near "three letters" (3 * letter) (keys "cat" round1).charge.chFill
  , "time drains it in a Round in play" ~: do
      let st = tickTo 10.5 (keys "ca" round1)
      near "fill" (2 * letter - 0.5 * 0.4 / 3.6) st.charge.chFill
      near "sticky held" (2 * letter) st.charge.chSticky
  , "a paused Round does not drain" ~: do
      let st = keys "ca" round1
          blurred = tickTo 12 (step cfg testWords Blur st)
      blurred.charge @?= st.charge
  , "it is held still in the second before a Break and in the Break" ~: do
      let c = Charge 2.5 2.7 0.4
          later s = tickTo 10.9 s { charge = c }
      (later round1 { stageStatus = Cleared 0 }).charge @?= c
      (later inBreak).charge @?= inBreak.charge
      assertBool "in play it does drain" ((later round1).charge /= c)
  , "typing in the menu on show fills nothing: the start page and the Break" ~: do
      let held = Charge 2 2.5 0.4
          idle = keys "pla" initialState { charge = held }
          start = step cfg testWords (Start 1 emptySave) initialState
      idle.charge @?= held
      start.charge @?= emptyCharge
      (keys "nex" inBreak).charge @?= inBreak.charge
  , "at a new Stage the bar is equally full" ~: do
      let next = typeNext cfg testWords inBreak
      next.currentStage @?= 2
      (next.charge.chFill, next.charge.chSticky) @?= (2.5, 2.7)
  , "and the Stage's pace is what a letter weighs there" ~: do
      let st = keys "c" round1 { currentStage = 2, charge = emptyCharge }
      near "a letter at Stage 2" (1 / (0.3 * 27)) st.charge.chFill
  , "every Round starts empty: Start, and leaving to the start page" ~: do
      let full = round1 { charge = Charge 3 3 0 }
      (step cfg testWords (Start 2 emptySave) full).charge @?= emptyCharge
      (step cfg testWords Escape full).charge @?= emptyCharge
  ]

settingRows :: Test
settingRows = TestLabel "settings" $ TestList
  [ "a fill set from outside (the Bomb range circle): a rise lifts the Sticky Fill, a fall holds, and a fall from a met Sticky Fill holds afresh" ~: do
      chargeSet 3 (Charge 1 2 0.4) @?= Charge 3 3 0
      chargeSet 1.5 (Charge 1 2 0.4) @?= Charge 1.5 2 0.4
      chargeSet 1.5 (Charge 2 2 7) @?= Charge 1.5 2 0
      chargeSet 9 emptyCharge @?= Charge 4 4 0
  , "the rules are made from the settings and the Stage's pace" ~: do
      let r = chargeRules defaultSettings { chargeLevelSize = 0.6, chargeDrain1 = 1.2, chargeDrain2 = 1.5, chargeDrain3 = 1.8, chargeDrain4 = 2.4, chargeHold = 3, chargeSlide = 1.5 } 1
      near "letter" (1 / (0.6 * 20)) r.crLetter
      near "drain 1" (1.2 / (12 * 0.6)) (r.crDrains !! 0)
      near "drain 4" (2.4 / (12 * 0.6)) (r.crDrains !! 3)
      (r.crHold, r.crSlide) @?= (3, 1.5)
      near "drain 2" (1.5 / (12 * 0.6)) (r.crDrains !! 1)
      near "drain 3" (1.8 / (12 * 0.6)) (r.crDrains !! 2)
  , "the Round reads them as it goes: the size at a letter, a drain at a Tick" ~: do
      let big = cfg { chargeLevelSize = 0.6, chargeDrain1 = 0 }
          st = keys "c" round1
          with s = s { liveSettings = big }
      near "a letter is half" (letter / 2) (step big testWords (Key 'c') (with round1)).charge.chFill
      near "no drain" st.charge.chFill (step big testWords (Tick 11) (with st)).charge.chFill
  ]

-- | The HUD's nodes of a Round with this Charge on a 16:9 window.
hudOf :: Charge -> [Node]
hudOf c = (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) 12.5) round1 { charge = c, streak = 12 }).sceneOverlay

squaresAtBottom :: [Node] -> [(V2, V2, Colour)]
squaresAtBottom ns = [ (p, sz, c) | Square (Transform p _ sz) c <- ns, let V2 _ y = p, y < -12 ]

minimumOn :: Ord b => (a -> b) -> [a] -> a
minimumOn f = foldr1 (\a b -> if f a <= f b then a else b)

textsOf :: [Node] -> [(String, V2)]
textsOf ns = [ (map fst cs, p) | Text (Transform p _ _) _ _ cs <- ns ]

-- | The vertical extent of a Text node (the menu's are in a scaled Group), if it is one.
textSpan :: Float -> Node -> [(String, (Float, Float))]
textSpan s n = case n of
  Text (Transform (V2 _ y) _ _) _ h cs -> [ (map fst cs, ((y - h / 2) * s, (y + h / 2) * s)) ]
  Group (Transform _ _ (V2 k _)) ns -> concatMap (textSpan (s * k)) ns
  _ -> []

hudRows :: Test
hudRows = TestLabel "on the HUD" $ TestList
  [ "in the Break, the word next stands clear of the Streak line over the Charge, from a narrow window to a wide one" ~:
      sequence_
        [ case ([ sp | (w, sp) <- spans, w == "next" ], [ sp | (w, sp) <- spans, w == "Streak 12" ]) of
            ([(nb, _)], [(_, st)]) -> assertBool ("next over Streak at aspect " <> show asp) (nb >= st)
            _ -> assertFailure "the word next and the Streak line are both expected"
        | asp <- [0.5, 0.7, 1, 16 / 9, 2.4 :: Float]
        , let sc = buildScene defaultSettings (Frame (Viewport 800 (800 / asp) asp) 12.5) inBreak { streak = 12 }
              spans = concatMap (textSpan 1) sc.sceneOverlay ]
  , "40 squares in a row at the bottom, from the left, in four groups of ten" ~: do
      let sq = squaresAtBottom (hudOf emptyCharge)
          xs = [ x | (V2 x _, _, _) <- sq ]
          ys = nub [ y | (V2 _ y, _, _) <- sq ]
      length sq @?= 40
      length ys @?= 1
      xs @?= sort xs
      let gaps = zipWith (-) (drop 1 xs) xs
      length [ () | g <- gaps, g > realToFrac 0.7 ] @?= 3
  , "the fill is in the Level's colour, the Sticky Fill above it faded, the rest dark" ~: do
      -- fill 1.3 of 4 Levels: 13 squares; Sticky Fill 2.2: Level 3 (amber), 9 more squares faded
      let sq = squaresAtBottom (hudOf (Charge 1.3 2.2 0))
          amber = hexColour "#f2b45a"
          Colour ar ag ab _ = amber
          colours = [ c | (_, _, c) <- sq ]
      take 13 colours @?= replicate 13 amber
      take 9 (drop 13 colours) @?= replicate 9 (Colour ar ag ab 0.35)
      length (nub (drop 22 colours)) @?= 1
      assertBool "the rest is not the Level's colour" (all (/= amber) (drop 22 colours))
  , "the Level's colour: blue, green, amber, pink" ~:
      sequence_
        [ (take 1 [ c | (_, _, c) <- squaresAtBottom (hudOf (filled s)) ]) @?= [hexColour col]
        | (s, col) <- [(0.5 :: Double, "#4aa3ff" :: T.Text), (1.5, "#6fd68a"), (2.5, "#f2b45a"), (3.5, "#ff5c9d")] ]
  , "labelled \"Charge\" to the left of the bar, with the Streak above the bar and the capitals line above that" ~: do
      let hud = hudOf (filled 1)
          ts = textsOf hud
          sq = squaresAtBottom hud
          V2 barLeft barY = (\(p, _, _) -> p) (minimumOn (\(V2 x _, _, _) -> x) sq)
          caps = textsOf (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) 12.5) round1 { capsLock = True, streak = 12 }).sceneOverlay
      case (lookup "Charge" ts, lookup "Streak 12" ts, lookup "CAPS LOCK IS ON" caps) of
        (Just (V2 lx ly), Just (V2 _ sy), Just (V2 _ cy)) -> do
          assertBool "the label is left of the bar and level with it" (lx < barLeft && abs (ly - barY) < 0.01)
          assertBool "the Streak is above the bar" (sy > barY + 0.4)
          assertBool "the capitals line is above the Streak" (cy > sy + 0.5)
        _ -> assertFailure "the label, the Streak line and the capitals line are all expected"
  ]
