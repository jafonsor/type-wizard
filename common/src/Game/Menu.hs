-- | The menus drawn on the canvas (spec section 16): what each one offers, how
-- a typed letter moves through it, where a click lands and how big the menu is
-- drawn. Pure, so the rules and the places are tested; "Game.Scene.Menu" draws
-- what these say and "Game.State" keeps the typing.
--
-- /Places./ A menu is laid out in the HUD's units (the overlay is
-- 'Game.Layout.hudViewHeight' high), with the origin at the middle of the
-- window and +y up, and drawn at 'menuScale' times that: 1 unless the window is
-- too narrow to fit the menu's width, so the menu's pixel is the HUD's own
-- and shrinks only then. A press is mapped back to the unscaled places
-- ('toMenuUnits').
--
-- /Words./ Every word of a menu starts with a different character (case
-- counts), so the first letter typed names the word ('typeKey'), but the Break's
-- @medics@ and @doubles@ and the Hangar's Powers, which share a first letter with
-- another word and go on with a different second. A wrong
-- letter locks it, as in the field: the expected letter shows red and nothing
-- moves until it is typed. Typing in a menu counts towards nothing: no Streak,
-- Bonus, words per minute or Accuracy, and a wrong letter costs nothing.
module Game.Menu
  ( -- * What a menu offers
    MenuKind (..)
  , MenuAction (..)
  , MenuItem (..)
  , MenuTyping (..)
  , MenuShot (..)
  , menuShotEnd
  , MenuBlast (..)
  , MenuShake (..)
  , shakeEnd
  , shakeOffset
  , Label (..)
  , labelText
  , blastEnd
  , blastedAt
  , floatOffset
  , ShotAt (..)
  , menuShotFor
  , startItems
  , pauseItems
  , breakItems
  , breakItemsFor
  , outpostCards
  , cardRectIn
  , cardItemIn
  , summaryItems
  , hangarItems
  , hangarBuyItem
  , hangarSwitchItem
  , hangarUnlockItem
  , hangarCometSwitchItem
  , hangarPowerUnlockItem
  , hangarPowerSwitchItem
  , cometSwitchWord
  , hangarBackItem
  , upgradeWord
  , switchWord
  , itemsOf
  , itemTextHeight
  , itemRect
  , cardItem
  , cardRect
  , cardWord
  , slotW
  , slotH
  , ringRx
  , ringRy
  , ringPlaces
  , slotDirection
  , placeUnit
  , hangarCardRect
  , hangarSwitchRect
  , hangarCometRect
  , hangarCometSwitchRect
  , hangarPowerRect
  , hangarPowerSwitchRect
  , switchWordDx
  , hangarBoltsX
  , hangarBackX
  , hangarTitleY
  , hangarHeadingY
  , hangarHintY
  , startHangarY
  , startBoltsY
  , startNoticeY
  , startNoticeStep
  , summaryContinueY
  , breakLivesY
  , breakPointsY
  , counterWordY
  , breakNextY
  , breakNextX
  , breakInfoX
  , summaryStatStep
  , summaryBoughtX
  , hintLine
  , settingsItems
  , settingsSwitchRect
  , effectsBarRect
  , effectsBarCells
  , effectsBarStep
  , effectsBarHit
  , settingsTitleY
  , settingsHintY
  , settingsMusicRowY
  , soundRowY
  , louderRowY
  , quieterRowY
  , typingRowY
  , effectsLabelY
  , settingsSwitchX
  , settingsWordX
    -- * Typing
  , typeKey
  , itemAngle
    -- * Places
  , menuWidth
  , menuScale
  , toMenuUnits
  , toHudUnits
  , Rect (..)
  , inRect
  , resetRect
  , menuControlRect
  , startCellSize
  , startCellGap
  , startLineY
  , furthestY
  , titleY
  , startHintY
  , startCapsY
  , breakMessageY
  , breakHintY
  , summaryRingRadius
  , summaryDartSize
  , summaryEndedY
  , summaryFurthestY
  , summaryStatY
  , summaryUpgradesY
  , summaryHintY
    -- * Clicks
  , clickedItem
  , clickedItemAt
  ) where

import Data.Char (toUpper)
import Data.Text (Text)
import Data.Text qualified as T

import Data.Maybe (fromMaybe)
import Data.List (elemIndex)

import Game.Comet (builtComets)
import Game.Outpost (Item (..), cometOf, extraOf, upgradeItem)
import Data.Set qualified as Set
import Game.Power (Power, builtPowers)
import Game.Settings (Settings (..))
import Game.Save (CometKind, Save (ownedPowers, unlockedComets), Upgrade (..), cometKey, powerKey)
import Game.Layout (glyphAdvance, hudViewHeight, menuControlHeight, menuControlWidth, menuGap, stageBlockWidth)

-- | The menus on the canvas: the start page, the Break, the Round Summary (of a
-- lost or a won Round), the Hangar and the Settings menu (both opened from the
-- start page).
data MenuKind = StartMenu | BreakMenu | SummaryMenu | HangarMenu | SettingsMenu | PauseMenu
  deriving stock (Eq, Show)

