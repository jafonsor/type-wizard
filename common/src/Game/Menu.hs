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
-- counts), so the first letter typed names the word ('typeKey'). A wrong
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
  , ShotAt (..)
  , menuShotFor
  , startItems
  , breakItems
  , winningItems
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
  , cardWidth
  , cardHeight
  , cardWordDy
  , MenuGroup (..)
  , menuGroup
  , groupShift
  , placeUnit
  , arcAnchor
  , sideAnchor
  , belowAnchor
  , cardRowY
  , hangarCardRect
  , hangarSwitchRect
  , hangarCometRect
  , hangarCometSwitchRect
  , hangarPowerRect
  , hangarPowerSwitchRect
  , hangarCardW
  , hangarCardH
  , hangarCardY
  , hangarCometW
  , hangarCometH
  , hangarCometY
  , hangarCometWordDy
  , hangarBoltsX
  , hangarBackX
  , hangarTitleY
  , hangarHintY
  , startHangarY
  , startBoltsY
  , startNoticeY
  , startNoticeStep
  , summaryHangarY
  , breakLivesY
  , breakPointsY
  , breakNextY
  , summaryStatStep
  , summaryBoughtX
  , hintLine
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
  , winningTitleY
  , winningRingRadius
  , winningDartSize
  , summaryEndedY
  , summaryFurthestY
  , summaryStatY
  , summaryUpgradesY
  , summaryHintY
    -- * Clicks
  , clickedItem
  ) where

import Data.Char (toUpper)
import Data.Text (Text)
import Data.Text qualified as T

import Data.List (elemIndex)
import Data.Maybe (fromMaybe)

import Game.Comet (builtComets)
import Game.Outpost (Item (..), upgradeItem)
import Game.Power (Power, builtPowers)
import Game.Save (CometKind, Upgrade (..), cometKey, powerKey)
import Game.Layout (glyphAdvance, hudViewHeight, menuControlHeight, menuControlWidth, menuGap, stageBlockWidth)

-- | The menus on the canvas: the start page, the Break, the winning screen, the
-- Round Summary and the Hangar (opened from the start page or the Summary).
data MenuKind = StartMenu | BreakMenu | WinningMenu | SummaryMenu | HangarMenu
  deriving stock (Eq, Show)

-- | What a completed word (or a click on it, or on the "Reset progress"
-- control) asks for. 'Next' starts the next Stage, 'Buy' buys an item of the
-- Trader Outpost, 'ShowSummary' opens the Round Summary and 'ToStart' leaves
-- for the start page; the Hangar's are 'OpenHangar', 'HangarBack' (return to
-- where it was opened from), 'HangarBuy' (the next permanent rank of an
-- Upgrade), 'HangarSwitch' (an owned Upgrade off or on) and 'HangarUnlock' (a
-- Comet kind) and 'HangarCometSwitch' (an unlocked Comet kind off or on),
-- 'HangarUnlockPower' (a Power) and 'HangarPowerSwitch' (an owned Power off or on); the rest are for
-- the page (start a Round, play again, open the Settings page, clear the saved
-- progress).
data MenuAction
  = Play | PlayAgain | OpenSettings | Next | Buy Item | ShowSummary | ToStart | ResetProgress
  | OpenHangar | HangarBack | HangarBuy Upgrade | HangarSwitch Upgrade | HangarUnlock CometKind
  | HangarCometSwitch CometKind | HangarUnlockPower Power | HangarPowerSwitch Power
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
menuShotFor :: MenuKind -> ShotAt -> MenuAction -> Maybe MenuShot
menuShotFor kind at action = case [ i | i <- itemsOf kind False, i.itemAction == action ] of
  i : _ | kind == BreakMenu || kind == HangarMenu ->
    let r = itemRect i in Just (MenuShot at.saNow (placeUnit kind at.saAspect (r.rectX, r.rectY)) at.saDuration)
  _ -> Nothing

