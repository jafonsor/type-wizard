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
  , startItems
  , breakItems
  , winningItems
  , summaryItems
  , hangarItems
  , hangarBuyItem
  , hangarSwitchItem
  , hangarUnlockItem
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
  , cardsAnchor
  , belowAnchor
  , cardsShift
  , belowShift
  , cardRowY
  , hangarCardRect
  , hangarSwitchRect
  , hangarCometRect
  , hangarCardW
  , hangarCardH
  , hangarCardY
  , hangarCometW
  , hangarCometH
  , hangarCometY
  , hangarCometWordDy
  , hangarUpperAnchor
  , hangarLowerAnchor
  , hangarUpperShift
  , hangarLowerShift
  , hangarBoltsX
  , hangarBackX
  , hangarTitleY
  , hangarHintY
  , startHangarY
  , startBoltsY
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
  , streakLineY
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
import Game.Save (CometKind, Upgrade (..), cometKey)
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
-- Comet kind); the rest are for
-- the page (start a Round, play again, open the Settings page, clear the saved
-- progress).
data MenuAction
  = Play | PlayAgain | OpenSettings | Next | Buy Item | ShowSummary | ToStart | ResetProgress
  | OpenHangar | HangarBack | HangarBuy Upgrade | HangarSwitch Upgrade | HangarUnlock CometKind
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
  <> [ hangarUnlockItem k | k <- builtComets ]
  <> [ hangarBackItem ]

-- | The word that buys the next rank of an Upgrade in the Hangar, at the top of its card.
hangarBuyItem :: Upgrade -> MenuItem
hangarBuyItem u = MenuItem (upgradeWord u) (HangarBuy u) r.rectX (r.rectY + hangarWordDy)
  where r = hangarCardRect u

-- | The word that switches an owned Upgrade, on its switch.
hangarSwitchItem :: Upgrade -> MenuItem
hangarSwitchItem u = MenuItem (switchWord u) (HangarSwitch u) (r.rectX - 1.3) r.rectY
  where r = hangarSwitchRect u

