-- | The menus of the scene (spec section 16), drawn in the overlay: the start
-- page and the Break, and the Menu control of the HUD. "Game.Menu" says what
-- is where and how big; this module draws it. A menu's nodes sit in a 'Group'
-- scaled by 'menuScale' (1 unless the window is too narrow for the menu's
-- width), so a menu is in its own units and shrinks as a whole.
--
-- Words are drawn large ('itemTextHeight'). The letters typed are in the typed
-- colour and, when a wrong letter has locked the word, the letter expected is
-- in the Lock colour (as in the field). The ship at the middle is the world's
-- Player and turns to the word being typed.
module Game.Scene.Menu
  ( startNodes
  , breakNodes
  , winningNodes
  , summaryNodes
  , hangarNodes
  , pausedNodes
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
import Game.Outpost (Item (..), Stock (..), cometOf, itemOfComet, ranksOf, rankLimit, price, verdict, WhyNot (..))
import Game.Scene.Hull (bombIcon, powerIcon)
import Game.Power (Power (PushBack))
import Game.Power qualified as P
import Game.Hangar qualified as Hangar
import Game.Outpost (upgradeItem)
import Data.Map.Strict qualified as Map
import Data.Set qualified as Set
import Game.Save (CometKind (..), Save (..), Upgrade (..), cometOn, powerOn, newerSaveNoticeLines, ownedRank, upgradeOn)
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
    nodes = cells <> furthest <> notice <> title <> concatMap (itemNodes cfg st) (startItems st.settingsWord) <> reset
      <> [ textLine AnchorCentre 0 startBoltsY hudTextHeight goldColour ("Bolts " <> show sv.bolts) ]
      <> [ textLine AnchorCentre 0 startCapsY hudTextHeight red msg | Just msg <- [capsLineAt st frame.time] ]
      <> [ textLine AnchorCentre 0 startHintY hudTextHeight muted (T.unpack (hintLine StartMenu st.settingsWord 0)) ]
    plain = hexColour cfg.letterDefaultColour

-- | The Break, the Trader Outpost: the Stage cleared, a card for each item
-- round the ship (its word, icon, name, effect, ranks bought and the price, or
-- why it cannot be bought), the Lives and the Points under the ship, the word
-- @next@ and the line saying what to type. The ship, the Lives marks and the
-- rest of the HUD are drawn under it.
breakNodes :: Settings -> Frame -> GameState -> [Node]
breakNodes cfg frame st =
  ringGroups BreakMenu sd (\g -> concatMap (cardNodes cfg st) [ i | i <- [minBound .. maxBound], ringGroupOf BreakMenu (cardRect i) == g ])
  <> [ Group (Transform (V2 dx dy) 0 (V2 s s)) lower ]
  where
    sd = menuScale BreakMenu (realToFrac frame.viewport.aspect)
    s = realToFrac sd
    (dx, dy) = shiftOf BreakMenu sd BelowGroup
    plain = hexColour cfg.letterDefaultColour
    lower =
      [ textLine AnchorCentre 0 breakMessageY itemTextHeight (stageColour cfg st.currentStage) ("Stage " <> show st.currentStage <> " cleared")
      , textLine AnchorCentre 0 breakHintY hudTextHeight muted (T.unpack (hintLine BreakMenu False st.currentStage)) ]
      <> [ textLine AnchorCentre 0 breakLivesY hudTextHeight plain ("Lives " <> show st.lives <> " of " <> show st.maxLives)
         , textLine AnchorCentre 0 breakPointsY hudTextHeight plain ("Points " <> show (st.roundPoints - st.pointsSpent)) ]
      <> concatMap (itemNodes cfg st) [ i | i <- breakItems, i.itemAction == Next ]

-- | The group of a ring menu a card stands in.
ringGroupOf :: MenuKind -> Rect -> MenuGroup
ringGroupOf kind r = menuGroup kind (r.rectX, r.rectY)

shiftOf :: MenuKind -> Double -> MenuGroup -> (Float, Float)
shiftOf kind sd g = (f dx, f dy) where (dx, dy) = groupShift kind sd g

-- | The nodes of a ring menu's card groups (the arc and the two sides), each in a
-- 'Group' scaled by the menu's scale and moved as 'groupShift' says.
ringGroups :: MenuKind -> Double -> (MenuGroup -> [Node]) -> [Node]
ringGroups kind sd cards =
  [ Group (Transform (V2 dx dy) 0 (V2 (f sd) (f sd))) (cards g)
  | g <- [ArcGroup, LeftGroup, RightGroup], let (dx, dy) = shiftOf kind sd g ]

-- | One card of the Trader Outpost. A card that cannot be bought is dimmed and
-- says why where the price stands.
cardNodes :: Settings -> GameState -> Item -> [Node]
cardNodes cfg st item =
  framed r (if buyable then plain else dim)
  <> [ Text (Transform (V2 (f word.itemX) (f word.itemY)) 0 (V2 1 1)) AnchorCentre (f (fitWordHeight itemTextHeight word.itemWord)) wordColours ]
  <> icon
  <> [ line (-0.5) (if buyable then plain else dim) name
     , line (-1.55) (if buyable then plain else dim) effect
     , line (-2.6) dim ranks
     , line (-3.65) (if buyable then goldColour else red) priceText ]
  where
    r = cardRect item
    cx = r.rectX
    cfgNow = st.liveSettings
    stock = stockOf st
    verdictNow = verdict cfgNow stock item
    buyable = verdictNow == Nothing
    word = cardItem item
    plain = hexColour cfg.letterDefaultColour
    dim = hexColour "#7d8590"
    cy = r.rectY
    line dy col str = textLine AnchorCentre cx (cy + dy) hudTextHeight col str
    typed = case st.menuTyping of
      Just t | t.mtWord == word.itemWord -> Just t
      _ -> Nothing
    wordColours =
      [ (c, colourOf k) | (k, c) <- zip [0 :: Int ..] (T.unpack word.itemWord) ]
    colourOf k = case typed of
      Just t
        | k < t.mtTyped -> hexColour cfg.letterTypedColour
        | k == t.mtTyped, t.mtLocked -> hexColour cfg.letterLockColour
      _ -> if buyable then plain else dim
    priceText = case verdictNow of
      Nothing -> show (price cfgNow stock item) ++ " Points"
      Just NotEnoughPoints -> "Too few Points"
      Just FullyRanked -> "All ranks bought"
      Just NoEmptyLife -> "No empty Life"
      Just HoldingMax -> "Holding the most"
      Just NotUnlocked
        | Just k <- cometOf item, k `Set.member` st.savedProgress.unlockedComets -> "Switched off in Hangar"
        | otherwise -> "Unlock in Hangar"
    (name, effect) = cardTexts cfgNow (ranksOf stock item) item
    ranks = case (item, rankLimit cfgNow item) of
      (Bomb, _) -> "Held " ++ show stock.stBombs ++ " of " ++ show cfgNow.bombsHeld
      (_, Just limit) | Just k <- cometOf item -> if Map.member k stock.stComets then "Rank " ++ show (ranksOf stock item) ++ " of " ++ show limit else "Not bought"
      (_, Just limit) -> "Bought " ++ show (ranksOf stock item) ++ " of " ++ show limit
      _ -> "Bought " ++ show (ranksOf stock item)
    icon = cardIcon cfg item cx (cy + 0.7) buyable

-- | A card's name and its effect, given the ranks of its kind bought (the Trader
-- Outpost's and the Hangar's).
cardTexts :: Settings -> Int -> Item -> (String, String)
cardTexts cfgNow ranksNow = \case
  ShockwaveItem -> ("Shockwave Comet", "Pushes " ++ shown (shockwavePushAt cfgNow ranksNow) ++ " units")
  FreezeItem -> ("Freeze Comet", "Stops " ++ shown (freezeCometAt cfgNow ranksNow) ++ " s")
  JackpotItem -> ("Jackpot Comet", "Doubles " ++ shown (jackpotAt cfgNow ranksNow) ++ " s")
  Hull -> ("Maximum Life", "+" ++ show cfgNow.lifePerRank ++ " Life, empty")
  Ward -> ("Grace Period", "+" ++ shown cfgNow.gracePerRank ++ " s of Grace")
  Drag -> ("Slower Enemies", "-" ++ shown cfgNow.slowerPerRank ++ "% Enemy speed")
  Loot -> ("More Points", "+" ++ shown cfgNow.pointsPerRank ++ "% Points")
  Repair -> ("Repair", "Fills one Life")
  Bomb -> ("Bomb", "Blasts a circle")
  where
    shown :: Double -> String
    shown v = let n = fromIntegral (round (v * 100) :: Int) / 100 :: Double
              in if n == fromIntegral (round n :: Int) then show (round n :: Int) else show n

