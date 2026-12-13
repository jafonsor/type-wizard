# Type Wizard

A top-down typing game: enemies approach a player at the centre of the screen, and the player kills them by typing the word under each one.

## Language

**Player**:
The ship at the centre of the world that the enemies approach and that the typing defends.
_Avoid_: Character, hero, wizard

**Enemy**:
A ship or Comet that spawns outside the screen edges and moves towards the Player. An ordinary Enemy is a small ship carrying one Word; a Mini-boss or Boss is a bigger one, of another shape, carrying several. A Comet is a faster one that carries symbols.
_Avoid_: Monster, target, mob

**Mini-boss**:
An Enemy that carries a list of Words, shown up to three at a time and typed in order. Mini-bosses appear within a Stage, among its Waves. The Words below the top one are hidden until the top Word is Visible, and are drawn below everything.
_Avoid_: Elite, small boss

**Boss**:
The last Enemy to spawn in a Stage. It carries a list of Words like a Mini-boss, but longer, and longer in each later Stage up to a limit. Its Words below the top one are hidden and drawn like a Mini-boss's.
_Avoid_: Final enemy

**Extra Enemy**:
An ordinary Enemy whose Word has a random length, from 3 to 12 letters. Extra Enemies come in Stages 11 to 18, on top of the Stage's pace, more of them in each later Stage. It is never a Power Enemy or Bolt Enemy.
_Avoid_: Straggler, bonus enemy

**Comet**:
A fast Enemy whose Word is made of symbols. Killing it applies the effect of its kind to the Enemies around it, unless a Typo removed the effect: a Shockwave pushes them away from the Player, a Freeze stops them, a Jackpot doubles what they award. It is removed when it touches the Player. It is never a Power Enemy or Bolt Enemy.
_Avoid_: Symbol Enemy, meteor

**Wave**:
A burst of Enemies within a Stage, followed by a breather. A Stage is made of several Waves.
_Avoid_: Horde, rush

**Word**:
A string the player types, case included: shown below an Enemy and typed to complete it, or part of a Bomb Challenge. It is lowercase a–z, except that a Mini-boss's or Boss's Words start with a capital and a Comet's Word has one different symbol per level of its kind (the ranks bought plus one). A Bomb Challenge's Words are lowercase, of 3 to 8 letters. An ordinary Enemy's Word has its Stage's length (3 to 12), except an Extra Enemy's; a Mini-boss or Boss carries Words of that length or longer, up to 14.
_Avoid_: Text, label

**Visible Word**:
A Word with at least some part inside what the screen currently shows. Only a Visible Word can receive Focus. Of a Mini-boss's or Boss's list, only the top Word counts.
_Avoid_: On-screen Enemy, selectable Enemy

**Available Letter**:
A letter that no Enemy's Word starts with, whether or not that Word is visible; every Word shown in a Mini-boss's or Boss's list counts. A capital is the same letter as its lowercase, and a Comet's symbol counts as a letter. A new Enemy's Word starts with an Available Letter whenever one has a Word of the wanted length that no Enemy carries.
_Avoid_: Free letter, unused letter

**Repeated Letter**:
A letter that two shown Words start with. A letter becomes repeated only when no Available Letter can be used, and no letter starts more than two shown Words, except when the next Word of a Mini-boss's or Boss's list cannot be chosen otherwise.
_Avoid_: Duplicate letter

**Stage**:
One part of a Round, numbered 1 to 18, which sets the Word length (two more than its number, up to 12 letters), the colour of its Enemies (shared by three Stages in a row) and the pace at which they arrive, faster in each later Stage. Every Round starts at Stage 1 and passes through the Stages in order. Each is made of Waves, with Mini-bosses among them, and ends with a Boss.
_Avoid_: Tier, Level, difficulty

**Focus**:
The state of one Enemy being the target of the typed letters. It begins when a key matches the start of a Visible Word. It ends when the Word is complete or when the Player presses tab.
_Avoid_: Target, lock-on, selection

**Typo**:
A wrong character typed while an Enemy is Focused or during a Bomb Challenge, a letter in the wrong case included. It clears the Streak, the Rhythm and the Bonus and empties the Charge. It puts a Focused Word in Lock. In a Bomb Challenge it animates the mistyped Word for a moment, then sets the Bomb off at its lowest range. A character typed with no Focus and no matching Visible Word is not a Typo.
_Avoid_: Mistake, error

**Keystroke**:
A key press that types a letter or symbol during a Round, not counting held-key auto-repeat. Outside a Bomb Challenge, a character that matches no Visible Word while nothing is Focused is not a Keystroke.
_Avoid_: Input, key event

**Lock**:
The state of a Focused Word after a typo: the expected letter is shown red, and nothing advances until that letter is typed. Wrong letters while Locked count against Accuracy but are not new Typos.
_Avoid_: Block, freeze

**Kill**:
An Enemy removed because its Word, or the last Word of its list, was fully typed.
_Avoid_: Defeat, destroy

**Shot**:
The small triangle animated from the Player to the Enemy whose Word was just completed. Its colour follows the Streak.
_Avoid_: Bullet, projectile

