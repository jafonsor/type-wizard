-- | The settings as a playtesting tool (ADR 0007): the defaults file, the
-- stored form that holds only what differs from it, the differences the
-- Settings page lists and the ranges. Nothing here states a default, so a
-- retuned defaults file passes (the specs' numbers are pinned in the
-- "settings" tests).
module DefaultsTests (defaultsTests) where

import Data.Aeson (Value (..), eitherDecodeStrict)
import Data.Aeson.Key qualified as Key
import Data.Aeson.KeyMap qualified as KeyMap
import Data.ByteString qualified as BS
import Data.Either (isLeft)
import Data.FileEmbed (embedFile, makeRelativeToProject)
import Data.List (isInfixOf, sort, sortOn)
import Data.Text (Text)
import Data.Text qualified as T
import Data.Text.Encoding (decodeUtf8, encodeUtf8)
import Renderer (Frame (..), Viewport (..))
import Renderer.Internal (Affine (..), Instance (..), flatten)
import Renderer.Internal qualified as Drawn
import Test.HUnit

import Game.Save (emptySave)
import Game.Scene (buildScene)
import Game.Settings
import Game.State
import Game.Words (Words, mkWords)

-- | @common/defaults.json@ as committed.
committed :: BS.ByteString
committed = $(makeRelativeToProject "defaults.json" >>= embedFile)

num :: Text -> NumSpec
num k = case [ n | f <- fields, f.fieldKey == k, Num n <- [f.fieldSpec] ] of
  n : _ -> n
  [] -> error ("no number " <> T.unpack k)

col :: Text -> ColourSpec
col k = case [ c | f <- fields, f.fieldKey == k, Colour c <- [f.fieldSpec] ] of
  c : _ -> c
  [] -> error ("no colour " <> T.unpack k)

edit :: Text -> Double -> Settings -> Settings
edit k = setNumber (num k)

paint :: Text -> Text -> Settings -> Settings
paint k = setColour (col k)

-- | The defaults.
d :: Settings
d = defaultSettings

-- | A record with a few values changed, as an owner would leave it.
retuned :: Settings
retuned = paint "playerColour" otherColour $ edit "startingLives" (fromIntegral newLives) $ edit "gracePeriod" grace
            $ edit "cursorPulseAmount" pulse d

-- | The values of 'retuned': none is its default, whatever that is.
newLives :: Int
newLives = if d.startingLives == 5 then 6 else 5

grace, pulse :: Double
grace = if d.gracePeriod == 3.5 then 4.5 else 3.5
pulse = if d.cursorPulseAmount == 0.001 then 0.002 else 0.001

otherColour :: Text
otherColour = if d.playerColour == "#ff00ff" then "#00ff00" else "#ff00ff"

-- | Every field pushed to one end of its range.
atBounds :: ((Double, Double) -> Double) -> Settings
atBounds end = foldl' push defaultSettings fields
  where
    push s f = case f.fieldSpec of
      Num n -> setNumber n (end (fieldBounds n s)) s
      Colour c -> setColour c "#ABCDEF" s

-- | Parses the committed file with the line of this key replaced by these.
withLine :: Text -> [Text] -> Either String Settings
withLine key new = case break isKey (T.lines (decodeUtf8 committed)) of
  (before, _ : after) -> parseDefaults (encodeUtf8 (T.unlines (before <> new <> after)))
  _ -> error ("no line for " <> T.unpack key)
  where isKey = T.isPrefixOf ("  \"" <> key <> "\":")

-- | A line of the file: this key with this text as its value.
entry :: Text -> Text -> Text
entry key value = "  \"" <> key <> "\": " <> value <> ","

-- | The file is refused, and the reason names this.
refused :: String -> Either String Settings -> Assertion
refused name = \case
  Left why -> assertBool why (name `isInfixOf` why)
  Right _ -> assertFailure ("accepted a bad " <> name)

cell :: Int -> Text -> Text
cell = stageKey

fileLines :: Settings -> [Text]
fileLines = T.lines . renderDefaultsFile

shown :: Int -> Text
shown = T.pack . show

