-- | The menus' rules in the state (spec section 16): which menu is on show,
-- how a letter typed or a press moves through it and what a finished word does.
-- The places and the word-by-word typing are pure and live in "Game.Menu".
--
-- A menu is on show on the start page ('Idle') and in the Break
-- ('Running' with @stageStatus@ 'InBreak'). Typing in it is never a Keystroke:
-- no counter ('correctKeys', 'wrongKeys', 'typos', the Streak, the Bonus,
-- 'roundTime') changes, and a wrong letter locks the word and costs nothing.
-- The first letter of a word turns the ship to it ('turnToward'). A finished
-- word, or a press on it, does what the word says: @next@ starts the next
-- Stage here, and the rest are requests for the page ('menuRequest', counted by
-- 'menuSeq').
module Game.State.Menus
  ( menuKind
  , menuKey
  , menuDrop
  , openPause
  , resumePause
  , menuPress
  , controlPress
  , hudShown
  , stockOf
  , menuItems
  , closeHangar
  , closeSettings
  , dragBar
  , soundSaveEdit
  , hangarSaveEdit
  , cutSavedRanks
  ) where

import Data.Char (isAsciiLower, isAsciiUpper)
import Data.Map.Strict qualified as Map
import Data.Maybe (fromMaybe)
import Data.Set qualified as Set

import Game.Hangar qualified as Hangar
import Game.Heading (turnToward)
import Game.Menu
import Game.Outpost (Item (..), Stock (..), canBuy, extraOf, price)
import Game.Save (CometKind (..), Save (..), SoundPrefs (..), cometOn, effectsCeiling, ownedRank, powerOn)
import Game.Settings (Settings (..))
import Game.Sound (SoundEvent (..), SoundKind (..))
import Game.State.Core
import Game.State.Round (leaveToStart)
import Game.State.Stage (advanceStage)

-- | The menu on show, if any.
menuKind :: GameState -> Maybe MenuKind
menuKind st | Just _ <- st.hangarFrom = Just HangarMenu
menuKind st | st.settingsOpen = Just SettingsMenu
menuKind st | st.pauseMenu, st.phase == Running = Just PauseMenu
menuKind st = case st.phase of
  Idle -> Just StartMenu
  Running | st.stageStatus == InBreak -> Just BreakMenu
  Over -> case st.overScreen of
    WinWait _ -> Nothing
    SummaryScreen -> Just SummaryMenu
  _ -> Nothing

-- | A letter typed: moves the word being typed, turns the ship to a word
-- just begun and finishes the word if it is complete. Anything but a letter,
-- and any letter when no menu is on show, does nothing.
menuKey :: Char -> GameState -> GameState
menuKey c st = case menuKind st of
  Just kind | isAsciiLower c || isAsciiUpper c ->
    let items = menuItems kind st
        (typing, done) = typeKey items c st.menuTyping
        chosen = case (typing, done) of
          (Just t, _) -> [ i | i <- items, i.itemWord == t.mtWord ]
          (Nothing, Just a) -> [ i | i <- items, i.itemAction == a ]
          _ -> []
        begun = case (st.menuTyping, chosen) of
          (Nothing, i : _) -> Just i
          _ -> Nothing
        st' = maybe id turnTo begun st { menuTyping = typing }
    in maybe st' (finish st') done
  _ -> st

-- | What the Trader Outpost reads of the Round: the Points earned less those
-- spent, the Lives, and what was bought.
stockOf :: GameState -> Stock
stockOf st = Stock
  { stPoints = st.roundPoints - st.pointsSpent
  , stLives = st.lives
  , stMaxLives = st.maxLives
  , stLifeRanks = st.lifeRanks
  , stRestores = st.restores
  , stGraceRanks = st.graceRanks
  , stSlowRanks = st.slowRanks
  , stPointsRanks = st.pointsRanks
  , stBombs = st.bombs
  , stBombsBought = st.bombsBought
  , stUnlocked = Set.filter (`cometOn` st.savedProgress) st.savedProgress.unlockedComets
  , stComets = st.cometsBought
  , stPowers = Set.filter (`powerOn` st.savedProgress) st.savedProgress.ownedPowers
  , stExtras = length st.extraPowers
  }

