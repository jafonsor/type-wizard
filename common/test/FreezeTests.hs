-- | The Freeze and Push back Powers (spec sections 4, 12, 15, 16 and 17): which Enemies a Kill reaches, what freezing and pushing do to them, the
-- reach circles and the snowflake timer.
module FreezeTests (freezeTests) where

import Data.List (nub)
import Data.Text (Text)
import Data.Text qualified as T
import Renderer
import Test.HUnit hiding (Node)

import BoltTests (cfg, quiet, type')
import Game.Charge (Charge (..))
import Game.Power (Power (..), reachAt, reachLongest)
import Game.Reach (Reach (..), emptyReach, reachAdvance)
import Game.Save (emptySave)
import Game.Scene (buildScene)
import Game.Settings (Field (..), Group (Powers), Settings (..), defaultSettings, fieldBounds, fields, renderDefaultsFile)
import Game.Settings qualified as S
import Game.State
import ScoringTests (scoredRound)
import StateTests (testWords)
import TestSupport (typeNext)
import TypingTests (enemyAt)

-- | The ice blue of a frozen Enemy's hexagon, the Freeze Power's colour.
iceColour :: Colour
iceColour = Colour (0x7f / 255) (0xd4 / 255) 1 1

freezeTests :: Test
freezeTests = TestLabel "freeze and push back" $ TestList [freezeRows, pushRows, bossRows, laterRows, reachRows, timerRows, settingRows]

-- | A Round on 'quiet' (nothing spawns), with a longer longest Tick, holding these Enemies.
hold :: Settings
hold = quiet { maxTickDt = 60, startingLives = 3, gracePeriod = 2 }

held :: [Enemy] -> GameState
held = scoredRound hold emptySave

-- | The charge a Kill finds, at a Step l in the middle of it.
levelled :: Int -> Charge
levelled l = Charge f f 0 where f = fromIntegral (l - 1) + 0.25

-- | A Power Enemy "cat" on the Player's right at a distance, and ordinary Enemies "dog", "dig", ... after it.
powerAt :: Power -> Double -> Enemy
powerAt p d = (enemyAt 0 (d, 0) "cat") { enemyPower = Just p }

others :: [Double] -> [Enemy]
others ds = [ enemyAt i (d, 0) w | (i, d, w) <- zip3 [1 ..] ds ["dog", "dig", "dug", "dag", "dgg", "dhh"] ]

-- | Kill the Power Enemy "cat" at Charge Step l with these other Enemies at these distances.
killedAt :: Settings -> Int -> Power -> [Double] -> GameState
killedAt c l p ds = type' c "cat" ((scoredRound c emptySave (powerAt p 6 : others ds)) { charge = levelled l })

frozenIds :: GameState -> [Int]
frozenIds st = [ e.enemyId | e <- st.enemies, isFrozen e ]

pushedIds :: GameState -> [Int]
pushedIds st = [ e.enemyId | e <- st.enemies, e.enemyPush /= Nothing ]

-- | Enemies at, just inside and just outside a Step's reach.
around :: Int -> [Double]
around l = [ r - 0.01, r, r + 0.01 ] where r = reachAt defaultSettings l

freezeRows :: Test
freezeRows = TestLabel "Freeze" $ TestList
  [ "every Enemy whose centre is within the Step's reach is frozen: radius 4 at Step 1 to 12.5 at Step 20, the edge counting" ~:
      sequence_ [ frozenIds (killedAt hold l Freeze (around l)) @?= [1, 2] | l <- [1, 7, 14, 20] ]

  , "the reach is that of the Step read at the Kill, its last letter included" ~: do
      let st0 = (scoredRound hold emptySave (powerAt Freeze 6 : others [3, 4.2])) { charge = Charge 0.9 0.9 0 }
      frozenIds (type' hold "cat" st0) @?= [1, 2]
      let lower = st0 { charge = Charge 0.2 0.2 0 }
      frozenIds (type' hold "cat" lower) @?= [1]

  , "an Enemy frozen is frozen for 4 s, and the Power Enemy itself is gone" ~: do
      let st = killedAt hold 1 Freeze [3]
      map (.enemyFrozen) st.enemies @?= [4]
      map (.enemyFrozen) (killedAt hold { freezeSeconds = 9 } 1 Freeze [3]).enemies @?= [9]

  , "Enemies outside the reach are not frozen" ~: do
      let st = killedAt hold 1 Freeze [3, 30]
      map (.enemyFrozen) st.enemies @?= [4, 0]

  , "gaining it again adds time, it does not get stronger" ~: do
      let c = hold
          st0 = (scoredRound c emptySave [powerAt Freeze 6, (enemyAt 1 (7, 0) "cat") { enemyPower = Just Freeze }, enemyAt 2 (3, 0) "dog"])
          st = type' c "cat" (type' c "cat" st0)
      map (.enemyFrozen) st.enemies @?= [8]

  , "a frozen Enemy does not move for its time, then moves again; another outside the reach moves all along" ~: do
      let st0 = killedAt hold { stageSpeeds = replicate 18 1 } 1 Freeze [3, 30]
          at t s = step hold testWords (Tick t) s
          s100 = at 100 st0
          s103 = at 103 s100
          s105 = at 105 s103
          s107 = at 107 s105
          xs s = map (.enemyPos.vx) s.enemies
      take 2 (xs s103) @?= [3, 30 - 3]
      -- frozen to 104: moved at 107 only after the thaw
      xs s105 !! 0 @?= 3
      assertBool "moves again" (xs s107 !! 0 < 3)
      take 2 (map (.enemyFrozen) s105.enemies) @?= [0, 0]

  , "a frozen Enemy cannot Hit, even touching when the Grace Period ends; it Hits once thawed" ~: do
      let st0 = killedAt hold 1 Freeze [0.5]
          at t = step hold testWords (Tick t)
          s1 = at 100 st0
          s2 = at 102 s1
          s3 = at 103.5 s2
          s4 = at 105 s3
      (s1.lives, s2.lives, s3.lives) @?= (3, 3, 3)
      s4.lives @?= 2

  , "an Enemy outside the reach still Hits" ~: do
      let c = hold { reachStep1 = 0 }
      (step c testWords (Tick 100) (killedAt c 1 Freeze [0.5])).lives @?= 2

  , "a frozen Enemy is drawn with an ice-blue hexagon round it, an ordinary one without" ~: do
      let world st = squares (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) 20) st).sceneWorld
          ice st = [ () | (_, _, _, _, c) <- world st, c == iceColour ]
          frozen = killedAt hold 1 Freeze [3]
          plain = held [enemyAt 1 (3, 0) "dog"]
      assertBool "a hexagon" (length (ice frozen) > 20)
      length (ice plain) @?= 0
      -- the hexagon is round the Enemy
      let near = [ (x, y) | (x, y, _, _, c) <- world frozen, c == iceColour ]
      assertBool "round its centre" (all (\(x, y) -> let dx = x - 3; dy = y in sqrt (dx * dx + dy * dy) > 0.9 && sqrt (dx * dx + dy * dy) < 1.3) near)
  ]

