-- | The state itself: its types, its start, and the questions about it that
-- several rules ask. The rules that change it are in the other @Game.State@
-- modules, which all import this one; "Game.State" is the interface to the
-- whole.
module Game.State.Core
  ( Seed
  , Rng (..)
  , Phase (..)
  , Focus (..)
  , focusInfo
  , StageStatus (..)
  , OverScreen (..)
  , GameState (..)
  , RoundResult (..)
  , initialState
  , totalRanks
  , typingTime
  , emitSounds
    -- * Enemies
  , findEnemy
  , focusedEnemy
  , rangeShown
  , focusRange
  , distanceToPlayer
  , distanceKey
  , closestKey
  , carriedWords
  , speedUp
  , keyClickMuted
  , drawListWord
  , capitalise
    -- * The Camera and the Kill animations now
  , cameraNow
  , activeShots
  , activePlusSigns
  , activeNuts
  ) where

import Data.IntMap.Strict (IntMap)
import Data.IntMap.Strict qualified as IntMap
import Data.Char (toUpper)
import Data.List (sortOn)
import Data.Maybe (fromMaybe)
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Text (Text)
import Data.Text qualified as T
import Data.Word (Word64)
import System.Random.SplitMix (SMGen, mkSMGen, unseedSMGen)

import Game.Bomb (Blast, Challenge)
import Game.Comet (Burst)
import Game.Charge (Charge, chargeStep, emptyCharge)
import Game.Comet (cometReachAt)
import Data.Set qualified as Set
import Game.Camera (CameraAnim, cameraCentreAt, restingCamera)
import Game.Cursor (CursorAnim)
import Game.Enemy (Comet (..), Enemy (..), Vec2 (..), shownWords)
import Game.Heading (HeadingAnim, restingHeading)
import Game.KillAnim (KillAnim (..), shotArrival, signEnd)
import Game.Layout (defaultAspect)
import Game.Menu (MenuAction, MenuBlast, MenuShake, MenuKind, MenuShot, MenuTyping)
import Game.Power (Power (..), reachAt)
import Game.Reach (Reach, emptyReach)
import Game.Rhythm (Payout, Rhythm, emptyRhythm)
import Game.Save (CometKind, Save (..), Upgrade (..), emptySave)
import Game.Settings (Settings (..), defaultSettings)
import Game.Sound (SoundEvent)
import Game.Words (Bag, Words, drawWord, fullBag)

type Seed = Word64

