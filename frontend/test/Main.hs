{-# LANGUAGE CPP #-}

-- | The two builds of the page (ADR 0007), as the cabal flag @local-settings@
-- chooses them. Run in both configurations (tools/check.sh --test, and the
-- flake checks @frontend-test@ and @frontend-test-local@): the library and
-- this suite get the flag together, so each expectation below is the one of
-- the build under test. What both builds do with storage is pure and tested for
-- both in common ("Game.Build"); this checks that the page is wired to the
-- right one and has the right pages. What the wasm holds is not checked.
module Main (main) where

import Data.Maybe (maybeToList)
import System.Exit (exitFailure)
import Test.HUnit

import GameCoreTests qualified
import Game.Save (SoundFeedback (..))
import Frontend.Audio (Code (..), codeNumber, feedbackCode, soundCode)
import Game.Sound qualified as S
import Frontend.Page (Page (Game), hasSettingsPage, pages)
import Frontend.Storage (thisBuild)
import Game.Build

#if defined(LOCAL_SETTINGS)
expected :: Build
expected = Local
#else
expected :: Build
expected = Deployed
#endif

other :: Build
other = if expected == Local then Deployed else Local

main :: IO ()
main = do
  c <- runTestTT $ TestList
    [ GameCoreTests.tests
    , "the sound codes are distinct and contiguous from 0" ~:
        map codeNumber [minBound .. maxBound :: Code] @?= [0 .. fromEnum (maxBound :: Code)]
    , "each sound the step reports has its code; a Mini-boss's or Boss's kill rings like an armour hit" ~:
        map soundCode [minBound .. maxBound :: S.SoundKind]
          @?= [ShotFired, ImpactOrdinary, ImpactArmour, ImpactArmour, ImpactComet, ImpactBolt, ImpactPower, EnemyExplosion, PointsCollected, BoltCollected, ChargeStepUp, Typo, BonusLost, PlayerHit, LifeRestored, CometShockwave, CometFreeze, CometJackpot, PowerPicked, UpgradeBought, CannotBuy, MenuConfirmed, BombFired, BombFuseTick, BombExplosion, BossSpawn, StageCleared, BreakStart, RoundWon, RoundLost, SpeedUpEngage]
    , "the Settings menu's master-on chime has its own code, not a code the mix drops first" ~:
        assertBool "shares the Bolt collected code" (feedbackCode MasterChime `notElem` [BoltCollected, PointsCollected])
    , "the page is the build the flag chooses" ~: thisBuild @?= expected
    , "only the local build offers the word settings" ~: hasSettingsPage @?= (expected == Local)
    , "only the local build has a second page (Settings)" ~:
        length pages @?= (if expected == Local then 2 else 1)
    , "every build has the Game page" ~: assertBool "no Game page" (Game `elem` pages)
    , "the build stores settings only if it is the local one" ~:
        (settingsKey thisBuild /= Nothing) @?= (expected == Local)
    , "the build keeps its progress under its own key" ~:
        saveKey thisBuild @?= (if expected == Local then "typewizard.local.save" else "typewizard.save")
    , "the two builds share no storage key" ~:
        assertBool "shared key"
          (null [k | k <- keys thisBuild, k `elem` keys other])
    ]
  if errors c + failures c == 0 then pure () else exitFailure
  where
    keys b = maybeToList (settingsKey b) <> [saveKey b]