pushRows :: Test
pushRows = TestLabel "Push back" $ TestList
  [ "every Enemy within the Step's reach slides: radius 4 at Step 1 to 12.5 at Step 20" ~:
      sequence_ [ pushedIds (killedAt hold l PushBack (around l)) @?= [1, 2] | l <- [1, 7, 14, 20] ]

  , "it slides 6 units away from the Player over 0.3 s, easing out" ~: do
      let c = hold { stageSpeeds = replicate 18 0 }
          st0 = step c testWords (Tick 100) (held [enemyAt 5 (5, 0) "dog"])
          st = type' c "cat" st0 { enemies = powerAt PushBack 6 : st0.enemies, charge = levelled 8 }
          x s = sum (map (.enemyPos.vx) s.enemies)
          s1 = step c testWords (Tick 100.15) st
          s2 = step c testWords (Tick 100.3) s1
          s3 = step c testWords (Tick 101) s2
      x st @?= 5
      assertBool "part of the way at 0.15 s" (x s1 > 5 && x s1 < 11)
      assertBool "ease-out: three quarters at half time" (abs (x s1 - (5 + 6 * 0.75)) < 1e-9)
      x s2 @?= 11
      x s3 @?= 11
      pushedIds s3 @?= []

  , "the Enemy is pushed along the line from the Player, whichever side" ~: do
      let e = (enemyAt 1 (0, -4) "dog")
          st = type' hold "cat" ((scoredRound hold emptySave [powerAt PushBack 6, e]) { charge = levelled 1 })
          s = step hold testWords (Tick 101) (step hold testWords (Tick 100) st)
      map (.enemyPos) s.enemies @?= [Vec2 0 (-10)]

  , "off screen if that takes it there; it is not removed" ~: do
      let st = type' hold "cat" ((scoredRound hold emptySave [powerAt PushBack 6, enemyAt 1 (12, 0) "dog"]) { charge = levelled 20 })
          s = step hold testWords (Tick 101) (step hold testWords (Tick 100) st)
      map (.enemyPos.vx) s.enemies @?= [18]
      assertBool "past the view's half height" (18 > hold.worldHeight / 2)

  , "the distance is the setting's" ~: do
      let st = killedAt hold { pushDistance = 2 } 1 PushBack [3]
          s = step hold testWords (Tick 101) (step hold testWords (Tick 100) st)
      map (.enemyPos.vx) s.enemies @?= [5]

  , "a pushed Enemy cannot Hit while it slides" ~: do
      let st = killedAt hold 1 PushBack [0.5]
          s = step hold testWords (Tick 100.1) (step hold testWords (Tick 100) st)
      (s.lives, map isSliding s.enemies) @?= (3, [True])

  , "the Player's Focus is not touched: the Kill drops it as ever, and no Enemy of the push is Focused" ~: do
      let st = killedAt hold 1 PushBack [3]
      st.focus @?= NoFocus
      map (.enemyWord) st.enemies @?= ["dog"]
  ]