-- | The text height of a menu's words (large, like the Points).
itemTextHeight :: Double
itemTextHeight = 2

-- | The start page's words: @play@, and @settings@ when the build has a
-- Settings page (the local build).
startItems :: Bool -> [MenuItem]
startItems withSettings
  | withSettings = [MenuItem "play" Play (-5) (-4.5), MenuItem "settings" OpenSettings 5 (-4.5), hangarWord]
  | otherwise = [MenuItem "play" Play 0 (-4.5), hangarWord]
  where hangarWord = MenuItem "hangar" OpenHangar 0 startHangarY

-- | The Break's words (the Trader Outpost, spec section 9): a card for @hull@
-- left of the ship and one for @repair@ right of it, the word at the top of
-- its card, and @next@ under the ship. All are listed whether or not they can
-- be bought: "Game.State.Menus" leaves out what cannot be for the typing.
breakItems :: [MenuItem]
breakItems = map cardItem [minBound .. maxBound] <> [MenuItem "next" Next 0 breakNextY]

-- | The word of an item of the Trader Outpost, at the top of its card.
cardItem :: Item -> MenuItem
cardItem item = MenuItem (cardWord item) (Buy item) r.rectX (r.rectY + cardWordDy)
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

-- | The winning screen's word: @summary@.
winningItems :: [MenuItem]
winningItems = [MenuItem "summary" ShowSummary 0 (-6.5)]

-- | The Round Summary's words: @again@ and @start@, either side of the ship.
summaryItems :: [MenuItem]
summaryItems = [MenuItem "again" PlayAgain (-6) 0, MenuItem "start" ToStart 6 0, MenuItem "hangar" OpenHangar 0 summaryHangarY]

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
hangarBuyItem u = MenuItem (upgradeWord u) (HangarBuy u) r.rectX (r.rectY + hangarWordDy)
  where r = hangarCardRect u

-- | The word that switches an owned Upgrade, on its switch.
hangarSwitchItem :: Upgrade -> MenuItem
hangarSwitchItem u = switchItem (switchWord u) (HangarSwitch u) (hangarSwitchRect u)