-- | The words of a menu that can be typed or clicked now: in the Break, an
-- item of the Trader Outpost that cannot be bought is left out (its card still
-- shows, and typing its word does nothing).
menuItems :: MenuKind -> GameState -> [MenuItem]
menuItems kind st = case kind of
  BreakMenu -> [ i | i <- allMenuItems kind st, cardShown i.itemAction ]
  HangarMenu -> [ i | i <- hangarItems, shown i.itemAction ]
  _ -> itemsOf kind st.tuningWord
  where
    sv = st.savedProgress
    -- an extra Power Enemy has its card while its Power is owned and on, and its locked
    -- card while the Power is not owned; an owned Power switched off has none
    cardShown = \case
      Buy item | Just p <- extraOf item -> powerOn p sv || p `Set.notMember` sv.ownedPowers
      _ -> True
    -- a switch is there only once its item is owned; an unlock word only until it is
    shown = \case
      HangarSwitch u -> ownedRank u sv > 0
      HangarCometSwitch k -> k `Set.member` sv.unlockedComets
      HangarPowerSwitch p -> p `Set.member` sv.ownedPowers
      HangarUnlock k -> k `Set.notMember` sv.unlockedComets
      HangarUnlockPower p -> p `Set.notMember` sv.ownedPowers
      _ -> True

-- | Every word of a menu with the places it has now: the Trader Outpost's
-- cards stand in the order of 'outpostCards', the locked ones last.
allMenuItems :: MenuKind -> GameState -> [MenuItem]
allMenuItems BreakMenu st = breakItemsFor (outpostCards st.savedProgress)
allMenuItems kind _ = itemsOf kind False

-- | Can this word's action be done now? A word of an Enemy that cannot be bought
-- can still be typed, and then shakes its Enemy instead (spec A9).
actionAvailable :: GameState -> MenuAction -> Bool
actionAvailable st = \case
  Buy item -> canBuy st.liveSettings (stockOf st) item
  HangarBuy u -> Hangar.canBuy st.liveSettings sv u
  HangarUnlock k -> Hangar.canUnlock st.liveSettings sv k
  HangarUnlockPower p -> Hangar.canUnlockPower st.liveSettings sv p
  _ -> True
  where sv = st.savedProgress

-- | Buys an item the Round can afford: the price leaves the Points, and a hull
-- adds its Lives to the maximum (they arrive empty) while a repair fills one.
buyItem :: Item -> GameState -> GameState
buyItem item st
  | not (canBuy cfg stock item) = st
  | otherwise = case item of
      Hull -> spent { maxLives = st.maxLives + cfg.lifePerRank, lifeRanks = st.lifeRanks + 1 }
      Ward -> spent { graceRanks = st.graceRanks + 1 }
      Drag -> spent { slowRanks = st.slowRanks + 1 }
      Loot -> spent { pointsRanks = st.pointsRanks + 1 }
      Repair -> spent { lives = min st.maxLives (st.lives + 1), restores = st.restores + 1 }
      Bomb -> spent { bombs = st.bombs + 1, bombsBought = st.bombsBought + 1 }
      ShockwaveItem -> spent { cometsBought = bought Shockwave }
      FreezeItem -> spent { cometsBought = bought Freeze }
      JackpotItem -> spent { cometsBought = bought Jackpot }
      _ | Just p <- extraOf item -> spent { extraPowers = st.extraPowers <> [p] }
      _ -> spent
  where
    cfg = st.liveSettings
    stock = stockOf st
    spent = st { pointsSpent = st.pointsSpent + price cfg stock item }
    -- the kind first (no ranks), then a rank each time
    bought k = Map.insertWith (\_ n -> n + 1) k 0 st.cometsBought

-- | Closes the Hangar: back to the screen it was opened from.
closeHangar :: GameState -> GameState
closeHangar st = st { hangarFrom = Nothing, menuTyping = Nothing }

-- | Closes the Settings menu: back to the start page.
closeSettings :: GameState -> GameState
closeSettings st = st { settingsOpen = False, barHeld = False, menuTyping = Nothing }

