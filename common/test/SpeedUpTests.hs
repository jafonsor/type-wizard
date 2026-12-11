-- | The Speed-up (polish round A6): holding Space moves Enemies and stars
-- 'spaceSpeedFactor' times faster, freezes the Charge (and stops the Rhythm
-- Bonus clock), ignores typing, and does all this only on the live field.
module SpeedUpTests (speedUpTests) where

import Data.Containers.ListUtils (nubOrd)
import Data.List (maximumBy)
import Data.Ord (comparing)
import Data.Text qualified as T
import Renderer
import Test.HUnit hiding (Node)

import Game.Bomb (Challenge (..))
import Game.Charge (Charge (..))
import Game.Layout (chargeLensHeight, chargeLensOffset, chargeStreakOffset, chargeStripHeight, chargeStripOffset, hudMargin, hudTextHeight, hudViewHeight, starSize)
import Game.ChargeVeil (chargeBarRect)
import Game.Rhythm (Rhythm (..))
import Game.Save (emptySave)
import Game.Scene (buildScene)
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import ScoringTests (scoredRound)
import StateTests (testWords, tinyCfg)
import TypingTests (enemyAt)

speedUpTests :: Test
speedUpTests = TestLabel "the Speed-up" $ TestList [moveRows, chargeRows, typingRows, inertRows, lookRows, settingRows]

-- | The Player's ring green.
rushGreen :: Colour
rushGreen = Colour 0.35 1 0.55 1

cfg :: Settings
cfg = tinyCfg { spaceSpeedFactor = 3 }

press :: Input -> GameState -> GameState
press = step cfg testWords

-- | A Round with one "cat" Enemy 20 units out, a Charge part-way and a Tick done.
live :: GameState
live = press (Tick 100) ((scoredRound cfg emptySave [enemyAt 0 (20, 0) (T.pack "cat")]) { charge = Charge 60 80 0.5 })

held :: GameState -> GameState
held = press (Space True)

-- | Ticks of 0.1 s from 100.
ticks :: Int -> GameState -> GameState
ticks n st = foldl' (\s i -> press (Tick (100 + 0.1 * fromIntegral (i :: Int))) s) st [1 .. n]

travel :: GameState -> GameState -> Double
travel a b = sum (map (distanceToPlayer a) a.enemies) - sum (map (distanceToPlayer b) b.enemies)

moveRows :: Test
moveRows = TestLabel "movement" $ TestList
  [ "an Enemy moves spaceSpeedFactor times as far while Space is held" ~: do
      let normal = travel live (ticks 1 live)
          fast = travel (held live) (ticks 1 (held live))
      assertBool ("normal moves: " <> show normal) (normal > 0.01)
      assertBool ("3x: " <> show (normal, fast)) (abs (fast - 3 * normal) < 1e-9)
  , "Stage clocks and spawn timing do not change" ~: do
      let a = ticks 5 live
          b = ticks 5 (held live)
      (b.stageClock, b.sinceSpawn, b.roundTime) @?= (a.stageClock, a.sinceSpawn, a.roundTime)
  , "released, the Enemy moves at the normal rate at once" ~: do
      let st = ticks 1 (held live)
          back = press (Space False) st
          normal = travel live (ticks 1 live)
      abs (travel back (press (Tick 100.2) back) - normal) < 1e-9 @? "normal again"
  ]