**Life**:
One of the Player's hit points. A Round starts with all of them filled: three by default (a setting), plus any bought in the Hangar. A Hit empties one, and restoring a Life fills an empty one. A maximum Life added during a Round starts empty.
_Avoid_: Health, heart, HP

**Hit**:
An Enemy touching the Player, which costs one Life and starts the Grace Period. A Mini-boss or Boss that makes a Hit is pushed back, and a Comet is removed. A frozen Enemy cannot make a Hit. A Hit never affects the Streak.
_Avoid_: Damage, collision

**Impact**:
A Shot landing on its Enemy. Each Enemy kind has its own sound for it; an Impact that does not kill a Mini-boss or Boss is the armour hit. Not a Hit, which is an Enemy reaching the Player.
_Avoid_: Hit (for a Shot landing)

**Settings menu**:
The typed menu on the start page, in every build, where the Player sets sound (master, effects volume, typing sounds). Kept with the Player's saved progress, so the deployed build has it. Not the Settings page.
_Avoid_: Options

**Settings page**:
The web page of playtesting tuning values that only the local build has, opened with the word `tuning`. Not the Settings menu.

**Grace Period**:
The period (2 seconds by default, a setting) after a Hit in which the Player cannot be Hit again. Except for a Comet, Enemies are not removed by touching the Player, and an Enemy still touching when it ends causes a new Hit.
_Avoid_: Cooldown, invulnerability, i-frames

**Power Enemy**:
An ordinary Enemy that gives a Power when it is killed. A Typo on its Word removes the Power for good. Only Powers the Player owns and has switched on appear: 2 per Stage, plus any bought at the Trader Outpost for the next Stage.
_Avoid_: Bonus enemy, special enemy

**Bolt Enemy**:
An ordinary Enemy with a special mark, which awards Bolts instead of Points. It is never a Power Enemy.
_Avoid_: Coin enemy, treasure enemy

**Power**:
A momentary effect given by a Power Enemy: restoring a Life, freezing Enemies, pushing them back or doubling Points. Each kind is owned through the Hangar (unlocked once with Bolts, then switched on or off) before any Power Enemy of it appears. Freeze and Push back act on the Enemies inside the reach circle round the Player, and doubled Points are paid only for Kills inside it.
_Avoid_: Power-up, item

**Charge**:
A bar, kept through a Round, that each correct letter or symbol typed on an Enemy fills and that drains all the time, faster the higher it stands. A Typo empties it at once (its Sticky Fill then slides down). It holds still during a Break and a Bomb Challenge. The bar goes transparent where an Enemy is behind it, and gray during a Speed-up.
_Avoid_: Combo, energy, Streak

**Charge Step**:
One of the 20 equal parts of the Charge (8 letters each, the empty bar is Step 1): the one the Sticky Fill reaches. The higher it is, the farther a freeze or push back Power or a Comet's effect reaches and the longer a Power that doubles Points lasts. Renamed from Charge Level.
_Avoid_: Charge Level, Range, stage

**Sticky Fill**:
The paler fill of the Charge that rises with it and, when it drains, waits before sliding down to meet it. The Charge's lens is centred on its top, and the gap between it and the real fill is drawn dimmed.
_Avoid_: Ghost bar, trail

**Upgrade**:
A lasting effect that makes a Round more forgiving or more rewarding. It is kept either permanently or until the Round ends.
_Avoid_: Perk, buff, power-up

**Bomb**:
Bought at the Trader Outpost with the Round's Points, held until fired, and fired through a Bomb Challenge. It removes the Enemies within its range. An Enemy removed this way gives Points but is not a Kill; a Bolt Enemy removed this way gives nothing. A Mini-boss or Boss within its range loses its top Word, paid like a removed Enemy, and is pushed back as by a Hit; it is removed (and paid, not a Kill) with its last Word.
_Avoid_: EMP, nuke