-- | What a completed word (or a click on it, or on the "Reset progress"
-- control) asks for. 'Next' starts the next Stage, 'Buy' buys an item of the
-- Trader Outpost, 'ToStart' leaves the Round Summary (its word @continue@)
-- for the start page; the Hangar's are 'OpenHangar', 'HangarBack' (return to
-- where it was opened from), 'HangarBuy' (the next permanent rank of an
-- Upgrade), 'HangarSwitch' (an owned Upgrade off or on) and 'HangarUnlock' (a
-- Comet kind) and 'HangarCometSwitch' (an unlocked Comet kind off or on),
-- 'HangarUnlockPower' (a Power) and 'HangarPowerSwitch' (an owned Power off or on); the rest are for
-- the page (start a Round, open the Settings page, clear the saved
-- progress). The Settings menu's are 'OpenSettings' (from the start page),
-- 'SettingsBack', 'ToggleSound' (master), 'Louder' and 'Quieter' (one step of
-- the effects volume) and 'ToggleTyping'; the page's Settings page (local build)
-- is 'OpenTuning'.
data MenuAction
  = Play | OpenTuning | Next | Buy Item | ToStart | ResetProgress
  | OpenHangar | HangarBack | HangarBuy Upgrade | HangarSwitch Upgrade | HangarUnlock CometKind
  | HangarCometSwitch CometKind | HangarUnlockPower Power | HangarPowerSwitch Power
  | OpenSettings | SettingsBack | ToggleSound | Louder | Quieter | ToggleTyping
  | Resume | QuitToMenu
  deriving stock (Eq, Show)

-- | A word of a menu and where it stands, in the menu's own units.
data MenuItem = MenuItem
  { itemWord :: Text
  , itemAction :: MenuAction
  , itemX :: Double
  , itemY :: Double
  }
  deriving stock (Eq, Show)

-- | The word being typed in a menu: how many letters are typed, and whether a
-- wrong letter has locked it.
data MenuTyping = MenuTyping
  { mtWord :: Text
  , mtTyped :: Int
  , mtLocked :: Bool
  }
  deriving stock (Eq, Show)

-- | The Shot that flies from the ship to a ring menu's card when its word is
-- completed (spec section 16): when it left (the Tick clock), where it goes (a
-- place of the HUD, from the ship at the middle) and how long it takes.
data MenuShot = MenuShot
  { msStart :: Double
  , msTo :: (Double, Double)
  , msDuration :: Double
  }
  deriving stock (Eq, Show)

-- | When a menu Shot arrives, and so ends.
menuShotEnd :: MenuShot -> Double
menuShotEnd s = s.msStart + s.msDuration

-- | An item of the Trader Outpost or the Hangar bought: its word, and when its
-- Enemy explodes (the Tick clock; the Shot arrives then). The Enemy is gone for
-- 'explodeReturnTime', then returns with its new state.
data MenuBlast = MenuBlast
  { mbWord :: Text
  , mbStart :: Double
  }
  deriving stock (Eq, Show)

-- | When a blast is over and its Enemy back.
blastEnd :: Settings -> MenuBlast -> Double
blastEnd cfg b = b.mbStart + cfg.explodeReturnTime

-- | Is this word's Enemy gone (exploding) at this time?
blastedAt :: Settings -> Double -> [MenuBlast] -> Text -> Bool
blastedAt cfg t bs w = any (\b -> b.mbWord == w && t >= b.mbStart && t < blastEnd cfg b) bs

-- | A word typed that cannot be bought (or is unavailable): its Enemy shakes.
data MenuShake = MenuShake
  { mkWord :: Text
  , mkStart :: Double
  }
  deriving stock (Eq, Show)

-- | When a shake is over.
shakeEnd :: Settings -> MenuShake -> Double
shakeEnd cfg k = k.mkStart + cfg.shakeTime

-- | How far the Enemy of this word is shifted sideways at a time (menu units).
shakeOffset :: Settings -> Double -> [MenuShake] -> Text -> Double
shakeOffset cfg t ks w = sum
  [ shakeReach * (1 - u) * sin (2 * pi * shakeWaves * u)
  | k <- ks, k.mkWord == w, t >= k.mkStart, t < shakeEnd cfg k
  , let u = (t - k.mkStart) / cfg.shakeTime ]

-- | The widest swing of a shake (menu units) and how many waves it has.
shakeReach, shakeWaves :: Double
shakeReach = 0.4
shakeWaves = 5

-- | What stands in place of the price of an item that is not for sale.
data Label = LMaxed | LOwned | LFull | LHeld Int Int
  deriving stock (Eq, Show)

-- | The label's text.
labelText :: Label -> String
labelText = \case
  LMaxed -> "maxed"
  LOwned -> "owned"
  LFull -> "full"
  LHeld n m -> "held " <> show n <> "/" <> show m

