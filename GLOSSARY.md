# Type Wizard

A top-down typing game: enemies approach a player at the centre of the screen, and the player kills them by typing the word under each one.

## Language

**Player**:
The square at the centre of the world that the enemies approach and that the typing defends.
_Avoid_: Character, hero, wizard

**Enemy**:
A square that spawns outside the screen edges, moves towards the Player, and carries one Word.
_Avoid_: Monster, target, mob

**Word**:
The lowercase a–z string, 3 to 8 letters long, shown below an Enemy and typed to kill it.
_Avoid_: Text, label

**Visible Word**:
A Word with at least some part inside what the screen currently shows. Only a Visible Word can receive Focus.
_Avoid_: On-screen Enemy, selectable Enemy

**Available Letter**:
A letter that no Enemy's Word starts with, whether or not that Word is visible. A new Enemy's Word starts with an Available Letter whenever one has a Word of the Tier's length that no Enemy carries.
_Avoid_: Free letter, unused letter

**Repeated Letter**:
A letter that the Words of two Enemies start with. A letter becomes repeated only when no Available Letter can be used, and no letter starts the Words of more than two Enemies.
_Avoid_: Duplicate letter

**Tier**:
The Word length (3 to 8) of an Enemy, which sets its colour. The Tier of new Enemies rises by one after every 100 Enemies of the current Tier have spawned, up to 8. At 8 it stays, and the Round is endless.
_Avoid_: Level, difficulty

**Focus**:
The state of one Enemy being the target of the typed letters. It begins when a key matches the start of a Visible Word. It ends when the Word is complete or when the Player presses tab.
_Avoid_: Target, lock-on, selection

**Typo**:
A wrong letter typed while an Enemy is Focused. It clears the Streak and puts the Word in Lock. A letter with no Focus and no matching Visible Word is not a Typo.
_Avoid_: Mistake, error

**Keystroke**:
A letter key press during a Round, not counting held-key auto-repeat. A letter that matches no Visible Word while nothing is Focused is not a Keystroke.
_Avoid_: Input, key event

**Lock**:
The state of a Focused Word after a typo: the expected letter is shown red, and nothing advances until that letter is typed. Wrong letters while Locked count against Accuracy but are not new Typos.
_Avoid_: Block, freeze

**Kill**:
An Enemy removed because its Word was fully typed.
_Avoid_: Defeat, destroy

**Shot**:
The small triangle animated from the Player to a killed Enemy. Its colour follows the Streak.
_Avoid_: Bullet, projectile

**Life**:
One of the Player's hit points (three by default, a setting) at the start of a Round.
_Avoid_: Health, heart, HP

**Hit**:
An Enemy touching the Player, which costs one Life and starts the Grace Period. A Hit never affects the Streak.
_Avoid_: Damage, collision

**Grace Period**:
The period (2 seconds by default, a setting) after a Hit in which the Player cannot be Hit again. Enemies are not removed by touching the Player, and an Enemy still touching when it ends causes a new Hit.
_Avoid_: Cooldown, invulnerability, i-frames

**Round**:
One play from start until the last Life is lost.
_Avoid_: Game, session, run

## Scoring

**Streak**:
The count of Kills without a typo. A typo clears it. It carries over between Rounds and is not affected by death.
_Avoid_: Combo, chain

**Longest Streak**:
The longest run of consecutive Kills within the current Round, counted from 0 at Round start regardless of the Streak carried in.
_Avoid_: Best streak, record

**Bonus**:
The +N added to the points of each Kill, equal to the number of completed groups of 10 in the Streak. It is kept after death and cleared with the Streak.
_Avoid_: Multiplier, combo level

**Streak Meter**:
The indicator next to the Player that fills over each group of 10 Kills in the Streak. When it fills, the Bonus rises by one, and the meter then clears.
_Avoid_: Progress bar, combo bar

**Points**:
What a Kill awards: 1 plus the Bonus. Points from a Round are added to the Total Points when the Round ends.
_Avoid_: Score, XP

**Total Points**:
The sum of Points from all finished Rounds.
_Avoid_: High score, balance

**Round Summary**:
The table shown at the end of a Round with Points, Total Points, words per minute, accuracy, Kills, Longest Streak and the current Streak.
_Avoid_: Results screen, game over

**Accuracy**:
The percentage of Keystrokes in a Round that were correct.
_Avoid_: Precision

## Presentation

**Scene**:
The data structure describing everything to draw in a frame, built each frame from the game state and read by the renderer.
_Avoid_: World state, frame

**Camera**:
The top-down view onto the world. When Focus begins it pans, animated, part of the way towards the Focused Enemy (less the closer the Enemy is to the Player), and further if needed to bring the Enemy's Word just inside the screen (the Enemy's square may stay partly outside), never letting the Player leave the screen. It stays fixed while that Enemy is typed and eases back to the Player when Focus ends.
_Avoid_: Viewport

**Plus Sign**:
A "+" spawned at a killed Enemy for each point earned, with no limit on their number. The signs are slightly spread, overlap, and leave one after another, animating slowly towards the Player.
_Avoid_: Coin, particle

**Cursor**:
The pair of brackets animated around the Focused Enemy. It appears when Focus begins, follows the Enemy, turns red during Lock, and disappears when Focus ends.
_Avoid_: Reticle, selection box

**Points Counter**:
The Round Points line of the HUD. The Points of a Kill are added to the score at once, but the Points Counter rises by one each time one of that Kill's Plus Signs reaches the Player.
_Avoid_: Score display

**Draw Order**:
Within the world, Enemy squares are drawn first and Words above all of them. Of two overlapping Words, the one whose Enemy is closer to the Player is on top.
_Avoid_: Z-index, layers

**Phase**:
Where a Round is: Idle (no Round yet), Running, or Over (the last Life is lost and the Round Summary is shown).
_Avoid_: Mode, screen

**Viewport**:
The canvas size in CSS pixels and its aspect ratio, as the renderer reports it each frame. Not the Camera.
_Avoid_: Using it for the Camera
