-- | The menus of the scene (spec section 16), drawn in the overlay: the start
-- page and the Break, and the Menu control of the HUD. "Game.Menu" says what
-- is where and how big; this module draws it. A menu's nodes sit in a 'Group'
-- scaled by 'menuScale' (1 unless the window is too narrow for the menu's
-- width), so a menu is in its own units and shrinks as a whole.
--
-- Every typable word is drawn in square brackets ('bracketedWord'), bright white,
-- its letters typed in gold and, when a wrong letter has locked the word, the
-- letter expected in the Lock colour; the other text is dimmed. The Trader
-- Outpost and the Hangar are a ring of Enemies, one for each item (amendment A8). The ship at the middle is the world's
-- Player and turns to the word being typed.
module Game.Scene.Menu
  ( startNodes
  , breakNodes
  , summaryNodes
  , hangarNodes
  , settingsNodes
  , pausedNodes
  , pauseMenuNodes
  , menuControlNodes
  , menuShotNodes
  , goldColour
  ) where

import Data.Maybe (fromMaybe)
import Data.Text qualified as T
import Renderer

import Game.Comet (builtComets, freezeCometAt, jackpotAt, shockwavePushAt)
import Game.Layout (glyphAdvance, hudTextHeight, hudViewHeight, spriteSize)
import Game.Menu
import Game.Outpost (Item (..), Stock (..), cometOf, extraCap, extraOf, itemOfComet, ranksOf, rankLimit, price, verdict, WhyNot (..))
import Game.Scene.Hull (bombIcon, cometNodes, powerIcon, powerRing)
import Game.Power (Power (PushBack))
import Game.Power qualified as P
import Game.Hangar qualified as Hangar
import Game.Outpost (upgradeItem)
import Data.Map.Strict qualified as Map
import Data.Set qualified as Set
import Game.Save (CometKind (..), Save (..), SoundPrefs (..), Upgrade (..), cometOn, powerOn, newerSaveNoticeLines, ownedRank, upgradeOn)
import Game.Scene.Paint
import Game.Settings (Settings (..))
import Game.State (GameState (..), RoundResult (..), capsLineAt, stockOf)
import Game.Summary (endedText, furthestRow, stagesPassed, summaryRows, upgradesActive)

-- | The colour of the Furthest Stage once a Round was won.
goldColour :: Colour
goldColour = Colour 1 0.82 0.25 1

-- | The start page: the 18 Stages in a line with the Furthest Stage under
-- them, the title either side of the ship, the words, the
-- "Reset progress" control, the capitals line and the hint line.
startNodes :: Settings -> Frame -> GameState -> [Node]
startNodes cfg frame st = [Group (Transform (V2 0 0) 0 (V2 s s)) nodes]
  where
    s = realToFrac (menuScale StartMenu (realToFrac frame.viewport.aspect))
    sv = st.savedProgress
    reached n = sv.won || maybe False (>= n) sv.furthestStage
    cellW = startCellSize + startCellGap
    cells =
      [ Square (at (V2 (f ((fromIntegral n - 9.5) * cellW)) (f startLineY)) (f startCellSize) (f startCellSize))
          (if sv.won then goldColour else if reached n then stageColour cfg n else trackColour)
      | n <- [1 .. 18 :: Int] ]
    furthest = case furthestRow sv of
      Just (_, label, shown) ->
        [ textLine AnchorCentre 0 furthestY hudTextHeight (if sv.won then goldColour else plain) (T.unpack (label <> ": " <> shown)) ]
      Nothing -> []
    title =
      [ textLine AnchorRight (-2.5) titleY itemTextHeight plain "TYPE"
      , textLine AnchorLeft 2.5 titleY itemTextHeight plain "WIZARD" ]
    reset =
      framed resetRect (if st.resetArmed then red else muted)
      <> [ textLine AnchorCentre resetRect.rectX resetRect.rectY hudTextHeight (if st.resetArmed then red else muted)
             (if st.resetArmed then "Really reset?" else "Reset progress") ]
    notice = [ textLine AnchorCentre 0 (startNoticeY - fromIntegral n * startNoticeStep) hudTextHeight red (T.unpack line)
             | st.saveNewer, (n, line) <- zip [0 :: Int ..] newerSaveNoticeLines ]
    nodes = cells <> furthest <> notice <> title <> concatMap (itemNodes cfg st) (startItems st.tuningWord) <> reset
      <> [ textLine AnchorCentre 0 startBoltsY hudTextHeight goldColour ("Bolts " <> show sv.bolts) ]
      <> [ textLine AnchorCentre 0 startCapsY hudTextHeight red msg | Just msg <- [capsLineAt st frame.time] ]
      <> [ textLine AnchorCentre 0 startHintY hudTextHeight muted (T.unpack (hintLine StartMenu st.tuningWord 0)) ]
    plain = hexColour cfg.letterDefaultColour

