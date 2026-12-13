-- | The Charge (spec sections 11 and 16): its fill, drain, Sticky Fill
-- and Charge Step, when it is held still and emptied, its settings and where the
-- HUD puts its label and Streak line (the bar's look is in "HudTests").
module ChargeTests (chargeTests) where

import Renderer
import Test.HUnit hiding (Node)

import Game.Charge
import Game.Power (Power (..))
import Game.Rhythm (emptyRhythm)
import Game.Save (CometKind (Shockwave), emptySave)
import Game.Scene (buildScene)
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import ScoringTests (scoredRound)
import StateTests (testWords, tinyCfg)
import TestSupport (typeNext)
import TypingTests (enemyAt)

near :: String -> Double -> Double -> Assertion
near what want got = assertBool (what <> ": wanted " <> show want <> ", got " <> show got) (abs (want - got) < 1e-6)

-- | The rules at the defaults: a Step holds 8 letters, in every Stage.
rules1 :: ChargeRules
rules1 = chargeRules defaultSettings

-- | A drain that is the same in every Step, a hold of 5 s and a slide of 0.6
-- Steps a second, so that the slide can be followed by hand.
flat :: ChargeRules
flat = ChargeRules { crLetter = 0.25, crDrains = replicate 20 0.1, crHold = 5, crSlide = 0.6 }

-- | The drain of Step k in Steps a second: T_k / 12 letters, 8 letters a Step.
drainOf :: Int -> Double
drainOf k = (20 + 9.47 * fromIntegral (k - 1)) / 12 / 8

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

-- | The letters typed on Enemies fill the Charge by a letter each: a Step is 8 letters.
letter :: Double
letter = 1 / 8

chargeTests :: Test
chargeTests = TestLabel "charge" $ TestList [fillRows, drainRows, stickyRows, levelRows, stateRows, settingRows, hudRows]

fillRows :: Test
fillRows = TestLabel "filling and the size of a Step" $ TestList
  [ "a Step holds 8 letters: eight letters are a Step, and Step 20 starts at 152 letters" ~: do
      near "a letter" letter rules1.crLetter
      near "eight letters" 1 (chFill (iterate (chargeAdd rules1) emptyCharge !! 8))
      chargeStep emptyCharge @?= 1
      chargeStep (iterate (chargeAdd rules1) emptyCharge !! 151) @?= 19
      chargeStep (iterate (chargeAdd rules1) emptyCharge !! 152) @?= 20
  , "a Stage's pace changes nothing: the rules are the same in every Stage" ~:
      assertBool "no Stage in the rules" (chargeRules defaultSettings == chargeRules defaultSettings { stageSpeeds = replicate 18 9 })
  , "the Sticky Fill rises with the fill, and the bar stops at twenty Steps" ~: do
      let c = chargeAdd rules1 (chargeAdd rules1 emptyCharge)
      near "fill" (2 * letter) c.chFill
      near "sticky" (2 * letter) c.chSticky
      let full = iterate (chargeAdd rules1) emptyCharge !! 200
      (full.chFill, full.chSticky) @?= (20, 20)
  ]

drainRows :: Test
drainRows = TestLabel "draining by Step" $ TestList [perStep, TestList others]
  where
   perStep = TestList
    [ ("Step " <> show k <> " drains at T_k / 12 letters a second, T_k = 20 + 9.47 (k - 1) wpm") ~: do
      let c = chargeAdvance rules1 0.01 (filled (fromIntegral k - 0.5))
      near "fill after 0.01 s" (fromIntegral k - 0.5 - 0.01 * drainOf k) c.chFill
      near "letters a second" ((20 + 9.47 * fromIntegral (k - 1)) / 12) (stepDrain k)
    | k <- [1, 2, 7, 13, 19, 20 :: Int] ]
   others =
    [ "Step 1 drains at 20 / 12 and Step 20 at 200 / 12 letters a second (about)" ~: do
      near "Step 1" (20 / 12) (stepDrain 1)
      near "Step 20" (200 / 12) (stepDrain 20 + 0.07 / 12)
    , "a fill crossing into a lower Step drains at the new rate from there" ~:
      near "fill" (5 - (1 - 0.05 / drainOf 6) * drainOf 5) (chargeAdvance rules1 1 (filled 5.05)).chFill
    , "many short steps make the same as one long one" ~:
      sequence_
        [ near "fill" (chargeAdvance rules1 6 c).chFill (iterate (chargeAdvance rules1 0.1) c !! 60).chFill
        | c <- [filled 15.7, filled 6.2, Charge 12.5 13 0.4] ]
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
  , "at the defaults the hold is 1 s and the slide 3 Steps a second, easing in over 0.3 s" ~: do
      (rules1.crHold, rules1.crSlide) @?= (1, 3)
      let d = drainOf 1
          c = chargeAdvance rules1 1.1 (filled 0.9)
      near "fill" (0.9 - 1.1 * d) c.chFill
      -- 0.1 s into the slide: the ease has closed 3 x 0.1 x 0.1 / 0.6 = 0.05 beyond the drain
      near "sticky" (0.9 - 0.1 * d - 0.05) c.chSticky
      let met = chargeAdvance rules1 2 (filled 0.9)
      near "met" met.chFill met.chSticky
  , "a letter that lifts the fill to the Sticky Fill starts the hold afresh" ~: do
      let c = chargeAdvance rules1 0.1 (filled 2)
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
levelRows = TestLabel "the Charge Step" $ TestList [bySticky, TestList rest]
  where
   bySticky = TestList
    [ ("the Sticky Fill " <> show s <> " is Step " <> show l) ~: chargeStep (Charge 0 s 0) @?= l
    | (s, l) <- [(0, 1), (0.999, 1), (1, 2), (1.5, 2), (9.99, 10), (10, 11), (18.99, 19), (19, 20), (20, 20)] ]
   rest =
    [ "it is read from the Sticky Fill, not the fill" ~: chargeStep (Charge 0.2 2.5 0.5) @?= 3
    , "an empty bar is Step 1" ~: chargeStep emptyCharge @?= 1
    ]

-- | A state in the Break with a charge in it, and its enemies gone.
inBreak :: GameState
inBreak = round1 { enemies = [], stageStatus = InBreak, charge = Charge 12.5 12.7 0.4 }

stateRows :: Test
stateRows = TestLabel "in a Round" $ TestList
  [ "each correct letter typed on an Enemy fills the bar by one letter; the Sticky Fill goes with it" ~: do
      let st = keys "ca" round1
      near "fill" (2 * letter) st.charge.chFill
      near "sticky" (2 * letter) st.charge.chSticky
  , "a Typo empties the fill at once; the Sticky Fill stays and slides down by the usual rule" ~: do
      let st = keys "cax" round1
      near "typo, fill" 0 st.charge.chFill
      near "typo, sticky" (2 * letter) st.charge.chSticky
      let later = foldl' (flip tickTo) st [11, 12 .. 40]
      assertBool "the Sticky Fill slides down" (later.charge.chSticky < 2 * letter)
  , "a Typo on a Power Enemy's Word and on a Comet's empties it too" ~: do
      let power = (enemyAt 0 (6, 0) "cat") { enemyPower = Just Freeze }
          comet = (enemyAt 0 (6, 0) "cat") { enemyComet = Just (Comet Shockwave False) }
      mapM_ (\e -> near "fill" 0 (keys "cax" (step cfg testWords (Tick 10) (scoredRound cfg emptySave [e]))).charge.chFill) [power, comet]
  , "a wrong letter while Locked, Tab and a key with no Focus do not empty it" ~: do
      let st = keys "cax" round1
      (step cfg testWords Tab (round1 { charge = Charge 0.5 0.5 0 })).charge @?= Charge 0.5 0.5 0
      (keys "z" round1 { charge = Charge 0.5 0.5 0 }).charge @?= Charge 0.5 0.5 0
      (keys "x" (st { charge = Charge 0.5 0.5 0 })).charge @?= Charge 0.5 0.5 0
      near "right letter after lock" letter (keys "t" st).charge.chFill
  , "the Rhythm, Streak and Bonus still clear on a Typo" ~: do
      let st = keys "cax" round1 { streak = 7, bonus = 2 }
      (st.streak, st.bonus, st.rhythm) @?= (0, 0, emptyRhythm)
  , "a letter that starts no Word fills nothing" ~: (keys "z" round1).charge @?= emptyCharge
  , "a Kill's last letter fills it too" ~: near "three letters" (3 * letter) (keys "cat" round1).charge.chFill
  , "time drains it in a Round in play" ~: do
      let st = tickTo 10.5 (keys "ca" round1)
      near "fill" (2 * letter - 0.5 * drainOf 1) st.charge.chFill
      near "sticky held" (2 * letter) st.charge.chSticky
  , "a paused Round does not drain" ~: do
      let st = keys "ca" round1
          blurred = tickTo 12 (step cfg testWords Blur st)
      blurred.charge @?= st.charge
  , "it is held still in the second before a Break and in the Break" ~: do
      let c = Charge 12.5 12.7 0.4
          later s = tickTo 10.9 s { charge = c }
      (later round1 { stageStatus = Cleared 0 }).charge @?= c
      (later inBreak).charge @?= inBreak.charge
      assertBool "in play it does drain" ((later round1).charge /= c)
  , "typing in the menu on show fills nothing: the start page and the Break" ~: do
      let held = Charge 10 12.5 0.4
          idle = keys "pla" initialState { charge = held }
          start = step cfg testWords (Start 1 emptySave) initialState
      idle.charge @?= held
      start.charge @?= emptyCharge
      (keys "nex" inBreak).charge @?= inBreak.charge
  , "at a new Stage the bar is equally full" ~: do
      let next = typeNext cfg testWords inBreak
      next.currentStage @?= 2
      (next.charge.chFill, next.charge.chSticky) @?= (12.5, 12.7)
  , "and a letter weighs the same there: a Step is 8 letters in every Stage" ~: do
      let st = keys "c" round1 { currentStage = 2, charge = emptyCharge }
      near "a letter at Stage 2" letter st.charge.chFill
  , "every Round starts empty: Start, and leaving to the start page" ~: do
      let full = round1 { charge = Charge 15 15 0 }
      (step cfg testWords (Start 2 emptySave) full).charge @?= emptyCharge
      (foldl' (flip (step cfg testWords)) full [Escape, Key 'q', Key 'u', Key 'i', Key 't']).charge @?= emptyCharge
  ]

settingRows :: Test
settingRows = TestLabel "settings" $ TestList
  [ "a fill set from outside (the Bomb range circle): a rise lifts the Sticky Fill, a fall holds, and a fall from a met Sticky Fill holds afresh" ~: do
      chargeSet 3 (Charge 1 2 0.4) @?= Charge 3 3 0
      chargeSet 1.5 (Charge 1 2 0.4) @?= Charge 1.5 2 0.4
      chargeSet 1.5 (Charge 2 2 7) @?= Charge 1.5 2 0
      chargeSet 99 emptyCharge @?= Charge 20 20 0
  , "the rules: 20 drains of T_k / 96 Steps a second, the hold and slide from the settings" ~: do
      let r = chargeRules defaultSettings { chargeHold = 3, chargeSlide = 1.5 }
      length r.crDrains @?= 20
      near "letter" (1 / 8) r.crLetter
      near "drain 1" (20 / 96) (r.crDrains !! 0)
      near "drain 20" ((20 + 9.47 * 19) / 96) (r.crDrains !! 19)
      (r.crHold, r.crSlide) @?= (3, 1.5)
  , "the Round reads them as it goes: the hold at a Tick" ~: do
      let long = cfg { chargeHold = 100 }
          st = tickTo 10.001 (keys "c" round1)
          with s = s { liveSettings = long }
      near "held, sticky stays" st.charge.chSticky (step long testWords (Tick 20) (with st)).charge.chSticky
  ]

-- | The HUD's nodes of a Round with this Charge on a 16:9 window.
hudOf :: Charge -> [Node]
hudOf c = (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) 12.5) round1 { charge = c, streak = 12 }).sceneOverlay

-- | The middle of the strip's row on a 16:9 window.
stripRowY :: Float
stripRowY = -13 + 0.6 + 0.5

textsOf :: [Node] -> [(String, V2)]
textsOf ns = [ (map fst cs, p) | Text (Transform p _ _) _ _ cs <- ns ]

-- | The vertical extent of a Text node (the menu's are in a scaled Group), if it is one.
textSpan :: Float -> Node -> [(String, (Float, Float))]
textSpan = textSpanAt 0

textSpanAt :: Float -> Float -> Node -> [(String, (Float, Float))]
textSpanAt off s n = case n of
  Text (Transform (V2 _ y) _ _) _ h cs -> [ (map fst cs, (off + (y - h / 2) * s, off + (y + h / 2) * s)) ]
  Group (Transform (V2 _ ty) _ (V2 k _)) ns -> concatMap (textSpanAt (off + s * ty) (s * k)) ns
  _ -> []

hudRows :: Test
hudRows = TestLabel "on the HUD" $ TestList
  [ "in the Break, the word next stands clear of the Streak line over the Charge, from a narrow window to a wide one" ~:
      sequence_
        [ case ([ sp | (w, sp) <- spans, w == "[next]" ], [ sp | (w, sp) <- spans, w == "Streak 12" ]) of
            ([(nb, _)], [(_, st)]) -> assertBool ("next over Streak at aspect " <> show asp) (nb >= st)
            _ -> assertFailure "the word next and the Streak line are both expected"
        | asp <- [0.5, 0.7, 1, 16 / 9, 2.4 :: Float]
        , let sc = buildScene defaultSettings (Frame (Viewport 800 (800 / asp) asp) 12.5) inBreak { streak = 12 }
              spans = concatMap (textSpan 1) sc.sceneOverlay ]
  , "labelled \"Charge\" to the left of the strip, with the Streak above the lens and the capitals line above that" ~: do
      let hud = hudOf (filled 5)
          ts = textsOf hud
          strip = [ x | Square (Transform (V2 x y) _ _) _ <- hud, abs (y - stripRowY) < 0.01 ]
          caps = textsOf (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) 12.5) round1 { capsLock = True, streak = 12 }).sceneOverlay
      length strip @?= 20
      case (lookup "Charge" ts, lookup "Bonus 0" ts, lookup "Streak 12" ts, lookup "CAPS LOCK IS ON" caps) of
        (Just (V2 lx ly), Just (V2 _ bonusY), Just (V2 _ sy), Just (V2 _ cy)) -> do
          assertBool "the label is left of the strip and level with it" (lx < minimum strip && abs (ly - stripRowY) < 0.01)
          assertBool "the Bonus counter is on the row above the strip" (bonusY > ly + 1)
          assertBool "the Streak is above the lens" (sy > bonusY + 0.5)
          assertBool "the capitals line is above the Streak" (cy > sy + 0.5)
        _ -> assertFailure "the label, the Bonus counter, the Streak line and the capitals line are all expected"
  ]