-- | A card's icon, centred at this place, dimmed when its item cannot be bought.
cardIcon :: Settings -> Item -> Double -> Double -> Bool -> [Node]
cardIcon cfg item cx iconY buyable = case item of
  Hull -> [filledAt (cx - 1.4), filledAt cx] <> outlineAt (cx + 1.4)
          <> [ textLine AnchorCentre (cx + 1.4) iconY hudTextHeight (if buyable then plain else dim) "+" ]
  Repair -> outlineAt (cx - 1.1) <> [ textLine AnchorCentre cx iconY hudTextHeight (if buyable then plain else dim) ">", filledAt (cx + 1.1) ]
  -- the Player blinking: its square, dimmed, then whole again
  Ward -> [filledAt (cx - 1.4)] <> outlineAt cx <> [filledAt (cx + 1.4)]
  -- a dart with the arrows of its slowing
  Drag -> [ Sprite (at (V2 (f (cx - 0.9)) (f iconY)) 0.9 0.9) Dart (directionOf pi) (if buyable then lifeColour else dim)
          , textLine AnchorCentre (cx + 0.9) iconY hudTextHeight (if buyable then plain else dim) "<<" ]
  Bomb -> [ bombIcon True (V2 (f cx) (f iconY)) 0.125 (if buyable then bombColour else dim) ]
  ShockwaveItem -> [ powerIcon PushBack (V2 (f cx) (f iconY)) 0.125 (if buyable then cometColour Shockwave else dim) ]
  FreezeItem -> [ powerIcon P.Freeze (V2 (f cx) (f iconY)) 0.125 (if buyable then cometColour Freeze else dim) ]
  JackpotItem -> [ powerIcon P.DoublePoints (V2 (f cx) (f iconY)) 0.125 (if buyable then cometColour Jackpot else dim) ]
  Loot -> [ textLine AnchorCentre (cx - 1.5) iconY hudTextHeight (if buyable then goldColour else dim) "+1"
          , textLine AnchorCentre cx iconY hudTextHeight (if buyable then goldColour else dim) "+1"
          , textLine AnchorCentre (cx + 1.5) iconY hudTextHeight (if buyable then goldColour else dim) "+1" ]
  where
    plain = hexColour cfg.letterDefaultColour
    dim = hexColour "#7d8590"
    sq = 0.9 :: Double
    filledAt x = Square (at (V2 (f x) (f iconY)) (f sq) (f sq)) (if buyable then lifeColour else dim)
    outlineAt x = [ Square (at (V2 (f x) (f (iconY + sy * (sq - th) / 2))) (f sq) (f th)) (if buyable then lifeColour else dim) | sy <- [-1, 1] ]
                  <> [ Square (at (V2 (f (x + sx * (sq - th) / 2)) (f iconY)) (f th) (f (sq - 2 * th))) (if buyable then lifeColour else dim) | sx <- [-1, 1] ]
    th = 1 / 16 * 2 :: Double