-- | A Mini-boss "xyz" at a distance.
mini :: Int -> Double -> Enemy
mini i d = (enemyAt i (d, 0) "xyz")
  { enemyMini = Just Mini { mbLater = ["uvw"], mbToShow = [], mbDone = 0, mbTotal = 2, mbSpeed = 1, mbSlide = Nothing, mbBoss = False } }

bossRows :: Test
bossRows = TestLabel "Mini-bosses and Bosses" $ TestList
  [ "a Mini-boss within reach is frozen and a Boss is pushed" ~: do
      frozenIds (killedAt hold 2 Freeze []) @?= []
      let st0 = (scoredRound hold emptySave [powerAt Freeze 6, mini 1 3]) { charge = levelled 1 }
      frozenIds (type' hold "cat" st0) @?= [1]
      let boss = (mini 1 3) { enemyMini = fmap (\m -> m { mbBoss = True }) (mini 1 3).enemyMini }
          st1 = type' hold "cat" ((scoredRound hold emptySave [powerAt PushBack 6, boss]) { charge = levelled 1 })
      pushedIds st1 @?= [1]

  , "a Mini-boss's own Hit slide gives way to the push, and it is not left half way" ~: do
      let slid = (mini 1 3) { enemyMini = fmap (\m -> m { mbSlide = Just (Slide 0 3 9) }) (mini 1 3).enemyMini }
          st = type' hold "cat" ((scoredRound hold emptySave [powerAt PushBack 6, slid]) { charge = levelled 1 })
          s = step hold testWords (Tick 101) (step hold testWords (Tick 100) st)
      map (.enemyPos.vx) s.enemies @?= [9]
      map isSliding s.enemies @?= [False]
  ]

laterRows :: Test
laterRows = TestLabel "later arrivals and the Break" $ TestList
  [ "an Enemy that arrives after the Kill is neither frozen nor pushed" ~: do
      let c = cfg { maxTickDt = 60 }
          kill = type' c "cat" ((scoredRound c emptySave [powerAt Freeze 6]) { charge = levelled 4, spawnWait = 0, sinceSpawn = 0 })
          late = step c testWords (Tick 101) (step c testWords (Tick 100) kill) { sinceSpawn = 99 }
      assertBool "an Enemy came" (not (null late.enemies))
      map (.enemyFrozen) late.enemies @?= map (const 0) late.enemies
      map (.enemyPush) late.enemies @?= map (const Nothing) late.enemies

  , "what is frozen ends at the Break: the field is cleared, the reach is put out and the next Stage's Enemies are not frozen" ~: do
      let st0 = (held [powerAt Freeze 6]) { stageClock = 1000, bossSpawned = True, charge = levelled 1, reachCircles = Reach 1 [0, 1, 0, 0] PushBack }
          killed = type' hold "cat" st0
          clear = step hold testWords (Tick 100) killed
          opened = step hold testWords (Tick 102) (step hold testWords (Tick 100.5) clear)
      assertBool "the circles were still showing before it" (clear.reachCircles.rcShown > 0)
      opened.stageStatus @?= InBreak
      (opened.enemies, opened.reachCircles) @?= ([], emptyReach)
      let next = typeNext hold testWords opened
      map isFrozen next.enemies @?= map (const False) next.enemies
  ]

squares :: [Node] -> [(Float, Float, Float, Float, Colour)]
squares = concatMap go
  where
    go n = case n of
      Group (Transform (V2 gx gy) _ _) ns -> [ (x + gx, y + gy, w, h, c) | (x, y, w, h, c) <- concatMap go ns ]
      Square (Transform (V2 x y) _ (V2 w h)) c -> [(x, y, w, h, c)]
      _ -> []

-- | A state whose reach has run to its goal: these Power Enemies alive.
withReach :: [Enemy] -> Int -> GameState
withReach es level = foldl' (\acc t -> step still testWords (Tick t) acc) s0 [100, 100.5 .. 110]
  where
    s0 = (scoredRound still emptySave es) { charge = levelled (5 * level - 2) }

-- | Enemies that stand still and a Sticky Fill that holds.
still :: Settings
still = hold { stageSpeeds = replicate 18 0, chargeHold = 100 }

reachRows :: Test
reachRows = TestLabel "reach circles" $ TestList
  [ "they show while a Freeze or Push back Power Enemy lives with its Power, and not for the others" ~: do
      let shown es = (withReach es 2).reachCircles.rcShown
      shown [powerAt Freeze 20] @?= 1
      shown [powerAt PushBack 20] @?= 1
      shown [powerAt Restore 20] @?= 0
      shown [powerAt DoublePoints 20] @?= 0
      shown [enemyAt 0 (20, 0) "cat"] @?= 0
      -- a Typo removes the Power and with it the circles
      let typo = step still testWords (Tick 120) (type' still "cx" (withReach [powerAt Freeze 20] 2))
      assertBool "going out" (typo.reachCircles.rcShown < 1)

  , "they fade in quickly and out slowly, and the Level's own cross-fades" ~: do
      let r0 = emptyReach
          up = reachAdvance 0.1 (Just Freeze) 2 r0
          down = reachAdvance 0.1 Nothing 2 (reachAdvance 1 (Just Freeze) 2 r0)
      assertBool "in within 0.15 s" ((reachAdvance 0.15 (Just Freeze) 2 r0).rcShown == 1)
      assertBool "out is slower" (down.rcShown > 0.8 && down.rcShown < 1)
      (up.rcLevels !! 1 > 0, up.rcLevels !! 0) @?= (True, 0)
      let to3 = reachAdvance 0.1 (Just Freeze) 3 (reachAdvance 1 (Just Freeze) 2 r0)
      assertBool "Level 3 comes in as 2 goes out, 2 slower" (to3.rcLevels !! 2 > 0 && to3.rcLevels !! 1 < 1 && to3.rcLevels !! 1 > 0.8)
      assertBool "the others stay out" (to3.rcLevels !! 0 == 0 && to3.rcLevels !! 3 == 0)

  , "with both kinds alive they take the colour of the nearer one's Power" ~: do
      (withReach [powerAt Freeze 12, (powerAt PushBack 20) { enemyId = 1, enemyWord = "dog" }] 2).reachCircles.rcPower @?= Freeze
      (withReach [powerAt Freeze 20, (powerAt PushBack 12) { enemyId = 1, enemyWord = "dog" }] 2).reachCircles.rcPower @?= PushBack

  , "all four reaches are rings round the Player, the current Level's bright and its area tinted" ~: do
      let st = withReach [powerAt Freeze 20] 3
          world = squares (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) 20) st).sceneWorld
          Colour pr pg pb _ = iceColour
          mine = [ (x, y, w, h, a) | (x, y, w, h, Colour r g b a) <- world, (r, g, b) == (pr, pg, pb), w > 0 ]
          rings = [ (sqrt (x * x + y * y), a) | (x, y, w, _, a) <- mine, w < 0.2, sqrt (x * x + y * y) > 3 ]
          radius l = realToFrac (reachAt defaultSettings (5 * l)) :: Float
          alphaOf l = [ a | (d, a) <- rings, abs (d - radius l) < 0.01 ]
      assertBool "every Level has a ring" (all (not . null . alphaOf) [1 .. 4])
      assertBool "the current Level's is brighter than the faint others" (minimum (alphaOf 3) > maximum (alphaOf 1) && minimum (alphaOf 3) > maximum (alphaOf 4))
      assertBool "the others are faint" (maximum (alphaOf 2) < 0.3)
      let tint = [ () | (_, _, w, _, _) <- mine, w > 1 ]
      assertBool "an area, wide strips" (length tint > 10)
      assertBool "no tint out to Level 4's reach" (maximum [ w | (_, _, w, _, _) <- mine ] <= 2 * radius 3 + 0.01)

  , "no circles without such a Power Enemy, and not in a Break" ~: do
      let bare = squares (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) 20) (withReach [enemyAt 0 (20, 0) "cat"] 3)).sceneWorld
          with = squares (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) 20) (withReach [powerAt Freeze 20] 3)).sceneWorld
      assertBool "more with" (length with > length bare + 100)
      let brk = (withReach [powerAt Freeze 20] 3) { stageStatus = InBreak }
          world st = squares (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) 20) st).sceneWorld
      world brk @?= world brk { reachCircles = emptyReach }
      assertBool "shown with it" (length (world (brk { stageStatus = Fighting })) > length (world brk) + 100)
  ]

