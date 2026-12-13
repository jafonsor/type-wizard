-- | Hits, Lives, the Grace Period and the Hit feedback.
--
-- /Hits./ After the Enemies move in a Tick, an Enemy touching the Player
-- (distance within @hitDistance@, plus rounding slack) with no Grace Period
-- active is a Hit: one Life lost, and a Grace Period of @gracePeriod@ seconds
-- starts. Several touching Enemies are still one Hit per moment. @graceStart@ is
-- the @roundTime@ at which the Grace began and @graceLength@ the setting as it
-- was then, which a Grace keeps whatever the setting becomes (Grace is active
-- while @roundTime < graceStart + graceLength@; Round time is the clamped Tick
-- sum, so it never counts a pause). When Grace ends and an Enemy still touches, the next
-- Hit comes at once and its Grace starts at the scheduled end of the last one
-- (not at the Tick that noticed it), so a parked Enemy costs a Life every Grace
-- Period without drift. A Comet that touches the Player is removed, in the Grace
-- Period as well (it costs the Life only outside it). A Hit never touches the Streak and an ordinary Enemy is not
-- removed by touching. At 0 Lives the Round ends
-- ('Game.State.Round.endRound').
--
-- /Hit feedback./ A start-time record on the same clock as the Kill records
-- (@lastTime@, see "Game.KillAnim"). @hitAt@ is the Tick clock of the latest
-- Hit (the Tick that noticed it, so a re-Hit at the scheduled Grace end is up to
-- one frame late; the fatal Hit sets it too). The builder evaluates
-- 'playerAlphaAt' (blink: full for 'blinkPeriod', dim for 'blinkPeriod', ...,
-- full first, only while 'graceActive' so it stops with the Grace Period, at
-- Round end and in 'Over'; while paused the Grace is frozen so the blink goes
-- on) and 'hitFlashAt' (0.3 at the Hit, linear to 0 over 'hitFlashTime', which
-- finishes behind the Summary). 'liveHit' drops @hitAt@ once its Grace and flash
-- are over.
module Game.State.Hits
  ( resolveHit
  , pushMini
  , graceActive
  , graceRemaining
    -- * The feedback
  , playerAlphaAt
  , hitFlashAt
  , liveHit
  ) where

import Game.Enemy (Enemy (..), Mini (..), Slide (..), Vec2 (..), edgeDistance, enemyHitDistance, isComet, isFrozen, isSliding)
import Game.Layout (blinkDimAlpha, blinkPeriod, hitFlashAlpha, hitFlashTime)
import Game.Outpost (graceExtra)
import Game.Save (Upgrade (..))
import Game.Settings (Settings (..))
import Game.State.Core
import Game.State.Round (endRound)

-- | Is an Enemy touching the Player? A frozen one never is (spec section 4). (Parked Enemies sit at @hitDistance@ up
-- to rounding.)
touching :: GameState -> Enemy -> Bool
touching st e = not (isSliding e) && not (isFrozen e) && distanceToPlayer st e <= enemyHitDistance st.liveSettings e + 1e-6

-- | The Grace Period is running.
graceActive :: GameState -> Bool
graceActive st = case st.graceStart of
  Just t0 -> st.roundTime < t0 + st.graceLength
  Nothing -> False

-- | Seconds of Grace left, 'Nothing' when none is running.
graceRemaining :: GameState -> Maybe Double
graceRemaining st = case st.graceStart of
  Just t0 | graceActive st -> Just (t0 + st.graceLength - st.roundTime)
  _ -> Nothing

-- | The Hit rule, once per Tick after movement: an ended Grace is cleared,
-- then, with no Grace running, any touching Enemy is one Hit.
resolveHit :: GameState -> GameState
resolveHit st = sweepComets (case st.graceStart of
  Just t0
    | graceActive st -> st
    | otherwise -> hitIfTouching (t0 + st.graceLength) st { graceStart = Nothing }
  Nothing -> hitIfTouching st.roundTime st)
  where
    -- A Comet that touches the Player is removed with no effect or reward (spec
    -- section 4): it costs a Life like any touching Enemy, unless the Grace Period
    -- runs, and goes either way. It drops the Focus if it had it.
    gone = [ e.enemyId | e <- st.enemies, isComet e, touching st e ]
    sweepComets s
      | null gone = s
      | otherwise = s
          { enemies = filter ((`notElem` gone) . (.enemyId)) s.enemies
          , focus = case focusInfo s.focus of
              Just (i, _) | i `elem` gone -> NoFocus
              _ -> s.focus
          }

-- | One Life lost (however many Enemies touch) and a Grace Period starting at
-- the given Round time; the last Life ends the Round.
hitIfTouching :: Double -> GameState -> GameState
hitIfTouching startAt st
  | not (any (touching st) st.enemies) = st
  | st.lives <= 1 = endRound st { lives = 0, hitAt = st.lastTime }
  | otherwise = st
      { lives = st.lives - 1
      , graceStart = Just startAt
      , graceLength = st.liveSettings.gracePeriod + graceExtra st.liveSettings (totalRanks GracePeriod st)
      , hitAt = st.lastTime
      , enemies = map (pushBack st) st.enemies
      }

-- | A Hit pushes every Mini-boss that is touching back: it slides, over
-- 'pushTime', from where it is to @miniPushback@ percent of the way to the edge
-- of the default view, along the line from the Player. Its Words stay as they
-- are and it approaches again afterwards ("Game.Enemy.advance").
pushBack :: GameState -> Enemy -> Enemy
pushBack st e
  | touching st e = pushMini st e
  | otherwise = e

-- | Slides a Mini-boss or Boss back as a Hit does, whether it touches or not
-- (a Bomb does this too); any other Enemy is left as it is.
pushMini :: GameState -> Enemy -> Enemy
pushMini st e = case e.enemyMini of
  Just m -> e { enemyMini = Just m { mbSlide = Just (Slide st.roundTime d (d + share * max 0 (edge - d))) } }
  _ -> e
  where
    cfg = st.liveSettings
    d = distanceToPlayer st e
    share = cfg.miniPushback / 100
    edge = edgeDistance cfg.worldHeight st.viewAspect (Vec2 (e.enemyPos.vx - st.playerPos.vx) (e.enemyPos.vy - st.playerPos.vy))

-- | The Player's opacity at time t: 'blinkDimAlpha' on the odd 'blinkPeriod's
-- after the latest Hit while the Grace Period lasts, else 1.
playerAlphaAt :: GameState -> Double -> Double
playerAlphaAt st t = case st.hitAt of
  Just h | graceActive st, t >= h, odd (floor ((t - h) / blinkPeriod) :: Int) -> blinkDimAlpha
  _ -> 1

-- | The red full-screen overlay's alpha at time t: 'hitFlashAlpha' at the
-- latest Hit, linear to 0 over 'hitFlashTime', 0 before and after.
hitFlashAt :: GameState -> Double -> Double
hitFlashAt st t = case st.hitAt of
  Just h | t >= h, t < h + hitFlashTime -> hitFlashAlpha * (1 - (t - h) / hitFlashTime)
  _ -> 0

-- | The @hitAt@ record to keep at this Tick's timestamp: none once its Grace
-- and flash are both over.
liveHit :: Double -> GameState -> Maybe Double
liveHit now st = case st.hitAt of
  Just h | graceActive st || now < h + hitFlashTime -> Just h
  _ -> Nothing
