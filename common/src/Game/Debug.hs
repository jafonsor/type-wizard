-- | A JSON summary of the state for the browser check
-- (@window.TypeWizardGame.state()@, dev only: it is written only when the
-- page URL has @?hook@). Not used by the game.
module Game.Debug
  ( stateSummary
  , stateSummaryText
  ) where

import Data.Aeson (Value (Null), encode, object, (.=))
import Data.Aeson.Key qualified as Key
import Data.ByteString.Lazy qualified as LBS
import Data.IntMap.Strict qualified as IntMap
import Data.Map.Strict qualified as Map
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Text.Encoding (decodeUtf8)

import Game.Bomb (Blast (..), Challenge (..), blastRadius, challengeSpeed)
import Game.Charge (Charge (..), chargeLevel)
import Game.Comet (Burst (..))
import Game.Menu (MenuTyping (..))
import Game.Reach (Reach (..))
import Game.Save (Owned (..), Save (..), upgradeKey)
import Game.State

stateSummary :: GameState -> Value
stateSummary st = object
  [ "phase" .= show st.phase
  , "staged" .= st.stagedWith
  , "stage" .= st.currentStage
  , "spawned" .= object [ Key.fromString (show t) .= n | (t, n) <- IntMap.toList st.spawnCounts ]
  , "totalSpawned" .= totalSpawned st
  , "extrasSpawned" .= object [ Key.fromString (show t) .= n | (t, n) <- IntMap.toList st.extrasSpawned ]
  , "extrasPlanned" .= length st.extraPlan
  , "enemyCount" .= length st.enemies
  , "aspect" .= st.viewAspect
  , "player" .= object ["x" .= st.playerPos.vx, "y" .= st.playerPos.vy]
  , "focus" .= case focusInfo st.focus of
      Nothing -> Null
      Just (i, k) -> object ["enemy" .= i, "k" .= k]
  , "locked" .= case st.focus of { Locked {} -> True; _ -> False }
  , "correct" .= st.correctKeys
  , "wrong" .= st.wrongKeys
  , "typos" .= st.typos
  , "kills" .= st.kills
  , "streak" .= st.streak
  , "bonus" .= streakBonus st
  , "roundPoints" .= st.roundPoints
  , "longestStreak" .= st.longestStreak
  , "meter" .= meterFill st
  , "groupCompletedAt" .= st.groupCompletedAt
  , "accuracy" .= accuracy st
  , "wpm" .= wpm st
  , "lives" .= st.lives
  , "maxLives" .= st.maxLives
  , "pointsSpent" .= st.pointsSpent
  , "lifeRanks" .= st.lifeRanks
  , "restores" .= st.restores
  , "graceRanks" .= st.graceRanks
  , "hangarRanks" .= object [ Key.fromText (upgradeKey u) .= n | (u, n) <- Map.toList st.hangarRanks ]
  , "savedBolts" .= st.savedProgress.bolts
  , "savedHangar" .= object [ Key.fromText (upgradeKey u) .= object ["rank" .= o.rank, "on" .= o.switchedOn] | (u, o) <- Map.toList st.savedProgress.hangar ]
  , "hangarOpen" .= (st.hangarFrom /= Nothing)
  , "hangarSeq" .= st.hangarSeq
  , "slowRanks" .= st.slowRanks
  , "pointsRanks" .= st.pointsRanks
  , "pointsRemainder" .= (fromRational st.pointsRemainder :: Double)
  , "roundBolts" .= st.roundBolts
  , "boltsRemainder" .= (fromRational st.boltsRemainder :: Double)
  , "boltsAtStart" .= st.boltsAtStart
  , "boltPlan" .= st.boltPlan
  , "powerPlan" .= [ object ["at" .= t, "power" .= show p] | (t, p) <- st.powerPlan ]
  , "cometPlan" .= [ object ["at" .= t, "kind" .= show k] | (t, k) <- st.cometPlan ]
  , "cometsBought" .= [ object ["kind" .= show k, "ranks" .= n] | (k, n) <- Map.toList st.cometsBought ]
  , "bursts" .= [ object ["start" .= b.buStart, "x" .= b.buCentre.vx, "y" .= b.buCentre.vy, "radius" .= b.buRadius, "kind" .= show b.buKind] | b <- st.bursts ]
  , "bombs" .= st.bombs
  , "bombsBought" .= st.bombsBought
  , "bombTime" .= st.bombTime
  , "challenge" .= fmap (\c -> object
      [ "words" .= c.bcWords, "done" .= c.bcDone, "typed" .= c.bcTyped, "chars" .= c.bcChars
      , "started" .= c.bcStarted, "elapsed" .= c.bcElapsed, "speed" .= challengeSpeed c
      , "radius" .= blastRadius st.liveSettings st.currentStage (challengeSpeed c) ]) st.challenge
  , "blast" .= fmap (\b -> object ["start" .= b.blStart, "radius" .= b.blRadius]) st.blast
  , "doubleLeft" .= st.doubleLeft
  , "reach" .= object [ "shown" .= st.reachCircles.rcShown, "levels" .= st.reachCircles.rcLevels, "power" .= show st.reachCircles.rcPower ]
  , "charge" .= object [ "fill" .= st.charge.chFill, "sticky" .= st.charge.chSticky, "below" .= st.charge.chBelow, "level" .= chargeLevel st.charge ]
  , "graceActive" .= graceActive st
  , "graceRemaining" .= graceRemaining st
  , "paused" .= st.paused
  , "panelOpen" .= st.panelOpen
  , "stageClock" .= st.stageClock
  , "sinceSpawn" .= st.sinceSpawn
  , "spawnWait" .= st.spawnWait
  , "windowFocused" .= st.windowFocused
  , "roundTime" .= st.roundTime
  , "lastTime" .= st.lastTime
  , "killAnims" .= length st.killAnims
  , "shots" .= maybe 0 (\t -> activeShots t st) st.lastTime
  , "plusSigns" .= maybe 0 (\t -> activePlusSigns t st) st.lastTime
  , "nuts" .= maybe 0 (\t -> activeNuts t st) st.lastTime
  , "anims" .=
      [ object
          [ "start" .= k.kaStart, "from" .= vec k.kaFrom, "to" .= vec k.kaTo, "streak" .= k.kaStreak
          , "points" .= k.kaPoints, "bolt" .= k.kaBolt, "signs" .= length k.kaSigns, "end" .= killAnimEnd k ]
      | k <- st.killAnims ]
  , "hitAt" .= st.hitAt
  , "menu" .= object
      [ "word" .= fmap (.mtWord) st.menuTyping, "typed" .= fmap (.mtTyped) st.menuTyping
      , "locked" .= maybe False (.mtLocked) st.menuTyping, "armed" .= st.resetArmed
      , "request" .= fmap show st.menuRequest, "seq" .= st.menuSeq ]
  , "capsLock" .= st.capsLock
  , "capsHintAt" .= st.capsHintAt
  , "feedback" .= feedbackSummary st
  , "camera" .= object
      [ "start" .= st.camera.caStart, "from" .= vec st.camera.caFrom
      , "target" .= vec st.camera.caTarget, "tau" .= st.camera.caTau
      , "centre" .= vec (cameraNow st) ]
  , "cursor" .= fmap (\c -> object [ "enemy" .= c.cuEnemy, "start" .= c.cuStart
                                    , "scale" .= cursorScaleAt (fromMaybe 0 st.lastTime) c ]) st.cursor
  , "heading" .= headingAt (fromMaybe 0 st.lastTime) st.heading
  , "roundResult" .= fmap resultSummary st.roundResult
  , "minisSpawned" .= st.minisSpawned
  , "bossSpawned" .= st.bossSpawned
  , "overScreen" .= case st.overScreen of { WinWait t -> "winWait " <> show t; WinningScreen -> "winning"; SummaryScreen -> "summary" }
  , "stageStatus" .= case st.stageStatus of { Fighting -> "fighting"; Cleared t -> "cleared " <> show t; InBreak -> "break" }
  , "enemies" .=
      [ object
          [ "id" .= e.enemyId, "word" .= e.enemyWord, "stage" .= e.enemyStage
          , "bolt" .= e.enemyBolt, "power" .= fmap show e.enemyPower, "comet" .= fmap (show . cometKind) e.enemyComet, "spoiled" .= fmap cometSpoiled e.enemyComet, "frozen" .= e.enemyFrozen, "jackpot" .= e.enemyJackpot, "pushed" .= isSliding e, "x" .= e.enemyPos.vx, "y" .= e.enemyPos.vy, "distance" .= distanceToPlayer st e
          , "mini" .= fmap (\m -> object
              [ "words" .= shownWords e, "hidden" .= hiddenWords e, "done" .= m.mbDone, "total" .= m.mbTotal
              , "boss" .= m.mbBoss, "speed" .= m.mbSpeed, "sliding" .= maybe False (const True) m.mbSlide ]) e.enemyMini ]
      | e <- st.enemies ]
  ]