-- | The winning screen: "Round won" over the ship, which 18 darts, one in each
-- Stage's colour, ring pointing at it, and the word @summary@ under it.
winningNodes :: Settings -> Frame -> GameState -> [Node]
winningNodes cfg frame st = [Group (Transform (V2 0 0) 0 (V2 s s)) nodes]
  where
    s = realToFrac (menuScale WinningMenu (realToFrac frame.viewport.aspect))
    nodes =
      [ textLine AnchorCentre 0 winningTitleY itemTextHeight goldColour "Round won" ]
      <> [ Sprite (at (V2 (f (r * cos a)) (f (r * sin a))) (f winningDartSize) (f winningDartSize)) Dart
             (directionOf (a + pi)) (stageColour cfg n)
         | n <- [1 .. 18 :: Int]
         , let a = pi / 2 + 2 * pi * fromIntegral (n - 1) / 18
               r = winningRingRadius ]
      <> concatMap (itemNodes cfg st) winningItems
      <> [ textLine AnchorCentre 0 startHintY hudTextHeight muted (T.unpack (hintLine WinningMenu False 0)) ]

-- | The Round Summary: the 18 Stages in a line (those passed in their colours),
-- how the Round ended, the Furthest Stage, the statistics under the ship and
-- the words @again@ and @start@ either side of it.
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
        <> bought (upgradesActive st.hangarRanks r)
        <> concatMap (itemNodes cfg st) summaryItems
        <> [ textLine AnchorCentre 0 summaryHintY hudTextHeight muted (T.unpack (hintLine SummaryMenu False 0)) ]
    plain = hexColour cfg.letterDefaultColour
    bought [] = []
    bought entries =
      textLine AnchorCentre 0 summaryUpgradesY hudTextHeight muted "Active Upgrades: Hangar + Trader Outpost ranks"
        : [ textLine AnchorCentre (if even i then -summaryBoughtX else summaryBoughtX) (summaryUpgradesY - summaryStatStep * fromIntegral (1 + i `div` 2)) hudTextHeight plain (T.unpack e)
          | (i, e) <- zip [0 :: Int ..] entries ]

