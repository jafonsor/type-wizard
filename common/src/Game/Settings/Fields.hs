-- | The field table: each setting's key, label, description, group and range.
-- It holds no values: it is given the defaults ('fieldTable'), so that the
-- check of the defaults file can read the ranges before there are any. A range
-- is wide and only stops values that would break the game.
module Game.Settings.Fields
  ( Group (..)
  , groups
  , groupLabel
  , Field (..)
  , Spec (..)
  , NumSpec (..)
  , ColourSpec (..)
  , fieldTable
  , validColour
  ) where

import Data.Char (isHexDigit)
import Data.Text (Text)
import Data.Text qualified as T

import Game.Settings.Record (Settings (..), stageCount, stageKey)

-- | The reset groups, in page order.
data Group = Rules | Spawning | Stages | MiniBosses | Upgrades | Charge | Powers | Comets | Bombs | Prices | Camera | Animation | Timing | Colours | Testing
  deriving stock (Eq, Ord, Show, Enum, Bounded)

groups :: [Group]
groups = [minBound .. maxBound]

groupLabel :: Group -> Text
groupLabel = \case
  Rules -> "Rules"
  Spawning -> "Spawning"
  Stages -> "Stages"
  MiniBosses -> "Mini-bosses and Bosses"
  Upgrades -> "Upgrades"
  Charge -> "Charge"
  Powers -> "Powers"
  Comets -> "Comets"
  Bombs -> "Bombs"
  Prices -> "Prices"
  Camera -> "Camera"
  Animation -> "Animation"
  Timing -> "Timing"
  Colours -> "Colours"
  Testing -> "Testing shortcuts"

data Field = Field
  { fieldKey :: Text -- ^ the JSON key
  , fieldLabel :: Text
  , fieldDescription :: Text
    -- ^ one short sentence for the Player, shown under the control (ADR 0005);
    -- it says what the code does with the value, so it changes with that code
  , fieldGroup :: Group
  , fieldSpec :: Spec
  , fieldInDefaultsFile :: Bool
    -- ^ whether the defaults file has it (a testing shortcut is kept out, so
    -- that the deployed game cannot use it)
  }

data Spec = Num NumSpec | Colour ColourSpec

-- | A number. Whole-number fields have @integral@; their value is held as a
-- 'Double' here and rounded when stored. The bounds may depend on other fields
-- (the cross-field rules).
data NumSpec = NumSpec
  { integral :: Bool
  , numDefault :: Double
  , numMin :: Settings -> Double
  , numMax :: Settings -> Double
  , getNum :: Settings -> Double
  , putNum :: Double -> Settings -> Settings
  }

-- | A colour, @#rrggbb@.
data ColourSpec = ColourSpec
  { colourDefault :: Text
  , getColour :: Settings -> Text
  , putColour :: Text -> Settings -> Settings
  }

-- | Is it @#rrggbb@ (either case)?
validColour :: Text -> Bool
validColour t = case T.uncons t of
  Just ('#', hex) -> T.length hex == 6 && T.all isHexDigit hex
  _ -> False