-- | The feedback evaluated at 'lastTime' (what the last frame's builder saw,
-- give or take a frame): the Player's alpha, the red overlay's alpha, and the
-- meter's view; plus the meter record's kind and start.
feedbackSummary :: GameState -> Value
feedbackSummary st = object
  [ "playerAlpha" .= playerAlphaAt st t
  , "flashAlpha" .= hitFlashAt st t
  , "meterFill" .= v.mvFill
  , "meterWhite" .= v.mvWhite
  , "labelBonus" .= fmap (.lvBonus) v.mvLabel
  , "labelScale" .= fmap (.lvScale) v.mvLabel
  , "labelAlpha" .= fmap (.lvAlpha) v.mvLabel
  , "meterAnim" .= fmap (\a -> object ["kind" .= show a.maKind, "start" .= a.maStart, "end" .= meterAnimEnd a]) st.meterAnim
  ]
  where
    t = fromMaybe 0 st.lastTime
    v = meterViewAt st t

vec :: Vec2 -> Value
vec p = object ["x" .= p.vx, "y" .= p.vy]

resultSummary :: RoundResult -> Value
resultSummary r = object
  [ "points" .= r.resPoints, "bolts" .= r.resBolts, "wpm" .= r.resWpm
  , "accuracy" .= r.resAccuracy, "kills" .= r.resKills
  , "longestStreak" .= r.resLongestStreak, "streak" .= r.resStreak
  , "won" .= r.resWon, "stage" .= r.resStage ]

-- | The summary as JSON text.
stateSummaryText :: GameState -> Text
stateSummaryText = decodeUtf8 . LBS.toStrict . encode . stateSummary