-- | The Settings menu: its title, the words with their switches and the effects
-- bar (a frame, filled up to the step), the free row for Music left empty, and
-- the hint line, in a group scaled by 'menuScale' as the start page is.
settingsNodes :: Settings -> Frame -> GameState -> [Node]
settingsNodes cfg frame st = [Group (Transform (V2 0 0) 0 (V2 s s)) nodes]
  where
    s = realToFrac (menuScale SettingsMenu (realToFrac frame.viewport.aspect))
    prefs = st.savedProgress.sound
    nodes = concatMap (itemNodes cfg st) settingsItems
      <> [ textLine AnchorCentre 0 settingsTitleY 1.4 dimColour "Settings" ]
      <> toggle soundRowY prefs.masterOn
      <> toggle typingRowY prefs.typingOn
      <> bar
      <> [ textLine AnchorCentre 0 settingsHintY hudTextHeight muted (T.unpack (hintLine SettingsMenu False 0)) ]
    -- a switch: a frame round a track with its knob right when on, left (dimmed) when off
    toggle y on =
      framed r colour
      <> [ Square (at (V2 (f r.rectX) (f y)) 1.8 0.3) colour
         , Square (at (V2 (f (r.rectX + (if on then 0.6 else -0.6))) (f y)) 0.45 0.45) (if on then lifeColour else dimColour) ]
      where
        r = settingsSwitchRect y
        colour = if on then wordWhite else dimColour
    bar =
      framed effectsBarRect colour
      <> [ Square (at (V2 (f (left + w / 2)) (f effectsBarRect.rectY)) (f w) (f (effectsBarRect.rectH - 0.4))) lifeColour | prefs.effectsStep > 0 ]
      <> [ textLine AnchorCentre effectsBarRect.rectX effectsLabelY hudTextHeight dimColour ("Effects " <> show prefs.effectsStep <> "/" <> show effectsBarCells) ]
      where
        colour = if prefs.effectsStep > 0 then wordWhite else dimColour
        left = effectsBarRect.rectX - effectsBarRect.rectW / 2 + 0.2
        w = (effectsBarRect.rectW - 0.4) * fromIntegral prefs.effectsStep / fromIntegral effectsBarCells

-- | The Break, the Trader Outpost (amendment A8): an Enemy for each item on a
-- ring round the ship (its sprite, its word in brackets under it, then its name
-- with the ranks bought, its effect and its price, or why it cannot be bought),
-- and inside the ring the Stage cleared message over the ship, the Lives and
-- the Points left of it, the word @next@ right of it and the line saying what to
-- type. The ship and the rest of the HUD are drawn under it.
breakNodes :: Settings -> Frame -> GameState -> [Node]
breakNodes cfg frame st =
  concat [ cardNodes cfg frame st cards i | i <- cards, maybe True (\p -> powerOn p st.savedProgress || p `Set.notMember` st.savedProgress.ownedPowers) (extraOf i) ]
  <> concat
    [ placedAt BreakMenu frame (x, y) [textLine AnchorCentre x y h col str]
    | (x, y, h, col, str) <-
        [ (0, breakMessageY, 1.4, stageColour cfg st.currentStage, "Stage " <> show st.currentStage <> " cleared")
        , (0, breakHintY, hudTextHeight, dimColour, T.unpack (hintLine BreakMenu False st.currentStage))
        , (breakInfoX, breakLivesY, hudTextHeight, dimColour, "Lives " <> show st.lives <> " of " <> show st.maxLives)
        , (0, counterWordY, smallHeight, goldColour, "Points") ] ]
  <> concat [ placedAt BreakMenu frame (i.itemX, i.itemY) (itemNodes cfg st i) | i <- breakItemsFor cards, i.itemAction == Next ]
  where cards = outpostCards st.savedProgress