-- | The keys of the stored form, in order.
storedKeys :: Settings -> Maybe [Text]
storedKeys s = case eitherDecodeStrict (encodeUtf8 (encodeSettings s)) of
  Right (Object o) -> Just (sort (map Key.toText (KeyMap.keys o)))
  _ -> Nothing

-- | A Word of every length of a Stage for every letter.
anyWords :: Words
anyWords = mkWords [ T.pack (c : replicate (n - 1) 'a') | n <- [3 .. 8], c <- ['a' .. 'z'] ]

-- | A 30 s Round with these settings: Ticks of 0.05 s with one gap of a minute
-- among them, and, for the first half, every half second a key at the closest
-- Visible Word: its first letter and a wrong one, then (the next time) the
-- rest. Then nothing is typed, so Enemies arrive.
playRound :: Settings -> [(Double, GameState)]
playRound cfg = go (0 :: Int) 0 (foldl' (flip run) initialState [Aspect (16 / 9), Start 1 emptySave])
  where
    run = step cfg anyWords
    go n now st
      | n == 600 = []
      | otherwise =
          let now' = now + (if n == 100 then 60 else 0.05)
              ticked = run (Tick now') st
              typed
                | n >= 300 || n `mod` 10 /= 0 = ticked
                | otherwise = foldl' (flip (run . Key)) ticked (nextKeys ticked)
          in (now', typed) : go (n + 1) now' typed
    nextKeys st = case (st.focus, focusedEnemy st) of
      (Locked _ k, Just e) -> drop k (T.unpack e.enemyWord)
      _ -> case sortOn (distanceKey st) (filter (wordVisible st) st.enemies) of
        e : _ -> T.unpack (T.take 1 e.enemyWord) <> "q"
        [] -> []

isLocked :: Focus -> Bool
isLocked = \case
  Locked _ _ -> True
  _ -> False

-- | Whether that Round can be drawn: every number of its Enemies and, at every
-- twentieth Tick and a little after it, of its Scene is finite. (That it ends at
-- all is the other half.)
playable :: Settings -> Bool
playable cfg = all fine (zip [0 :: Int ..] (playRound cfg))
  where
    fine (n, (now, st)) =
      all (\e -> finite [e.enemyPos.vx, e.enemyPos.vy]) st.enemies
        && (n `mod` 20 /= 0 || all (drawn st) [now, now + 0.03, now + 1])
    drawn st t =
      all instanceFinite (flatten (buildScene st.liveSettings (Frame (Viewport 1600 900 (16 / 9)) t) st))
    instanceFinite i = case (i.affine, i.colour) of
      (Affine a b c e x y, Drawn.Colour r g bl al) -> finite (map realToFrac [a, b, c, e, x, y, r, g, bl, al])
    finite :: [Double] -> Bool
    finite = not . any (\v -> isNaN v || isInfinite v)

defaultsTests :: Test
defaultsTests = TestLabel "defaults" $ TestList
  [ TestLabel "defaults file" $ TestList
    [ "the committed file is the one the build compiled in" ~: parseDefaults committed @?= Right defaultSettings
    , "the committed file is exactly what \"Copy defaults file\" writes for the defaults" ~:
        renderDefaultsFile defaultSettings @?= decodeUtf8 committed
    , "it holds every setting once, in page order" ~:
        [ T.takeWhile (/= '"') (T.drop 3 l) | l <- fileLines defaultSettings, "  \"" `T.isPrefixOf` l ]
          @?= map (.fieldKey) (filter (.fieldInDefaultsFile) fields)
    , "Starting Stage is not in the file, and a file that has it is refused" ~: do
        assertBool "in the file" (not (any (("startingStage" `T.isInfixOf`)) (fileLines d)))
        refused "startingStage" (withLine "gracePeriod" [entry "gracePeriod" "2", entry "startingStage" "4"])
    , "changed values are accepted as a new file, and become its values" ~:
        parseDefaults (encodeUtf8 (renderDefaultsFile retuned)) @?= Right retuned
    , "only the changed lines differ" ~:
        [ new | (old, new) <- zip (fileLines d) (fileLines retuned), old /= new ]
          @?= [ entry "startingLives" (shown newLives), entry "gracePeriod" (renderNum grace)
              , entry "cursorPulseAmount" (renderNum pulse), entry "playerColour" ("\"" <> otherColour <> "\"") ]
    , "and no line is added or lost" ~: length (fileLines retuned) @?= length (fileLines defaultSettings)
    , "whatever the page can hold at the bottom of every range is accepted" ~:
        parseDefaults (encodeUtf8 (renderDefaultsFile (atBounds fst))) @?= Right (atBounds fst)
    , "and at the top of every range" ~:
        parseDefaults (encodeUtf8 (renderDefaultsFile (atBounds snd))) @?= Right (atBounds snd) {startingStage = 1, savedBolts = 0}
    , "a missing key is refused" ~: refused "gracePeriod" (withLine "gracePeriod" [])
    , "an unknown key is refused" ~:
        refused "graceTime" (withLine "gracePeriod" [entry "gracePeriod" "2", entry "graceTime" "2"])
    , "a wrong type is refused" ~: refused "gracePeriod" (withLine "gracePeriod" [entry "gracePeriod" "\"2\""])
    , "a fraction for a whole number is refused" ~:
        refused "startingLives" (withLine "startingLives" [entry "startingLives" "3.5"])
    , "a number below its range is refused" ~:
        refused "stage1Speed" (withLine "stage1Speed" [entry "stage1Speed" "0"])
    , "a number above its range is refused" ~:
        refused "worldHeight" (withLine "worldHeight" [entry "worldHeight" "5000"])
    , "a Stage length of nothing is refused" ~:
        refused "stage2Length" (withLine "stage2Length" [entry "stage2Length" "0"])
    , "a colour that is not #rrggbb is refused" ~:
        refused "playerColour" (withLine "playerColour" [entry "playerColour" "\"white\""])
    , "an upper-case colour is refused (the page writes lower case)" ~:
        refused "playerColour" (withLine "playerColour" [entry "playerColour" "\"#F5F5F5\""])
    , "text that is not JSON is refused" ~: assertBool "accepted" (isLeft (parseDefaults "{"))
    , "numbers are written without a point or an exponent where they need neither" ~:
        map renderNum [2, 0.06, 0.001, 100000, 0.7, 1.0e-7] @?= ["2", "0.06", "0.001", "100000", "0.7", "0.0000001"]
    ]

  , TestLabel "stored form" $ TestList
    [ "the defaults store nothing" ~: encodeSettings d @?= "{}"
    , "only the values that differ from the defaults are stored" ~:
        storedKeys retuned @?= Just ["cursorPulseAmount", "gracePeriod", "playerColour", "startingLives"]
    , "what is not stored comes from the defaults, so a changed default applies with no migration" ~:
        decodeSettings ("{\"startingLives\":" <> shown newLives <> "}") @?= d {startingLives = newLives}
    , "a value set back to its default is no longer stored" ~:
        encodeSettings (edit "startingLives" (fromIntegral d.startingLives) (edit "startingLives" (fromIntegral newLives) d))
          @?= "{}"
    , "a stored value equal to the default (a default that has caught up) is dropped" ~:
        storedKeys (decodeSettings ("{\"startingLives\":" <> shown d.startingLives <> ",\"gracePeriod\":" <> renderNum grace <> "}"))
          @?= Just ["gracePeriod"]
    , "the stored form reads back, a few values changed and at every bound" ~:
        map (\s -> decodeSettings (encodeSettings s) == s) [retuned, atBounds fst, atBounds snd] @?= [True, True, True]
    ]

  , TestLabel "differences" $ TestList
    [ "the defaults have none" ~: changes d @?= []
    , "each changed value, in page order, with its default and current value" ~:
        map (\c -> (c.changeKey, c.changeName, c.changeDefault, c.changeCurrent)) (changes retuned)
          @?= [ ("startingLives", "Starting Lives", shown d.startingLives, shown newLives)
              , ("gracePeriod", "Grace Period (s)", renderNum d.gracePeriod, renderNum grace)
              , ("cursorPulseAmount", "Cursor pulse amount", renderNum d.cursorPulseAmount, renderNum pulse)
              , ("playerColour", "Player", d.playerColour, otherColour) ]
    , "worded as name: default \8594 current" ~:
        map changeText (take 1 (changes retuned))
          @?= ["Starting Lives: " <> shown d.startingLives <> " \8594 " <> shown newLives]
    , "resetting one value leaves the others" ~: do
        let s = resetValue "gracePeriod" retuned
        s.gracePeriod @?= d.gracePeriod
        map (.changeKey) (changes s) @?= ["startingLives", "cursorPulseAmount", "playerColour"]
    , "resetting a colour" ~: (resetValue "playerColour" retuned).playerColour @?= d.playerColour
    , "resetting an unknown key changes nothing" ~: resetValue "version" retuned @?= retuned
    , "any one change can be reset, whatever else is changed" ~:
        [ c.changeKey | s <- [atBounds fst, atBounds snd], c <- changes s
        , c.changeKey `elem` map (.changeKey) (changes (resetValue c.changeKey s)) ] @?= []
    , "resetting every change gives the defaults" ~:
        foldl' (\s f -> resetValue f.fieldKey s) (atBounds snd) fields @?= d
    ]

  , TestLabel "ranges" $ TestList
    [ "every number's range" ~:
        [ (f.fieldKey, fieldBounds n d) | f <- fields, Num n <- [f.fieldSpec] ]
          @?= [ ("startingLives", (1, 1000)), ("gracePeriod", (0, 3600)), ("streakGroupSize", (1, 10000))
              , ("breather", (0, 60)), ("wavePaceStart", (1, 1000)), ("wavePaceEnd", (1, 1000)), ("hitDistance", (0.1, 2)), ("miniHitDistance", (0.1, 10)), ("bossHitDistance", (0.1, 10))
              , ("extraLettersMin", (3, 14)), ("extraLettersMax", (3, 14)), ("boltEnemies", (0, 100)), ("powerEnemies", (0, 100)), ("cometsPerStage", (0, 100)) ]
            <> concat [ [ (cell n "Pace", (1, 2000)), (cell n "Length", (1, 3600))
                        , (cell n "Letters", (3, 14)), (cell n "Minis", (0, 100)), (cell n "Boss", (1, 50)), (cell n "Speed", (0.01, 100)), (cell n "Extra", (0, 1000)) ]
                      | n <- [1 .. 18 :: Int] ]
            <> [ ("miniBossWords", (1, 20)), ("miniLongerChance", (0, 100)), ("miniLongerMax", (0, 11))
              , ("miniApproach", (0.1, 100)), ("miniPushback", (0, 100)) ]
            <> [ ("lifePerRank", (1, 100)), ("outpostLifeRanks", (0, 99))
              , ("gracePerRank", (0, 60)), ("outpostGraceRanks", (0, 99)), ("slowerPerRank", (0, 100)), ("outpostSlowerRanks", (0, 99))
              , ("pointsPerRank", (0, 1000)), ("outpostPointsRanks", (0, 99))
              , ("hangarLifeRanks", (0, 3)), ("hangarGraceRanks", (0, 3)), ("hangarSlowerRanks", (0, 3)), ("hangarPointsRanks", (0, 3))
              , ("chargeHold", (0, 60)), ("chargeSlide", (0, 100))
              , ("rhythmFill", (0.5, 600)), ("rhythmGap", (0.1, 60)), ("bonusFirst", (0, 100)), ("bonusLast", (0, 100))
              , ("chargeThrobPeriod", (0.1, 60)), ("chargeThrobPeak", (0, 1)), ("chargeBorderThickness", (0, 0.5)), ("chargeHaloReach", (0, 2))
              , ("doubleSecondsStep1", (0, 600)), ("doubleSecondsStep20", (0, 600))
              , ("reachStep1", (0, 100)), ("reachStep20", (0, 100)), ("freezeSeconds", (0, 600)), ("pushDistance", (0, 1000))
              , ("cometSpeed", (0, 20)), ("cometSymbolsMin", (1, 20)), ("cometSymbolsMax", (1, 20))
              , ("cometReachStep1", (0, 100)), ("cometReachStep20", (0, 100))
              , ("shockwavePush", (0, 1000)), ("shockwaveStep", (0, 1000)), ("freezeCometSeconds", (0, 600)), ("freezeCometStep", (0, 600)), ("jackpotSeconds", (0, 600)), ("jackpotStep", (0, 600)), ("cometRanks", (0, 9))
              , ("bombsHeld", (0, 9)), ("bombWords", (1, 40)), ("bombLettersMin", (3, 14)), ("bombLettersMax", (3, 14))
              , ("bombRadiusMin", (0, 200)), ("bombRadiusMax", (0, 200)), ("bombSpeedMin", (0, 10000)), ("bombSpeedMax", (0, 10000))
              , ("upgradeRankPrice", (0, 1000000))
              , ("upgradeRankStep", (0, 1000000)), ("restorePrice", (0, 1000000)), ("restoreStep", (0, 1000000))
              , ("bombPrice", (0, 1000000)), ("bombStep", (0, 1000000))
              , ("extraPrice1", (0, 1000000)), ("extraPrice2", (0, 1000000)), ("extraPrice3", (0, 1000000))
              , ("cometKindPrice", (0, 1000000)), ("cometRankPrice", (0, 1000000)), ("cometRankStep", (0, 1000000)), ("cometUnlockPrice", (0, 1000000))
              , ("restoreUnlockPrice", (0, 1000000)), ("freezeUnlockPrice", (0, 1000000)), ("pushUnlockPrice", (0, 1000000)), ("doubleUnlockPrice", (0, 1000000))
              , ("hangarPrice1", (0, 1000000)), ("hangarPrice2", (0, 1000000)), ("hangarPrice3", (0, 1000000)) ]
            <> [ ("worldHeight", (4, 200)), ("cameraTimeConstant", (0, 60)), ("cameraInset", (0, 100))
              , ("playerMargin", (0, 100)), ("cameraFollow", (0, 2))
              , ("shotDuration", (0, 60)), ("plusFlyDuration", (0, 60)), ("plusHold", (0, 60))
              , ("plusStagger", (0, 60)), ("plusStaggerMax", (0, 60)), ("plusSpreadRadius", (0, 100))
              , ("cursorSnapTime", (0, 60)), ("cursorSnapScale", (0, 100)), ("cursorPulseAmount", (0, 10))
              , ("cursorPulsePeriod", (0.01, 60))
              , ("explodeReturnTime", (0, 60)), ("floatPixels", (0, 100)), ("shakeTime", (0, 60)), ("rangeFade", (0.01, 60)), ("starHueEase", (0.1, 60))
              , ("otherWordsPercent", (0, 100)), ("unaffordablePercent", (0, 100)), ("spaceSpeedFactor", (1, 10)), ("rushStarFactor", (1, 50)), ("chargeBehindOpacity", (0, 100)), ("chargeFade", (0, 5)), ("counterOpacity", (0, 100))
              , ("maxTickDt", (0.001, 10))
              , ("wordPlateOpacity", (0, 1)), ("startingStage", (1, 18)), ("savedBolts", (0, 1000000000)) ]
    , "the Round the next two play has Kills, a Lock on show and Hits (at ordinary values)" ~: do
        let ordinary = d { startingLives = 3, gracePeriod = 2, worldHeight = 26
                         , stagePaces = replicate 18 60, stageSpeeds = replicate 18 2, startingStage = 1 }
            states = map snd (playRound ordinary)
            end = last states
        assertBool "no Kill" (end.kills > 0)
        assertBool "no Lock drawn" (or [ isLocked st.focus | (n, st) <- zip [0 :: Int ..] states, n `mod` 20 == 0 ])
        assertBool "no Hit" (end.lives < ordinary.startingLives)
    , "a Round runs and draws with any one number at either end of its range" ~:
        [ (f.fieldKey, x)
        | f <- fields, Num n <- [f.fieldSpec], let (lo, hi) = fieldBounds n defaultSettings, x <- [lo, hi]
        , not (playable (setNumber n x defaultSettings)) ] @?= []
    , "and with every number at the same end at once" ~:
        map (playable . atBounds) [fst, snd] @?= [True, True]
    ]
  ]