-- | The Hangar (spec section 10): a card for each Upgrade round the top of the
-- screen (its word, icon, name, effect, Hangar ranks owned of the most and the
-- price in Bolts, or why not, and its switch when owned), the Bolts under the
-- ship, and @back@ with the line saying what to type.
hangarNodes :: Settings -> Frame -> GameState -> [Node]
hangarNodes cfg frame st =
  ringGroups HangarMenu sd (\g ->
    concatMap (hangarCard cfg st) [ u | u <- [minBound .. maxBound], ringGroupOf HangarMenu (hangarCardRect u) == g ]
    <> concatMap (hangarCometCard cfg st) [ k | k <- builtComets, ringGroupOf HangarMenu (hangarCometRect k) == g ]
    <> concatMap (hangarPowerCard cfg st) [ p | p <- P.builtPowers, ringGroupOf HangarMenu (hangarPowerRect p) == g ])
  <> [ Group (Transform (V2 dx dy) 0 (V2 s s)) lower ]
  where
    sd = menuScale HangarMenu (realToFrac frame.viewport.aspect)
    s = realToFrac sd
    (dx, dy) = shiftOf HangarMenu sd BelowGroup
    plain = hexColour cfg.letterDefaultColour
    lower =
      [ textLine AnchorCentre hangarBoltsX hangarTitleY hudTextHeight goldColour ("Bolts " <> show st.savedProgress.bolts)
         , textLine AnchorCentre 0 hangarTitleY itemTextHeight plain "Hangar"
         , textLine AnchorCentre 0 hangarHintY hudTextHeight muted (T.unpack (hintLine HangarMenu False 0)) ]
      <> itemNodes cfg st hangarBackItem

-- | One Comet kind's card in the Hangar (spec section 10): its word, icon, name,
-- effect and the price in Bolts, or "Unlocked", or why it cannot be unlocked yet.
hangarCometCard :: Settings -> GameState -> CometKind -> [Node]
hangarCometCard cfg st k =
  framed r (if buyable || unlocked then plain else dim)
  <> wordNodes cfg st word.itemWord word.itemX word.itemY itemTextHeight (if buyable then plain else dim)
  <> cardIcon cfg item cx (cy + 0.4) (buyable || unlocked)
  <> [ line (-0.75) (if buyable || unlocked then plain else dim) name
     , line (-1.8) (if buyable || unlocked then plain else dim) effect
     ]
  <> (if unlocked then switch else [ line (-2.85) (if buyable then goldColour else red) status ])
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
    word = hangarUnlockItem k
    plain = hexColour cfg.letterDefaultColour
    dim = hexColour "#7d8590"
    line dy col str = textLine AnchorCentre cx (cy + dy) hudTextHeight col str
    (name, effect) = cardTexts cfgNow 0 item
    status = case verdictNow of
      Nothing -> show cfgNow.cometUnlockPrice ++ " Bolts"
      _ -> "Too few Bolts"
    -- an unlocked kind's switch at the foot: the capitalised word and a track with its knob right when on, left (dimmed) when off
    on = cometOn k sv
    sw = hangarCometSwitchItem k
    swRect = hangarCometSwitchRect k
    colour = if on then plain else dim
    switch =
      framed swRect colour
      <> wordNodes cfg st sw.itemWord sw.itemX sw.itemY hudTextHeight colour
      <> [ Square (at (V2 (f (swRect.rectX + 2.5)) (f swRect.rectY)) 2.2 0.5) colour
         , Square (at (V2 (f (swRect.rectX + (if on then 3.3 else 1.7))) (f swRect.rectY)) 0.9 0.9) (if on then lifeColour else dim) ]