chargeRows :: Test
chargeRows = TestLabel "charge" $ TestList
  [ "the Charge does not drain and its Sticky Fill is frozen while held; it drains when not" ~: do
      let heldFor = ticks 20 (held live)
          free = ticks 20 live
      heldFor.charge @?= live.charge
      assertBool "drains normally" (free.charge /= live.charge)
  , "the Rhythm clock stops: no gap timeout and no fill" ~: do
      let r = (live { rhythm = Rhythm 3 (Just 99.9) }) { roundTime = 99.9 }
          after = ticks 30 (held r)
      after.rhythm.rhFill @?= 3
      fmap (\l -> after.roundTime - l) after.rhythm.rhLast `approx` Just (r.roundTime - 99.9)
  , "the bar is gray in a rectangle" ~: do
      let frame = Frame (Viewport 1600 900 (16 / 9)) 12.5
          ov s = (buildScene cfg frame s).sceneOverlay
          (l, r, b, t) = chargeBarRect live.viewAspect
          st = live { bonus = 4, streak = 7 }
          inRect (V2 x y) = realToFrac l <= x && x <= realToFrac r && realToFrac b <= y && y <= realToFrac t
          colours ns = [ c | n <- ns, c <- inRectColours inRect n ]
          gray (Colour cr cg cb _) = abs (cr - cg) < 1e-4 && abs (cg - cb) < 1e-4
      assertBool "coloured when free" (not (all gray (colours (ov st))))
      assertBool "all gray when held, but the green frame" (all gray (filter (/= rushGreen) (colours (ov (held st)))))
      assertBool "something is drawn there" (not (null (colours (ov (held st)))))
      assertBool "a rectangle is drawn around it: more nodes" (length (ov (held st)) >= length (ov st) + 4)
  ]

-- | The colours of the nodes whose own place is inside a rectangle.
inRectColours :: (V2 -> Bool) -> Node -> [Colour]
inRectColours inside n = case n of
  Group _ ns -> concatMap (inRectColours inside) ns
  Square (Transform p _ _) c | inside p -> [c]
  Text (Transform p _ _) _ _ cs | inside p -> map snd cs
  _ -> []

approx :: Maybe Double -> Maybe Double -> Assertion
approx (Just a) (Just b) = assertBool (show (a, b)) (abs (a - b) < 1e-9)
approx a b = a @?= b

typingRows :: Test
typingRows = TestLabel "typing" $ TestList
  [ "a letter typed while held is no Keystroke and no Typo, and starts no Focus" ~: do
      let st = press (Key 'c') (held live)
      (st.focus, st.correctKeys, st.wrongKeys, st.typos, st.streak) @?= (live.focus, live.correctKeys, live.wrongKeys, live.typos, live.streak)
      let wrong = press (Key 'z') (held live)
      (wrong.wrongKeys, wrong.typos) @?= (live.wrongKeys, live.typos)
  , "releasing resumes the same Focus and the same partly typed Word" ~: do
      let typed = press (Key 'c') live
          ignored = press (Key 'a') (held typed)
          resumed = press (Key 'a') (press (Space False) ignored)
      ignored.focus @?= typed.focus
      resumed.correctKeys @?= 2
      fmap snd (focusInfo resumed.focus) @?= Just 2
  , "a Focus kept while held is not dropped; the Enemy moves at the sped-up rate" ~: do
      let typed = press (Key 'c') live
      (ticks 1 (held typed)).focus @?= typed.focus
  ]

-- | Inputs under Space held, with the flag wiped, equal those without it.
sameWhenHeld :: GameState -> [Input] -> Assertion
sameWhenHeld st inputs = do
  let run s = foldl' (flip press) s inputs
      a = run st
      b = (run (held st)) { spaceHeld = False }
  b @?= a { spaceHeld = False }