-- | How far a menu Enemy's sprite floats along the line to the ship, at a time,
-- for the item of this index (the offsets are out of step): a slow sine of
-- the setting @floatPixels@ (a field pixel is 1/16 unit), toward the ship when positive.
floatOffset :: Settings -> Double -> Int -> Double
floatOffset cfg t i = cfg.floatPixels / 16 * sin (2 * pi * t / floatPeriod + 0.7 * fromIntegral i)

-- | The float's period, in seconds.
floatPeriod :: Double
floatPeriod = 8.4

-- | When and where a menu Shot is fired: the Tick clock, the Shot's duration
-- and the window's aspect.
data ShotAt = ShotAt
  { saNow :: Double
  , saDuration :: Double
  , saAspect :: Double
  }
  deriving stock (Eq, Show)

-- | The Shot of a finished word of a ring menu (the Trader Outpost and the
-- Hangar), if it has one, fired as 'ShotAt' says. It goes to the middle of the
-- item's card (of the word, for @next@ and @back@), as that stands on the screen.
menuShotFor :: MenuKind -> [MenuItem] -> ShotAt -> MenuAction -> Maybe MenuShot
menuShotFor kind items at action = case [ i | i <- items, i.itemAction == action ] of
  i : _ | kind == BreakMenu || kind == HangarMenu ->
    let r = itemRect i in Just (MenuShot at.saNow (placeUnit kind at.saAspect (r.rectX, r.rectY)) at.saDuration)
  _ -> Nothing

-- | The text height of a menu's words (large, like the Points).
itemTextHeight :: Double
itemTextHeight = 2

-- | The start page's words: @play@, @settings@ and @hangar@, and @tuning@
-- (the web Settings page) when the build has one (the local build; @hangar@
-- then moves left to make room).
startItems :: Bool -> [MenuItem]
startItems withTuning
  | withTuning = base <> [MenuItem "hangar" OpenHangar (-6) startHangarY, MenuItem "tuning" OpenTuning 6 startHangarY]
  | otherwise = base <> [MenuItem "hangar" OpenHangar 0 startHangarY]
  where base = [MenuItem "play" Play (-6) (-4.5), MenuItem "settings" OpenSettings 6 (-4.5)]

-- | The Break's words (the Trader Outpost, spec section 9): a card for @hull@
-- left of the ship and one for @repair@ right of it, the word at the top of
-- its card, and @next@ under the ship. All are listed whether or not they can
-- be bought: "Game.State.Menus" leaves out what cannot be for the typing.
breakItems :: [MenuItem]
breakItems = map cardItem [minBound .. maxBound] <> [MenuItem "next" Next breakNextX breakNextY]

-- | The Trader Outpost's items in the order of its ring: the Comet kinds and
-- Powers unlocked in the Hangar and the other items first, in the order of
-- 'Item', then the locked ones (a Comet kind not unlocked, a Power not owned),
-- in that order too. An owned Power that is switched off is not locked; its
-- slot stays and "Game.State.Menus" leaves its card out.
outpostCards :: Save -> [Item]
outpostCards sv = [ i | i <- items, not (lockedIn sv i) ] <> [ i | i <- items, lockedIn sv i ]
  where items = [minBound .. maxBound]

-- | Is this item's kind not unlocked in the Hangar?
lockedIn :: Save -> Item -> Bool
lockedIn sv = \case
  i | Just k <- cometOf i -> k `Set.notMember` sv.unlockedComets
    | Just p <- extraOf i -> p `Set.notMember` sv.ownedPowers
  _ -> False

-- | The Break's words for a ring in this order ('outpostCards'), and @next@.
breakItemsFor :: [Item] -> [MenuItem]
breakItemsFor cards = map (cardItemIn cards) cards <> [MenuItem "next" Next breakNextX breakNextY]

-- | The word of an item in its place of the ring.
cardItemIn :: [Item] -> Item -> MenuItem
cardItemIn cards item = MenuItem (cardWord item) (Buy item) r.rectX (r.rectY + slotWordDy)
  where r = cardRectIn cards item

-- | The place of an item's Enemy in a ring of these cards, in this order.
cardRectIn :: [Item] -> Item -> Rect
cardRectIn cards item = slotRect (length [minBound .. maxBound :: Item]) (fromMaybe 0 (elemIndex item cards))

-- | How far over a slot's centre its word stands.
slotWordDy :: Double
slotWordDy = 0.2

-- | The word of an item of the Trader Outpost, in its Enemy's slot.
cardItem :: Item -> MenuItem
cardItem item = MenuItem (cardWord item) (Buy item) r.rectX (r.rectY + slotWordDy)
  where r = cardRect item

-- | The word that buys an item.
cardWord :: Item -> Text
cardWord = \case
  Hull -> "hull"
  Ward -> "ward"
  Drag -> "drag"
  Loot -> "loot"
  Repair -> "repair"
  Bomb -> "bomb"
  ShockwaveItem -> "shockwave"
  FreezeItem -> "freeze"
  JackpotItem -> "jackpot"
  HealItem -> "medics"
  ChillItem -> "chills"
  PushItem -> "pushes"
  DoubleItem -> "doubles"