-- | One Power's card in the Hangar (amendment A6): its word, icon, name, effect
-- and the price in Bolts, or the switch once owned, or why it cannot be unlocked yet.
hangarPowerCard :: Settings -> GameState -> Power -> [Node]
hangarPowerCard cfg st p =
  framed r (if buyable || unlocked then plain else dim)
  <> wordNodes cfg st word.itemWord word.itemX word.itemY itemTextHeight (if buyable then plain else dim)
  <> [ powerIcon p (V2 (f cx) (f (cy + 0.4))) 0.125 (if buyable || unlocked then powerColour p else dim) ]
  <> [ line (-0.75) (if buyable || unlocked then plain else dim) name
     , line (-1.8) (if buyable || unlocked then plain else dim) effect
     ]
  <> (if unlocked then switch else [ line (-2.85) (if buyable then goldColour else red) status ])
  where
    sv = st.savedProgress
    r = hangarPowerRect p
    cx = r.rectX
    cy = r.rectY
    verdictNow = Hangar.unlockPowerVerdict sv p
    unlocked = verdictNow == Just Hangar.AlreadyUnlocked
    buyable = verdictNow == Nothing
    word = hangarPowerUnlockItem p
    plain = hexColour cfg.letterDefaultColour
    dim = hexColour "#7d8590"
    line dy col str = textLine AnchorCentre cx (cy + dy) hudTextHeight col str
    (name, effect) = case p of
      P.Restore -> ("Restore a Life", "Fills one Life")
      P.Freeze -> ("Freeze", "Stops Enemies")
      P.PushBack -> ("Push back", "Pushes Enemies")
      P.DoublePoints -> ("Double Points", "Doubles Points")
    status = case verdictNow of
      Nothing -> show (Hangar.powerPrice p) ++ " Bolts"
      _ -> "Too few Bolts"
    on = powerOn p sv
    sw = hangarPowerSwitchItem p
    swRect = hangarPowerSwitchRect p
    colour = if on then plain else dim
    switch =
      framed swRect colour
      <> wordNodes cfg st sw.itemWord sw.itemX sw.itemY hudTextHeight colour
      <> [ Square (at (V2 (f (swRect.rectX + 2.5)) (f swRect.rectY)) 2.2 0.5) colour
         , Square (at (V2 (f (swRect.rectX + (if on then 3.3 else 1.7))) (f swRect.rectY)) 0.9 0.9) (if on then lifeColour else dim) ]