-- | The nodes (in a menu's units) placed where a ring menu puts the place given:
-- scaled by the menu's scale and moved as 'placeUnit' says.
placedAt :: MenuKind -> Frame -> (Double, Double) -> [Node] -> [Node]
placedAt kind frame (x, y) nodes = [ Group (Transform (V2 (f (px - s * x)) (f (py - s * y))) 0 (V2 (f s) (f s))) nodes ]
  where
    asp = realToFrac frame.viewport.aspect
    s = menuScale kind asp
    (px, py) = placeUnit kind asp (x, y)

-- | The dimmed colour of the text that is not a typable word.
dimColour :: Colour
dimColour = hexColour "#7d8590"

-- | The bright white of a typable word.
wordWhite :: Colour
wordWhite = hexColour "#ffffff"

-- | How bright an item's Enemy is drawn (amendment A9): as it is, muted to 40% grey
-- when the Player cannot pay for it, or dimmed when it is not for sale (maxed, owned,
-- full, held).
data Tone = Bright | Muted | Dimmed
  deriving stock (Eq)

-- | A colour as the tone draws it.
toneColour :: Settings -> Tone -> Colour -> Colour
toneColour cfg = \case
  Bright -> id
  Muted -> const (withAlpha (realToFrac cfg.unaffordablePercent / 100) dimColour)
  Dimmed -> const dimColour

-- | The tone of an Enemy by what stops its purchase: nothing, the money, or anything else.
toneOf :: Bool -> Bool -> Tone
toneOf buyable poor
  | buyable = Bright
  | poor = Muted
  | otherwise = Dimmed

-- | An Enemy's nodes shifted sideways by its shake.
shaken :: Settings -> Frame -> GameState -> T.Text -> [Node] -> [Node]
shaken cfg frame st w ns = case shakeOffset cfg frame.time st.menuShakes w of
  0 -> ns
  dx -> [Group (Transform (V2 (f dx) 0) 0 (V2 1 1)) ns]

-- | How an item's Enemy looks (amendment A8): a Power Enemy (a dart in a ring of
-- its colour with its icon above), a Comet (a round head with its icon, its trail
-- away from the ship) or a supply pod with the item's own icon.
data Look = PowerLook Power | CometLook CometKind | PodLook Item

-- | Rows of a slot, above or under its centre: the sprite, the icon over a Power's
-- dart, the lines of text (their height).
spriteDy, iconDy, nameDy, effectDy, priceDy, smallHeight :: Double
spriteDy = 1.75
iconDy = 2.65
nameDy = -0.8
effectDy = -1.65
priceDy = -2.5
smallHeight = 0.62

-- | The sprite of an item's Enemy, floating, or its blast.
spriteNodes :: Settings -> Frame -> GameState -> Int -> Rect -> T.Text -> Look -> Tone -> [Node]
spriteNodes cfg frame st idx r word look tone = case [ b | b <- st.menuBlasts, b.mbWord == word, t >= b.mbStart, t < blastEnd cfg b ] of
  b : _ -> burst ((t - b.mbStart) / cfg.explodeReturnTime)
  [] -> sprite
  where
    t = frame.time
    (dx, dy) = slotDirection r
    off = floatOffset cfg t idx
    cx = r.rectX + dx * off
    cy = r.rectY + dy * off
    hot = toneColour cfg tone
    toward = directionOf (atan2 dy dx)
    sprite = case look of
      PowerLook p ->
        [ Sprite (at (V2 (f cx) (f (cy + spriteDy))) 0.8 0.8) Dart toward (hot (stageColour cfg 1))
        , powerRing (V2 (f cx) (f (cy + spriteDy))) 0.55 (hot (powerColour p)) 0.9
        , powerIcon p (V2 (f cx) (f (cy + iconDy))) 0.09 (hot (powerColour p)) ]
      CometLook k ->
        let c = V2 (f cx) (f (cy + spriteDy + 0.15))
            k' = 0.5 :: Float
            V2 x y = c
        in [ Group (Transform (V2 (x * (1 - k')) (y * (1 - k'))) 0 (V2 k' k'))
               [ cometNodes k c (realToFrac (atan2 dy dx)) (hot (cometColour k)) True (hexColour cfg.backgroundColour) ] ]
      PodLook item ->
        cardIcon cfg item cx (cy + spriteDy + 0.15) tone
    -- the blast: sparks flying out from the sprite's middle and fading
    burst u =
      [ Square (at (V2 (f (r.rectX + d * cos a)) (f (r.rectY + spriteDy + d * sin a))) (f (0.22 * (1 - u))) (f (0.22 * (1 - u))))
          (withAlpha (realToFrac (1 - u)) (if even k then goldColour else wordWhite))
      | k <- [0 .. 15 :: Int]
      , let a = 2 * pi * fromIntegral k / 16
            d = (0.3 + 2.2 * (1 - (1 - u) * (1 - u))) * (if odd k then 0.65 else 1) ]