timerRows :: Test
timerRows = TestLabel "snowflake timer" $ TestList
  [ "a snowflake and a bar show the longest freeze left, only while an Enemy is frozen, at the bottom right" ~: do
      let ov asp es = squares (buildScene defaultSettings (Frame (Viewport 1600 900 asp) 20) ((held []) { enemies = es })).sceneOverlay
          frozenE i left = (enemyAt i (9, 0) "dog") { enemyFrozen = left }
          added asp es = filter (`notElem` ov asp []) (ov asp es)
          bar asp es = [ w | (_, _, w, 0.25, _) <- added asp es ]
      added (16 / 9) [] @?= []
      added (16 / 9) [enemyAt 1 (9, 0) "dog"] @?= []
      assertBool "icon and bar" (length (added (16 / 9) [frozenE 1 3]) > 10)
      assertBool "bottom right" (all (\(x, y, _, _, _) -> x > 0 && y < 0) (added (16 / 9) [frozenE 1 3]))
      let full = maximum (0 : bar (16 / 9) [frozenE 1 100])
      assertBool "a bar" (full > 1)
      -- the fill is the longest left over the longer of the Power's freeze time and the
      -- longest a Freeze Comet's can be (6 s with all its ranks)
      bar (16 / 9) [frozenE 1 2, frozenE 2 1] @?= [full, full / 3]
      bar (16 / 9) [frozenE 1 100] @?= [full, full]

  , "the snowflake is one of the ice-blue row; double Points keeps the row below it and neither overlaps the other, the Charge or the edge" ~: do
      sequence_
        [ do let ov st = squares (buildScene defaultSettings (Frame (Viewport 1600 900 asp) 20) st).sceneOverlay
                 base = ov (held [])
                 dbl = (held []) { doubleLeft = 12 }
                 frz = (held []) { enemies = [(enemyAt 1 (9, 0) "dog") { enemyFrozen = 4 }], streak = 123 }
                 both = frz { doubleLeft = 12 }
                 rowOf st = [ s | s <- ov st, s `notElem` base ]
                 box (x, y, w, h, _) = (x - w / 2, x + w / 2, y - h / 2, y + h / 2)
                 overlap a b = let (a0, a1, a2, a3) = box a; (b0, b1, b2, b3) = box b in a0 < b1 && b0 < a1 && a2 < b3 && b2 < a3
                 dRow = [ s | s <- ov dbl, s `notElem` base ]
                 fAll = rowOf both
                 fRow = [ s | s <- fAll, s `notElem` dRow ]
                 text = fromIntegral (length ("Streak " <> show frz.streak)) * 0.5 / 2
             assertBool ("both rows show at " <> show asp) (not (null dRow) && not (null fRow))
             assertBool "rows do not overlap each other" (not (or [ overlap a b | a <- dRow, b <- fRow ]))
             assertBool "the snowflake row is above the ×2 row" (minimum [ y | (_, y, _, _, _) <- fRow ] > minimum [ y | (_, y, _, _, _) <- dRow ])
             assertBool ("clear of the Charge at " <> show asp) (not (or [ overlap a b | a <- fRow <> dRow, b <- base, let (_, y, _, _, _) = b, y < -11.9 ]))
             assertBool "inside the window" (maximum [ x + w / 2 | (x, _, w, _, _) <- fAll ] <= 13 * asp)
             assertBool ("clear of the Streak line at " <> show asp) (minimum [ x - w / 2 | (x, _, w, _, _) <- fRow ] >= text)
        | asp <- [16 / 9, 1, 0.6, 0.45] ]
  ]