-- | The word that unlocks a Comet kind, at the top of its card (the Trader
-- Outpost's word for it).
hangarUnlockItem :: CometKind -> MenuItem
hangarUnlockItem k = MenuItem (cometKey k) (HangarUnlock k) r.rectX (r.rectY + hangarCometWordDy)
  where r = hangarCometRect k

-- | The word that switches an unlocked Comet kind, at the foot of its card:
-- the kind's word capitalised.
hangarCometSwitchItem :: CometKind -> MenuItem
hangarCometSwitchItem k = switchItem (cometSwitchWord k) (HangarCometSwitch k) (hangarCometSwitchRect k)

-- | The word that unlocks a Power, at the top of its card: its key (@heal@,
-- @chill@, @push@, @double@).
hangarPowerUnlockItem :: Power -> MenuItem
hangarPowerUnlockItem p = MenuItem (powerKey p) (HangarUnlockPower p) r.rectX (r.rectY + hangarCometWordDy)
  where r = hangarPowerRect p

-- | The word that switches an owned Power, at the foot of its card: its key capitalised.
hangarPowerSwitchItem :: Power -> MenuItem
hangarPowerSwitchItem p = switchItem (capitalised (powerKey p)) (HangarPowerSwitch p) (hangarPowerSwitchRect p)

-- | A switch's word, on its rectangle: 'switchWordDx' left of its middle.
switchItem :: Text -> MenuAction -> Rect -> MenuItem
switchItem word action r = MenuItem word action (r.rectX - switchWordDx) r.rectY

-- | How far left of its rectangle's middle a switch's word stands.
switchWordDx :: Double
switchWordDx = 1.3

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
itemsOf StartMenu withSettings = startItems withSettings
itemsOf BreakMenu _ = breakItems
itemsOf WinningMenu _ = winningItems
itemsOf SummaryMenu _ = summaryItems
itemsOf HangarMenu _ = hangarItems

-- | The line that says what to type.
hintLine :: MenuKind -> Bool -> Int -> Text
hintLine StartMenu withSettings _
  | withSettings = "Type play, hangar or settings"
  | otherwise = "Type play to start, or hangar"
hintLine BreakMenu _ stage = "Type a card's word to buy, or next for Stage " <> T.pack (show (stage + 1))
hintLine WinningMenu _ _ = "Type summary to see how the Round went"
hintLine SummaryMenu _ _ = "Type again for a new Round, hangar or start"
hintLine HangarMenu _ _ = "Type a card's word to buy or unlock, its capital form to switch, or back"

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

-- | A card of the Trader Outpost: its size, the gap between two, the height of
-- the arc's centre above the ship and how far above a card's centre its word
-- stands.
cardWidth, cardHeight, cardGap, cardRowY, cardWordDy :: Double
cardWidth = 9
cardHeight = 8.4
cardGap = 0.2
cardRowY = 6.6
cardWordDy = 3.0

-- | The centre of the column of side cards of the Trader Outpost and of the
-- Hangar (either side of the ship), as a distance from the middle.
breakSideX, hangarSideX :: Double
breakSideX = 17
hangarSideX = (fromIntegral hangarArcCount * (hangarCometW + cardGap) - cardGap) / 2 + cardGap + hangarCardW / 2

-- | The Hangar's cards share the ring (spec section 16): the four Upgrades'
-- cards stand two down each side of the ship, in the order of 'Upgrade' (the
-- first two on the left, upper one first), and one card of each Comet kind
-- built stands in the arc over the ship. The Upgrades' cards: size, the height
-- of the upper one's centre (the lower one's is its mirror) and how far above a
-- card's centre its word stands.
hangarCardW, hangarCardH, hangarCardY, hangarWordDy :: Double
hangarCardW = 9
hangarCardH = 10
hangarCardY = 5.1
hangarWordDy = 3.7

-- | The Comet cards (in the arc): size, the height of the arc's centre and how
-- far above a card's centre its word stands.
hangarCometW, hangarCometH, hangarCometY, hangarCometWordDy :: Double
hangarCometW = 9
hangarCometH = 6.8
hangarCometY = 5.8
hangarCometWordDy = 2.3

-- | The cards of the arc: the Comet kinds, then the Powers (spec A6: 7).
hangarArcCount :: Int
hangarArcCount = length builtComets + length builtPowers

-- | The title's row under the ship, which holds @back@ on its left and the
-- Bolts on its right, and the hint line under it.
hangarBackX, hangarBoltsX, hangarTitleY, hangarHintY :: Double
hangarBackX = -12
hangarBoltsX = 12
hangarTitleY = -10.4
hangarHintY = -12.2

-- | The place of an Upgrade's card in the Hangar: a side of the ring.
hangarCardRect :: Upgrade -> Rect
hangarCardRect u = Rect (if i < 2 then -hangarSideX else hangarSideX) (if even i then hangarCardY else -hangarCardY) hangarCardW hangarCardH
  where i = fromEnum u

-- | The place of a Comet kind's card in the Hangar: the cards of the kinds built
-- stand in a row centred over the ship.
hangarCometRect :: CometKind -> Rect
hangarCometRect k = arcRect (fromMaybe 0 (elemIndex k builtComets))

-- | The place of a Power's card: in the arc after the Comet kinds.
hangarPowerRect :: Power -> Rect
hangarPowerRect p = arcRect (length builtComets + fromMaybe 0 (elemIndex p builtPowers))

-- | The place of the arc's @i@th card, the row centred over the ship.
arcRect :: Int -> Rect
arcRect i = Rect ((fromIntegral i - (fromIntegral hangarArcCount - 1) / 2) * (hangarCometW + cardGap)) hangarCometY hangarCometW hangarCometH