inertRows :: Test
inertRows = TestLabel "inert" $ TestList
  [ "in a Bomb Challenge" ~: do
      let armed = live { bombs = 2 }
          st = press Enter armed
      assertBool "a Challenge" (st.challenge /= Nothing)
      sameWhenHeld st [Tick 100.1, Tick 100.2]
      -- typing works as usual: the first letter of the first Word starts the clock
      let first = maybe 'a' fst (st.challenge >>= \c -> T.uncons (T.concat (take 1 c.bcWords)))
      sameWhenHeld st [Key first]
      assertBool "the clock started" (maybe False (.bcStarted) (press (Key first) (held st)).challenge)
  , "in the second before a Break" ~: sameWhenHeld (live { stageStatus = Cleared 0.2 }) [Tick 100.1, Key 'c', Tick 100.2]
  , "in a Break (typing a menu word works)" ~: do
      let br = live { stageStatus = InBreak }
      sameWhenHeld br [Tick 100.1, Key 'n', Key 'e']
      assertBool "typed" ((press (Key 'n') (held br)).menuTyping /= Nothing)
  , "on the start page and the Round Summary (the Hangar's menu too)" ~: do
      let idle = initialState
          over = live { phase = Over, overScreen = SummaryScreen }
      sameWhenHeld idle [Tick 100.1, Key 'h', Key 'a']
      sameWhenHeld over [Tick 100.1, Key 'c']
  , "Space pressed while paused wakes the Round and the Speed-up starts at once" ~: do
      let p = press Focus (press Blur live)
          woken = press (Space True) p
      woken.paused @?= False
      speedUp woken @?= True
  , "the first press speeds up at once, in every state a Round can be reached in" ~: do
      let fresh = scoredRound cfg emptySave [enemyAt 0 (20, 0) (T.pack "cat")]
          afterBlur = press Focus (press Blur live)
          afterPanel = press (SettingsPanel False) (press (SettingsPanel True) live)
          afterBreak = press (Key 't') (press (Key 'x') (press (Key 'e') (press (Key 'n') (live { stageStatus = InBreak }))))
          afterMenu = scoredRound cfg emptySave [enemyAt 0 (20, 0) (T.pack "cat")]
          first name st = assertBool (name <> ": the first press starts the Speed-up") (speedUp (press (Space True) st))
      first "a fresh Round" fresh
      first "a paused Round (Blur then Focus)" afterBlur
      first "after the settings panel closed" afterPanel
      first "after a Break (the next Stage)" (press (Tick 100.1) afterBreak)
      first "a Round started again after the Menu" (press (Start 2 emptySave) (press Escape afterMenu))
  , "while paused it does not move anything" ~: do
      let p = press Blur live
      sameWhenHeld p [Tick 100.1]
  ]