-- | One item's Enemy of the Trader Outpost. An item that cannot be bought is dimmed
-- and says why where the price stands.
cardNodes :: Settings -> Frame -> GameState -> [Item] -> Item -> [Node]
cardNodes cfg frame st cards item =
  ringSlot BreakMenu frame r $ shaken cfg frame st word.itemWord
    ( spriteNodes cfg frame st idx r word.itemWord look tone
    <> wordNode cfg st word.itemWord word.itemX word.itemY (toneColour cfg tone wordWhite)
    <> [ line nameDy dimColour nameText
       , line effectDy dimColour effect
       , line priceDy (if forSale then goldColour else dimColour) priceText ] )
  where
    r = cardRectIn cards item
    idx = fromEnum item
    cx = r.rectX
    cy = r.rectY
    cfgNow = st.liveSettings
    stock = stockOf st
    verdictNow = verdict cfgNow stock item
    buyable = verdictNow == Nothing
    -- the price stays at normal brightness while the Player could still buy it
    forSale = verdictNow `elem` [Nothing, Just NotEnoughPoints]
    tone = toneOf buyable (verdictNow == Just NotEnoughPoints)
    word = cardItemIn cards item
    line dy col str = textLine AnchorCentre cx (cy + dy) smallHeight col str
    look = case item of
      ShockwaveItem -> CometLook Shockwave
      FreezeItem -> CometLook Freeze
      JackpotItem -> CometLook Jackpot
      _ | Just p <- extraOf item -> PowerLook p
      _ -> PodLook item
    priceText = case verdictNow of
      Nothing -> show (price cfgNow stock item) ++ " Points"
      Just NotEnoughPoints -> show (price cfgNow stock item) ++ " Points"
      Just FullyRanked -> labelText LMaxed
      Just NoEmptyLife -> labelText LFull
      Just HoldingMax
        | Just _ <- extraOf item -> labelText (LHeld stock.stExtras (extraCap cfgNow))
        | otherwise -> labelText (LHeld stock.stBombs cfgNow.bombsHeld)
      Just NotUnlocked
        | Just k <- cometOf item, k `Set.member` st.savedProgress.unlockedComets -> "Off in Hangar"
        | otherwise -> "Unlock in Hangar"
    (name, effect) = cardTexts cfgNow (ranksOf stock item) item
    nameText = case (item, rankLimit cfgNow item) of
      (Bomb, _) -> name ++ " held " ++ show stock.stBombs ++ "/" ++ show cfgNow.bombsHeld
      (_, Just limit) | Just k <- cometOf item -> if Map.member k stock.stComets then name ++ " " ++ show (ranksOf stock item) ++ "/" ++ show limit else name
      (_, Just limit) -> name ++ " " ++ show (ranksOf stock item) ++ "/" ++ show limit
      _ -> name

withAlpha :: Float -> Colour -> Colour
withAlpha a (Colour r g b _) = Colour r g b a

-- | An Enemy's nodes (in the menu's units) placed where the ring puts its slot.
ringSlot :: MenuKind -> Frame -> Rect -> [Node] -> [Node]
ringSlot kind frame r = placedAt kind frame (r.rectX, r.rectY)

-- | A card's name and its effect, given the ranks of its kind bought (the Trader
-- Outpost's and the Hangar's).
cardTexts :: Settings -> Int -> Item -> (String, String)
cardTexts cfgNow ranksNow = \case
  ShockwaveItem -> ("Shockwave", "Pushes " ++ shown (shockwavePushAt cfgNow ranksNow) ++ " units")
  FreezeItem -> ("Freeze", "Stops " ++ shown (freezeCometAt cfgNow ranksNow) ++ " s")
  JackpotItem -> ("Jackpot", "Doubles " ++ shown (jackpotAt cfgNow ranksNow) ++ " s")
  Hull -> ("Maximum Life", "+" ++ show cfgNow.lifePerRank ++ " Life, empty")
  Ward -> ("Grace Period", "+" ++ shown cfgNow.gracePerRank ++ " s of Grace")
  Drag -> ("Slower Enemies", "-" ++ shown cfgNow.slowerPerRank ++ "% Enemy speed")
  Loot -> ("More Points", "+" ++ shown cfgNow.pointsPerRank ++ "% Points")
  Repair -> ("Repair", "Fills one Life")
  Bomb -> ("Bomb", "Blasts a circle")
  HealItem -> ("Medic Enemy", "+1 next Stage")
  ChillItem -> ("Freeze Enemy", "+1 next Stage")
  PushItem -> ("Push Enemy", "+1 next Stage")
  DoubleItem -> ("Double Enemy", "+1 next Stage")
  where
    shown :: Double -> String
    shown v = let n = fromIntegral (round (v * 100) :: Int) / 100 :: Double
              in if n == fromIntegral (round n :: Int) then show (round n :: Int) else show n

