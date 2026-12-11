-- | Extra Power Enemies at the Trader Outpost (amendment A7): four cards (heals,
-- chills, pushes, doubles) for the Powers owned and switched on, three to a Break
-- at 15, 25 and 40 Points, spawning in the next Stage on top of its 2 regular
-- ones and not carrying on.
module ExtraPowerTests (extraPowerTests) where

import Data.Set qualified as Set
import Data.Text qualified as T
import Renderer
import Test.HUnit hiding (Node)

import Game.Menu
import Game.Power (Power (..), builtPowers)
import Game.Save (Save (..), emptySave)
import Game.Scene
import Game.Settings (Settings (..), defaultSettings)
import Game.State
import StateTests (testWords, tinyCfg)

extraPowerTests :: Test
extraPowerTests = TestLabel "extra Power Enemies" $ TestList [cards, prices, cap, spawning]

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
extras = ["heals", "chills", "pushes", "doubles"]

-- Cards ---------------------------------------------------------------------------

cards :: Test
cards = TestLabel "cards" $ TestList
  [ "no card for a Power that is not owned" ~: do
      let st = breakWith emptySave 100
      assertBool "no extra word" (not (any (`elem` words' st) (map T.pack extras)))
      assertBool "nothing drawn" (not (any (\w -> ('[' : w ++ "]") `elem` texts st) extras))
      spent (typeWord "heals" st) @?= 0
      (typeWord "heals" st).extraPowers @?= []

  , "no card for an owned Power that is switched off" ~: do
      let st = breakWith allOwned { powersOff = Set.fromList [Freeze, DoublePoints] } 100
      assertBool "heals and pushes stand" (all (`elem` words' st) ["heals", "pushes"])
      assertBool "chills and doubles do not" (not (any (`elem` words' st) ["chills", "doubles"]))
      assertBool "drawn" ("[heals]" `elem` texts st && "[pushes]" `elem` texts st)
      assertBool "not drawn" (not ("[chills]" `elem` texts st || "[doubles]" `elem` texts st))
      spent (typeWord "chills" st) @?= 0

  , "an owned Power on has a card that buys one Enemy of its kind" ~: do
      let st = typeWord "heals" (breakWith allOwned 100)
      st.extraPowers @?= [Restore]
      mapM_ (\(w, p) -> (typeWord w (breakWith allOwned 100)).extraPowers @?= [p])
        [("heals", Restore), ("chills", Freeze), ("pushes", PushBack), ("doubles", DoublePoints)]
  ]

-- Prices --------------------------------------------------------------------------

prices :: Test
prices = TestLabel "prices" $ TestList
  [ "the price steps 15, 25, 40 across kinds" ~: do
      let s0 = breakWith allOwned 1000
          s1 = typeWord "heals" s0
          s2 = typeWord "chills" s1
          s3 = typeWord "heals" s2
      map spent [s0, s1, s2, s3] @?= [0, 15, 40, 80]
      s3.extraPowers @?= [Restore, Freeze, Restore]

  , "the card shows the next price" ~: do
      assertBool "15" ("15 Points" `elem` texts (breakWith allOwned 1000))
      assertBool "25" ("25 Points" `elem` texts (typeWord "heals" (breakWith allOwned 1000)))
      assertBool "40" ("40 Points" `elem` texts (typeWord "chills" (typeWord "heals" (breakWith allOwned 1000))))

  , "a Player short of the price buys nothing and the Points stay" ~: do
      let st = typeWord "heals" (breakWith allOwned 14)
      (spent st, st.extraPowers) @?= (0, [])
  ]

-- Cap -----------------------------------------------------------------------------

cap :: Test
cap = TestLabel "cap" $ TestList
  [ "the fourth purchase is refused whatever the kind, and every card says held 3/3" ~: do
      let three = typeWord "doubles" (typeWord "chills" (typeWord "heals" (breakWith allOwned 1000)))
      spent three @?= 80
      mapM_ (\w -> do
               let st = typeWord w three
               (spent st, length st.extraPowers) @?= (80, 3)
               map (.mkWord) st.menuShakes @?= [T.pack w])
        extras
      length (filter (== "held 3/3") (texts three)) @?= 4

  , "a new Break starts again at 15" ~: do
      let three = typeWord "heals" (typeWord "heals" (typeWord "heals" (breakWith allOwned 1000)))
          next = typeWord "next" three
      next.extraPowers @?= []
  ]

-- Spawning ------------------------------------------------------------------------

spawning :: Test
spawning = TestLabel "spawning" $ TestList
  [ "bought Enemies spawn in the next Stage on top of the 2 regular ones" ~: do
      let st = typeWord "next" (typeWord "chills" (typeWord "heals" (breakWith allOwned 1000)))
          kinds = map snd st.powerPlan
      length kinds @?= 4
      assertBool "the bought ones are in it" (all (`elem` kinds) [Restore, Freeze])
      let plain = typeWord "next" (breakWith allOwned 1000)
      length plain.powerPlan @?= 2
      -- the 2 regular ones are the ones there were with nothing bought
      assertBool "regular two kept" (all (`elem` map snd st.powerPlan) (map snd plain.powerPlan))

  , "they do not carry into the Stage after" ~: do
      let st = typeWord "next" (typeWord "chills" (typeWord "heals" (breakWith allOwned 1000)))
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