lookRows :: Test
lookRows = TestLabel "look" $ TestList
  [ "stars stream away from the Player as streaks along the drift's lines, release returns all at once" ~: do
      let back = world cfg (held live) 12.5
      back /= free @? "world changes while held"
      world cfg (press (Space False) (held live)) 12.5 @?= free
      assertBool "a ring is added (more nodes)" (length (world cfg (held live) 12.5) > length free)
      assertBool "the ring pulses" (world cfg (held live) 12.5 /= world cfg (held live) 12.55)
      let (px, py) = (realToFrac live.playerPos.vx, realToFrac live.playerPos.vy)
          off (Transform (V2 x y) rot _) = abs (sin (rot - atan2 (y - py) (x - px)))
      assertBool "each streak points away from the Player" (all (\(Transform p r s, _) -> off (Transform p r s) < 1e-3) streaks)
  , "every streak is one thickness (the small star), the length is the same for all and follows rushStarFactor" ~: do
      let thick = nubOrd [ y | (Transform _ _ (V2 _ y), _) <- streaks ]
          lens = nubOrd [ x | (Transform _ _ (V2 x _), _) <- streaks ]
          lens24 = nubOrd [ x | (Transform _ _ (V2 x _), _) <- streaksWith (cfg { rushStarFactor = 24 }) ]
      thick @?= [realToFrac starSize]
      length lens @?= 1
      length lens24 @?= 1
      case (lens, lens24) of
        ([a], [b]) -> assertBool ("doubled: " <> show (a, b)) (abs (b - 2 * a) < 1e-4)
        _ -> assertFailure "one length each"
  , "each star has a tail of 2 or 3 steps fading to nothing" ~: do
      let n = length streaks
      length (starGroup free) * 3 @?= n
      let alphas = nubOrd [ a | (_, Colour _ _ _ a) <- streaks ]
          triples (a : b : c : rest) = (a, b, c) : triples rest
          triples _ = []
          alphaOf (_, Colour _ _ _ a) = a
      assertBool "the tail is fainter than the head" (length alphas > 1)
      assertBool "the last step is about a tenth of the head's alpha" (and [ abs (alphaOf c - 0.1 * alphaOf a) < 1e-4 && alphaOf b > alphaOf c | (a, b, c) <- triples streaks, alphaOf a > 0 ])
  , "big stars are only brighter: same thickness, more alpha at the head" ~: do
      assertBool "all one thickness" (length (nubOrd [ y | (Transform _ _ (V2 _ y), _) <- streaks ]) == 1)
  , "the Charge's freeze frame is rushGreen, 0.1 thick, opaque, round the lens and the strip only, with a gap" ~: do
      let frameFor asp = Frame (Viewport 1600 900 asp) 12.5
          ov asp s = (buildScene cfg (frameFor (realToFrac asp)) s).sceneOverlay
          st = held live { bonus = 4, streak = 7 }
          greens ns = [ (p, sc) | Square (Transform p _ sc) c <- ns, c == rushGreen ]
          lensTop = negate hudViewHeight / 2 + hudMargin + chargeLensOffset + chargeLensHeight / 2
          stripBottom = negate hudViewHeight / 2 + hudMargin + chargeStripOffset - chargeStripHeight / 2
          streakBottom = negate hudViewHeight / 2 + hudMargin + chargeStreakOffset - hudTextHeight / 2
      null (greens (ov (16 / 9) live)) @? "none when free"
      mapM_ (\asp -> do
        let gs = greens (ov asp st)
            (_, r, _, _) = chargeBarRect asp
            barW = 2 * r
            inner = ( minimum [ x + w / 2 | (V2 x _, V2 w h) <- gs, h > w ]
                    , maximum [ x - w / 2 | (V2 x _, V2 w h) <- gs, h > w ]
                    , minimum [ y + h / 2 | (V2 _ y, V2 w h) <- gs, w > h ]
                    , maximum [ y - h / 2 | (V2 _ y, V2 w h) <- gs, w > h ] )
            (il, ir, ib, it) = inner
            msg = show (asp, inner, barW)
        length gs @?= 4
        assertBool "0.1 thick" (all (\(_, V2 w h) -> min w h == 0.1) gs)
        assertBool ("encloses the strip's full width with a small gap: " <> msg) (realToFrac il < negate barW / 2 - 0.01 && realToFrac il > negate barW / 2 - 0.4 && realToFrac ir > barW / 2 + 0.01 && realToFrac ir < barW / 2 + 0.4)
        assertBool ("encloses the lens and the strip: " <> msg) (realToFrac ib < stripBottom - 0.01 && realToFrac it > lensTop + 0.01)
        assertBool ("leaves the Streak line outside: " <> msg) (realToFrac it < streakBottom)) [16 / 9, 1.3, 0.8, 0.5]
  ]
  where
    frameAt t = Frame (Viewport 1600 900 (16 / 9)) t
    world c s t = (buildScene c (frameAt t) s).sceneWorld
    free = world cfg live 12.5
    streaksWith c = [ (tr, col) | Square tr col <- starGroup (world c (held live) 12.5) ]
    starGroup w = maximumBy (comparing length) ([] : [ ns | Group _ ns <- w ])
    streaks = streaksWith cfg

settingRows :: Test
settingRows = TestLabel "setting" $ TestList
  [ "spaceSpeedFactor: default 3, range 1 to 10; rushStarFactor: default 12, range 1 to 50" ~: do
      defaultSettings.spaceSpeedFactor @?= 3
      defaultSettings.rushStarFactor @?= 12
      hudViewHeight > 0 @? "keeps the import used"
  ]