-- | One Upgrade's card in the Hangar. A card whose next rank cannot be bought is
-- dimmed and says why where the price stands. An owned Upgrade has its switch
-- at the foot: the capitalised word and a track with its knob right when on,
-- left (dimmed) when off.
hangarCard :: Settings -> GameState -> Upgrade -> [Node]
hangarCard cfg st u =
  framed r (if buyable then plain else dim)
  <> wordNodes cfg st word.itemWord word.itemX word.itemY itemTextHeight (if buyable then plain else dim)
  <> cardIcon cfg item cx (cy + 1.6) buyable
  <> [ line 0.3 (if buyable then plain else dim) name
     , line (-0.75) (if buyable then plain else dim) effect
     , line (-1.8) dim ("Rank " <> show owned <> " of " <> show limit)
     , line (-2.85) (if buyable then goldColour else red) priceText ]
  <> switch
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
    word = hangarBuyItem u
    plain = hexColour cfg.letterDefaultColour
    dim = hexColour "#7d8590"
    line dy col str = textLine AnchorCentre cx (cy + dy) hudTextHeight col str
    (name, effect0) = cardTexts cfgNow 0 item
    effect = if item == Hull then "+" ++ show cfgNow.lifePerRank ++ " Life, filled" else effect0
    priceText = case verdictNow of
      Nothing -> show (Hangar.rankPrice cfgNow owned) ++ " Bolts"
      Just Hangar.NotEnoughBolts -> "Too few Bolts"
      Just _ -> "All ranks bought"
    on = upgradeOn u sv
    sw = hangarSwitchItem u
    swRect = hangarSwitchRect u
    colour = if on then plain else dim
    switch
      | owned <= 0 = [ textLine AnchorCentre cx swRect.rectY hudTextHeight dim "Not owned" ]
      | otherwise =
          framed swRect colour
          <> wordNodes cfg st sw.itemWord sw.itemX sw.itemY 1.2 colour
          <> [ Square (at (V2 (f (swRect.rectX + 1.7)) (f swRect.rectY)) 2.2 0.5) colour
             , Square (at (V2 (f (swRect.rectX + (if on then 2.5 else 0.9))) (f swRect.rectY)) 0.9 0.9) (if on then lifeColour else dim) ]

-- | The height a card's word is drawn at: the one given, or less for a word too long
-- for a 9 unit card, so that it is 8 units wide at most.
fitWordHeight :: Double -> T.Text -> Double
fitWordHeight h w = min h (8 / (glyphAdvance * fromIntegral (max 1 (T.length w))))

-- | A word centred at a place, at this height, its letters coloured by the
-- typing (the typed ones and a locked one), the rest in the colour given, fitted
-- to a card ('fitWordHeight').
wordNodes :: Settings -> GameState -> T.Text -> Double -> Double -> Double -> Colour -> [Node]
wordNodes cfg st w x y h0 base = [ Text (Transform (V2 (f x) (f y)) 0 (V2 1 1)) AnchorCentre (f h) coloured ]
  where
    h = fitWordHeight h0 w
    coloured = [ (c, colourOf k) | (k, c) <- zip [0 :: Int ..] (T.unpack w) ]
    typed = case st.menuTyping of
      Just t | t.mtWord == w -> Just t
      _ -> Nothing
    colourOf k = case typed of
      Just t
        | k < t.mtTyped -> hexColour cfg.letterTypedColour
        | k == t.mtTyped, t.mtLocked -> hexColour cfg.letterLockColour
      _ -> base

-- | The paused notice: the field dimmed and the line saying how to go on.
pausedNodes :: Frame -> [Node]
pausedNodes frame =
  [ Square (at (V2 0 0) (h * frame.viewport.aspect + 2) (h + 2)) (Colour 0.055 0.067 0.09 0.75)
  , Group (Transform (V2 0 0) 0 (V2 k k)) [ textLine AnchorCentre 0 0 1.4 (Colour 0.9 0.9 0.9 1) "Paused, click or press any key to resume" ] ]
  where
    h = f hudViewHeight
    -- the line shrinks to fit a narrow window
    k = min 1 (frame.viewport.aspect * h * 0.9 / 28)

-- | One word of a menu, centred where it stands, its letters coloured by the
-- typing.
itemNodes :: Settings -> GameState -> MenuItem -> [Node]
itemNodes cfg st i = [ Text (Transform (V2 (f i.itemX) (f i.itemY)) 0 (V2 1 1)) AnchorCentre (f itemTextHeight) coloured ]
  where
    coloured = [ (c, colourOf k) | (k, c) <- zip [0 :: Int ..] (T.unpack i.itemWord) ]
    typed = case st.menuTyping of
      Just t | t.mtWord == i.itemWord -> Just t
      _ -> Nothing
    colourOf k = case typed of
      Just t
        | k < t.mtTyped -> hexColour cfg.letterTypedColour
        | k == t.mtTyped, t.mtLocked -> hexColour cfg.letterLockColour
      _ -> hexColour cfg.letterDefaultColour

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
