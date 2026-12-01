-- | Typing (spec section 4's table: Focus, Typo, Lock, Tab, Kill): what a
-- letter does, and which Words it can reach. What a Kill and a Typo then do is
-- "Game.State.Score".
--
-- /Typing./ "Game.State" hands input on only while the Phase is Running. Only
-- a-z letters are Keystrokes (a @Key@ with anything else is ignored). The Focus
-- is one of 'NoFocus' (the table's Idle), 'Focused' or 'Locked', each carrying
-- the Enemy's id and the typed count k; a Tab or a Kill drops it (so the Word
-- is back at k = 0 and every Word shows default letters).
--
-- /Visible Words./ With nothing Focused, a letter picks among the Enemies whose
-- Word is Visible ('wordVisible': some of its text is inside what the screen
-- shows at the key press). A letter that starts only hidden Words changes
-- nothing, like a letter that starts none: it is no Keystroke and no Typo.
-- Visibility counts only for that choice: a Focus lasts until the Kill, Tab or
-- Round end even if the Word leaves the screen, and a spawn reads every Enemy's
-- Word, hidden ones included. The screen is that of the last frame drawn: its
-- Camera centre ('cameraNow') and aspect (@viewAspect@). That holds because the
-- page applies a frame's @Aspect@ and @Tick@ before any key pressed after it,
-- and a retarget starts from the centre at @lastTime@. The Enemies are one
-- Tick further on than that frame drew them.
module Game.State.Typing
  ( keystroke
  , wordVisible
  ) where

import Data.List (minimumBy)
import Data.Ord (comparing)
import Data.Text qualified as T

import Game.Enemy (Enemy (..), Vec2 (..))
import Game.Layout (wordOffset, wordTextSize)
import Game.Settings (Settings (..))
import Game.State.Core
import Game.State.Score (correct, onKill, onTypo, wrong)
import Game.Words (startLetter)

-- | One a-z Keystroke, by the table of spec section 4.
keystroke :: Char -> GameState -> GameState
keystroke c st = case st.focus of
  NoFocus -> case closestMatching c st of
    Nothing -> st -- matches no Word: not a Keystroke, not a Typo
    Just e -> advanceWord e 1 (correct st)
  Focused i k -> withEnemy i \e ->
    if expected e k == c then advanceWord e (k + 1) (correct st) else onTypo i k (wrong st)
  Locked i k -> withEnemy i \e ->
    if expected e k == c then advanceWord e (k + 1) (correct st) else wrong st
  where
    -- A Focus on an Enemy that is gone cannot happen (only a Kill removes an
    -- Enemy, and it drops the Focus); if it ever did, drop it.
    withEnemy i f = maybe st { focus = NoFocus } f (findEnemy i st)

expected :: Enemy -> Int -> Char
expected e k = T.index e.enemyWord k

-- | The closest Enemy (by 'closestKey') among those whose Word starts with the
-- letter and is Visible: the one the letter gives the Focus.
closestMatching :: Char -> GameState -> Maybe Enemy
closestMatching c st = case filter matches st.enemies of
  [] -> Nothing
  es -> Just (minimumBy (comparing (closestKey st)) es)
  where
    matches e = startLetter e.enemyWord == Just c && wordVisible st e

-- | Is the Enemy's Word Visible (ADR 0003): does its text ('wordTextSize',
-- centred 'wordOffset' below the Enemy) overlap, by more than an edge, the
-- rectangle the screen shows? That rectangle is centred on the Camera as the
-- last frame drawn had it ('cameraNow', which may be mid-slide), is the Round's
-- @worldHeight@ high and has the view aspect. The HUD and the page's controls
-- over the canvas hide nothing. An overlap of a billionth of a unit or less on
-- either axis is an edge, so that rounding cannot make a touching Word Visible
-- (a spawn may touch the view's edge exactly).
wordVisible :: GameState -> Enemy -> Bool
wordVisible st e =
  overlaps (e.enemyPos.vx - centre.vx) (halfW + textWidth / 2)
    && overlaps (e.enemyPos.vy - wordOffset - centre.vy) (halfH + textHeight / 2)
  where
    centre = cameraNow st
    halfH = st.roundSettings.worldHeight / 2
    halfW = halfH * st.viewAspect
    (textWidth, textHeight) = wordTextSize (T.length e.enemyWord)
    -- One axis: the two centres are this far apart, and the two overlap by
    -- what that is short of their half-sizes added.
    overlaps apart reach = reach - abs apart > 1e-9

-- | k letters of the Enemy's Word are typed: at the Word's length it is a
-- Kill, otherwise it is Focused.
advanceWord :: Enemy -> Int -> GameState -> GameState
advanceWord e k st
  | k >= T.length e.enemyWord = onKill e st
  | otherwise = st { focus = Focused e.enemyId k }