-- | The generator, comparable (splitmix's own has no 'Eq'): two are equal when
-- they are at the same point of the same stream.
newtype Rng = Rng { unRng :: SMGen }
  deriving stock (Show)

instance Eq Rng where
  Rng a == Rng b = unseedSMGen a == unseedSMGen b

data Phase = Idle | Running | Over
  deriving stock (Eq, Show)

-- | Who is being typed (the table's Idle, Focused and Locked). k is the number
-- of letters typed; the expected letter is Word index k.
data Focus
  = NoFocus
  | Focused Int Int -- ^ Enemy id, k
  | Locked Int Int -- ^ Enemy id, k (the letter expected next is Word index k)
  deriving stock (Eq, Show)

-- | Where a Stage is, past its fighting (spec section 3): in play; the Boss and
-- every other Enemy gone, the field empty for this many seconds (the Break
-- opens at 'Game.Layout.breakDelay', and keys are ignored until then); or in the
-- Break, the empty field that Enter ends. A Round's clock (@roundTime@) and the
-- Stage's stand still in the last two, so words per minute leaves them out.
data StageStatus
  = Fighting
  | Cleared Double
  | InBreak
  deriving stock (Eq, Show)

-- | What an ended Round shows (phase 'Over', spec section 16): after a win, the
-- field as it was for 'Game.Layout.breakDelay' seconds from the time held (the
-- 'lastTime' of the winning Kill), then the Round Summary; after a loss, the
-- Round Summary at once.
data OverScreen
  = WinWait Double
  | SummaryScreen
  deriving stock (Eq, Show)

-- | The Enemy id and the typed count k, when there is a Focus.
focusInfo :: Focus -> Maybe (Int, Int)
focusInfo = \case
  NoFocus -> Nothing
  Focused i k -> Just (i, k)
  Locked i k -> Just (i, k)

data GameState = GameState
  { phase :: Phase
  , liveSettings :: Settings
    -- ^ the settings in force: those handed to 'Game.State.step' with the
    -- latest input (after @Start@). A change applies the next time a value is
    -- read; what was made from a value keeps it (@maxLives@, @graceLength@ and
    -- the start-time records).
  , enemies :: [Enemy] -- ^ in spawn order
  , spawnCounts :: IntMap Int -- ^ paced Enemies spawned so far, per Stage (Extra Enemies are not counted here)
  , minisSpawned :: Int -- ^ Mini-bosses spawned so far in the current Stage
  , bossSpawned :: Bool -- ^ the current Stage's Boss has spawned: nothing spawns after it
  , overScreen :: OverScreen -- ^ what the ended Round shows ('Over' only)
  , stageStatus :: StageStatus -- ^ in play, the empty second before a Break, or the Break
  , extraPlan :: [(Double, Int)]
    -- ^ the Stage's Extra Enemies still to come, soonest first: the Wave time
    -- each is due at and the letters of its Word; made when the Stage starts
    -- ("Game.State.Stage")
  , extrasSpawned :: IntMap Int -- ^ Extra Enemies spawned so far, per Stage
  , charge :: Charge
    -- ^ the Round's Charge (see "Game.Charge"): filled by each correct letter
    -- typed on an Enemy and drained by the Ticks of a Stage in play; empty at
    -- @Start@, held still in the second before a Break and in the Break, equally
    -- full at a new Stage
  , boltPlan :: [Double]
    -- ^ the moments in the Stage's Wave time at which its Bolt Enemies still to
    -- come are due, soonest first; made when the Stage starts
    -- ("Game.State.Stage.planBolts")
  , powerPlan :: [(Double, Power)]
    -- ^ the Power Enemies still to come in the Stage, soonest first: the moment
    -- in its Wave time each is due at and its Power; made when the Stage starts
    -- ("Game.State.Stage.planPowers")
  , powerBag :: [Power]
    -- ^ the kinds left of the shuffled set the next Power Enemy is drawn from
    -- (it runs on across Stages and starts again, full, when it is empty)
  , cometPlan :: [(Double, CometKind)]
    -- ^ the Comets still to come in the Stage, soonest first: the moment in its
    -- Wave time each is due at and its kind; made when a Stage after the first
    -- starts, from the kinds bought ("Game.State.Stage.planComets")
  , cometBag :: [CometKind]
    -- ^ the bought kinds left of the shuffled set the next Comet is drawn from
    -- (it runs on across Stages)
  , cometsBought :: Map CometKind Int
    -- ^ the Comet kinds bought at the Trader Outpost this Round, each with the
    -- ranks bought of it (0 once the kind is bought); a kind not in it is not bought
  , bursts :: [Burst]
    -- ^ the bursts of the Comet effects fired in the last moments, which the scene draws as rings
  , doubleLeft :: Double
    -- ^ seconds of double Points left (0 when none runs): every award is doubled
    -- while it is above 0; it runs down in the Ticks of a Stage in play and ends at the Break
  , reachCircles :: Reach
    -- ^ the Focus circle's fade (see "Game.Reach"): moved on in each Tick of a Stage
    -- in play, and put out at the Break
  , nextEnemyId :: Int
  , currentStage :: Int
  , stageClock :: Double
    -- ^ seconds since the Stage began, breathers included (0 at its start);
    -- "Game.State.Stage" turns it into Wave time
  , sinceSpawn :: Double -- ^ seconds of Wave time since the last spawn (or since the Stage began)
  , spawnWait :: Double
    -- ^ the Wave time the next paced spawn waits after the last one, made at
    -- that spawn from the pace then in force; 0 at the start of a Stage, whose
    -- first Enemy spawns at once
  , spawnOwed :: Bool -- ^ a spawn fell due and no Word could be drawn (see "Game.State.Spawn")
  , bags :: IntMap Bag -- ^ one Word bag per Word length, made on first use
  , rng :: Rng
  , playerPos :: Vec2 -- ^ the Player does not move
  , lastTime :: Maybe Double -- ^ the previous Tick's time; 'Nothing' until the first
  , viewAspect :: Double -- ^ width over height of the view, from @Aspect@
  , focus :: Focus
  , correctKeys :: Int -- ^ correct Keystrokes this Round
  , wrongKeys :: Int -- ^ Focused Typos plus wrong letters while Locked
  , typos :: Int -- ^ Typos this Round (not the wrong letters while Locked)
  , kills :: Int
  , streak :: Int -- ^ the Words completed without a Typo, 0 at @Start@ (only data: no effect on Points, not carried or saved); a Typo clears it
  , bonus :: Int -- ^ the Bonus: the sum of the Rhythm's bonusPayouts, added to each Word's points (@1 + Bonus@); cleared by a Typo, 0 at @Start@
  , rhythm :: Rhythm -- ^ the hidden Rhythm ("Game.Rhythm"): filled by steady typing, cleared by a Typo or a fall of the Charge Step
  , bonusPayouts :: [Payout] -- ^ the Rhythm's bonusPayouts whose @+N@ is still flying or has just landed on the HUD's Bonus counter; cleared by a Typo
  , lensAt :: Double -- ^ where the HUD's Charge lens is centred, in Steps: eases toward the Sticky Fill's top in the Ticks of a Stage in play
  , chargeVeil :: Double -- ^ how far the Charge bar has faded because an Enemy body or Word is behind it, 0 (opaque) to 1 (at its behind opacity): moves at 1 over the chargeFade setting in the Ticks of a Round in play
  , roundPoints :: Int -- ^ Points earned this Round
  , runKills :: Int -- ^ consecutive Kills this Round (0 at @Start@, cleared by a Typo)
  , longestStreak :: Int -- ^ the longest 'runKills' this Round
  , roundTime :: Double -- ^ seconds of Round time (sum of the clamped Tick steps)
  , firstKeyAt :: Maybe Double -- ^ 'roundTime' at the first Keystroke
  , pointsSpent :: Int -- ^ Points spent at the Trader Outpost this Round (the HUD counts 'roundPoints' less these; the Round Summary counts all earned)
  , lifeRanks :: Int -- ^ ranks of Maximum Life bought at the Trader Outpost this Round
  , restores :: Int -- ^ restores of a Life bought at the Trader Outpost this Round
  , graceRanks :: Int -- ^ ranks of Grace Period bought at the Trader Outpost this Round
  , slowRanks :: Int -- ^ ranks of slower Enemy movement bought at the Trader Outpost this Round
  , pointsRanks :: Int -- ^ ranks of More Points bought at the Trader Outpost this Round
  , bombs :: Int -- ^ Bombs held (bought at the Trader Outpost; the unused ones end with the Round)
  , bombsBought :: Int -- ^ Bombs bought at the Trader Outpost this Round
  , extraPowers :: [Power]
    -- ^ the extra Power Enemies bought in this Break, in the order bought: they spawn in
    -- the next Stage and are cleared as it starts ("Game.State.Stage.advanceStage")
  , challenge :: Maybe Challenge
    -- ^ the Bomb Challenge being typed (spec section 14): while there is one the
    -- field is held ("Game.State.Bombs")
  , bombTime :: Double
    -- ^ seconds the Challenges have been typed on, from each first key: they
    -- count for words per minute with 'roundTime' ('typingTime')
  , blast :: Maybe Blast -- ^ the latest blast, which the scene draws as a ring for a moment
  , pointsRemainder :: Rational -- ^ the part of a Point not yet paid, carried within the Round: always at least 0 and less than 1 (exact, so five awards of 1.2 pay 6)
  , roundBolts :: Int -- ^ Bolts earned this Round (a Bolt Enemy's awards, in whole Bolts)
  , boltsRemainder :: Rational -- ^ the same for the part of a Bolt not yet paid
  , boltsAtStart :: Int -- ^ the saved Bolts the Round started with (the HUD's Bolt count is this and 'roundBolts' less the hex nuts still flying)
  , lives :: Int -- ^ Lives left
  , maxLives :: Int -- ^ the Lives the Round started with (@startingLives@ as it was at @Start@) and those bought at the Trader Outpost
  , graceStart :: Maybe Double -- ^ 'roundTime' at which the running Grace Period began
  , graceLength :: Double -- ^ how long that Grace Period lasts: @gracePeriod@ and the ranks of Grace Period as they were at the Hit
  , paused :: Bool -- ^ the window lost focus or the settings panel was opened; the Round logic is frozen
  , panelOpen :: Bool -- ^ the settings panel is open: nothing resumes the Round
  , windowFocused :: Bool -- ^ the window has focus (after a @Blur@, until @Focus@)
  , roundResult :: Maybe RoundResult -- ^ set when the Round ends ('Over')
  , soundOut :: [SoundEvent] -- ^ what the last input made sound, with delays: emptied at the start of every input, filled by the rules (spec "Sound" section 2)
  , killAnims :: [KillAnim] -- ^ the Shots and Plus Signs in flight, oldest first
  , menuBlasts :: [MenuBlast] -- ^ the items of the Trader Outpost or the Hangar bought lately, whose Enemies explode and return (spec A8)
  , menuShakes :: [MenuShake] -- ^ the words typed lately that cannot be bought: their Enemies shake (spec A9)
  , menuShots :: [MenuShot] -- ^ the Shots from the ship to a card of the Trader Outpost or the Hangar in flight (spec section 16)
  , camera :: CameraAnim -- ^ the Camera's current easing record
  , heading :: HeadingAnim
    -- ^ which way the Player's ship faces (see "Game.Heading"); it turns to a newly Focused Enemy and keeps its heading when Focus ends
  , cursor :: Maybe CursorAnim
    -- ^ the Cursor's start-time record while an Enemy has Focus (see "Game.Cursor")
  , capsLock :: Bool
  , spaceHeld :: Bool
    -- ^ Space is down, as the key shim last reported it; a Speed-up only on the live field ("speedUp"); carries over a @Start@
    -- ^ Caps Lock is on, as the key shim last reported it (False until it
    -- reports; it carries over a @Start@)
  , capsHintAt :: Maybe Double
    -- ^ the Tick clock of the latest lowercase press that matched no Visible
    -- Word while its capital would have started one: the "HOLD SHIFT FOR
    -- CAPITALS" line shows for 'capitalsHintTime' from it (see
    -- "Game.State.Typing")
  , hitAt :: Maybe Double
    -- ^ the Tick clock at the latest Hit (start-time record of the Hit feedback:
    -- the Player's blink and the red flash are evaluated from it)
  , animRng :: Rng
    -- ^ the generator for the Plus Signs' random places, derived from the
    -- Round's seed; separate from 'rng' so animations never change the Words
    -- or spawn angles of a seed
  , savedProgress :: Save
    -- ^ the saved progress as the page last told it ('Game.State.Saved'): what
    -- the start page shows. It carries over a @Start@ and leaving to the start page
  , saveNewer :: Bool -- ^ the saved progress is a newer build's and is not saved ('Game.State.SaveNewer')
  , tuningWord :: Bool
    -- ^ the start page offers the word @tuning@, the web Settings page (the local build only)
  , pauseMenu :: Bool
    -- ^ the pause menu is on show (Escape in a Round): the Round is 'paused' and its
    -- words @resume@ and @quit@ can be typed or clicked; Escape again resumes
  , settingsOpen :: Bool
    -- ^ the Settings menu is on show (opened from the start page): @back@ and
    -- Escape close it
  , barHeld :: Bool
    -- ^ a press on the Settings menu's effects bar is held: a drag moves it
  , soundSeq :: Int
    -- ^ counts the changes the Settings menu made to the saved sound choices,
    -- so the page sees each one, stores it and plays its feedback; like
    -- 'hangarSeq' it never goes back
  , menuTyping :: Maybe MenuTyping
    -- ^ the word being typed in the menu on show (the start page, the Break):
    -- never a Keystroke, so no counter reads it ("Game.Menu")
  , hangarFrom :: Maybe MenuKind
    -- ^ the Hangar is on show, opened from this menu (the start page or the
    -- Round Summary): @back@ and Escape return there ("Game.Hangar")
  , hangarSeq :: Int
    -- ^ counts the changes the Hangar made to the saved progress (a rank bought,
    -- a switch, ranks cut), so the page sees each one and stores it; it never
    -- goes back (it carries over a @Start@ and leaving to the start page)
  , hangarRanks :: Map Upgrade Int
    -- ^ the Hangar ranks that count in this Round (taken at @Start@: an owned
    -- Upgrade switched on, up to the maximum; those bought later apply to the next Round)
  , resetArmed :: Bool -- ^ "Reset progress" was clicked once and waits for its second click
  , menuRequest :: Maybe MenuAction
    -- ^ what the latest completed word of the start page or click on "Reset
    -- progress" asks the page for (start a Round, open Settings, reset)
  , menuSeq :: Int
    -- ^ counts the requests, so the page sees each one, a repeated one too; it
    -- never goes back (it carries over a @Start@ and leaving to the start page)
  , stagedWith :: [Text]
    -- ^ what a staged URL applied, as @key=value@ ("Game.Staged", local build
    -- only); empty otherwise. The hook's state shows it.
  }
  deriving stock (Eq, Show)

-- | What a finished Round reports (the Round Summary's rows and the payload
-- of @RoundEnded@).
data RoundResult = RoundResult
  { resPoints :: Int -- ^ every Point earned, the ones spent at the Trader Outpost included
  , resBolts :: Int -- ^ every Bolt earned
  , resWpm :: Double
  , resAccuracy :: Double
  , resKills :: Int
  , resLongestStreak :: Int
  , resWon :: Bool -- ^ the Round was won (Stage 18 cleared) and not lost
  , resStage :: Int -- ^ the Stage it ended in: the one it was lost in, or 18 when won
  , resLifeRanks :: Int -- ^ the ranks of Maximum Life bought at the Trader Outpost
  , resGraceRanks :: Int -- ^ the ranks of Grace Period bought there
  , resSlowRanks :: Int -- ^ the ranks of slower Enemy movement bought there
  , resPointsRanks :: Int -- ^ the ranks of More Points bought there
  }
  deriving stock (Eq, Show)

-- | The state with these sounds added, after those the input has already made, to
-- be played in order (spec "Sound" section 2).
emitSounds :: [SoundEvent] -> GameState -> GameState
emitSounds es st = st { soundOut = st.soundOut <> es }

-- | Before the first @Start@.
initialState :: GameState
initialState = GameState
  { phase = Idle
  , liveSettings = defaultSettings
  , enemies = []
  , spawnCounts = IntMap.empty
  , minisSpawned = 0
  , bossSpawned = False
  , overScreen = SummaryScreen
  , stageStatus = Fighting
  , extraPlan = []
  , extrasSpawned = IntMap.empty
  , boltPlan = []
  , charge = emptyCharge
  , powerPlan = []
  , powerBag = []
  , cometPlan = []
  , cometBag = []
  , cometsBought = Map.empty
  , bursts = []
  , doubleLeft = 0
  , reachCircles = emptyReach
  , nextEnemyId = 0
  , currentStage = defaultSettings.startingStage
  , stageClock = 0
  , sinceSpawn = 0
  , spawnWait = 0
  , spawnOwed = False
  , bags = IntMap.empty
  , rng = Rng (mkSMGen 0)
  , playerPos = Vec2 0 0
  , lastTime = Nothing
  , viewAspect = defaultAspect
  , focus = NoFocus
  , correctKeys = 0
  , wrongKeys = 0
  , typos = 0
  , kills = 0
  , streak = 0
  , bonus = 0
  , rhythm = emptyRhythm
  , bonusPayouts = []
  , lensAt = 0
  , chargeVeil = 0
  , roundPoints = 0
  , runKills = 0
  , longestStreak = 0
  , roundTime = 0
  , firstKeyAt = Nothing
  , pointsSpent = 0
  , lifeRanks = 0
  , restores = 0
  , graceRanks = 0
  , slowRanks = 0
  , pointsRanks = 0
  , bombs = 0
  , bombsBought = 0
  , extraPowers = []
  , challenge = Nothing
  , bombTime = 0
  , blast = Nothing
  , pointsRemainder = 0
  , roundBolts = 0
  , boltsRemainder = 0
  , boltsAtStart = 0
  , lives = defaultSettings.startingLives
  , maxLives = defaultSettings.startingLives
  , graceStart = Nothing
  , graceLength = 0
  , paused = False
  , panelOpen = False
  , windowFocused = True
  , roundResult = Nothing
  , soundOut = []
  , killAnims = []
  , menuBlasts = []
  , menuShakes = []
  , menuShots = []
  , camera = restingCamera defaultSettings.cameraTimeConstant (Vec2 0 0)
  , heading = restingHeading
  , cursor = Nothing
  , capsLock = False
  , spaceHeld = False
  , capsHintAt = Nothing
  , hitAt = Nothing
  , animRng = Rng (mkSMGen 0)
  , savedProgress = emptySave
  , saveNewer = False
  , tuningWord = False
  , pauseMenu = False
  , settingsOpen = False
  , barHeld = False
  , soundSeq = 0
  , menuTyping = Nothing
  , hangarFrom = Nothing
  , hangarSeq = 0
  , hangarRanks = Map.empty
  , resetArmed = False
  , menuRequest = Nothing
  , menuSeq = 0
  , stagedWith = []
  }

-- | The ranks of an Upgrade in force this Round: the Hangar's active ranks and
-- those bought at the Trader Outpost, which add (spec section 8).
totalRanks :: Upgrade -> GameState -> Int
totalRanks u st = Map.findWithDefault 0 u st.hangarRanks + case u of
  MaxLife -> st.lifeRanks
  GracePeriod -> st.graceRanks
  SlowerEnemies -> st.slowRanks
  MorePoints -> st.pointsRanks

-- | The clock words per minute is measured on: the Round's time and the time
-- the Bomb Challenges were typed on (spec section 16: "includes Bomb
-- Challenges"; the field's own clocks hold during one).
typingTime :: GameState -> Double
typingTime st = st.roundTime + st.bombTime

-- | The Enemy being typed, if any.
focusedEnemy :: GameState -> Maybe Enemy
focusedEnemy st = focusInfo st.focus >>= \(i, _) -> findEnemy i st

-- | Does the Round show the Focus circle, the line to the Player, the dimmed
-- Words and the star hue (spec A5, A6)? Only once the Hangar's save holds a
-- Power with a range (Freeze or Push back) or a Comet kind.
rangeShown :: GameState -> Bool
rangeShown st = not (Set.null (Set.intersection st.savedProgress.ownedPowers (Set.fromList [Freeze, PushBack])))
  || not (Set.null st.savedProgress.unlockedComets)

-- | A Speed-up is on: Space is held while the field is live (a Round running, not
-- paused, a Stage in play, no Bomb Challenge). Anywhere else Space is inert.
speedUp :: GameState -> Bool
speedUp st = st.spaceHeld && st.phase == Running && not st.paused && st.challenge == Nothing && st.stageStatus == Fighting

-- | The Focus circle's goal (spec A5): the centre and the reach at the Charge Step
-- of the Focused Enemy once a letter of its Word is typed, when it is a Power
-- Enemy that still has a ranged Power (round the Player) or a Comet a Typo has not
-- spoiled (round the Comet); 'Nothing' for Restore a Life, for a Lock, a Tab or no
-- Focus, and while 'rangeShown' is false.
focusRange :: GameState -> Maybe (Vec2, Double)
focusRange st = case st.focus of
  Focused i k | rangeShown st, k >= 1, Just e <- findEnemy i st -> case (e.enemyComet, e.enemyPower) of
    (Just c, _) | not c.cometSpoiled -> Just (e.enemyPos, cometReachAt cfg step)
    (Nothing, Just p) | p /= Restore -> Just (st.playerPos, reachAt cfg step)
    _ -> Nothing
  _ -> Nothing
  where
    cfg = st.liveSettings
    step = chargeStep st.charge

-- | The Enemy with this id, if it is still there.
findEnemy :: Int -> GameState -> Maybe Enemy
findEnemy i st = case filter ((== i) . (.enemyId)) st.enemies of
  e : _ -> Just e
  [] -> Nothing

distanceToPlayer :: GameState -> Enemy -> Double
distanceToPlayer st e = sqrt (dx * dx + dy * dy)
  where
    dx = e.enemyPos.vx - st.playerPos.vx
    dy = e.enemyPos.vy - st.playerPos.vy

-- | The distance to the Player as the game compares it, in whole millionths of
-- a unit: parked Enemies sit at @hitDistance@ up to rounding,
-- and that is a tie, not a win for whichever rounded lower. Used by the Focus
-- choice, the Words' Draw Order and the choice of the start letter a spawn
-- repeats. An 'Integer', because 'Int' has 32 bits in the wasm build, which
-- millionths of a unit overflow past about 2147 units.
distanceKey :: GameState -> Enemy -> Integer
distanceKey st e = round (1e6 * distanceToPlayer st e)

-- | The order "closest to the Player": by 'distanceKey', a tie going to the
-- earlier spawn (the smaller id). Used by the Focus choice and the choice of
-- the start letter to repeat.
closestKey :: GameState -> Enemy -> (Integer, Int)
closestKey st e = (distanceKey st e, e.enemyId)

-- | The Camera centre as of the last Tick ('Nothing' time reads as 0): where the
-- last frame drawn had it. 'Game.State.Typing.wordVisible' judges by it.
cameraNow :: GameState -> Vec2
cameraNow st = cameraCentreAt (fromMaybe 0 st.lastTime) st.camera

-- | Shots in flight at a time (the Dev hook's count).
activeShots :: Double -> GameState -> Int
activeShots t st = length [ () | k <- st.killAnims, t < shotArrival k ]

-- | Plus Signs on show at a time (arrived, not yet at the Player).
activePlusSigns :: Double -> GameState -> Int
activePlusSigns t st = length [ () | k <- st.killAnims, not k.kaBolt, p <- k.kaSigns, t >= shotArrival k, t < signEnd k p ]

-- | Hex nuts on show at a time (the signs of a Bolt Enemy's Kill).
activeNuts :: Double -> GameState -> Int
activeNuts t st = length [ () | k <- st.killAnims, k.kaBolt, p <- k.kaSigns, t >= shotArrival k, t < signEnd k p ]

-- | Every Word on show on any Enemy (a Mini-boss's shown Words each count),
-- the closest Enemy's first: what the start letter rules read ("Game.Words").
carriedWords :: GameState -> [Text]
carriedWords st = concatMap shownWords (sortOn (closestKey st) st.enemies)

-- | A Word with its first letter a capital.
capitalise :: Text -> Text
capitalise w = case T.uncons w of
  Just (c, rest) -> T.cons (toUpper c) rest
  Nothing -> w

-- | Draws a Word of a list of this many letters, given the Words carried (the
-- ones on show, closest first, and those of the list drawn so far). The start
-- letter rules hold; when no Word of that length fits them the limit is ignored
-- for this Word (spec section 5), so a Word is refused only when no Word of the
-- length is left that is not already on show. The bag and the generator move on.
drawListWord :: Words -> Int -> [Text] -> GameState -> Maybe (Text, GameState)
drawListWord ws len carried st = case drawWord ws len carried bag (unRng st.rng) of
  Just found -> Just (taken found)
  Nothing -> taken <$> relaxed [] (64 :: Int)
  where
    bag = IntMap.findWithDefault fullBag len st.bags
    -- Every Word of a list starts with a capital (spec section 5); the bag
    -- keeps the Word as the list has it.
    taken (w, bag', g) = (capitalise w, st { bags = IntMap.insert len bag' st.bags, rng = Rng g })
    -- Only the Words refused so far count, so no letter is full for the rest.
    relaxed rejected tries
      | tries <= 0 = Nothing
      | otherwise = case drawWord ws len rejected bag (unRng st.rng) of
          Just (w, _, _) | T.toLower w `elem` map T.toLower carried -> relaxed (w : rejected) (tries - 1)
          found -> found

-- | No key click: a Round that is paused
-- makes no game sound and no click, and a Speed-up ignores typing.
keyClickMuted :: GameState -> Bool
keyClickMuted st = (st.phase == Running && st.paused) || speedUp st