-- | The Settings menu changed the sound choices: the page stores them and plays
-- the feedback (the count of the changes rises). A change to what they already
-- are does nothing.
soundChanged :: (SoundPrefs -> SoundPrefs) -> GameState -> GameState
soundChanged edit st
  | new == old = st { menuTyping = Nothing }
  | otherwise = st { savedProgress = st.savedProgress { sound = new }, soundSeq = st.soundSeq + 1, menuTyping = Nothing }
  where
    old = st.savedProgress.sound
    new = edit old

-- | What the page does to its saved progress when the state says the Settings
-- menu changed the sound choices.
soundSaveEdit :: GameState -> Save -> Save
soundSaveEdit st sv = sv { sound = st.savedProgress.sound }

-- | A held press on the effects bar moved to this place of the window.
dragBar :: (Double, Double) -> GameState -> GameState
dragBar fr st = soundChanged (\p -> p { effectsStep = effectsBarStep (fst (toMenuUnits SettingsMenu st.viewAspect fr)) }) st

-- | The Hangar changed the progress it holds: the page stores that (the count
-- of the changes rises).
hangarChanged :: (Save -> Save) -> GameState -> GameState
hangarChanged edit st = st { savedProgress = edit st.savedProgress, hangarSeq = st.hangarSeq + 1, menuTyping = Nothing }

-- | What the page does to its saved progress when the state says the Hangar
-- changed it: the Hangar's ranks, switches and the Bolts they cost are the
-- state's.
hangarSaveEdit :: GameState -> Save -> Save
hangarSaveEdit st sv = sv { hangar = st.savedProgress.hangar, bolts = st.savedProgress.bolts, unlockedComets = st.savedProgress.unlockedComets, cometsOff = st.savedProgress.cometsOff
  , ownedPowers = st.savedProgress.ownedPowers, powersOff = st.savedProgress.powersOff }

-- | Cuts the saved ranks above the maximum in force, with no refund, and tells
-- the page when it did. Run after every input, so lowering a maximum cuts at
-- once.
cutSavedRanks :: GameState -> GameState
cutSavedRanks st
  | cut == st.savedProgress = st
  | otherwise = st { savedProgress = cut, hangarSeq = st.hangarSeq + 1 }
  where cut = Hangar.cutRanks st.liveSettings st.savedProgress

-- | Closes the pause menu and goes on with the Round, unless the window has
-- lost its focus or the settings panel is open (then the plain pause stays).
resumePause :: GameState -> GameState
resumePause st = st { pauseMenu = False, menuTyping = Nothing, paused = not st.windowFocused || st.panelOpen }

-- | Opens the pause menu over a Round in play (Escape).
openPause :: GameState -> GameState
openPause st = st { pauseMenu = True, paused = True, spaceHeld = False, menuTyping = Nothing }

-- | Tab drops a half-typed word.
menuDrop :: GameState -> GameState
menuDrop st = st { menuTyping = Nothing }

-- | The ship turns to a word.
turnTo :: MenuItem -> GameState -> GameState
turnTo i st = st { heading = turnToward (fromMaybe 0 st.lastTime) (itemAngle i) st.heading }

-- | What a finished word does.
finish :: GameState -> MenuAction -> GameState
finish st action = emitSounds sounds done
  where
    done
      | not (actionAvailable st action) = shaken
      | otherwise = act (blasting (shoot st)) action
    -- spec "Sound" section 6: a word that cannot be bought sounds at once, a
    -- purchase when its Shot arrives, any other word at once; the Settings menu's
    -- own words have their sample instead
    sounds
      | not (actionAvailable st action) = [SoundEvent CannotBuy 0 0]
      | buys action = [SoundEvent UpgradeBought 0 st.liveSettings.shotDuration]
      | action `elem` [ToggleSound, ToggleTyping, Louder, Quieter] = []
      | otherwise = [SoundEvent MenuConfirmed 0 0]
    -- an Enemy that cannot be bought shakes: no Shot, no cost, the word resets
    shaken = case [ i.itemWord | Just k <- [menuKind st], i <- allMenuItems k st, i.itemAction == action ] of
      w : _ -> st { menuTyping = Nothing, menuShakes = st.menuShakes <> [MenuShake w (fromMaybe 0 st.lastTime)] }
      [] -> st { menuTyping = Nothing }
    -- a purchase blasts its Enemy when the Shot arrives; it returns 'explodeReturnTime' later
    blasting s = case (menuKind s, buys action) of
      (Just k, True) | w : _ <- [ i.itemWord | i <- allMenuItems k st, i.itemAction == action ] ->
        s { menuBlasts = s.menuBlasts <> [MenuBlast w (fromMaybe 0 s.lastTime + s.liveSettings.shotDuration)] }
      _ -> s
    buys = \case
      Buy _ -> True
      HangarBuy _ -> True
      HangarUnlock _ -> True
      HangarUnlockPower _ -> True
      _ -> False
    -- a finished word of a ring menu first fires a Shot from the ship to its card
    shoot s = case menuKind s >>= \k -> menuShotFor k (allMenuItems k s) (shotAt s) action of
      Just shot -> s { menuShots = s.menuShots <> [shot] }
      Nothing -> s