-- | The switches at the foot of a Hangar card: their width, and how far under
-- the card's centre each stands and how high it is (an Upgrade's, a Comet kind's).
switchW, upgradeSwitchDy, upgradeSwitchH, cometSwitchDy, cometSwitchH :: Double
switchW = 7.6
upgradeSwitchDy = 4.1
upgradeSwitchH = 1.6
cometSwitchDy = 2.7
cometSwitchH = 1.0

-- | The place of a Comet kind's switch, at the foot of its card.
hangarCometSwitchRect :: CometKind -> Rect
hangarCometSwitchRect k = Rect r.rectX (r.rectY - cometSwitchDy) switchW cometSwitchH
  where r = hangarCometRect k

-- | The place of a Power's switch, at the foot of its card.
hangarPowerSwitchRect :: Power -> Rect
hangarPowerSwitchRect p = Rect r.rectX (r.rectY - cometSwitchDy) switchW cometSwitchH
  where r = hangarPowerRect p

-- | The place of an Upgrade's switch, at the foot of its card: where a click
-- switches it.
hangarSwitchRect :: Upgrade -> Rect
hangarSwitchRect u = Rect r.rectX (r.rectY - upgradeSwitchDy) switchW upgradeSwitchH
  where r = hangarCardRect u

-- | The start page's @hangar@ word and the Bolts line under it, and the
-- Round Summary's @hangar@ word (menu units).
startHangarY, startBoltsY, startNoticeY, startNoticeStep, summaryHangarY :: Double
startHangarY = 4.8
startBoltsY = 3.0
-- | The newer-version notice: its first line under the Furthest Stage, the
-- lines 'startNoticeStep' apart.
startNoticeY = 8.4
startNoticeStep = 1.2
summaryHangarY = 3.2

-- | The place of an item's card in the Trader Outpost's ring (spec section 16):
-- the four Upgrades' cards two down each side of the ship (@hull@ and @ward@
-- left, @drag@ and @loot@ right, the upper one first), the other five in an arc
-- over it, left to right in the order of 'Item'.
cardRect :: Item -> Rect
cardRect item
  | i < 4 = Rect (if i < 2 then -breakSideX else breakSideX) (if even i then sideUpperY else sideLowerY) cardWidth cardHeight
  | otherwise = Rect ((fromIntegral (i - 4) - 2) * (cardWidth + cardGap)) cardRowY cardWidth cardHeight
  where i = fromEnum item

-- | The gap between the arc's bottom edge ('arcAnchor') and the top edge of
-- the Trader Outpost's upper side card, and how far under the ship's middle
-- that top edge ends as the scale goes to 0 (clear of the ship and its Lives).
sideArcGap, shipClearance :: Double
sideArcGap = 0.2
shipClearance = 2

-- | The margins of 'ringGroup': how far under the arc's anchor a place still
-- counts as the arc, and how far inside a side card's inner edge a side begins.
arcMargin, sideMargin :: Double
arcMargin = 0.1
sideMargin = 0.25

-- | The heights of the upper and the lower side card of the Trader Outpost: the
-- upper one's top edge stands 'sideArcGap' under the arc's bottom edge ('arcAnchor').
sideUpperY, sideLowerY :: Double
sideUpperY = arcAnchor - sideArcGap - cardHeight / 2
sideLowerY = sideUpperY - cardHeight - cardGap

-- | The ring's groups (spec section 16): the arc over the ship, the cards down
-- each side of it and the texts under it. 'menuGroup' says which one a place
-- of a menu's units belongs to, and each is scaled by 'menuScale' about its own
-- anchor ('groupShift'), so that a window too narrow for the menu shrinks it
-- without moving a card into the ship, which the HUD draws unscaled: the bottom
-- edge of the arc stays 'arcAnchor' above the ship's middle, the inner edge of
-- the side cards 'sideAnchor' from it (as the scale goes to 0) and the top of the
-- first text under the ship 'belowAnchor' under it (HUD units).
data MenuGroup = ArcGroup | LeftGroup | RightGroup | BelowGroup
  deriving stock (Eq, Show)

