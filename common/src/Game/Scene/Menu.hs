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
  , pausedNodes
  , menuControlNodes
  , goldColour
  ) where

import Data.Text qualified as T
import Renderer

import Game.Layout (hudTextHeight, hudViewHeight)
import Game.Menu
import Game.Save (Save (..))
import Game.Scene.Paint
import Game.Settings (Settings (..))
import Game.State (GameState (..), RoundResult (..), capsLineAt)
import Game.Summary (endedText, furthestRow, stagesPassed, summaryRows)

-- | The colour of the Furthest Stage once a Round was won.
goldColour :: Colour
goldColour = Colour 1 0.82 0.25 1

-- | The start page: the 18 Stages in a line with the Furthest Stage under
-- them, the title either side of the ship, the words, Streak and Bonus, the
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
    streakLine = textLine AnchorCentre 0 streakLineY hudTextHeight plain
      ("Streak " <> show sv.streak <> "   Bonus " <> show sv.bonus)
    reset =
      framed resetRect (if st.resetArmed then red else muted)
      <> [ textLine AnchorCentre resetRect.rectX resetRect.rectY hudTextHeight (if st.resetArmed then red else muted)
             (if st.resetArmed then "Really reset?" else "Reset progress") ]
    nodes = cells <> furthest <> title <> concatMap (itemNodes cfg st) (startItems st.settingsWord) <> [streakLine] <> reset
      <> [ textLine AnchorCentre 0 startCapsY hudTextHeight red msg | Just msg <- [capsLineAt st frame.time] ]
      <> [ textLine AnchorCentre 0 startHintY hudTextHeight muted (T.unpack (hintLine StartMenu st.settingsWord 0)) ]
    plain = hexColour cfg.letterDefaultColour

-- | The Break: the Stage cleared, the word @next@ and the line saying what to
-- type.
breakNodes :: Settings -> Frame -> GameState -> [Node]
breakNodes cfg frame st = [Group (Transform (V2 0 0) 0 (V2 s s)) nodes]
  where
    s = realToFrac (menuScale BreakMenu (realToFrac frame.viewport.aspect))
    nodes =
      [ textLine AnchorCentre 0 breakMessageY itemTextHeight (stageColour cfg st.currentStage) ("Stage " <> show st.currentStage <> " cleared")
      , textLine AnchorCentre 0 breakHintY hudTextHeight muted (T.unpack (hintLine BreakMenu False st.currentStage)) ]
      <> concatMap (itemNodes cfg st) breakItems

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
        <> [ textLine AnchorCentre 0 (summaryStatY - 1.3 * fromIntegral i) hudTextHeight plain (T.unpack (label <> ": " <> shown))
           | (i, (_, label, shown)) <- zip [0 :: Int ..] (summaryRows r) ]
        <> concatMap (itemNodes cfg st) summaryItems
        <> [ textLine AnchorCentre 0 summaryHintY hudTextHeight muted (T.unpack (hintLine SummaryMenu False 0)) ]
    plain = hexColour cfg.letterDefaultColour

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