-- | A card's icon, centred at this place, dimmed when its item cannot be bought.
cardIcon :: Settings -> Item -> Double -> Double -> Tone -> [Node]
cardIcon cfg item cx iconY tone = case item of
  Hull -> [filledAt (cx - 1.4), filledAt cx] <> outlineAt (cx + 1.4)
          <> [ textLine AnchorCentre (cx + 1.4) iconY hudTextHeight (toneColour cfg tone (plain)) "+" ]
  Repair -> outlineAt (cx - 1.1) <> [ textLine AnchorCentre cx iconY hudTextHeight (toneColour cfg tone (plain)) ">", filledAt (cx + 1.1) ]
  -- the Player blinking: its square, dimmed, then whole again
  Ward -> [filledAt (cx - 1.4)] <> outlineAt cx <> [filledAt (cx + 1.4)]
  -- a dart with the arrows of its slowing
  Drag -> [ Sprite (at (V2 (f (cx - 0.9)) (f iconY)) 0.9 0.9) Dart (directionOf pi) (toneColour cfg tone (lifeColour))
          , textLine AnchorCentre (cx + 0.9) iconY hudTextHeight (toneColour cfg tone (plain)) "<<" ]
  Bomb -> [ bombIcon True (V2 (f cx) (f iconY)) 0.125 (toneColour cfg tone (bombColour)) ]
  ShockwaveItem -> [ powerIcon PushBack (V2 (f cx) (f iconY)) 0.125 (toneColour cfg tone (cometColour Shockwave)) ]
  FreezeItem -> [ powerIcon P.Freeze (V2 (f cx) (f iconY)) 0.125 (toneColour cfg tone (cometColour Freeze)) ]
  JackpotItem -> [ powerIcon P.DoublePoints (V2 (f cx) (f iconY)) 0.125 (toneColour cfg tone (cometColour Jackpot)) ]
  -- the extra Power Enemies show their Power Enemy look, not a pod
  HealItem -> []
  ChillItem -> []
  PushItem -> []
  DoubleItem -> []
  Loot -> [ textLine AnchorCentre (cx - 1.5) iconY hudTextHeight (toneColour cfg tone (goldColour)) "+1"
          , textLine AnchorCentre cx iconY hudTextHeight (toneColour cfg tone (goldColour)) "+1"
          , textLine AnchorCentre (cx + 1.5) iconY hudTextHeight (toneColour cfg tone (goldColour)) "+1" ]
  where
    plain = hexColour cfg.letterDefaultColour
    sq = 0.9 :: Double
    filledAt x = Square (at (V2 (f x) (f iconY)) (f sq) (f sq)) (toneColour cfg tone (lifeColour))
    outlineAt x = [ Square (at (V2 (f x) (f (iconY + sy * (sq - th) / 2))) (f sq) (f th)) (toneColour cfg tone (lifeColour)) | sy <- [-1, 1] ]
                  <> [ Square (at (V2 (f (x + sx * (sq - th) / 2)) (f iconY)) (f th) (f (sq - 2 * th))) (toneColour cfg tone (lifeColour)) | sx <- [-1, 1] ]
    th = 1 / 16 * 2 :: Double

-- | The Round Summary: the 18 Stages in a line (those passed in their colours),
-- how the Round ended, the Furthest Stage, the statistics under the ship and
-- the word @continue@ over it. A won Round says "Round won" and rings the ship
-- with 18 darts, one in each Stage's colour, pointing at it.
summaryNodes :: Settings -> Frame -> GameState -> [Node]
summaryNodes cfg frame st = [Group (Transform (V2 0 0) 0 (V2 s s)) nodes]
  where
    s = realToFrac (menuScale SummaryMenu (realToFrac frame.viewport.aspect))
    sv = st.savedProgress
    cellW = startCellSize + startCellGap
    nodes = case st.roundResult of
      Nothing -> []
      Just r ->
        [ Square (at (V2 (f ((fromIntegral n - 9.5) * cellW)) (f startLineY)) (f startCellSize) (f startCellSize))
            (if n <= stagesPassed r then stageColour cfg n else trackColour)
        | n <- [1 .. 18 :: Int] ]
        <> [ textLine AnchorCentre 0 summaryEndedY itemTextHeight (if r.resWon then goldColour else red) (T.unpack (endedText r)) ]
        <> [ textLine AnchorCentre 0 summaryFurthestY hudTextHeight (if sv.won then goldColour else plain) (T.unpack (label <> ": " <> shown))
           | Just (_, label, shown) <- [furthestRow sv] ]
        <> [ textLine AnchorCentre 0 (summaryStatY - summaryStatStep * fromIntegral i) hudTextHeight plain (T.unpack (label <> ": " <> shown))
           | (i, (_, label, shown)) <- zip [0 :: Int ..] (summaryRows r) ]
        <> [ Sprite (at (V2 (f (rad * cos a)) (f (rad * sin a))) (f summaryDartSize) (f summaryDartSize)) Dart
               (directionOf (a + pi)) (stageColour cfg n)
           | r.resWon
           , n <- [1 .. 18 :: Int]
           , let a = pi / 2 + 2 * pi * fromIntegral (n - 1) / 18
                 rad = summaryRingRadius ]
        <> bought (upgradesActive st.hangarRanks r)
        <> concatMap (itemNodes cfg st) summaryItems
        <> [ textLine AnchorCentre 0 summaryHintY hudTextHeight muted (T.unpack (hintLine SummaryMenu False 0)) ]
    plain = hexColour cfg.letterDefaultColour
    bought [] = []
    bought entries =
      textLine AnchorCentre 0 summaryUpgradesY hudTextHeight muted "Active Upgrades: Hangar + Trader Outpost ranks"
        : [ textLine AnchorCentre (if even i then -summaryBoughtX else summaryBoughtX) (summaryUpgradesY - summaryStatStep * fromIntegral (1 + i `div` 2)) hudTextHeight plain (T.unpack e)
          | (i, e) <- zip [0 :: Int ..] entries ]

