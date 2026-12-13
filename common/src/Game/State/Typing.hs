-- | Typing (spec section 4's table: Focus, Typo, Lock, Tab, Kill): what a
-- letter does, and which Words it can reach. What a Kill and a Typo then do is
-- "Game.State.Score".
--
-- /Typing./ "Game.State" hands input on only while the Phase is Running. Only
-- letters, a-z and A-Z, and the symbols of a Comet's Word ('isKeystroke') are
-- Keystrokes (a @Key@ with anything else is ignored), and case counts: a Focused Word takes exactly its letter, and with
-- nothing Focused a letter matches only a Word that starts with the same case. The Focus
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
  , nextWord
  ) where

import Data.Char (isAsciiLower, toUpper)
import Data.List (minimumBy)
import Data.Maybe (fromMaybe)
import Data.Ord (comparing)
import Data.Text qualified as T

import Game.Enemy (Enemy (..), Mini (..), Vec2 (..), enemyWordOffset, isBoss)
import Game.Layout (wordTextSize)
import Game.Settings (Settings (..), stageCount)
import Game.State.Core
import Game.State.Round (winRound)
import Game.State.Score (correct, onKill, onListWord, onTypo, wrong)
import Game.Words (Words)

-- | One a-z Keystroke, by the table of spec section 4.
keystroke :: Words -> Char -> GameState -> GameState
keystroke ws c st = case st.focus of
  NoFocus -> case closestMatching c st of
    Nothing -> hintCapitals c st -- matches no Word: not a Keystroke, not a Typo
    Just e -> advanceWord ws e 1 (correct st) { capsHintAt = Nothing }
  Focused i k -> withEnemy i \e ->
    if expected e k == c then advanceWord ws e (k + 1) (correct st) else onTypo i k (wrong st)
  Locked i k -> withEnemy i \e ->
    if expected e k == c then advanceWord ws e (k + 1) (correct st) else wrong st
  where
    -- A Focus on an Enemy that is gone cannot happen (only a Kill removes an
    -- Enemy, and it drops the Focus); if it ever did, drop it.
    withEnemy i f = maybe st { focus = NoFocus } f (findEnemy i st)

expected :: Enemy -> Int -> Char
expected e k = T.index e.enemyWord k

-- | A press that matched no Visible Word. If it is a lowercase letter and its
-- capital starts a Visible Word, the capitals line shows from now on (another
-- such press restarts it); it is neither a Typo nor a Keystroke. A press that
-- would not have matched with the other case either shows nothing.
hintCapitals :: Char -> GameState -> GameState
hintCapitals c st
  | isAsciiLower c, any (starts (toUpper c)) st.enemies = st { capsHintAt = Just (fromMaybe 0 st.lastTime) }
  | otherwise = st
  where starts u e = firstChar e == Just u && wordVisible st e

-- | The first character of the Enemy's Word, as it is (case counts).
firstChar :: Enemy -> Maybe Char
firstChar e = fst <$> T.uncons e.enemyWord

-- | The closest Enemy (by 'closestKey') among those whose Word starts with the
-- character, case counting, and is Visible: the one the character gives the
-- Focus.
closestMatching :: Char -> GameState -> Maybe Enemy
closestMatching c st = case filter matches st.enemies of
  [] -> Nothing
  es -> Just (minimumBy (comparing (closestKey st)) es)
  where
    matches e = firstChar e == Just c && wordVisible st e

-- | Is the Enemy's Word Visible (ADR 0003): does its text ('wordTextSize',
-- centred 'wordOffset' below the Enemy) overlap, by more than an edge, the
-- rectangle the screen shows? That rectangle is centred on the Camera as the
-- last frame drawn had it ('cameraNow', which may be mid-slide), is
-- @worldHeight@ high and has the view aspect. The HUD and the page's controls
-- over the canvas hide nothing. An overlap of a billionth of a unit or less on
-- either axis is an edge, so that rounding cannot make a touching Word Visible
-- (a spawn may touch the view's edge exactly).
wordVisible :: GameState -> Enemy -> Bool
wordVisible st e =
  overlaps (e.enemyPos.vx - centre.vx) (halfW + textWidth / 2)
    && overlaps (e.enemyPos.vy - enemyWordOffset e - centre.vy) (halfH + textHeight / 2)
  where
    centre = cameraNow st
    halfH = st.liveSettings.worldHeight / 2
    halfW = halfH * st.viewAspect
    (textWidth, textHeight) = wordTextSize (T.length e.enemyWord)
    -- One axis: the two centres are this far apart, and the two overlap by
    -- what that is short of their half-sizes added.
    overlaps apart reach = reach - abs apart > 1e-9

-- | k letters of the Enemy's Word are typed: at the Word's length that Word is
-- done, otherwise it is Focused. The last Word of an Enemy is a Kill; any
-- other Word of a Mini-boss's or Boss's list brings up the next ('nextWord')
-- and it stays. The Kill of the Stage 18 Boss wins the Round at once, the other
-- Enemies discarded without Points.
advanceWord :: Words -> Enemy -> Int -> GameState -> GameState
advanceWord ws e k st
  | k < T.length e.enemyWord = st { focus = Focused e.enemyId k }
  | otherwise = case e.enemyMini of
      Just m | not (null m.mbLater) -> let (next, st') = nextWord ws e m st in onListWord next e st'
      _ | isBoss e, st.currentStage >= stageCount -> winRound (onKill e st)
        | otherwise -> onKill e st

-- | The Mini-boss with its top Word done: the next Word is on top, and the
-- Word that now shows in the third place, if one is left, is drawn (each Word
-- is chosen when it first shows, and counts for the start letters of the Words
-- drawn after it). When none of that length can be drawn it is left out.
nextWord :: Words -> Enemy -> Mini -> GameState -> (Enemy, GameState)
nextWord ws e m st = (promoted, st')
  where
    carried = filter (/= e.enemyWord) (carriedWords st)
    (later, total, toShow, st') = case m.mbToShow of
      [] -> (m.mbLater, m.mbTotal, [], st)
      n : rest -> case drawListWord ws n carried st of
        Just (w, s1) -> (m.mbLater <> [w], m.mbTotal, rest, s1)
        Nothing -> (m.mbLater, m.mbTotal - 1, rest, st)
    promoted = case later of
      top : more -> e { enemyWord = top, enemyMini = Just m { mbLater = more, mbToShow = toShow, mbDone = m.mbDone + 1, mbTotal = total } }
      [] -> e