-- | Every field, given the defaults, in page order (also the order of the
-- defaults file). A field comes after the one its bounds read ('firstStage'
-- before 'lastStage'), so one pass of 'Game.Settings.clampSettings' settles the
-- cross-field rules. The argument is only read for 'numDefault' and
-- 'colourDefault'.
fieldTable :: Settings -> [Field]
fieldTable defaults =
  [ whole "startingLives" "Starting Lives"
      "How many Lives you have when a Round starts; losing the last one ends the Round."
      Rules (.startingLives) (\v s -> s {startingLives = v}) (const 1) (const 1000)
  , real "gracePeriod" "Grace Period (s)"
      "How long the Player is safe after a Hit; an Enemy still touching the Player when this ends Hits again."
      Rules (.gracePeriod) (\v s -> s {gracePeriod = v}) (const 0) (const 3600)
  , whole "streakGroupSize" "Streak group size"
      "How many Kills without a Typo take a Shot's colour along its ramp from the first colour to the last."
      Rules (.streakGroupSize) (\v s -> s {streakGroupSize = v}) (const 1) (const 10000)

  , real "breather" "Breather (s)"
      "The pause between two Waves, in which nothing spawns; too long for a Stage, it shrinks to leave a second of Waves."
      Spawning (.breather) (\v s -> s {breather = v}) (const 0) (const 60)
  , real "wavePaceStart" "Wave pace at the start (%)"
      "The pace at the start of a Stage's Waves, in percent of the Stage's pace; the pace changes evenly from it to the end one."
      Spawning (.wavePaceStart) (\v s -> s {wavePaceStart = v}) (const 1) (const 1000)
  , real "wavePaceEnd" "Wave pace at the end (%)"
      "The pace at the end of a Stage's Waves, in percent of the Stage's pace; the pace rises evenly to it from the start one."
      Spawning (.wavePaceEnd) (\v s -> s {wavePaceEnd = v}) (const 1) (const 1000)
  , real "hitDistance" "Hit distance (units)"
      "How close an ordinary Enemy comes to the Player, centre to centre, before it stops and Hits."
      Spawning (.hitDistance) (\v s -> s {hitDistance = v}) (const 0.1) (const 2)
  , real "miniHitDistance" "Mini-boss Hit distance (units)"
      "How close a Mini-boss comes to the Player, centre to centre, before it Hits and is pushed back."
      Spawning (.miniHitDistance) (\v s -> s {miniHitDistance = v}) (const 0.1) (const 10)
  , real "bossHitDistance" "Boss Hit distance (units)"
      "How close a Boss comes to the Player, centre to centre, before it Hits and is pushed back."
      Spawning (.bossHitDistance) (\v s -> s {bossHitDistance = v}) (const 0.1) (const 10)
  , whole "extraLettersMin" "Extra Enemy letters, fewest"
      "The fewest letters an Extra Enemy's Word can have; each has a random number of letters from this to the most."
      Spawning (.extraLettersMin) (\v s -> s {extraLettersMin = v}) (const 3) (const 14)
  , whole "extraLettersMax" "Extra Enemy letters, most"
      "The most letters an Extra Enemy's Word can have; set below the fewest, the two swap places."
      Spawning (.extraLettersMax) (\v s -> s {extraLettersMax = v}) (const 3) (const 14)
  , whole "boltEnemies" "Bolt Enemies per Stage"
      "How many Enemies of each Stage award Bolts instead of Points, each in place of an ordinary spawn at a random moment."
      Spawning (.boltEnemies) (\v s -> s {boltEnemies = v}) (const 0) (const 100)
  , whole "powerEnemies" "Power Enemies per Stage"
      "How many Enemies of each Stage carry a Power, each in place of an ordinary spawn that is not a Bolt Enemy."
      Spawning (.powerEnemies) (\v s -> s {powerEnemies = v}) (const 0) (const 100)
  , whole "cometsPerStage" "Comets per Stage"
      "How many Enemies of each Stage after a Comet kind is bought are Comets, each taking an ordinary spawn not marked otherwise."
      Spawning (.cometsPerStage) (\v s -> s {cometsPerStage = v}) (const 0) (const 100)
  ] <> stageFields <>
  [ whole "miniBossWords" "Mini-boss Words"
      "How many Words a Mini-boss carries, typed in order; each one typed pays like a Kill."
      MiniBosses (.miniBossWords) (\v s -> s {miniBossWords = v}) (const 1) (const 20)
  , real "miniLongerChance" "Longer Word chance (%)"
      "The chance that a Word of a Mini-boss or Boss has more letters than the Stage's; 0 keeps them at the Stage's."
      MiniBosses (.miniLongerChance) (\v s -> s {miniLongerChance = v}) (const 0) (const 100)
  , whole "miniLongerMax" "Longer Word, extra letters"
      "The most letters a longer Mini-boss or Boss Word has above the Stage's (14 at most); each is 1 to this many more."
      MiniBosses (.miniLongerMax) (\v s -> s {miniLongerMax = v}) (const 0) (const 11)
  , real "miniApproach" "Mini-boss approach time"
      "How long a Mini-boss or Boss takes to reach the Player, as a multiple of the time typing all its letters at the Stage's pace."
      MiniBosses (.miniApproach) (\v s -> s {miniApproach = v}) (const 0.1) (const 100)
  , real "miniPushback" "Mini-boss pushback (%)"
      "How far a Hit slides a Mini-boss or Boss back, in percent of the way from where it is to the edge of the default view."
      MiniBosses (.miniPushback) (\v s -> s {miniPushback = v}) (const 0) (const 100)

  , whole "lifePerRank" "Maximum Life per rank"
      "How many Lives one rank of Maximum Life bought at the Trader Outpost adds; the new Lives arrive empty."
      Upgrades (.lifePerRank) (\v s -> s {lifePerRank = v}) (const 1) (const 100)
  , whole "outpostLifeRanks" "Maximum Life ranks at the Trader Outpost"
      "How many ranks of Maximum Life a Round can buy at the Trader Outpost; they last the Round."
      Upgrades (.outpostLifeRanks) (\v s -> s {outpostLifeRanks = v}) (const 0) (const 99)
  , real "gracePerRank" "Grace Period per rank (s)"
      "How many seconds one rank of Grace Period bought at the Trader Outpost adds to the Grace Period after a Hit."
      Upgrades (.gracePerRank) (\v s -> s {gracePerRank = v}) (const 0) (const 60)
  , whole "outpostGraceRanks" "Grace Period ranks at the Trader Outpost"
      "How many ranks of Grace Period a Round can buy at the Trader Outpost; they last the Round."
      Upgrades (.outpostGraceRanks) (\v s -> s {outpostGraceRanks = v}) (const 0) (const 99)
  , real "slowerPerRank" "Slower Enemies per rank (%)"
      "The percent one rank of slower Enemy movement takes off every Enemy's speed, Mini-bosses and Bosses too; ranks add up."
      Upgrades (.slowerPerRank) (\v s -> s {slowerPerRank = v}) (const 0) (const 100)
  , whole "outpostSlowerRanks" "Slower Enemies ranks at the Trader Outpost"
      "How many ranks of slower Enemy movement a Round can buy at the Trader Outpost; they last the Round."
      Upgrades (.outpostSlowerRanks) (\v s -> s {outpostSlowerRanks = v}) (const 0) (const 99)
  , real "pointsPerRank" "More Points per rank (%)"
      "The percent one rank of More Points adds to every award of Points; ranks add up and fractions carry over in the Round."
      Upgrades (.pointsPerRank) (\v s -> s {pointsPerRank = v}) (const 0) (const 1000)
  , whole "outpostPointsRanks" "More Points ranks at the Trader Outpost"
      "How many ranks of More Points a Round can buy at the Trader Outpost; they last the Round."
      Upgrades (.outpostPointsRanks) (\v s -> s {outpostPointsRanks = v}) (const 0) (const 99)
  , whole "hangarLifeRanks" "Maximum Life ranks in the Hangar"
      "The most permanent ranks of Maximum Life the Hangar sells; owned ranks above it are cut, with no refund."
      Upgrades (.hangarLifeRanks) (\v s -> s {hangarLifeRanks = v}) (const 0) (const 3)
  , whole "hangarGraceRanks" "Grace Period ranks in the Hangar"
      "The most permanent ranks of Grace Period the Hangar sells; owned ranks above it are cut, with no refund."
      Upgrades (.hangarGraceRanks) (\v s -> s {hangarGraceRanks = v}) (const 0) (const 3)
  , whole "hangarSlowerRanks" "Slower Enemies ranks in the Hangar"
      "The most permanent ranks of slower Enemy movement the Hangar sells; owned ranks above it are cut, with no refund."
      Upgrades (.hangarSlowerRanks) (\v s -> s {hangarSlowerRanks = v}) (const 0) (const 3)
  , whole "hangarPointsRanks" "More Points ranks in the Hangar"
      "The most permanent ranks of More Points the Hangar sells; owned ranks above it are cut, with no refund."
      Upgrades (.hangarPointsRanks) (\v s -> s {hangarPointsRanks = v}) (const 0) (const 3)
  , real "chargeHold" "Sticky Fill hold (s)"
      "How many seconds the Sticky Fill stays put once the Charge has fallen below it, before it slides down."
      Charge (.chargeHold) (\v s -> s {chargeHold = v}) (const 0) (const 60)
  , real "chargeSlide" "Sticky Fill slide (Steps/s)"
      "How fast the Sticky Fill closes on the Charge once its hold is over, in Steps a second beyond the drain; it eases in."
      Charge (.chargeSlide) (\v s -> s {chargeSlide = v}) (const 0) (const 100)
  , real "rhythmFill" "Rhythm fill (s)"
      "Seconds of steady typing that fill the Rhythm once; a full Rhythm pays its Bonus and starts again."
      Charge (.rhythmFill) (\v s -> s {rhythmFill = v}) (const 0.5) (const 600)
  , real "rhythmGap" "Rhythm gap (s)"
      "The longest pause between two correct letters that still counts as steady typing; a longer one stops the Rhythm's fill."
      Charge (.rhythmGap) (\v s -> s {rhythmGap = v}) (const 0.1) (const 60)
  , whole "bonusFirst" "Rhythm Bonus, Charge Step 1"
      "The Bonus a full Rhythm adds at Charge Step 1, rising in five even groups of Steps to the Step 20 value."
      Charge (.bonusFirst) (\v s -> s {bonusFirst = v}) (const 0) (const 100)
  , whole "bonusLast" "Rhythm Bonus, Charge Step 20"
      "The Bonus a full Rhythm adds at Charge Step 20, the last of the five groups of Steps."
      Charge (.bonusLast) (\v s -> s {bonusLast = v}) (const 0) (const 100)
  , real "chargeThrobPeriod" "Charge border throb (s)"
      "Seconds one throb of the border round the current Charge Step takes; its brightness and spread grow with the Rhythm's fill."
      Charge (.chargeThrobPeriod) (\v s -> s {chargeThrobPeriod = v}) (const 0.1) (const 60)
  , real "chargeThrobPeak" "Charge border brightness"
      "How bright the border round the current Charge Step is at the top of its throb, from 0 (dark) to 1 (full)."
      Charge (.chargeThrobPeak) (\v s -> s {chargeThrobPeak = v}) (const 0) (const 1)
  , real "chargeBorderThickness" "Charge border thickness"
      "How thick the border round the current Charge Step is at a full Rhythm, in HUD units, where a Step is about one tall."
      Charge (.chargeBorderThickness) (\v s -> s {chargeBorderThickness = v}) (const 0) (const 0.5)
  , real "chargeHaloReach" "Charge border halo"
      "How far the soft halo round that border spills outside the Step at a full Rhythm, in HUD units; 0 has no halo."
      Charge (.chargeHaloReach) (\v s -> s {chargeHaloReach = v}) (const 0) (const 2)
  , real "doubleSecondsStep1" "Double Points, Charge Step 1 (s)"
      "Seconds of double Points from a Power Enemy killed at Charge Step 1, rising evenly to Step 20; more time adds."
      Powers (.doubleSecondsStep1) (\v s -> s {doubleSecondsStep1 = v}) (const 0) (const 600)
  , real "doubleSecondsStep20" "Double Points, Charge Step 20 (s)"
      "How many seconds double Points lasts when its Power Enemy is killed at Charge Step 20."
      Powers (.doubleSecondsStep20) (\v s -> s {doubleSecondsStep20 = v}) (const 0) (const 600)
  , real "reachStep1" "Reach, Charge Step 1 (units)"
      "How far from the Player a Freeze or Push back Power Enemy killed at Charge Step 1 reaches, rising evenly to Step 20."
      Powers (.reachStep1) (\v s -> s {reachStep1 = v}) (const 0) (const 100)
  , real "reachStep20" "Reach, Charge Step 20 (units)"
      "How far from the Player a Freeze or Push back Power Enemy killed at Charge Step 20 reaches."
      Powers (.reachStep20) (\v s -> s {reachStep20 = v}) (const 0) (const 100)
  , real "freezeSeconds" "Freeze time (s)"
      "How many seconds a Freeze Power Enemy stops each Enemy within its reach; freezing it again adds time."
      Powers (.freezeSeconds) (\v s -> s {freezeSeconds = v}) (const 0) (const 600)
  , real "pushDistance" "Push back distance (units)"
      "How many units a Push back Power Enemy slides each Enemy within its reach away from the Player, over a third of a second."
      Powers (.pushDistance) (\v s -> s {pushDistance = v}) (const 0) (const 1000)
  , real "cometSpeed" "Comet speed (times the Stage's)"
      "How fast a Comet flies at the Player, as a multiple of the Stage's Enemy speed; slower-movement ranks apply to it as well."
      Comets (.cometSpeed) (\v s -> s {cometSpeed = v}) (const 0) (const 20)
  , whole "cometSymbolsMin" "Comet Word symbols, fewest"
      "The fewest symbols a Comet's Word can have; each Comet has a random number of symbols from this to the most."
      Comets (.cometSymbolsMin) (\v s -> s {cometSymbolsMin = v}) (const 1) (const 20)
  , whole "cometSymbolsMax" "Comet Word symbols, most"
      "The most symbols a Comet's Word can have; set below the fewest, the two swap places."
      Comets (.cometSymbolsMax) (\v s -> s {cometSymbolsMax = v}) (const 1) (const 20)
  , real "cometReachStep1" "Comet reach, Charge Step 1 (units)"
      "How far from where a Comet is killed at Charge Step 1 its effect reaches, centre to centre; the Steps between are even."
      Comets (.cometReachStep1) (\v s -> s {cometReachStep1 = v}) (const 0) (const 100)
  , real "cometReachStep20" "Comet reach, Charge Step 20 (units)"
      "How far from where a Comet is killed at Charge Step 20 its effect reaches."
      Comets (.cometReachStep20) (\v s -> s {cometReachStep20 = v}) (const 0) (const 100)
  , real "shockwavePush" "Shockwave push (units)"
      "How many units a Shockwave Comet slides each Enemy in its reach away from the Player, with no ranks bought."
      Comets (.shockwavePush) (\v s -> s {shockwavePush = v}) (const 0) (const 1000)
  , real "shockwaveStep" "Shockwave push per rank (units)"
      "How many more units each rank of Shockwave bought this Round adds to the push."
      Comets (.shockwaveStep) (\v s -> s {shockwaveStep = v}) (const 0) (const 1000)
  , real "freezeCometSeconds" "Freeze Comet time (s)"
      "How many seconds a Freeze Comet stops each Enemy in its reach, with no ranks bought; freezing it again adds time."
      Comets (.freezeCometSeconds) (\v s -> s {freezeCometSeconds = v}) (const 0) (const 600)
  , real "freezeCometStep" "Freeze Comet time per rank (s)"
      "How many more seconds each rank of Freeze bought this Round adds to the time."
      Comets (.freezeCometStep) (\v s -> s {freezeCometStep = v}) (const 0) (const 600)
  , real "jackpotSeconds" "Jackpot time (s)"
      "How many seconds a Jackpot Comet doubles what each Enemy in its reach awards, with no ranks bought; more time adds."
      Comets (.jackpotSeconds) (\v s -> s {jackpotSeconds = v}) (const 0) (const 600)
  , real "jackpotStep" "Jackpot time per rank (s)"
      "How many more seconds each rank of Jackpot bought this Round adds to the time."
      Comets (.jackpotStep) (\v s -> s {jackpotStep = v}) (const 0) (const 600)
  , whole "cometRanks" "Comet ranks at the Trader Outpost"
      "The most ranks of a Comet kind a Round buys at the Trader Outpost, once the kind itself is bought."
      Comets (.cometRanks) (\v s -> s {cometRanks = v}) (const 0) (const 9)
  , whole "bombsHeld" "Bombs held"
      "The most Bombs you can hold at once; the Trader Outpost sells no more while you hold that many."
      Bombs (.bombsHeld) (\v s -> s {bombsHeld = v}) (const 0) (const 9)
  , whole "bombWords" "Bomb Challenge Words"
      "How many Words a Bomb Challenge has, none twice; each completed Word adds 1 to the Streak and pays no Points."
      Bombs (.bombWords) (\v s -> s {bombWords = v}) (const 1) (const 40)
  , whole "bombLettersMin" "Challenge Word letters, fewest"
      "The fewest letters a Bomb Challenge Word can have; each Word has a random number of letters from this to the most."
      Bombs (.bombLettersMin) (\v s -> s {bombLettersMin = v}) (const 3) (const 14)
  , whole "bombLettersMax" "Challenge Word letters, most"
      "The most letters a Bomb Challenge Word can have; set below the fewest, the two swap places."
      Bombs (.bombLettersMax) (\v s -> s {bombLettersMax = v}) (const 3) (const 14)
  , real "bombRadiusMin" "Blast radius, lowest (units)"
      "How far from the Player a Bomb reaches when the challenge was typed at the lowest speed or with a Typo."
      Bombs (.bombRadiusMin) (\v s -> s {bombRadiusMin = v}) (const 0) (const 200)
  , real "bombRadiusMax" "Blast radius, highest (units)"
      "How far from the Player a Bomb reaches when the challenge was typed at the highest speed; the radius grows evenly between."
      Bombs (.bombRadiusMax) (\v s -> s {bombRadiusMax = v}) (const 0) (const 200)
  , real "bombSpeedMin" "Challenge speed, lowest (% of pace)"
      "The challenge speed, in percent of the Stage's pace, at or below which the Bomb has its lowest radius."
      Bombs (.bombSpeedMin) (\v s -> s {bombSpeedMin = v}) (const 0) (const 10000)
  , real "bombSpeedMax" "Challenge speed, highest (% of pace)"
      "The challenge speed, in percent of the Stage's pace, at or above which the Bomb has its highest radius."
      Bombs (.bombSpeedMax) (\v s -> s {bombSpeedMax = v}) (const 0) (const 10000)
  , whole "upgradeRankPrice" "Upgrade rank price (Points)"
      "What the first rank of an Upgrade costs at the Trader Outpost, in the Round's Points."
      Prices (.upgradeRankPrice) (\v s -> s {upgradeRankPrice = v}) (const 0) (const 1000000)
  , whole "upgradeRankStep" "Upgrade rank price step (Points)"
      "What each rank of an Upgrade already bought this Round adds to the price of its next rank."
      Prices (.upgradeRankStep) (\v s -> s {upgradeRankStep = v}) (const 0) (const 1000000)
  , whole "restorePrice" "Restore price (Points)"
      "What the first restore of a Life costs at the Trader Outpost, in the Round's Points."
      Prices (.restorePrice) (\v s -> s {restorePrice = v}) (const 0) (const 1000000)
  , whole "restoreStep" "Restore price step (Points)"
      "What each restore already bought this Round adds to the price of the next one."
      Prices (.restoreStep) (\v s -> s {restoreStep = v}) (const 0) (const 1000000)
  , whole "bombPrice" "Bomb price (Points)"
      "What the first Bomb of a Round costs at the Trader Outpost, in the Round's Points."
      Prices (.bombPrice) (\v s -> s {bombPrice = v}) (const 0) (const 1000000)
  , whole "bombStep" "Bomb price step (Points)"
      "What each Bomb already bought this Round adds to the price of the next one."
      Prices (.bombStep) (\v s -> s {bombStep = v}) (const 0) (const 1000000)
  , whole "extraPrice1" "Extra Power Enemy 1 price (Points)"
      "What the first extra Power Enemy bought in a Break costs at the Trader Outpost, in the Round's Points."
      Prices (.extraPrice1) (\v s -> s {extraPrice1 = v}) (const 0) (const 1000000)
  , whole "extraPrice2" "Extra Power Enemy 2 price (Points)"
      "What the second extra Power Enemy bought in a Break costs at the Trader Outpost, in the Round's Points."
      Prices (.extraPrice2) (\v s -> s {extraPrice2 = v}) (const 0) (const 1000000)
  , whole "extraPrice3" "Extra Power Enemy 3 price (Points)"
      "What the third extra Power Enemy bought in a Break costs at the Trader Outpost, in the Round's Points."
      Prices (.extraPrice3) (\v s -> s {extraPrice3 = v}) (const 0) (const 1000000)
  , whole "cometKindPrice" "Comet kind price (Points)"
      "What a Comet kind costs at the Trader Outpost, in the Round's Points, once a Round, after it is unlocked in the Hangar."
      Prices (.cometKindPrice) (\v s -> s {cometKindPrice = v}) (const 0) (const 1000000)
  , whole "cometRankPrice" "Comet rank price (Points)"
      "What the first rank of a Comet kind costs at the Trader Outpost, in the Round's Points."
      Prices (.cometRankPrice) (\v s -> s {cometRankPrice = v}) (const 0) (const 1000000)
  , whole "cometRankStep" "Comet rank price step (Points)"
      "What each rank of that Comet kind already bought this Round adds to the price of the next one."
      Prices (.cometRankStep) (\v s -> s {cometRankStep = v}) (const 0) (const 1000000)
  , whole "cometUnlockPrice" "Comet unlock price (Bolts)"
      "What unlocking a Comet kind costs in the Hangar, in Bolts."
      Prices (.cometUnlockPrice) (\v s -> s {cometUnlockPrice = v}) (const 0) (const 1000000)
  , whole "restoreUnlockPrice" "Restore a Life unlock price (Bolts)"
      "What unlocking the Restore a Life Power costs in the Hangar, in Bolts; it is bought once and not refunded."
      Prices (.restoreUnlockPrice) (\v s -> s {restoreUnlockPrice = v}) (const 0) (const 1000000)
  , whole "freezeUnlockPrice" "Freeze unlock price (Bolts)"
      "What unlocking the Freeze Power costs in the Hangar, in Bolts; it is bought once and not refunded."
      Prices (.freezeUnlockPrice) (\v s -> s {freezeUnlockPrice = v}) (const 0) (const 1000000)
  , whole "pushUnlockPrice" "Push back unlock price (Bolts)"
      "What unlocking the Push back Power costs in the Hangar, in Bolts; it is bought once and not refunded."
      Prices (.pushUnlockPrice) (\v s -> s {pushUnlockPrice = v}) (const 0) (const 1000000)
  , whole "doubleUnlockPrice" "Double Points unlock price (Bolts)"
      "What unlocking the Double Points Power costs in the Hangar, in Bolts; it is bought once and not refunded."
      Prices (.doubleUnlockPrice) (\v s -> s {doubleUnlockPrice = v}) (const 0) (const 1000000)
  , whole "hangarPrice1" "Hangar rank 1 price (Bolts)"
      "What the first permanent rank of any Upgrade costs in the Hangar, in Bolts."
      Prices (.hangarPrice1) (\v s -> s {hangarPrice1 = v}) (const 0) (const 1000000)
  , whole "hangarPrice2" "Hangar rank 2 price (Bolts)"
      "What the second permanent rank of any Upgrade costs in the Hangar, in Bolts."
      Prices (.hangarPrice2) (\v s -> s {hangarPrice2 = v}) (const 0) (const 1000000)
  , whole "hangarPrice3" "Hangar rank 3 price (Bolts)"
      "What the third permanent rank of any Upgrade costs in the Hangar, in Bolts."
      Prices (.hangarPrice3) (\v s -> s {hangarPrice3 = v}) (const 0) (const 1000000)

  , real "worldHeight" "World height (units)"
      "How many units the field shows from top to bottom (the HUD keeps its size); higher zooms out and makes Words smaller."
      Camera (.worldHeight) (\v s -> s {worldHeight = v}) (const 4) (const 200)
  , real "cameraTimeConstant" "Camera time constant (s)"
      "How long a Camera slide, to a Focused Enemy or back, takes to get about two thirds of the way; higher is slower."
      Camera (.cameraTimeConstant) (\v s -> s {cameraTimeConstant = v}) (const 0) (const 60)
  , real "cameraInset" "Camera inset (units)"
      "When Focus begins, the Camera tries to bring the whole Word at least this far inside the screen edges."
      Camera (.cameraInset) (\v s -> s {cameraInset = v}) (const 0) (const 100)
  , real "playerMargin" "Player margin (units)"
      "When Focus begins, the Camera never slides the Player closer to an edge than this, even if the Word stays off screen."
      Camera (.playerMargin) (\v s -> s {playerMargin = v}) (const 0) (const 100)
  , real "cameraFollow" "Camera follow"
      "How far towards a Focused Enemy the Camera slides, or further to show its Word; higher spawns Enemies further out."
      Camera (.cameraFollow) (\v s -> s {cameraFollow = v}) (const 0) (const 2)

  , real "shotDuration" "Shot duration (s)"
      "How long the Shot takes to reach a killed Enemy, whose ship stays on screen until then."
      Animation (.shotDuration) (\v s -> s {shotDuration = v}) (const 0) (const 60)
  , real "plusFlyDuration" "Plus Sign fly duration (s)"
      "How long a Plus Sign takes to fly to the Player, where it adds 1 to the Points Counter."
      Animation (.plusFlyDuration) (\v s -> s {plusFlyDuration = v}) (const 0) (const 60)
  , real "plusHold" "Plus Sign hold (s)"
      "How long a Kill's Plus Signs wait where they appear before the first one flies to the Player."
      Animation (.plusHold) (\v s -> s {plusHold = v}) (const 0) (const 60)
  , real "plusStagger" "Plus Sign gap (s)"
      "The gap between one Plus Sign leaving and the next, shortened to fit the longest stagger; 0 sends them together."
      Animation (.plusStagger) (\v s -> s {plusStagger = v}) (const 0) (const 60)
  , real "plusStaggerMax" "Plus Sign longest stagger (s)"
      "The most time from a Kill's first Plus Sign leaving to its last; 0 sends them all together."
      Animation (.plusStaggerMax) (\v s -> s {plusStaggerMax = v}) (const 0) (const 60)
  , real "plusSpreadRadius" "Plus Sign spread radius (units)"
      "How far from the killed Enemy its Plus Signs can appear, scattered at random; 0 stacks them on one spot."
      Animation (.plusSpreadRadius) (\v s -> s {plusSpreadRadius = v}) (const 0) (const 100)
  , real "cursorSnapTime" "Cursor snap time (s)"
      "How long the Cursor's brackets take to close in on an Enemy when Focus begins."
      Animation (.cursorSnapTime) (\v s -> s {cursorSnapTime = v}) (const 0) (const 60)
  , real "cursorSnapScale" "Cursor snap scale"
      "How far apart the Cursor's brackets start, as a multiple of their resting gap; 1 means no closing in."
      Animation (.cursorSnapScale) (\v s -> s {cursorSnapScale = v}) (const 0) (const 100)
  , real "cursorPulseAmount" "Cursor pulse amount"
      "How far the Cursor's brackets move in and out once closed, as a fraction of their gap; 0 keeps them still."
      Animation (.cursorPulseAmount) (\v s -> s {cursorPulseAmount = v}) (const 0) (const 10)
  , real "cursorPulsePeriod" "Cursor pulse period (s)"
      "How long one in-and-out pulse of the Cursor takes; higher pulses more slowly."
      Animation (.cursorPulsePeriod) (\v s -> s {cursorPulsePeriod = v}) (const 0.01) (const 60)
  , real "explodeReturnTime" "Item explode-and-return time (s)"
      "How long a bought item's Enemy is gone from the Outpost or Hangar ring before it returns with its new state."
      Animation (.explodeReturnTime) (\v s -> s {explodeReturnTime = v}) (const 0) (const 60)
  , real "floatPixels" "Menu Enemy float (px)"
      "How many field pixels a menu Enemy's sprite drifts toward and away from the ship; 0 keeps it still."
      Animation (.floatPixels) (\v s -> s {floatPixels = v}) (const 0) (const 100)
  , real "shakeTime" "Menu shake time (s)"
      "How long a menu Enemy shakes when its word is typed but cannot be bought."
      Animation (.shakeTime) (\v s -> s {shakeTime = v}) (const 0) (const 60)
  , real "rangeFade" "Focus circle fade (s)"
      "How long the Focus circle takes to fade out after a Typo or a Tab."
      Animation (.rangeFade) (\v s -> s {rangeFade = v}) (const 0.01) (const 60)
  , real "starHueEase" "Star hue ease (s)"
      "About how long the stars take to settle on the hue of a new Charge Step."
      Animation (.starHueEase) (\v s -> s {starHueEase = v}) (const 0.1) (const 60)
  , real "otherWordsPercent" "Other Words brightness (%)"
      "How much of its brightness each other Word keeps while the Player types one; 100 leaves them as they are."
      Animation (.otherWordsPercent) (\v s -> s {otherWordsPercent = v}) (const 0) (const 100)
  , real "unaffordablePercent" "Unaffordable opacity (%)"
      "How opaque a menu Enemy is when the Player cannot pay for its item; 100 shows it like any other."
      Animation (.unaffordablePercent) (\v s -> s {unaffordablePercent = v}) (const 0) (const 100)
  , real "spaceSpeedFactor" "Space speed-up (times)"
      "How many times faster Enemies move while Space is held; 1 changes nothing."
      Animation (.spaceSpeedFactor) (\v s -> s {spaceSpeedFactor = v}) (const 1) (const 10)
  , real "rushStarFactor" "Speed-up star speed (times)"
      "How many times faster stars stream away than the idle drift while Space is held; streaks grow with it."
      Animation (.rushStarFactor) (\v s -> s {rushStarFactor = v}) (const 1) (const 50)
  , real "chargeBehindOpacity" "Charge bar behind Enemies (%)"
      "How much of the Charge bar still shows while an Enemy or a Word is behind it; 100 never fades it."
      Animation (.chargeBehindOpacity) (\v s -> s {chargeBehindOpacity = v}) (const 0) (const 100)
  , real "chargeFade" "Charge bar fade time (s)"
      "How many seconds the Charge bar takes to fade as an Enemy or a Word comes behind it or leaves; 0 is at once."
      Animation (.chargeFade) (\v s -> s {chargeFade = v}) (const 0) (const 5)
  , real "counterOpacity" "Counter opacity (%)"
      "How faint the huge Points (Trader Outpost) or Bolts (Hangar) number behind the ship is: 0 is invisible, 100 is solid gold."
      Animation (.counterOpacity) (\v s -> s {counterOpacity = v}) (const 0) (const 100)
  , real "maxTickDt" "Longest tick (s)"
      "The most time the Round can advance in one screen update; a longer gap slows play, and higher allows bigger jumps."
      Timing (.maxTickDt) (\v s -> s {maxTickDt = v}) (const 0.001) (const 10)

  , colour "stage1Colour" "Stages 1 to 3"
      "The colour of the squares of Enemies in Stages 1 to 3."
      (.stage1Colour) (\v s -> s {stage1Colour = v})
  , colour "stage2Colour" "Stages 4 to 6"
      "The colour of the squares of Enemies in Stages 4 to 6."
      (.stage2Colour) (\v s -> s {stage2Colour = v})
  , colour "stage3Colour" "Stages 7 to 9"
      "The colour of the squares of Enemies in Stages 7 to 9."
      (.stage3Colour) (\v s -> s {stage3Colour = v})
  , colour "stage4Colour" "Stages 10 to 12"
      "The colour of the squares of Enemies in Stages 10 to 12."
      (.stage4Colour) (\v s -> s {stage4Colour = v})
  , colour "stage5Colour" "Stages 13 to 15"
      "The colour of the squares of Enemies in Stages 13 to 15."
      (.stage5Colour) (\v s -> s {stage5Colour = v})
  , colour "stage6Colour" "Stages 16 to 18"
      "The colour of the squares of Enemies in Stages 16 to 18."
      (.stage6Colour) (\v s -> s {stage6Colour = v})
  , colour "playerColour" "Player"
      "The colour of the Player's ship (its engine is blue)."
      (.playerColour) (\v s -> s {playerColour = v})
  , colour "backgroundColour" "Background"
      "The colour of the background during a Round, and of the plate behind each Word."
      (.backgroundColour) (\v s -> s {backgroundColour = v})
  , real "wordPlateOpacity" "Word plate opacity"
      "How solid the background-coloured plate behind each Word is: 0 is invisible, 1 hides what is behind it."
      Colours (.wordPlateOpacity) (\v s -> s {wordPlateOpacity = v}) (const 0) (const 1)
  , colour "starColour" "Stars"
      "The colour of the still stars on the background."
      (.starColour) (\v s -> s {starColour = v})
  , colour "letterDefaultColour" "Letter"
      "The colour of letters still to be typed in Words, and of the Points, Total and Streak lines."
      (.letterDefaultColour) (\v s -> s {letterDefaultColour = v})
  , colour "letterTypedColour" "Letter typed"
      "The colour of the typed letters of the Focused Word, and of the Cursor outside Lock."
      (.letterTypedColour) (\v s -> s {letterTypedColour = v})
  , colour "letterLockColour" "Letter Lock-expected"
      "During Lock, the colour of the letter you must type next, and of the Cursor."
      (.letterLockColour) (\v s -> s {letterLockColour = v})
  , colour "shotStartColour" "Shot ramp start"
      "The Shot and Plus Signs start at this colour and shift to the end one as the Streak grows."
      (.shotStartColour) (\v s -> s {shotStartColour = v})
  , colour "shotEndColour" "Shot ramp end"
      "The colour the Shot and Plus Signs reach once the Streak has gone through ten Streak groups."
      (.shotEndColour) (\v s -> s {shotEndColour = v})

  , (whole "startingStage" "Starting Stage"
      "The Stage a Round starts at, to try a late one; it is kept out of the defaults file."
      Testing (.startingStage) (\v s -> s {startingStage = v}) (const 1) (const (fromIntegral stageCount)))
      {fieldInDefaultsFile = False}
  , (whole "savedBolts" "Saved Bolts"
      "Sets the saved Bolts to this number when you change it to more than 0; 0 leaves them alone."
      Testing (.savedBolts) (\v s -> s {savedBolts = v}) (const 0) (const 1000000000))
      {fieldInDefaultsFile = False}
  ]
  where
    -- The Stage table, row by row: a column's cells all have its description
    -- (ADR 0005), and each cell its own place in the column's list.
    stageFields =
      [ f
      | n <- [1 .. stageCount]
      , f <-
          [ real (stageKey n "Pace") ("Stage " <> tshow n <> " pace (wpm)")
              "The words a minute the Stage's Enemies come at, averaged over its length (5 characters a word); higher is more crowded."
              Stages ((.stagePaces) `cell` n) (\v s -> s {stagePaces = setAt n v s.stagePaces})
              (const 1) (const 2000)
          , real (stageKey n "Length") ("Stage " <> tshow n <> " length (s)")
              "How long the Stage's three Waves and the pauses between them last together; it ends after that, once the field is empty."
              Stages ((.stageLengths) `cell` n) (\v s -> s {stageLengths = setAt n v s.stageLengths})
              (const 1) (const 3600)
          , whole (stageKey n "Letters") ("Stage " <> tshow n <> " Word letters")
              "How many letters the Words of the Stage's Enemies have."
              Stages ((.stageWordLetters) `cell` n) (\v s -> s {stageWordLetters = setAt n v s.stageWordLetters})
              (const 3) (const 14)
          , whole (stageKey n "Minis") ("Stage " <> tshow n <> " Mini-bosses")
              "How many Mini-bosses come among the Stage's Waves, each in place of an ordinary Enemy and spread evenly through them."
              Stages ((.stageMinis) `cell` n) (\v s -> s {stageMinis = setAt n v s.stageMinis})
              (const 0) (const 100)
          , whole (stageKey n "Boss") ("Stage " <> tshow n <> " Boss Words")
              "How many Words the Stage's Boss carries, typed in order; each one typed pays like a Kill."
              Stages ((.stageBossWords) `cell` n) (\v s -> s {stageBossWords = setAt n v s.stageBossWords})
              (const 1) (const 50)
          , real (stageKey n "Speed") ("Stage " <> tshow n <> " Enemy speed (units/s)")
              "How fast the Stage's Enemies move towards the Player; higher leaves less time to type their Words."
              Stages ((.stageSpeeds) `cell` n) (\v s -> s {stageSpeeds = setAt n v s.stageSpeeds})
              (const 0.01) (const 100)
          , real (stageKey n "Extra") ("Stage " <> tshow n <> " extra letters (%)")
              "How many letters of Extra Enemies come on top of the Stage's pace, in percent of the letters its pace brings; 0 brings none."
              Stages ((.stageExtraLetters) `cell` n) (\v s -> s {stageExtraLetters = setAt n v s.stageExtraLetters})
              (const 0) (const 1000)
          ]
      ]
    tshow = T.pack . show
    cell :: (Settings -> [a]) -> Int -> Settings -> a
    cell get n s = get s !! (n - 1)
    setAt :: Int -> a -> [a] -> [a]
    setAt n v xs = take (n - 1) xs <> [v] <> drop n xs
    real :: Text -> Text -> Text -> Group -> (Settings -> Double) -> (Double -> Settings -> Settings)
         -> (Settings -> Double) -> (Settings -> Double) -> Field
    real key label description grp get put lo hi =
      Field key label description grp (Num (NumSpec False (get defaults) lo hi get put)) True

    whole :: Text -> Text -> Text -> Group -> (Settings -> Int) -> (Int -> Settings -> Settings)
          -> (Settings -> Double) -> (Settings -> Double) -> Field
    whole key label description grp get put lo hi =
      Field key label description grp
        (Num (NumSpec True (fromIntegral (get defaults)) lo hi (fromIntegral . get) (put . round))) True

    colour :: Text -> Text -> Text -> (Settings -> Text) -> (Text -> Settings -> Settings) -> Field
    colour key label description get put =
      Field key label description Colours (Colour (ColourSpec (get defaults) get put)) True
