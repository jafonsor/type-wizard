-- | Extra Power Enemies at the Trader Outpost (amendment A7): four cards (medics,
-- chills, pushes, doubles) for the Powers owned and switched on, three to a Break
-- at 15, 25 and 40 Points, spawning in the next Stage on top of its 2 regular
-- ones and not carrying on.
module ExtraPowerTests (extraPowerTests) where

import Data.Set qualified as Set
import Data.Text qualified as T
import Renderer
import Test.HUnit hiding (Node)

import Game.Menu
import Game.Layout (hudViewHeight)
import Game.Outpost (Item (..))
import Data.Map.Strict qualified as Map
import Game.Power (Power (..), builtPowers)
import Game.Save (Save (..), emptySave)
import Game.Save qualified as Sv
import Game.Scene
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import StateTests (testWords, tinyCfg)

extraPowerTests :: Test
extraPowerTests = TestLabel "extra Power Enemies" $ TestList [cards, locked, prices, cap, spawning]

-- Fixtures ----------------------------------------------------------------------

cfg :: Settings
cfg = tinyCfg { startingLives = 3, powerEnemies = 2 }

press :: Input -> GameState -> GameState
press = step cfg testWords

typeWord :: String -> GameState -> GameState
typeWord cs st = foldl' (flip press) st (map Key cs)

-- | All four Powers owned and on.
allOwned :: Save
allOwned = emptySave { ownedPowers = Set.fromList builtPowers }

-- | The Break after Stage 3 at 100 s with this Save and these Points.
breakWith :: Save -> Int -> GameState
breakWith sv pts =
  (step cfg testWords (Tick 100) (step cfg testWords (Start 7 sv) initialState))
    { stageStatus = InBreak, currentStage = 3, roundPoints = pts }

spent :: GameState -> Int
spent = (.pointsSpent)

words' :: GameState -> [T.Text]
words' st = map (.itemWord) (menuItems BreakMenu st)

texts :: GameState -> [String]
texts st = go ((.sceneOverlay) (buildScene defaultSettings (Frame (Viewport 1600 900 (16 / 9)) 100) st))
  where
    go = concatMap $ \case
      Group _ ns -> go ns
      Text _ _ _ cs -> [map fst cs]
      _ -> []

extras :: [String]
extras = ["medics", "chills", "pushes", "doubles"]

-- Cards ---------------------------------------------------------------------------