-- | The Hangar (spec section 10, amendment A8): an Enemy for each Upgrade, Comet
-- kind and Power on a ring round the ship (its sprite, its word in brackets, its
-- name with the Hangar ranks owned, its effect and its price in Bolts, or its
-- switch when owned), and inside the ring the heading over the ship, the Bolts
-- left of it, @back@ right of it and the line saying what to type.
hangarNodes :: Settings -> Frame -> GameState -> [Node]
hangarNodes cfg frame st =
  concat [ hangarCard cfg frame st u | u <- [minBound .. maxBound] ]
  <> concat [ hangarCometCard cfg frame st k | k <- builtComets ]
  <> concat [ hangarPowerCard cfg frame st p | p <- P.builtPowers ]
  <> concat
    [ placedAt HangarMenu frame (x, y) [textLine AnchorCentre x y h col str]
    | (x, y, h, col, str) <-
        [ (0 :: Double, counterWordY, smallHeight, goldColour, "Bolts")
        , (0, hangarHeadingY, 1.4, dimColour, "Hangar")
        , (0, hangarHintY, hudTextHeight, dimColour, T.unpack (hintLine HangarMenu False 0)) ] ]
  <> placedAt HangarMenu frame (hangarBackItem.itemX, hangarBackItem.itemY) (itemNodes cfg st hangarBackItem)

-- | The index of a slot on its ring.
slotIndex :: Int -> Rect -> Int
slotIndex n r = fromMaybe 0 (lookup (r.rectX, r.rectY) (zip (ringPlaces n) [0 ..]))

hangarSlotCount :: Int
hangarSlotCount = length [minBound .. maxBound :: Upgrade] + length builtComets + length P.builtPowers

-- | The switch at the foot of an Hangar Enemy: its word (capitalised) in brackets
-- and a track with its knob right when on, left (dimmed) when off.
switchNodes :: Settings -> GameState -> Rect -> MenuItem -> Bool -> [Node]
switchNodes cfg st swRect sw on =
  framed swRect colour
  <> wordNodeH cfg st 0.7 sw.itemWord sw.itemX sw.itemY colour
  <> [ Square (at (V2 (f (swRect.rectX + 2.4)) (f swRect.rectY)) 1.2 0.3) colour
     , Square (at (V2 (f (swRect.rectX + (if on then 2.75 else 2.05))) (f swRect.rectY)) 0.45 0.45) (if on then lifeColour else dimColour) ]
  where colour = if on then wordWhite else dimColour

-- | One Comet kind's Enemy in the Hangar: its word, name, effect and the price in
-- Bolts, or its switch once unlocked, or why it cannot be unlocked yet.
hangarCometCard :: Settings -> Frame -> GameState -> CometKind -> [Node]
hangarCometCard cfg frame st k =
  ringSlot HangarMenu frame r $ shaken cfg frame st word.itemWord
    ( spriteNodes cfg frame st (slotIndex hangarSlotCount r) r word.itemWord (CometLook k) tone
    <> wordNode cfg st word.itemWord word.itemX word.itemY (toneColour cfg tone wordWhite)
    <> [ line nameDy dimColour name, line effectDy dimColour effect ]
    <> (if unlocked then switchNodes cfg st (hangarCometSwitchRect k) (hangarCometSwitchItem k) on else [ line priceDy goldColour status ]) )
  where
    cfgNow = st.liveSettings
    sv = st.savedProgress
    item = fromMaybe ShockwaveItem (itemOfComet k)
    r = hangarCometRect k
    cx = r.rectX
    cy = r.rectY
    verdictNow = Hangar.unlockVerdict cfgNow sv k
    unlocked = verdictNow == Just Hangar.AlreadyUnlocked
    buyable = verdictNow == Nothing
    tone = if unlocked then Bright else toneOf buyable True
    word = hangarUnlockItem k
    line dy col str = textLine AnchorCentre cx (cy + dy) smallHeight col str
    (name, effect) = cardTexts cfgNow 0 item
    status = show cfgNow.cometUnlockPrice ++ " Bolts"
    on = cometOn k sv