**Bomb Challenge**:
The list of Words typed to fire a Bomb, while the field is paused. A fuse starts burning when the Bomb is fired, at a fixed pace towards the first Word; it lasts as long as the Words take to type at the Fuse speed (150% of the Stage's pace by default). The share of the characters typed right sets the Bomb's range, shown live from the first letters as the Charge shows its Step: its 20 Steps run from the lowest to the highest radius, and the highest needs every character typed before the fuse arrives, so a lower range takes a lower speed. When the fuse arrives the Bomb goes off at the range reached. A Typo animates the mistyped Word, then sets the Bomb off at the lowest range.
_Avoid_: Activation challenge, minigame

**Speed-up**:
Holding Space during a Round: it freezes the Charge, stops the Rhythm Bonus clock, ignores typing and moves Enemies faster (a setting, 3 times by default) and streams the stars away from the Player as streaks, much faster than their drift (a setting, 12 times by default). The Charge's bar (its lens and strip, not its text) is then framed in green.
_Avoid_: Warp, fast-forward, pause

**Break**:
The stop on an empty field after a Stage's Boss, in which the Trader Outpost is shown.
_Avoid_: Pause, intermission

**Trader Outpost**:
What a Break shows: the place to spend the Round's Points between Stages, on Upgrades that last the Round, Comets, Bombs, restoring Lives and extra Power Enemies for the next Stage. It shows the Power and Comet kinds the Hangar has not unlocked too, last in the ring and dimmed, with `Unlock in Hangar`. The Points show as a Watermark behind the ship.
_Avoid_: Shop, store, market

**Hangar**:
The place between Rounds that sells permanent Upgrades, and unlocks Comet kinds and Power kinds, for Bolts.
_Avoid_: Store, shop

**Furthest Stage**:
The highest Stage the player has reached in any Round, or the win once any Round has been won.
_Avoid_: High score, record, best

**Round**:
One play from start until the last Life is lost or the Boss of Stage 18 is killed, which wins it.
_Avoid_: Game, session, run

## Scoring

**Streak**:
The count of Words completed without a typo, from 0 at each Round start. A typo clears it. It is only data: it has no effect on Points, and it is not carried between Rounds or saved.
_Avoid_: Combo, chain

**Longest Streak**:
The longest run of consecutive Words completed within the current Round, counted from 0 at Round start.
_Avoid_: Best streak, record

**Bonus**:
The +N added to the points of each completed Word: the sum of the Rhythm's payouts. A typo clears it. It is not carried between Rounds or saved.
_Avoid_: Multiplier, combo level

**Rhythm**:
A hidden progress that fills while the Player keeps typing (each correct letter within 1.5 s of the last; one full fill takes 6 s of steady typing). It keeps its value when the Charge Step rises and is cleared when the Charge Step falls or on a typo. Its progress shows as a border drawn round the current Charge Step's rectangle, clockwise from the top-left corner, whole when the Rhythm is full; the border's glow throbs slowly. A full Rhythm pays Bonus +N, N growing with the Charge Step (+1 at Step 1 to +5 at Step 20), and starts again.
_Avoid_: Streak bar

**Points**:
What a completed Word on an Enemy, or an Enemy removed by a Bomb, awards: 1 plus the Bonus, with no bonus for distance. A double Points Power doubles it only for a Kill inside the Focus circle. A Bomb Challenge's Words award none. They are spent at the Trader Outpost and end with the Round. A Bolt Enemy awards Bolts instead.
_Avoid_: Score, XP

**Bolts**:
The currency of the Hangar, kept between Rounds until spent, shown there as a Watermark behind the ship. Only a Bolt Enemy awards them, as many as the Points it would otherwise give.
_Avoid_: Coins, runes, gems

**Round Summary**:
What is shown at the end of a Round (a won Round shows it 1 s after the Stage 18 Boss's Kill): the Points and Bolts earned in it, the active Upgrades, words per minute, accuracy, Kills, Longest Streak and the Furthest Stage.
_Avoid_: Results screen, game over

**Accuracy**:
The percentage of Keystrokes in a Round that were correct.
_Avoid_: Precision

## Presentation

**Scene**:
The data structure describing everything to draw in a frame, built each frame from the game state and read by the renderer.
_Avoid_: World state, frame

**Camera**:
The top-down view onto the world. When Focus begins it pans, animated, part of the way towards the Focused Enemy (less the closer the Enemy is to the Player), and further if needed to bring the Enemy's Word (a Mini-boss's or Boss's top Word) just inside the screen (the Enemy's body may stay partly outside), never letting the Player leave the screen. It stays fixed while that Enemy is typed and eases back to the Player when Focus ends.
_Avoid_: Viewport

**Plus Sign**:
A "+" spawned at an Enemy for each point earned from it, by a completed Word or a Bomb, with no limit on their number. The signs are slightly spread, overlap, and leave one after another, animating slowly towards the Player.
_Avoid_: Coin, particle

**Focus circle**:
The one range drawn on the field: while a Power Enemy with a range (Freeze, Push back) or a Comet is Focused and a letter of it is typed, a circle shows how far its effect reaches at the Charge Step, round the Player or round the Comet. It fades on a Typo or a Tab and is shown only once the Player owns a Power with a range or a Comet kind. The other Words dim while it shows, and the stars shift hue with the Charge Step.
_Avoid_: Range ring, reach circle

**Cursor**:
The pair of brackets animated around the Focused Enemy. It appears when Focus begins, follows the Enemy, turns red during Lock, and disappears when Focus ends.
_Avoid_: Reticle, selection box

**Points Counter**:
The Round Points line of the HUD. Points are added to the score at once, but the Points Counter rises by one each time one of their Plus Signs reaches the Player.
_Avoid_: Score display

**Draw Order**:
Within the world, Enemy bodies are drawn first and Words above all of them. Of two overlapping Words, the one whose Enemy is closer to the Player is on top.
_Avoid_: Z-index, layers

**Phase**:
Where a Round is: Idle (no Round yet), Running, or Over (the Round has ended: the Round Summary is shown, a second after the Kill for a won Round).
_Avoid_: Mode, screen

**Viewport**:
The canvas size in CSS pixels and its aspect ratio, as the renderer reports it each frame. Not the Camera.
_Avoid_: Using it for the Camera