-- | The Round Summary's one word, @continue@, over the ship; it leaves for the
-- start page.
summaryItems :: [MenuItem]
summaryItems = [MenuItem "continue" ToStart 0 summaryContinueY]

-- | The Hangar's words (spec section 10), all listed: a card for each Upgrade
-- (its word, @hull@, @ward@, @drag@, @loot@) with its switch (the word
-- capitalised) and @back@ under the ship. "Game.State.Menus" leaves out what
-- cannot be done now: a rank that cannot be bought, the switch of an Upgrade
-- not owned.
hangarItems :: [MenuItem]
hangarItems =
  [ hangarSwitchItem u | u <- [minBound .. maxBound] ]
  <> [ hangarBuyItem u | u <- [minBound .. maxBound] ]
  <> [ hangarCometSwitchItem k | k <- builtComets ]
  <> [ hangarUnlockItem k | k <- builtComets ]
  <> [ hangarPowerSwitchItem p | p <- builtPowers ]
  <> [ hangarPowerUnlockItem p | p <- builtPowers ]
  <> [ hangarBackItem ]

-- | The word that buys the next rank of an Upgrade in the Hangar, at the top of its card.
hangarBuyItem :: Upgrade -> MenuItem
hangarBuyItem u = MenuItem (upgradeWord u) (HangarBuy u) r.rectX (r.rectY + slotWordDy)
  where r = hangarCardRect u

-- | The word that switches an owned Upgrade, on its switch.
hangarSwitchItem :: Upgrade -> MenuItem
hangarSwitchItem u = switchItem (switchWord u) (HangarSwitch u) (hangarSwitchRect u)