fieldOf :: Text -> Field
fieldOf key = case [ x | x <- fields, x.fieldKey == key ] of
  f : _ -> f
  [] -> error ("no field " <> T.unpack key)

settingRows :: Test
settingRows = TestLabel "settings" $ TestList
  [ "the reaches are 4 at Step 1 and 12.5 at Step 20 in 20 even steps, freeze 4 s and push back 6 by default, in the Powers group, ranged, and in the defaults file" ~: do
      let keys = ["reachStep1", "reachStep20", "freezeSeconds", "pushDistance"]
      map ((.fieldGroup) . fieldOf) keys @?= replicate 4 Powers
      [ n.numDefault | k <- keys, S.Num n <- [(fieldOf k).fieldSpec] ] @?= [4, 12.5, 4, 6]
      [ fieldBounds n defaultSettings | k <- keys, S.Num n <- [(fieldOf k).fieldSpec] ] @?= replicate 2 (0, 100) <> [(0, 600), (0, 1000)]
      map (reachAt defaultSettings) [0, 1, 20, 21] @?= [4, 4, 12.5, 12.5]
      assertBool "even steps" (abs (reachAt defaultSettings 2 - 4 - 8.5 / 19) < 1e-9 && abs (reachAt defaultSettings 11 - 4 - 8.5 * 10 / 19) < 1e-9)
      reachLongest defaultSettings @?= 12.5
      sequence_ [ assertBool "in the file" (k `T.isInfixOf` renderDefaultsFile defaultSettings) | k <- keys ]
      length (nub (map (.fieldDescription) (map fieldOf keys))) @?= 4

  , "they are read at the Kill: a reach, the freeze time and the distance of the settings then" ~: do
      let c = hold { reachStep1 = 20, freezeSeconds = 7, pushDistance = 3 }
      frozenIds (killedAt c 1 Freeze [15]) @?= [1]
      map (.enemyFrozen) (killedAt c 1 Freeze [15]).enemies @?= [7]
      frozenIds (killedAt hold 1 Freeze [15]) @?= []
      pushedIds (killedAt c 1 PushBack [15]) @?= [1]
  ]