arcAnchor, sideAnchor, belowAnchor :: Double
arcAnchor = 2.4
sideAnchor = 2
belowAnchor = breakLivesY + belowMargin

-- | How far above the Lives line the first text under the ship starts.
belowMargin :: Double
belowMargin = 0.5

-- | How far the Trader Outpost's side cards move down as the scale goes to 0 (the
-- Hangar's do not): their top edge goes from just under the arc to just under
-- the ship and its Lives, which the HUD draws
-- unscaled (and negative: down).
sideDrop :: MenuKind -> Double
sideDrop BreakMenu = negate (arcAnchor - sideArcGap + shipClearance)
sideDrop _ = 0

-- | The group a place of a menu's units is in. Only the Trader Outpost and the
-- Hangar have more than one.
menuGroup :: MenuKind -> (Double, Double) -> MenuGroup
menuGroup BreakMenu p = ringGroup False breakSideX cardWidth p
menuGroup HangarMenu p = ringGroup True hangarSideX hangarCardW p
menuGroup _ _ = BelowGroup

-- | The group of a place in a ring menu whose side cards are centred 'sideX'
-- from the middle and 'cardW' wide: the arc is from just under its anchor up,
-- a side is beyond the cards' inner edge less a margin. Where the two meet (a
-- place high and far out) the Hangar's side wins ('sideFirst') and the Trader
-- Outpost's arc does.
ringGroup :: Bool -> Double -> Double -> (Double, Double) -> MenuGroup
ringGroup sideFirst sideX cardW (x, y)
  | sideFirst, Just g <- side = g
  | y >= arcAnchor - arcMargin = ArcGroup
  | Just g <- side = g
  | otherwise = BelowGroup
  where
    sideSplit = sideX - cardW / 2 - sideMargin
    side
      | x < -sideSplit = Just LeftGroup
      | x > sideSplit = Just RightGroup
      | otherwise = Nothing

-- | How far a group is moved at a scale (0 at full size): what keeps its edge
-- at its anchor as the scale shrinks about the middle.
groupShift :: MenuKind -> Double -> MenuGroup -> (Double, Double)
groupShift kind s = \case
  ArcGroup -> (0, arcAnchor * (1 - s))
  LeftGroup -> (-sideAnchor * (1 - s), sideDrop kind * (1 - s))
  RightGroup -> (sideAnchor * (1 - s), sideDrop kind * (1 - s))
  BelowGroup | kind == BreakMenu -> (0, belowAnchor * (1 - s))
  BelowGroup -> (0, 0)

-- | A place of a menu's units as a place in the HUD's units, in a window of
-- this aspect.
placeUnit :: MenuKind -> Double -> (Double, Double) -> (Double, Double)
placeUnit kind aspect (x, y) = (s * x + dx, s * y + dy)
  where
    s = menuScale kind aspect
    (dx, dy) = groupShift kind s (menuGroup kind (x, y))

-- | The Lives line, the Points line, the Stage cleared message, its hint line
-- and the word @next@, under the ship in the Break; @next@ ends 0.1 above the
-- Streak line of the HUD, which stands on the Charge at the bottom of the screen.
breakLivesY, breakPointsY, breakMessageY, breakHintY, breakNextY :: Double
breakLivesY = -3
breakPointsY = -4.2
breakMessageY = -6.1
breakHintY = -7.7
breakNextY = -9.5

-- | The margin a word's click place has beyond its text, across and down.
itemMarginW, itemMarginH :: Double
itemMarginW = 1
itemMarginH = 0.6