-- | The word that unlocks a Comet kind, at the top of its card (the Trader
-- Outpost's word for it).
hangarUnlockItem :: CometKind -> MenuItem
hangarUnlockItem k = MenuItem (cometKey k) (HangarUnlock k) r.rectX (r.rectY + hangarCometWordDy)
  where r = hangarCometRect k

-- | @back@ stands on the left of the title's row.
hangarBackItem :: MenuItem
hangarBackItem = MenuItem "back" HangarBack hangarBackX hangarTitleY

-- | The word of an Upgrade (its Trader Outpost card's), and its capitalised
-- form, which switches it.
upgradeWord :: Upgrade -> Text
upgradeWord = cardWord . upgradeItem

switchWord :: Upgrade -> Text
switchWord u = case T.uncons (upgradeWord u) of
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
-- the row's centre above the ship and how far above a card's centre its word
-- stands.
cardWidth, cardHeight, cardGap, cardRowY, cardWordDy :: Double
cardWidth = 9
cardHeight = 8.4
cardGap = 0.2
cardRowY = 5.7
cardWordDy = 3.0

-- | The Hangar's cards: four of the Upgrades in one row above the ship, in the
-- order of 'Upgrade', and one of each Comet kind built in one row under it (the
-- row is centred, 'hangarCometRect'). The Upgrades' cards: size, the height of
-- the row's centre and how far above a card's centre its word stands.
hangarCardW, hangarCardH, hangarCardY, hangarWordDy :: Double
hangarCardW = 9
hangarCardH = 10
hangarCardY = 6.5
hangarWordDy = 3.7

-- | The Comet cards (under the ship): size, the height of the row's centre and
-- how far above a card's centre its word stands.
hangarCometW, hangarCometH, hangarCometY, hangarCometWordDy :: Double
hangarCometW = 9
hangarCometH = 6.8
hangarCometY = -5.5
hangarCometWordDy = 2.3

-- | The title's row under the Comet cards, which holds @back@ on its left and
-- the Bolts on its right, and the hint line under it.
hangarBackX, hangarBoltsX, hangarTitleY, hangarHintY :: Double
hangarBackX = -12
hangarBoltsX = 12
hangarTitleY = -10.4
hangarHintY = -12.2

-- | The Hangar draws its Upgrade cards and what is under the ship in two groups,
-- each scaled by 'menuScale' about its own anchor (as the Break does, see
-- 'cardsAnchor'), so that a window too narrow for the menu shrinks them without
-- moving them into the ship, which the HUD draws unscaled: the bottom edge of the
-- Upgrade cards stays 'hangarUpperAnchor' above the ship's middle and the top of
-- the Comet cards 'hangarLowerAnchor' under it (HUD units).
hangarUpperAnchor, hangarLowerAnchor :: Double
hangarUpperAnchor = hangarCardY - hangarCardH / 2
hangarLowerAnchor = hangarCometY + hangarCometH / 2

-- | How far the two groups are moved from the middle at a scale (0 at full size).
hangarUpperShift, hangarLowerShift :: Double -> Double
hangarUpperShift s = hangarUpperAnchor * (1 - s)
hangarLowerShift s = hangarLowerAnchor * (1 - s)

-- | The place of an Upgrade's card in the Hangar.
hangarCardRect :: Upgrade -> Rect
hangarCardRect u = Rect ((fromIntegral (fromEnum u) - 1.5) * (hangarCardW + cardGap)) hangarCardY hangarCardW hangarCardH

-- | The place of a Comet kind's card in the Hangar: the cards of the kinds built
-- stand in a row centred under the ship.
hangarCometRect :: CometKind -> Rect
hangarCometRect k = Rect ((fromIntegral i - (fromIntegral (length builtComets) - 1) / 2) * (hangarCometW + cardGap)) hangarCometY hangarCometW hangarCometH
  where i = fromMaybe 0 (elemIndex k builtComets)

-- | The place of an Upgrade's switch, at the foot of its card: where a click
-- switches it.
hangarSwitchRect :: Upgrade -> Rect
hangarSwitchRect u = Rect r.rectX (r.rectY - 4.1) 7.6 1.6
  where r = hangarCardRect u

-- | The start page's @hangar@ word and the Bolts line under it, and the
-- Round Summary's @hangar@ word (menu units).
startHangarY, startBoltsY, summaryHangarY :: Double
startHangarY = 4.8
startBoltsY = 3.0
summaryHangarY = 3.2

-- | The place of an item's card: the cards stand in one row above the ship, in
-- the order of 'Item' (the four Upgrades, @repair@, @bomb@, then the three Comet
-- kinds), the nine in a row centred over the ship.
cardRect :: Item -> Rect
cardRect item = Rect ((fromIntegral (fromEnum item) - fromIntegral (fromEnum (maxBound :: Item)) / 2) * (cardWidth + cardGap)) cardRowY cardWidth cardHeight

-- | The Break draws the cards in one group and the texts under the ship in
-- another, each scaled by 'menuScale' about its own anchor, so that a window
-- too narrow for the menu shrinks them without moving them into the ship (which
-- the HUD draws unscaled): the bottom edge of the cards stays 'cardsAnchor'
-- above the ship's middle and the top of the first text 'belowAnchor' under it
-- (HUD units). The ship, its Streak Meter and Lives fit between the two.
cardsAnchor, belowAnchor :: Double
cardsAnchor = cardRowY - cardHeight / 2
belowAnchor = breakLivesY + 0.5

-- | How far the Break's cards, and its texts under the ship, are moved up or
-- down from the middle at a scale (0 at full size): what keeps their edge at
-- its anchor as the scale shrinks about the middle.
cardsShift, belowShift :: Double -> Double
cardsShift s = cardsAnchor * (1 - s)
belowShift s = belowAnchor * (1 - s)

-- | The Lives line, the Points line, the Stage cleared message, its hint line
-- and the word @next@, under the ship in the Break; @next@ ends 0.1 above the
-- Streak line of the HUD, which stands on the Charge at the bottom of the screen.
breakLivesY, breakPointsY, breakMessageY, breakHintY, breakNextY :: Double
breakLivesY = -3
breakPointsY = -4.2
breakMessageY = -6.1
breakHintY = -7.7
breakNextY = -9.5

-- | Where a word can be clicked: its text and a margin; an item of the Trader
-- Outpost, all its card.
itemRect :: MenuItem -> Rect
itemRect i | Buy it <- i.itemAction = cardRect it
itemRect i | HangarBuy u <- i.itemAction = hangarCardRect u
itemRect i | HangarSwitch u <- i.itemAction = hangarSwitchRect u
itemRect i | HangarUnlock k <- i.itemAction = hangarCometRect k
itemRect i = Rect i.itemX i.itemY (fromIntegral (T.length i.itemWord) * glyphAdvance * itemTextHeight + 1) (itemTextHeight + 0.6)

-- | The item under a point of the menu's units, if any.
clickedItem :: [MenuItem] -> (Double, Double) -> Maybe MenuItem
clickedItem items p = case [ i | i <- items, inRect (itemRect i) p ] of
  i : _ -> Just i
  [] -> Nothing

-- | How wide a menu's contents are, in its own units: the window must be this
-- wide, in units, before the menu is drawn at full size.
menuWidth :: MenuKind -> Double
menuWidth StartMenu = 18
menuWidth BreakMenu = cards * cardWidth + (cards - 1) * cardGap
  where cards = fromIntegral (fromEnum (maxBound :: Item)) + 1
menuWidth WinningMenu = 20
menuWidth SummaryMenu = 22
menuWidth HangarMenu = 38

-- | The scale a menu is drawn at in a window of this aspect (width over
-- height): 1, or less when the window is too narrow for the menu's width.
menuScale :: MenuKind -> Double -> Double
menuScale kind aspect = max 0.01 (min 1 (aspect * hudViewHeight / menuWidth kind))

-- | A press at these fractions of the window (from its left and from its top)
-- as a place in a menu's own units.
toMenuUnits :: MenuKind -> Double -> (Double, Double) -> (Double, Double)
toMenuUnits kind aspect (fx, fy) =
  ((fx - 0.5) * hudViewHeight * aspect / s, (hy - shift) / s)
  where
    s = menuScale kind aspect
    hy = (0.5 - fy) * hudViewHeight
    -- the Break moves its cards and its lower texts as 'cardsShift' says
    shift = case kind of
      BreakMenu | hy >= 0 -> cardsShift s
      BreakMenu -> belowShift s
      HangarMenu | hy >= 0 -> hangarUpperShift s
      HangarMenu -> hangarLowerShift s
      _ -> 0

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
-- size, the Furthest Stage under them, the title, Streak and Bonus, the hint
-- line and, above it, the capitals line.
startCellSize, startCellGap, startLineY, furthestY, titleY, streakLineY, startHintY, startCapsY :: Double
startCellSize = 0.7
startCellGap = 0.25
startLineY = 11.2
furthestY = 9.8
titleY = 0
streakLineY = -7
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