-- | One Power's Enemy in the Hangar (amendment A6): its word, name, effect and the
-- price in Bolts, or the switch once owned, or why it cannot be unlocked yet.
hangarPowerCard :: Settings -> Frame -> GameState -> Power -> [Node]
hangarPowerCard cfg frame st p =
  ringSlot HangarMenu frame r $ shaken cfg frame st word.itemWord
    ( spriteNodes cfg frame st (slotIndex hangarSlotCount r) r word.itemWord (PowerLook p) tone
    <> wordNode cfg st word.itemWord word.itemX word.itemY (toneColour cfg tone wordWhite)
    <> [ line nameDy dimColour name, line effectDy dimColour effect ]
    <> (if unlocked then switchNodes cfg st (hangarPowerSwitchRect p) (hangarPowerSwitchItem p) on else [ line priceDy goldColour status ]) )
  where
    sv = st.savedProgress
    r = hangarPowerRect p
    cx = r.rectX
    cy = r.rectY
    verdictNow = Hangar.unlockPowerVerdict cfg sv p
    unlocked = verdictNow == Just Hangar.AlreadyUnlocked
    buyable = verdictNow == Nothing
    tone = if unlocked then Bright else toneOf buyable True
    word = hangarPowerUnlockItem p
    line dy col str = textLine AnchorCentre cx (cy + dy) smallHeight col str
    (name, effect) = case p of
      P.Restore -> ("Restore a Life", "Fills one Life")
      P.Freeze -> ("Freeze", "Stops Enemies")
      P.PushBack -> ("Push back", "Pushes Enemies")
      P.DoublePoints -> ("Double Points", "Doubles Points")
    status = show (Hangar.powerPrice cfg p) ++ " Bolts"
    on = powerOn p sv

-- | One Upgrade's Enemy in the Hangar. One whose next rank cannot be bought is dimmed
-- and says why where the price stands. An owned Upgrade has its switch at the foot
-- (in the place of its effect line, which the price takes the place of).
hangarCard :: Settings -> Frame -> GameState -> Upgrade -> [Node]
hangarCard cfg frame st u =
  ringSlot HangarMenu frame r $ shaken cfg frame st word.itemWord
    ( spriteNodes cfg frame st (slotIndex hangarSlotCount r) r word.itemWord (PodLook item) tone
    <> wordNode cfg st word.itemWord word.itemX word.itemY (toneColour cfg tone wordWhite)
    <> [ line nameDy dimColour (name ++ " " ++ show owned ++ "/" ++ show limit) ]
    <> (if owned > 0
          then [ line effectDy priceColour priceText ] <> switchNodes cfg st (hangarSwitchRect u) (hangarSwitchItem u) on
          else [ line effectDy dimColour effect, line priceDy priceColour priceText ]) )
  where
    cfgNow = st.liveSettings
    sv = st.savedProgress
    item = upgradeItem u
    r = hangarCardRect u
    cx = r.rectX
    cy = r.rectY
    owned = ownedRank u sv
    limit = Hangar.maxRank cfgNow u
    verdictNow = Hangar.verdict cfgNow sv u
    buyable = verdictNow == Nothing
    tone = toneOf buyable (verdictNow == Just Hangar.NotEnoughBolts)
    priceColour = if buyable || verdictNow == Just Hangar.NotEnoughBolts then goldColour else dimColour
    word = hangarBuyItem u
    line dy col str = textLine AnchorCentre cx (cy + dy) smallHeight col str
    (name, effect0) = cardTexts cfgNow 0 item
    effect = if item == Hull then "+" ++ show cfgNow.lifePerRank ++ " Life, filled" else effect0
    priceText = case verdictNow of
      Just Hangar.FullyRanked -> labelText LMaxed
      Just Hangar.AlreadyUnlocked -> labelText LOwned
      _ -> show (Hangar.rankPrice cfgNow owned) ++ " Bolts"
    on = upgradeOn u sv

-- | The height a slot's word is drawn at: the one given, or less for a word
-- (in its brackets) too long for the slot.
fitWordHeight :: Double -> T.Text -> Double
fitWordHeight h w = min h (6.8 / (glyphAdvance * fromIntegral (T.length w + 2)))