-- | Where a word can be clicked: its text and a margin; an item of the Trader
-- Outpost, all its card.
itemRect :: MenuItem -> Rect
itemRect i | Buy it <- i.itemAction = cardRect it
itemRect i | HangarBuy u <- i.itemAction = hangarCardRect u
itemRect i | HangarSwitch u <- i.itemAction = hangarSwitchRect u
itemRect i | HangarCometSwitch k <- i.itemAction = hangarCometSwitchRect k
itemRect i | HangarUnlock k <- i.itemAction = hangarCometRect k
itemRect i | HangarPowerSwitch p <- i.itemAction = hangarPowerSwitchRect p
itemRect i | HangarUnlockPower p <- i.itemAction = hangarPowerRect p
itemRect i = Rect i.itemX i.itemY (fromIntegral (T.length i.itemWord) * glyphAdvance * itemTextHeight + itemMarginW) (itemTextHeight + itemMarginH)

-- | The item under a point of the menu's units, if any.
clickedItem :: [MenuItem] -> (Double, Double) -> Maybe MenuItem
clickedItem items p = case [ i | i <- items, inRect (itemRect i) p ] of
  i : _ -> Just i
  [] -> Nothing

-- | How wide a menu's contents are, in its own units: the window must be this
-- wide, in units, before the menu is drawn at full size. (The Trader Outpost's
-- and the Hangar's rings are also kept in the window's height and from each
-- other by 'menuScale'.)
menuWidth :: MenuKind -> Double
menuWidth StartMenu = 18
menuWidth BreakMenu = 5 * cardWidth + 4 * cardGap
menuWidth WinningMenu = 20
menuWidth SummaryMenu = 22
menuWidth HangarMenu = 2 * (hangarSideX + hangarCardW / 2)

-- | The scale a menu is drawn at in a window of this aspect (width over
-- height): 1, or less when the window is too narrow for the menu's width. A
-- ring's scale also keeps its cards inside the window: the arc's width, the side
-- cards' outer edge (moved by 'groupShift') and, for the Trader Outpost, the
-- bottom of its lower side cards, which stay above the HUD's Charge bar
-- ('breakMinScale').
menuScale :: MenuKind -> Double -> Double
menuScale kind aspect = max 0.01 (minimum (1 : limits))
  where
    hw = aspect * hudViewHeight / 2
    side e = (hw - sideAnchor) / (e - sideAnchor)
    limits = case kind of
      BreakMenu ->
        [ hw / (menuWidth BreakMenu / 2)
        , side (breakSideX + cardWidth / 2)
        , breakMinScale ]
      HangarMenu ->
        [ hw / ((fromIntegral hangarArcCount * (hangarCometW + cardGap) - cardGap) / 2)
        , side (hangarSideX + hangarCardW / 2) ]
      _ -> [ aspect * hudViewHeight / menuWidth kind ]

-- | The scale limit that keeps the Trader Outpost's lower side cards above the
-- HUD's Charge bar (the Charge bar's squares are 'Game.Layout.chargeSquare'
-- high). It is a scale, not a height, and the HUD has no constant for it: a
-- tuned value kept here.
breakMinScale :: Double
breakMinScale = 0.68

-- | A press at these fractions of the window (from its left and from its top)
-- as a place in a menu's own units: the inverse of 'placeUnit'.
toMenuUnits :: MenuKind -> Double -> (Double, Double) -> (Double, Double)
toMenuUnits kind aspect (fx, fy) = case [ u | g <- [ArcGroup, LeftGroup, RightGroup, BelowGroup], let u = unplace g, menuGroup kind u == g ] of
  u : _ -> u
  [] -> unplace BelowGroup
  where
    s = menuScale kind aspect
    (hx, hy) = toHudUnits aspect (fx, fy)
    unplace g = let (dx, dy) = groupShift kind s g in ((hx - dx) / s, (hy - dy) / s)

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

-- | The winning screen: its title (above the ship), the radius of the ring of
-- 18 darts round the ship and the darts' size, in menu units.
winningTitleY, winningRingRadius, winningDartSize :: Double
winningTitleY = 7
winningRingRadius = 3.6
winningDartSize = 1.1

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