-- | When and where a Shot fired now flies.
shotAt :: GameState -> ShotAt
shotAt s = ShotAt { saNow = fromMaybe 0 s.lastTime, saDuration = s.liveSettings.shotDuration, saAspect = s.viewAspect }

-- | What a finished word does, the Shot aside.
act :: GameState -> MenuAction -> GameState
act st = \case
  Next -> advanceStage st { menuTyping = Nothing }
  Buy item -> buyItem item st { menuTyping = Nothing }
  ToStart -> leaveToStart st
  QuitToMenu -> leaveToStart st
  Resume -> resumePause st
  OpenHangar -> st { menuTyping = Nothing, hangarFrom = menuKind st }
  OpenSettings -> st { menuTyping = Nothing, settingsOpen = True }
  SettingsBack -> closeSettings st
  ToggleSound -> soundChanged (\p -> p { masterOn = not p.masterOn }) st
  ToggleTyping -> soundChanged (\p -> p { typingOn = not p.typingOn }) st
  Louder -> soundChanged (\p -> p { effectsStep = min effectsCeiling (p.effectsStep + 1) }) st
  Quieter -> soundChanged (\p -> p { effectsStep = max 0 (p.effectsStep - 1) }) st
  HangarBack -> closeHangar st
  HangarBuy u -> hangarChanged (Hangar.buyRank st.liveSettings u) st
  HangarSwitch u -> hangarChanged (Hangar.switchUpgrade u) st
  HangarCometSwitch k -> hangarChanged (Hangar.switchComet k) st
  HangarUnlock k -> hangarChanged (Hangar.unlockComet st.liveSettings k) st
  HangarPowerSwitch p -> hangarChanged (Hangar.switchPower p) st
  HangarUnlockPower p -> hangarChanged (\sv -> Hangar.unlockPower st.liveSettings sv p) st
  a -> st { menuTyping = Nothing, menuRequest = Just a, menuSeq = st.menuSeq + 1 }

-- | A press at these fractions of the window (from its left and its top) on
-- the menu on show: on a word it does what finishing the word does (the ship
-- turns to it first), on "Reset progress" (the start page) the first press arms
-- it and the second asks for the reset, elsewhere nothing.
menuPress :: (Double, Double) -> GameState -> GameState
menuPress fr st = case menuKind st of
  Nothing -> st
  Just kind ->
    let p = toMenuUnits kind st.viewAspect fr
        items = menuItems kind st
    in case clickedItemAt kind st.viewAspect items fr of
      Just i -> finish (turnTo i st) i.itemAction
      Nothing
        | kind == SettingsMenu, Just n <- effectsBarHit st.viewAspect fr ->
            (soundChanged (\sp -> sp { effectsStep = n }) st) { barHeld = True }
        | kind == StartMenu, inRect resetRect p ->
            if st.resetArmed
              then (finish st ResetProgress) { resetArmed = False }
              else st { resetArmed = True }
        | otherwise -> st

-- | Is a press on the Menu control of the HUD? ('menuControlRect'; the HUD is
-- not scaled.)
controlPress :: (Double, Double) -> GameState -> Bool
controlPress fr st = inRect menuControlRect (toHudUnits st.viewAspect fr)

-- | Is the HUD (and so its Menu control) on show: in a Round, and behind the
-- second a won Round's field stands before the Round Summary. In a Break the
-- menu is drawn over it.
hudShown :: GameState -> Bool
hudShown st = case st.phase of
  Running -> True
  Over | WinWait _ <- st.overScreen -> True
  _ -> False