-- | A typable word in square brackets, its letters coloured by the typing (the
-- typed ones gold, a locked one's expected letter in the Lock colour) over the
-- colour given.
bracketedWord :: Settings -> GameState -> T.Text -> Colour -> [(Char, Colour)]
bracketedWord cfg st w base = [('[', base)] <> [ (c, colourOf k) | (k, c) <- zip [0 :: Int ..] (T.unpack w) ] <> [(']', base)]
  where
    typed = case st.menuTyping of
      Just t | t.mtWord == w -> Just t
      _ -> Nothing
    colourOf k = case typed of
      Just t
        | k < t.mtTyped -> goldColour
        | k == t.mtTyped, t.mtLocked -> hexColour cfg.letterLockColour
      _ -> base

-- | A word of a slot, centred at a place at 'itemTextHeight' or less, fitted to the slot.
wordNode :: Settings -> GameState -> T.Text -> Double -> Double -> Colour -> [Node]
wordNode cfg st = wordNodeH cfg st slotWordHeight

-- | A word of a slot at this height or less.
wordNodeH :: Settings -> GameState -> Double -> T.Text -> Double -> Double -> Colour -> [Node]
wordNodeH cfg st h0 w x y base = [ Text (Transform (V2 (f x) (f y)) 0 (V2 1 1)) AnchorCentre (f (fitWordHeight h0 w)) (bracketedWord cfg st w base) ]

-- | The height of a word in an Enemy's slot.
slotWordHeight :: Double
slotWordHeight = 0.9

-- | The pause menu (Escape in a Round): the field dimmed, its title, the words
-- @resume@ and @quit@ and the line saying what to type.
pauseMenuNodes :: Settings -> Frame -> GameState -> [Node]
pauseMenuNodes cfg frame st =
  [ Square (at (V2 0 0) (h * frame.viewport.aspect + 2) (h + 2)) (Colour 0.055 0.067 0.09 0.75)
  , Group (Transform (V2 0 0) 0 (V2 s s)) nodes ]
  where
    h = f hudViewHeight
    s = realToFrac (menuScale PauseMenu (realToFrac frame.viewport.aspect))
    nodes = [ textLine AnchorCentre 0 4.5 itemTextHeight (Colour 0.9 0.9 0.9 1) "Paused" ]
      <> concatMap (itemNodes cfg st) pauseItems
      <> [ textLine AnchorCentre 0 (-4.5) hudTextHeight muted (T.unpack (hintLine PauseMenu False 0)) ]

-- | The paused notice: the field dimmed and the line saying how to go on.
pausedNodes :: Frame -> [Node]
pausedNodes frame =
  [ Square (at (V2 0 0) (h * frame.viewport.aspect + 2) (h + 2)) (Colour 0.055 0.067 0.09 0.75)
  , Group (Transform (V2 0 0) 0 (V2 k k)) [ textLine AnchorCentre 0 0 1.4 (Colour 0.9 0.9 0.9 1) "Paused, click or press any key to resume" ] ]
  where
    h = f hudViewHeight
    -- the line shrinks to fit a narrow window
    k = min 1 (frame.viewport.aspect * h * 0.9 / 28)

-- | One word of a menu, in brackets, centred where it stands, its letters coloured
-- by the typing.
itemNodes :: Settings -> GameState -> MenuItem -> [Node]
itemNodes cfg st i = [ Text (Transform (V2 (f i.itemX) (f i.itemY)) 0 (V2 1 1)) AnchorCentre (f itemTextHeight) (bracketedWord cfg st i.itemWord wordWhite) ]

-- | The Shots flying from the ship (the middle) to the cards of the Trader
-- Outpost and the Hangar whose words were completed (spec section 16): the
-- 'ShotArrow' of the Kill's Shot, in the Shot colour of the Streak, travelling
-- with the same quadratic ease-out for the Shot duration it was fired with and
-- gone on arrival. In the HUD's units, unscaled.
menuShotNodes :: Settings -> Frame -> GameState -> [Node]
menuShotNodes cfg frame st =
  [ Sprite (at (V2 (px * u) (py * u)) size size) ShotArrow (directionOf (atan2 ty tx)) (shotColour cfg st.streak)
  | sh <- st.menuShots
  , let t = frame.time
        p = max 0 (min 1 ((t - sh.msStart) / max 1e-9 sh.msDuration))
        u = realToFrac (1 - (1 - p) * (1 - p)) :: Float
        (tx, ty) = sh.msTo
        (px, py) = (f tx, f ty)
        size = realToFrac spriteSize
  , t >= sh.msStart, t < menuShotEnd sh ]

-- | The Menu control of the HUD: a frame round "Menu", right of the Stage's
-- line. A press on it leaves the Round.
menuControlNodes :: Settings -> [Node]
menuControlNodes cfg =
  framed r grey <> [ textLine AnchorCentre r.rectX r.rectY hudTextHeight (hexColour cfg.letterDefaultColour) "Menu" ]
  where
    r = menuControlRect
    grey = hexColour "#7d8590"

f :: Double -> Float
f = realToFrac

textLine :: Anchor -> Double -> Double -> Double -> Colour -> String -> Node
textLine anchor x y h col str = Text (Transform (V2 (f x) (f y)) 0 (V2 1 1)) anchor (f h) [ (c, col) | c <- str ]

-- | A one pixel frame (of the HUD's pixel, 1/16 unit) round a rectangle.
framed :: Rect -> Colour -> [Node]
framed r col =
  [ Square (at (V2 (f r.rectX) (f (r.rectY + sy * (r.rectH - th) / 2))) (f r.rectW) (f th)) col | sy <- [-1, 1] ]
  <> [ Square (at (V2 (f (r.rectX + sx * (r.rectW - th) / 2)) (f r.rectY)) (f th) (f (r.rectH - 2 * th))) col | sx <- [-1, 1] ]
  where th = 1 / 16 * 2

red, muted :: Colour
red = Colour 1 0.2 0.2 1
muted = hexColour "#a8aeb8"