-- | The word that unlocks a Comet kind, at the top of its card (the Trader
-- Outpost's word for it).
hangarUnlockItem :: CometKind -> MenuItem
hangarUnlockItem k = MenuItem (cometKey k) (HangarUnlock k) r.rectX (r.rectY + slotWordDy)
  where r = hangarCometRect k

-- | The word that switches an unlocked Comet kind, at the foot of its card:
-- the kind's word capitalised.
hangarCometSwitchItem :: CometKind -> MenuItem
hangarCometSwitchItem k = switchItem (cometSwitchWord k) (HangarCometSwitch k) (hangarCometSwitchRect k)

-- | The word that unlocks a Power, at the top of its card: its key (@heal@,
-- @chill@, @push@, @double@).
hangarPowerUnlockItem :: Power -> MenuItem
hangarPowerUnlockItem p = MenuItem (powerKey p) (HangarUnlockPower p) r.rectX (r.rectY + slotWordDy)
  where r = hangarPowerRect p

-- | The word that switches an owned Power, at the foot of its card: its key capitalised.
hangarPowerSwitchItem :: Power -> MenuItem
hangarPowerSwitchItem p = switchItem (capitalised (powerKey p)) (HangarPowerSwitch p) (hangarPowerSwitchRect p)

-- | A switch's word, on its rectangle: 'switchWordDx' left of its middle.
switchItem :: Text -> MenuAction -> Rect -> MenuItem
switchItem word action r = MenuItem word action (r.rectX - switchWordDx) r.rectY

-- | How far left of its rectangle's middle a switch's word stands.
switchWordDx :: Double
switchWordDx = 1.4

-- | @back@ stands on the left of the title's row.
hangarBackItem :: MenuItem
hangarBackItem = MenuItem "back" HangarBack hangarBackX hangarTitleY

-- | The word of an Upgrade (its Trader Outpost card's), and its capitalised
-- form, which switches it.
upgradeWord :: Upgrade -> Text
upgradeWord = cardWord . upgradeItem

switchWord :: Upgrade -> Text
switchWord = capitalised . upgradeWord

-- | The word that switches a Comet kind: its key capitalised.
cometSwitchWord :: CometKind -> Text
cometSwitchWord = capitalised . cometKey

capitalised :: Text -> Text
capitalised t = case T.uncons t of
  Just (c, rest) -> T.cons (toUpper c) rest
  Nothing -> ""

itemsOf :: MenuKind -> Bool -> [MenuItem]
itemsOf StartMenu withTuning = startItems withTuning
itemsOf SettingsMenu _ = settingsItems
itemsOf BreakMenu _ = breakItems
itemsOf SummaryMenu _ = summaryItems
itemsOf HangarMenu _ = hangarItems
itemsOf PauseMenu _ = pauseItems

-- | The pause menu's words (Escape in a Round): @resume@ goes on with the Round,
-- @quit@ leaves it for the start page.
pauseItems :: [MenuItem]
pauseItems = [MenuItem "resume" Resume 0 1.5, MenuItem "quit" QuitToMenu 0 (-1.5)]

-- | The line that says what to type.
hintLine :: MenuKind -> Bool -> Int -> Text
hintLine StartMenu withTuning _
  | withTuning = "Type play, hangar, settings or tuning"
  | otherwise = "Type play, hangar or settings"
hintLine BreakMenu _ stage = "Type a word to buy, or next for Stage " <> T.pack (show (stage + 1))
hintLine SummaryMenu _ _ = "Type continue to go back to the start page"
hintLine HangarMenu _ _ = "Type a word, a Capital to switch"
hintLine SettingsMenu _ _ = "Type a word, or click the bar"
hintLine PauseMenu _ _ = "Type resume or quit, or press Escape to resume"

-- | A letter typed in a menu, given its words and the typing so far: the new
-- typing and the action when the word is complete. With nothing typed, a
-- letter that starts no word does nothing. With a word begun, its expected
-- letter moves on (a complete word ends the typing and gives its action) and
-- any other letter locks it; while locked only the expected letter counts.
typeKey :: [MenuItem] -> Char -> Maybe MenuTyping -> (Maybe MenuTyping, Maybe MenuAction)
typeKey items c = \case
  Nothing -> case [ i | i <- items, T.take 1 i.itemWord == T.singleton c ] of
    i : _ -> advance i 0
    [] -> (Nothing, Nothing)
  Just t -> case [ i | i <- items, i.itemWord == t.mtWord ] of
    i : _
      | T.index i.itemWord t.mtTyped == c -> advance i t.mtTyped
      -- a word that shares the typed letters and goes on with this one takes over
      | not t.mtLocked, j : _ <- [ j | j <- items, T.take t.mtTyped j.itemWord == T.take t.mtTyped t.mtWord, T.length j.itemWord > t.mtTyped, T.index j.itemWord t.mtTyped == c ] -> advance j t.mtTyped
      | otherwise -> (Just t { mtLocked = True }, Nothing)
    [] -> (Nothing, Nothing)
  where
    advance i k
      | k + 1 >= T.length i.itemWord = (Nothing, Just i.itemAction)
      | otherwise = (Just (MenuTyping i.itemWord (k + 1) False), Nothing)

-- | The direction of a word from the ship at the middle (radians, counter-
-- clockwise from +x): the ship turns to it.
itemAngle :: MenuItem -> Double
itemAngle i = atan2 i.itemY i.itemX

-- | A rectangle: its centre and its width and height.
data Rect = Rect { rectX :: Double, rectY :: Double, rectW :: Double, rectH :: Double }
  deriving stock (Eq, Show)

inRect :: Rect -> (Double, Double) -> Bool
inRect r (x, y) = abs (x - r.rectX) <= r.rectW / 2 && abs (y - r.rectY) <= r.rectH / 2

-- | The ring (amendment A8): the Trader Outpost's and the Hangar's items are
-- Enemies on an ellipse round the ship, 'ringRx' wide and 'ringRy' high, one to
-- each item, evenly spaced along its length with a gap under the ship (so the
-- one at the top stands over the ship; the gap is that of nine Enemies at least). An Enemy's slot is 'slotW' wide and
-- 'slotH' high: its sprite at the top, its word below that, then its name, its
-- effect and its price.
ringRx, ringRy, slotW, slotH :: Double
ringRx = 21
ringRy = 7.3
slotW = 6
slotH = 5.6

-- | The places of the @n@ Enemies of a ring, from the left of the gap under the
-- ship clockwise (round to the top and down the right).
ringPlaces :: Int -> [(Double, Double)]
ringPlaces n
  | n >= 0 && n < length ringTable = ringTable !! n
  | otherwise = computeRing n

ringTable :: [[(Double, Double)]]
ringTable = [ computeRing n | n <- [0 .. 16] ]

computeRing :: Int -> [(Double, Double)]
computeRing n = [ at' (gap + fromIntegral k * (total - 2 * gap) / fromIntegral (max 1 (n - 1))) | k <- [0 .. n - 1] ]
  where
    steps = 720 :: Int
    -- the ship's side of the gap: half a step of nine, and no less for a ring of more (so the
    -- two Enemies nearest the gap keep clear of the Streak line under the ship)
    gap = max (total / (2 * fromIntegral n)) (total / 18)
    pts = [ (negate ringRx * sin t, negate ringRy * cos t) | i <- [0 .. steps], let t = 2 * pi * fromIntegral i / fromIntegral steps ]
    lens = scanl (+) 0 (zipWith (\(x0, y0) (x1, y1) -> sqrt ((x1 - x0) ^ (2 :: Int) + (y1 - y0) ^ (2 :: Int))) pts (drop 1 pts))
    total = last lens
    segs = zip3 lens (drop 1 lens) (zip pts (drop 1 pts))
    at' d = case [ (l0, l1, a, b) | (l0, l1, (a, b)) <- segs, l1 >= d ] of
      (l0, l1, (x0, y0), (x1, y1)) : _ -> let u = if l1 > l0 then (d - l0) / (l1 - l0) else 0 in (x0 + u * (x1 - x0), y0 + u * (y1 - y0))
      [] -> (0, negate ringRy)

-- | The Rect of the @i@th Enemy of a ring of @n@.
slotRect :: Int -> Int -> Rect
slotRect n i = case drop i (ringPlaces n) of
  (x, y) : _ -> Rect x y slotW slotH
  [] -> Rect 0 0 slotW slotH

-- | The direction from a slot to the ship at the middle (a unit vector), along
-- which its sprite floats and which a Comet's trail points away from.
slotDirection :: Rect -> (Double, Double)
slotDirection r = (negate r.rectX / d, negate r.rectY / d)
  where d = max 1e-9 (sqrt (r.rectX * r.rectX + r.rectY * r.rectY))

-- | The Hangar's Enemies on the ring, in the Trader Outpost's order: the four
-- Upgrades, the Comet kinds, then the Powers.
hangarSlots :: Int
hangarSlots = length [minBound .. maxBound :: Upgrade] + length builtComets + length builtPowers

-- | The place of an Upgrade's Enemy in the Hangar.
hangarCardRect :: Upgrade -> Rect
hangarCardRect u = slotRect hangarSlots (fromEnum u)

-- | The place of a Comet kind's Enemy in the Hangar.
hangarCometRect :: CometKind -> Rect
hangarCometRect k = slotRect hangarSlots (length [minBound .. maxBound :: Upgrade] + fromMaybe 0 (elemIndex k builtComets))

-- | The place of a Power's Enemy in the Hangar.
hangarPowerRect :: Power -> Rect
hangarPowerRect p = slotRect hangarSlots (length [minBound .. maxBound :: Upgrade] + length builtComets + fromMaybe 0 (elemIndex p builtPowers))

-- | The switch at the foot of an Hangar Enemy: its width and how far under the
-- slot's centre it stands (it takes the place of the price line).
switchW, switchH, switchDy :: Double
switchW = 7
switchH = 1
switchDy = 2.5

switchRectOf :: Rect -> Rect
switchRectOf r = Rect r.rectX (r.rectY - switchDy) switchW switchH

hangarCometSwitchRect :: CometKind -> Rect
hangarCometSwitchRect = switchRectOf . hangarCometRect

hangarPowerSwitchRect :: Power -> Rect
hangarPowerSwitchRect = switchRectOf . hangarPowerRect

hangarSwitchRect :: Upgrade -> Rect
hangarSwitchRect = switchRectOf . hangarCardRect

-- | The title's row of the Hangar: @back@ right of the ship and the Bolts left of it
-- (at 'hangarTitleY'), the heading over the ship and the hint line under it.
hangarBackX, hangarBoltsX, hangarTitleY, hangarHeadingY, hangarHintY :: Double
hangarBackX = 12
hangarBoltsX = -12
hangarTitleY = 0
hangarHeadingY = 3
hangarHintY = -2.9

-- | The start page's @hangar@ word and the Bolts line under it, and the
-- Round Summary's @hangar@ word (menu units).
startHangarY, startBoltsY, startNoticeY, startNoticeStep, summaryContinueY :: Double
startHangarY = 4.8
startBoltsY = 3.0
-- | The newer-version notice: its first line under the Furthest Stage, the
-- lines 'startNoticeStep' apart.
startNoticeY = 8.4
startNoticeStep = 1.2
summaryContinueY = 4.6

-- | The place of an item's Enemy in the Trader Outpost's ring (amendment A8):
-- one slot for each item, in the order of 'Item'.
cardRect :: Item -> Rect
cardRect item = slotRect (length [minBound .. maxBound :: Item]) (fromEnum item)

-- | How far a ring menu's places are moved outward as the scale goes to 0, and
-- over what distance from the middle that move builds up: it keeps the Enemies
-- and the texts clear of the ship and its Lives, which the HUD draws unscaled.
-- A place at the middle's axis does not move across it.
ringShiftX, ringShiftY, ringRampX, ringRampY :: Double
ringShiftX = 5
ringShiftY = 3
ringRampX = 4
ringRampY = 3

isRing :: MenuKind -> Bool
isRing k = k == BreakMenu || k == HangarMenu

-- | A place of a menu's units as a place in the HUD's units, in a window of
-- this aspect: the menu scale about the middle, and for a ring also the move
-- outward ('ringShiftX', 'ringShiftY').
placeUnit :: MenuKind -> Double -> (Double, Double) -> (Double, Double)
placeUnit kind aspect (x, y)
  | isRing kind = (s * x + ringShiftX * (1 - s) * ramp ringRampX x, s * y + ringShiftY * (1 - s) * ramp ringRampY y)
  | otherwise = (s * x, s * y)
  where
    s = menuScale kind aspect
    ramp w v = max (-1) (min 1 (v / w))

-- | The texts of the Break, inside the ring (menu units): the Stage cleared
-- message over the ship, the hint under it, the Lives and the Points left of it
-- ('breakInfoX') and @next@ right of it ('breakNextX', 'breakNextY').
breakLivesY, breakPointsY, breakMessageY, breakHintY, breakNextY, breakInfoX, breakNextX :: Double
breakLivesY = 0.6
breakPointsY = -0.6
breakMessageY = 3
breakHintY = -2.6
breakNextY = 0
breakInfoX = -12
breakNextX = 12

-- | The small word under the ship's centre (menu units) that names the Watermark:
-- @Points@ on the Trader Outpost, @Bolts@ in the Hangar. The Lives hang
-- under the ship and the hint line stands 2.6 (the Hangar's 2.9) below it, so the
-- word stands below the hint.
counterWordY :: Double
counterWordY = -4

-- | The margin a word's click place has beyond its text, across and down.
itemMarginW, itemMarginH :: Double
itemMarginW = 1
itemMarginH = 0.6

-- | Where a word can be clicked: its text in its brackets and a margin; an item
-- of the Trader Outpost or the Hangar, all its Enemy's slot.
itemRect :: MenuItem -> Rect
itemRect i | Buy _ <- i.itemAction = Rect i.itemX (i.itemY - slotWordDy) slotW slotH
itemRect i | HangarBuy u <- i.itemAction = hangarCardRect u
itemRect i | HangarSwitch u <- i.itemAction = hangarSwitchRect u
itemRect i | HangarCometSwitch k <- i.itemAction = hangarCometSwitchRect k
itemRect i | HangarUnlock k <- i.itemAction = hangarCometRect k
itemRect i | HangarPowerSwitch p <- i.itemAction = hangarPowerSwitchRect p
itemRect i | HangarUnlockPower p <- i.itemAction = hangarPowerRect p
itemRect i | ToggleSound <- i.itemAction = settingsRowRect soundRowY
itemRect i | ToggleTyping <- i.itemAction = settingsRowRect typingRowY
itemRect i = Rect i.itemX i.itemY (fromIntegral (T.length i.itemWord + 2) * glyphAdvance * itemTextHeight + itemMarginW) (itemTextHeight + itemMarginH)

-- | The item under a point of the menu's units, if any.
clickedItem :: [MenuItem] -> (Double, Double) -> Maybe MenuItem
clickedItem items p = case [ i | i <- items, inRect (itemRect i) p ] of
  i : _ -> Just i
  [] -> Nothing

-- | The item under a press at these fractions of the window, if any: each
-- item's place on the screen is where 'placeUnit' puts it, its size scaled.
clickedItemAt :: MenuKind -> Double -> [MenuItem] -> (Double, Double) -> Maybe MenuItem
clickedItemAt kind aspect items fr = case [ i | i <- items, inRect (shown (itemRect i)) hud ] of
  i : _ -> Just i
  [] -> Nothing
  where
    hud = toHudUnits aspect fr
    s = menuScale kind aspect
    shown r = let (x, y) = placeUnit kind aspect (r.rectX, r.rectY) in Rect x y (s * r.rectW) (s * r.rectH)

-- | How wide a menu's contents are, in its own units: the window must be this
-- wide, in units, before the menu is drawn at full size. (The Trader Outpost's
-- and the Hangar's rings are also kept in the window's height and from each
-- other by 'menuScale'.)
menuWidth :: MenuKind -> Double
menuWidth StartMenu = 22
menuWidth BreakMenu = 2 * (ringRx + slotW / 2)
menuWidth SummaryMenu = 22
menuWidth HangarMenu = 2 * (ringRx + slotW / 2)
menuWidth SettingsMenu = 22
menuWidth PauseMenu = 22

-- | The scale a menu is drawn at in a window of this aspect (width over
-- height): 1, or less when the window is too narrow for the menu's width. A
-- ring's scale keeps its Enemies inside the window, the outermost ones
-- moved outward by 'ringShiftX'.
menuScale :: MenuKind -> Double -> Double
menuScale kind aspect = max 0.01 (min 1 limit)
  where
    hw = aspect * hudViewHeight / 2
    limit
      | isRing kind = (hw - ringShiftX) / (ringRx + slotW / 2 - ringShiftX)
      | otherwise = aspect * hudViewHeight / menuWidth kind

-- | A press at these fractions of the window (from its left and from its top)
-- as a place in a menu's own units: the inverse of 'placeUnit'.
toMenuUnits :: MenuKind -> Double -> (Double, Double) -> (Double, Double)
toMenuUnits kind aspect (fx, fy)
  | isRing kind = (undo ringShiftX ringRampX hx, undo ringShiftY ringRampY hy)
  | otherwise = (hx / s, hy / s)
  where
    s = menuScale kind aspect
    (hx, hy) = toHudUnits aspect (fx, fy)
    -- the map is s v + c (1 - s) clamp (v / w): linear, steeper in the middle's ramp
    undo c w v
      | abs v >= edge = (v - signum v * c * (1 - s)) / s
      | otherwise = v / (s + c * (1 - s) / w)
      where edge = s * w + c * (1 - s)

-- | A press at these fractions of the window as a place in the HUD's units
-- (the HUD is never scaled).
toHudUnits :: Double -> (Double, Double) -> (Double, Double)
toHudUnits aspect (fx, fy) = ((fx - 0.5) * hudViewHeight * aspect, (0.5 - fy) * hudViewHeight)

-- | The "Reset progress" control of the start page.
resetRect :: Rect
resetRect = Rect 0 (-9.2) 8 1.6

-- | The Menu control of the HUD, in the HUD's units (it is not scaled): just
-- right of the Stage line ('menuGap' from its end), at the top.
menuControlRect :: Rect
menuControlRect = Rect
  (stageBlockWidth / 2 + menuGap + menuControlWidth / 2)
  (hudViewHeight / 2 - 0.6 - menuControlHeight / 2)
  menuControlWidth menuControlHeight

-- | The start page's rows (menu units, centre y): the 18 Stages and the cells'
-- size, the Furthest Stage under them, the title, the hint
-- line and, above it, the capitals line.
startCellSize, startCellGap, startLineY, furthestY, titleY, startHintY, startCapsY :: Double
startCellSize = 0.7
startCellGap = 0.25
startLineY = 11.2
furthestY = 9.8
titleY = 0
startHintY = -12
startCapsY = -10.8

-- | The Round Summary of a won Round: the radius of the ring of
-- 18 darts round the ship and the darts' size, in menu units.
summaryRingRadius, summaryDartSize :: Double
summaryRingRadius = 2.1
summaryDartSize = 0.8

-- | The Round Summary's rows (centre y): how the Round ended (large) and the
-- Furthest Stage under the 18 Stages ('startLineY'; the local build's Settings
-- button sits under the Stages' line, right of the middle, so these keep
-- clear of it), the first of the seven
-- statistics (the rest follow 'summaryStatStep' apart, downwards), the heading
-- of the Upgrades bought (their lines follow in two columns, 'summaryBoughtX'
-- either side of the middle, one step apart) and the hint line.
summaryEndedY, summaryFurthestY, summaryStatY, summaryStatStep, summaryUpgradesY, summaryBoughtX, summaryHintY :: Double
summaryEndedY = 7.6
summaryFurthestY = 6
summaryStatY = -2.8
summaryStatStep = 0.95
summaryUpgradesY = -9.45
summaryBoughtX = 5.5
summaryHintY = -12.6

-- The Settings menu ------------------------------------------------------------

-- | The Settings menu (spec "Sound" section 1): a plain list 'menuWidth' wide,
-- one row to a setting, the words in a column left of the middle and what they
-- set (a switch, the bar of the effects volume) in a column right of it, so the
-- ship at the middle stays clear. Rows, top down: Sound (master on or off),
-- Effects (@louder@ and @quieter@, over the bar), Typing (key clicks on or off),
-- a free row for Music ('settingsMusicRowY') and @back@.
settingsItems :: [MenuItem]
settingsItems =
  [ MenuItem "sound" ToggleSound settingsWordX soundRowY
  , MenuItem "louder" Louder settingsWordX louderRowY
  , MenuItem "quieter" Quieter settingsWordX quieterRowY
  , MenuItem "typing" ToggleTyping settingsWordX typingRowY
  , MenuItem "back" SettingsBack 0 settingsBackY ]

-- | The rows' places (menu units, centre y), the title and the hint line, and
-- the free slot the Music row will take.
settingsTitleY, soundRowY, louderRowY, quieterRowY, effectsLabelY, typingRowY, settingsMusicRowY, settingsBackY, settingsHintY :: Double
settingsTitleY = 9.5
soundRowY = 5.5
louderRowY = 2.6
quieterRowY = 0.2
effectsLabelY = 3.5
typingRowY = -2.6
settingsMusicRowY = -5.4
settingsBackY = -8.2
settingsHintY = -11.2

-- | Where the words stand (their middle) and the middle of the switches and the bar.
settingsWordX, settingsSwitchX :: Double
settingsWordX = -6
settingsSwitchX = 7

-- | A row of on/off: the word or a press anywhere on the row flips it.
settingsRowRect :: Double -> Rect
settingsRowRect y = Rect 0 y (menuWidth SettingsMenu) (itemTextHeight + itemMarginH)

-- | The track of an on/off row's switch.
settingsSwitchRect :: Double -> Rect
settingsSwitchRect y = Rect settingsSwitchX y 3 1

-- | The bar of the effects volume, between the two words' rows, and the width
-- of each of its 'effectsCeiling' cells.
effectsBarRect :: Rect
effectsBarRect = Rect settingsSwitchX ((louderRowY + quieterRowY) / 2) 8 1.2

effectsBarCells :: Int
effectsBarCells = 10

-- | The step a place along the bar is, at the nearest tenth, from 0 (its left end)
-- to the top (its right): a drag keeps it in that range wherever it goes.
effectsBarStep :: Double -> Int
effectsBarStep x = max 0 (min effectsBarCells (round ((x - left) / (effectsBarRect.rectW / fromIntegral effectsBarCells))))
  where left = effectsBarRect.rectX - effectsBarRect.rectW / 2

-- | A press at these fractions of the window on the bar (it has a margin of a
-- cell either side so its ends are easy to hit): the step it sets.
effectsBarHit :: Double -> (Double, Double) -> Maybe Int
effectsBarHit aspect fr
  | inRect effectsBarRect { rectW = effectsBarRect.rectW + 1, rectH = effectsBarRect.rectH + 1 } p = Just (effectsBarStep (fst p))
  | otherwise = Nothing
  where p = toMenuUnits SettingsMenu aspect fr