cards :: Test
cards = TestLabel "cards" $ TestList
  [ "a Power that is not owned has only the locked card: nothing is bought from it" ~: do
      let st = breakWith emptySave 100
      (typeWord "medics" st).extraPowers @?= []
      spent (typeWord "medics" st) @?= 0

  , "no card for an owned Power that is switched off" ~: do
      let st = breakWith allOwned { powersOff = Set.fromList [Freeze, DoublePoints] } 100
      assertBool "medics and pushes stand" (all (`elem` words' st) ["medics", "pushes"])
      assertBool "chills and doubles do not" (not (any (`elem` words' st) ["chills", "doubles"]))
      assertBool "drawn" ("[medics]" `elem` texts st && "[pushes]" `elem` texts st)
      assertBool "not drawn" (not ("[chills]" `elem` texts st || "[doubles]" `elem` texts st))
      spent (typeWord "chills" st) @?= 0

  , "an owned Power on has a card that buys one Enemy of its kind" ~: do
      let st = typeWord "medics" (breakWith allOwned 100)
      st.extraPowers @?= [Restore]
      mapM_ (\(w, p) -> (typeWord w (breakWith allOwned 100)).extraPowers @?= [p])
        [("medics", Restore), ("chills", Freeze), ("pushes", PushBack), ("doubles", DoublePoints)]
  ]

-- Locked items (polish round A1) ------------------------------------------------

-- | Restore owned and Shockwave unlocked: Freeze and Jackpot (Comets) and chills, pushes, doubles (Powers) are locked.
partial :: Save
partial = emptySave { ownedPowers = Set.fromList [Restore], unlockedComets = Set.fromList [Sv.Shockwave] }

lockedItems :: [Item]
lockedItems = [FreezeItem, JackpotItem, ChillItem, PushItem, DoubleItem]

unlockCount :: GameState -> Int
unlockCount st = length (filter (== "Unlock in Hangar") (texts st))

locked :: Test
locked = TestLabel "locked items" $ TestList
  [ "every kind not unlocked in the Hangar is a card after the buyable ones, with the price line Unlock in Hangar" ~: do
      let st = breakWith partial 100
      outpostCards partial @?= [Hull, Ward, Drag, Loot, Repair, Bomb, ShockwaveItem, HealItem] <> lockedItems
      unlockCount st @?= 5
      assertBool "locked words drawn" (all (\w -> ('[' : w ++ "]") `elem` texts st) ["chills", "pushes", "doubles", "freeze", "jackpot"])
      unlockCount (breakWith emptySave 100) @?= 7
      unlockCount (breakWith allOwned { unlockedComets = Set.fromList [Sv.Shockwave, Sv.Freeze, Sv.Jackpot] } 100) @?= 0

  , "typing a locked word shakes it: nothing bought, no Typo, no Shot" ~: do
      let st = breakWith partial 1000
      mapM_ (\w -> do
               let st' = typeWord w st
               map (.mkWord) st'.menuShakes @?= [T.pack w]
               (spent st', st'.extraPowers, Map.null st'.cometsBought, st'.typos, null st'.menuShots) @?= (0, [], True, st.typos, True))
        ["chills", "pushes", "doubles", "freeze", "jackpot"]

  , "a click on a locked card shakes it where the ring puts it" ~: do
      let st = breakWith partial 1000
          r = cardRectIn (outpostCards partial) ChillItem
          (px, py) = placeUnit BreakMenu st.viewAspect (r.rectX, r.rectY)
          st' = press (Press (0.5 + px / (hudViewHeight * st.viewAspect)) (0.5 - py / hudViewHeight)) st
      map (.mkWord) st'.menuShakes @?= ["chills"]
      spent st' @?= 0

  , "the words on the screen start differently, and the locked medics and doubles are still reached" ~: do
      let st = breakWith emptySave 1000
          ws = words' st
      length (nubOn (T.take 2) ws) @?= length ws
      map (.mkWord) (typeWord "medics" st).menuShakes @?= ["medics"]
      map (.mkWord) (typeWord "doubles" st).menuShakes @?= ["doubles"]
      spent (typeWord "hull" st) @?= 20

  , "unlocking a kind removes its locked card at the next Outpost, and the card then sells" ~: do
      let sv1 = partial { ownedPowers = Set.fromList [Restore, Freeze], unlockedComets = Set.fromList [Sv.Shockwave, Sv.Freeze] }
      outpostCards sv1 @?= [Hull, Ward, Drag, Loot, Repair, Bomb, ShockwaveItem, FreezeItem, HealItem, ChillItem] <> [JackpotItem, PushItem, DoubleItem]
      unlockCount (breakWith sv1 100) @?= 3
      (typeWord "chills" (breakWith sv1 100)).extraPowers @?= [Freeze]

  , "an owned Power that is switched off is not locked: no card" ~: do
      let sv = partial { powersOff = Set.fromList [Restore] }
          st = breakWith sv 100
      assertBool "not typable" ("medics" `notElem` words' st)
      assertBool "not drawn" ("[medics]" `notElem` texts st)
      unlockCount st @?= 5
  ]

nubOn :: Eq b => (a -> b) -> [a] -> [a]
nubOn f = foldr (\x acc -> x : filter ((/= f x) . f) acc) []

-- Prices --------------------------------------------------------------------------

prices :: Test
prices = TestLabel "prices" $ TestList
  [ "the price steps 15, 25, 40 across kinds" ~: do
      let s0 = breakWith allOwned 1000
          s1 = typeWord "medics" s0
          s2 = typeWord "chills" s1
          s3 = typeWord "medics" s2
      map spent [s0, s1, s2, s3] @?= [0, 15, 40, 80]
      s3.extraPowers @?= [Restore, Freeze, Restore]

  , "the card shows the next price" ~: do
      assertBool "15" ("15 Points" `elem` texts (breakWith allOwned 1000))
      assertBool "25" ("25 Points" `elem` texts (typeWord "medics" (breakWith allOwned 1000)))
      assertBool "40" ("40 Points" `elem` texts (typeWord "chills" (typeWord "medics" (breakWith allOwned 1000))))

  , "a Player short of the price buys nothing and the Points stay" ~: do
      let st = typeWord "medics" (breakWith allOwned 14)
      (spent st, st.extraPowers) @?= (0, [])
  ]

-- Cap -----------------------------------------------------------------------------

cap :: Test
cap = TestLabel "cap" $ TestList
  [ "the fourth purchase is refused whatever the kind, and every card says held 3/3" ~: do
      let three = typeWord "doubles" (typeWord "chills" (typeWord "medics" (breakWith allOwned 1000)))
      spent three @?= 80
      mapM_ (\w -> do
               let st = typeWord w three
               (spent st, length st.extraPowers) @?= (80, 3)
               map (.mkWord) st.menuShakes @?= [T.pack w])
        extras
      length (filter (== "held 3/3") (texts three)) @?= 4

  , "a new Break starts again at 15" ~: do
      let three = typeWord "medics" (typeWord "medics" (typeWord "medics" (breakWith allOwned 1000)))
          next = typeWord "next" three
      next.extraPowers @?= []
  ]

-- Spawning ------------------------------------------------------------------------

spawning :: Test
spawning = TestLabel "spawning" $ TestList
  [ "bought Enemies spawn in the next Stage on top of the 2 regular ones" ~: do
      let st = typeWord "next" (typeWord "chills" (typeWord "medics" (breakWith allOwned 1000)))
          kinds = map snd st.powerPlan
      length kinds @?= 4
      assertBool "the bought ones are in it" (all (`elem` kinds) [Restore, Freeze])
      let plain = typeWord "next" (breakWith allOwned 1000)
      length plain.powerPlan @?= 2
      -- the 2 regular ones are the ones there were with nothing bought
      assertBool "regular two kept" (all (`elem` map snd st.powerPlan) (map snd plain.powerPlan))

  , "they do not carry into the Stage after" ~: do
      let st = typeWord "next" (typeWord "chills" (typeWord "medics" (breakWith allOwned 1000)))
          later = typeWord "next" st { stageStatus = InBreak, powerPlan = [] }
      length later.powerPlan @?= 2
      st.extraPowers @?= []

  , "a Power switched off after buying does not spawn" ~: do
      let b = typeWord "chills" (breakWith allOwned 1000)
          off = b { savedProgress = b.savedProgress { powersOff = Set.singleton Freeze } }
          st = typeWord "next" off
      assertBool "no Freeze in the plan" (Freeze `notElem` map snd st.powerPlan)

  , "a Round started afresh holds none" ~: do
      (step cfg testWords (Start 7 allOwned) initialState).extraPowers @?= []
  ]
