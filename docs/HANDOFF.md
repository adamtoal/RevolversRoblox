# To do

**2026-12-24: vrzxc stepped back. Everything below that says "for vrzxc" is now adamtoal's own list; the rest is history.**

Running list, kept by adamtoal's Claude since 2026-12-22. It becomes one prompt for vrzxc's Claude, done in small milestones.
Both sides' code is on GitHub since 2026-12-22.
adamtoal does all UI and its code, including the crosshair, and the whole case system, server code included (docs/CASES.md). Everything else here is for vrzxc.

## Done: the last 49 gun skins (user, 2026-12-29)
Goal: 20 guns per case, all fitting its theme, each gun in one case only. Frostbite and Hellfire are full.
User: make them all in one go, then one collage of every skin. High quality, professional, sleek, satisfying to play with.
**Picking up after a break: a gun is made when `Assets/Guns/<Name>.blend` and `Assets/Renders/guns/<Name>_hero.png` exist and its picture was looked at (ticked here).**
Scripts: `Assets/guns_design15.py` (wraps, on pictures from `guns_art15.py`), `guns_design16.py` onwards (modelled). (w) = wrap on the Classic.

- [x] Mythic, 4: Koi (w), Porcelain (w), Morpho (w), Cathedral (w)
- [x] Outlaw, 13. Common: Wanted (w), Bandana (w), Denim (w), Lasso. Rare: Cowhide (w), BankJob, Jailbreak, Banjo, Windmill. Epic: Raccoon, Stagecoach, Vulture. Legendary: Gatling.
- [x] High Roller, 16. Rare: BigMoney (w), Tuxedo (w), BigCat (w), Pearls, Vinyl, Trophy, Typewriter, BoxOffice. Epic: Disco, TopHat, Jazz, Chandelier, ArtDeco (w), Brilliant (w). Legendary: CrownJewels, Peacock.
- [x] Mirage, 16. Rare: Oasis (w), Dunes (w), MagicCarpet (w), Mosaic (w), Caravan, Fossil, Hourglass, Fennec. Epic: Genie, Scorpion, Scarab, Chameleon, Kaleidoscope (w), Stargazer. Legendary: Pharaoh, Sandworm.
- [x] Collage of every skin, by case: `Assets/Renders/guns/All skins.jpg` (`Assets/guns_collage.py`)
- [x] User approved all 49 designs and one case per gun (2026-12-29).
- [x] Per case, Mythic first: moving layers, shots (Mythics also kill scenes), show the user, upload (needs the user's OK), Studio, `Config/Cases`. Trim guns well over 20,000 triangles before export.
  - Mythic: menu pictures, sliding layers and shot pictures made (`guns_pictures15.py`), moving preview `Assets/Renders/guns/Mythic effects preview.html`. 20 pictures uploaded (ids in `Assets/mythic2_ids.txt`), four guns and `SkinFx` modules built in Studio, sizes toned down and checked on dummies, all four in the Mythic case (20 guns, 2026-12-29). Still: the user fires them in a real match.
  - Outlaw, High Roller, Mirage: all 45 in Studio and in `Config/Cases` (ids `Assets/new45_ids.txt`, text `Assets/import45.py`, moving parts `Assets/SkinFx/<Case>Guns`, shots `<Case>Shots`). Tested: all 45 fired twice without errors, all 45 equip, the three cases open, 13 seen in first person in a match. Left for the user: a match with friends.

Each case keeps (in the game since 2026-12-29): Outlaw Longhorn, Prospector, TinStar, Barbwire, QueenBee, Sideshow, Twister; High Roller Overcharge, Ragtime, HighRoller, Timekeeper; Mirage PricklyPear, Singularity, Sidewinder, HighNoon. Kill scenes only on Mythics.

## Added by adamtoal

| What | Where | Status |
|---|---|---|
| Death animations: Dramatic (default), Blowback, Spinout, Timber, Undertaker | `Assets.Effects.DeathEffects` | done: play in matches (M3) |
| Four effect skins: Singularity, Hellmouth, Overcharge, HighRoller | `Assets.Revolvers` | done: can be equipped (M4). All five guns have new painted models since 2026-12-24; same names, joints and attachments, no code change needed |
| Six more skins (2026-12-25): Iron Horse, Short Fuse, Sidewinder, Cold Snap, Boneyard, Prickly Pear, each with its own moving parts and shot | `Assets.Revolvers`, `Effects.Skins`, `Effects.SkinFx` | in Studio, looked at in playtests; a real match and the loadout previews not tested yet. In the cases since 2026-12-25, so locked until won |
| Third set of skins (2026-12-25): Longhorn, Prospector (Common), Queen Bee (Rare), Ragtime (Epic), Twister (Legendary), High Noon (Mythic), each with its own moving parts and shot | `Assets.Revolvers`, `Effects.Skins`, `Effects.SkinFx` | in Studio, checked in playtests (High Noon also in first person with real shots); a real two-player match not tested yet. In the cases since 2026-12-25, so locked until won |
| Fourth set of skins (2026-12-25): Tin Star, Barbwire (Common), Snow Globe (Rare), Timberwolf, Sideshow (Epic), Timekeeper (Legendary), each with its own moving parts and shot | `Assets.Revolvers`, `Effects.Skins`, `Effects.SkinFx` | in Studio, checked in playtests (four of them also with real shots in first person); a real two-player match not tested yet. In the cases since 2026-12-25, so locked until won |
| Level guns (2026-12-28): Greenhorn (Common, level 3), Lamplighter (Rare, 15), Riverboat (Epic, 25), El Dorado (Legendary, 50), each with its own moving parts and shot | `Assets.Revolvers`, `Effects.Skins`, `Effects.SkinFx` | in Studio, checked in playtests, also in first person. Not in any case or the shop; bots only carry them at a level that has them |
| Wraps (2026-12-28): Supernova, Meltdown, Prism, Stormcaller, Toxic, Glitch, Blackout, Whiteout, each with a living surface and its own shot | `Assets.Revolvers`, `Effects.Skins`, `Effects.SkinFx` | in Studio, checked in a match; all Mythic, in the Mythic case (499 Robux or 25,000 Stars, `docs/CASES.md`); the case, its shop card and the guns are Studio only: save and publish together with the code |
| Second set of wraps (2026-12-29): Leviathan, Wyrm, Aurora, Quicksilver, Phantom, Sundown, Toon, Blossom | `Assets.Revolvers`, `Effects.Skins`, `Effects.SkinFx` | in Studio, all Mythic, in the Mythic case; shots and kills looked at on a test range, Wyrm also in a match; the guns are Studio only: save and publish together with the code |
| Frostbite set (2026-12-29): Snowman, Ice Fisher, Gingerbread, Knitwear, Waddle (Rare), Icebreaker, Mammoth, Thin Ice (Epic), Yeti, Frostfire (Legendary); four of them are wraps | `Assets.Revolvers`, `Effects.Skins`, `Effects.SkinFx` | in Studio, in the Frostbite case; shots and kills looked at on a test range, Yeti also fired in a match. Studio only: save and publish together with the code |
| Frostbite set, last seven (2026-12-29): Sleigh Ride, Hot Cocoa, Fairy Lights (Rare), Narwhal, Nutcracker, Jack Frost (Epic), Ice Castle (Legendary); Jack Frost and Fairy Lights are wraps | `Assets.Revolvers`, `Effects.Skins`, `Effects.SkinFx` | in Studio, in the Frostbite case; shots and kills looked at on a test range, Ice Castle also fired in a match. Studio only: save and publish together with the code |
| Hellfire set (2026-12-29): Forge, Hot Sauce, Smokehouse, Hot Rod (Rare), Lil' Devil, Jack-o'-Lantern, Eruption, Evil Eye (Epic), Cerberus, Phoenix (Legendary); Hot Rod and Evil Eye are wraps | `Assets.Revolvers`, `Effects.Skins`, `Effects.SkinFx` | in Studio, in the Hellfire case; shots and kills looked at on a test range, Cerberus, Phoenix, Eruption and Smokehouse also on bots in a match. Their kill scenes, and those of the Frostbite sets above, were taken out again the same day (see DECISIONS). Studio only: save and publish together with the code |
| Hellfire set 2 (2026-12-29): Matchstick, Campfire, Fire Engine (Rare), Witch's Brew, Gargoyle (Epic), Reaper (Legendary); no kill scenes | `Assets.Revolvers`, `Effects.Skins`, `Effects.SkinFx` | in Studio, in the Hellfire case; shots looked at on a test range, all six in first person in a match; Witch's Brew, Reaper, Fire Engine and Campfire also killed bots. Studio only: save and publish together with the code |
| Last 45 skins (2026-12-29): 13 Outlaw, 16 High Roller, 16 Mirage; no kill scenes | `Assets.Revolvers`, `Effects.Skins`, `Effects.SkinFx` (`OutlawGuns`, `HighRollerGuns`, `MirageGuns`) | in Studio, in their cases; fired on a test range, some also in a match |
| Level outfits (2026-12-28): Ranch Hand (Rare, level 10), Trapper (Epic, 30), Grand Marshal (Legendary, 50), in both team colours | `Assets.Characters`, `Assets.Outfits` | in Studio; run, roll and a death looked at, Grand Marshal worn in a real match. Not in the shop |
| Loadout menu | `StarterGui.Loadout`, `LoadoutController` | done: Equip works and saves (M4) |
| Death preview fix: picking another death stops the old one | `LoadoutController`, `DeathEffects.play` now returns the copy | on GitHub |
| Map vote sign | `StarterGui.MapVote`, `MapVoteController`, `Assets.MapCards` | on GitHub |
| Scoreboard: names on the right in the saloon, timer and team scores at the top in a match, full board on Tab | `StarterGui.Scoreboard`, `StarterGui.MatchBoard`, `ScoreboardController`, `MatchBoardController` | on GitHub |
| Kill feedback: hitmarker, ring, gold edge glow, name, cylinder that fills with the streak, and a metal "da-ding" | `StarterGui.KillEffects`, `KillEffectsController` | done: synced, two-player test passed 2026-12-23 |
| Winner screen: the winning team poses on the map, board with kills, deaths and best streak | `StarterGui.WinnerScreen`, `WinnerScreenController` | on GitHub; tested solo with stand-in players |
| Kill feed: killer, revolver, victim, at the top right | `StarterGui.KillFeed`, `KillFeedController` | done: synced, two-player test passed 2026-12-23 |
| Death camera: turns down to your body and floats up above it, colours drain and a sinking thump plays until the respawn | `DeathCameraController` | done: synced, two-player test passed 2026-12-23 |
| "You were eliminated by:" poster: the killer's character, name, revolver skin and team seal | `StarterGui.EliminatedBy`, `EliminatedByController` | done: synced, two-player test passed 2026-12-23 |
| Ability cooldown: a horseshoe under the crosshair that fills with gold, then flashes and fades | `CrosshairController` | done: synced, two-player test passed 2026-12-23 |
| Roblox's default walk, jump, landing and death sounds silenced | `CharacterSoundsController` | done: synced, two-player test passed 2026-12-23 |
| Case opening: server side, five 3D cases, wheel, nine reveal animations, reward screen. Studio only until there is a shop | `StarterGui.Cases`, `Assets.Cases`, `CaseService`, `CaseOdds`, `Config/Cases`, `CaseController`, `Ui/CaseStage`, `Ui/CaseBox`, `Ui/CaseOpenings`, `Ui/CaseSounds`, three remotes | on GitHub; needs a sync; tested solo |
| Cases menu: owned cases, what's inside with odds, open 1, 3 or 5 at once. Studio only until there is a shop | `StarterGui.Cases`, `Ui/CaseMenu`, `Ui/CaseReels`, `Ui/CaseCards`, two more remotes | on GitHub; needs a sync; tested solo |
| Lobby HUD: money, daily quests, Play, invite, menu buttons; levels in the player list; Settings and Shop in the top bar | `StarterGui.Hud`, `StarterGui.HudMessage`, `StarterGui.Scoreboard` (Level), `HudController`, `ScoreboardController`, `Config/Progress`, `Ui/InLobby`, `Packages/TopbarPlus` (not our code, MPL-2.0) | on GitHub; needs a sync; tested solo |
| Levels, Stars, daily quests, daily case, buying cases with Stars. Opening cases is no longer Studio only | `ProgressService`, `CaseService`, `Config/Progress`, two remotes; the kill reward next to the crosshair: `StarterGui.KillEffects.Reward`, `KillEffectsController` | on GitHub; needs a sync; tested solo |
| Round rewards under the winner screen's board: XP bar, Stars, level up. The top bar and lobby HUD hide behind the winner screen | `StarterGui.WinnerScreen.Root.Board.Rewards`, `Ui/RoundRewards`, `WinnerScreenController`, `HudController`, `ProgressService`, `Shared/Levels` | on GitHub; tested in game 2026-12-24 |
| `PlayerDataService`: new `saveNow(player)`, and one save at a time per player | `PlayerDataService` | on GitHub; needs a sync; tested solo; please review, it is your file |
| Level rewards: a reward for every level, the Level Rewards screen, the "Level up!" moment. All ten items are in Studio: four guns, three outfits and three deaths (Smoking Boots, Tumbleweed, Dust Devil) | `StarterGui.LevelRewards`, `Config/LevelRewards`, `LevelRewards`, `RewardService`, `LevelRewardsController` | tested solo with stand-in items |
| Weekly bounties: three harder goals for XP each week. The Quests button puts the vote sign away so the quests can be seen | `StarterGui.Bounties`, `Shared/Bounties`, `Config/Progress`, `BountyController`, `ProgressService`, `MedalService` | tested solo with bots |
| Medal case: all 14 medals with how often you earned each, a dark shape and "?" for the rest | `StarterGui.MedalCase`, `MedalCaseController`, `Ui/LobbyScreen`, `Config/Medals`, `ProgressService`, `MedalService` | tested solo with bots |
| Gun mastery: kills per gun, five charms (25/75/150/300/500) that hang and swing under any gun, the Gun mastery screen (Loadout > Charms) | `StarterGui.GunMastery`, `Loadout.Menu.Canvas.Mastery`, `Assets.Charms`, `MasteryController`, `CharmController`, `Ui/CharmSwing`, `Ui/CharmView`, `Config/Charms`, `Shared/Mastery`, `Shared/Charm`, `MasteryService` | tested solo with bots |
| Daily punch card: one punch a day, seven rewards (Stars, 4 Outlaw cases), then a new card. Replaces the free daily case | `StarterGui.PunchCard`, `PunchCardController`, `Config/Progress.PunchCard`, `CaseService` | tested solo, a whole week with short days |
| Progression menu: tabs Level Rewards and Challenges (gun mastery, daily quests and weekly bounties, medals, punch card on one page; the top bar's Challenges button opens it) | `LevelRewards.Menu.Canvas.Bar.Tabs`, `.Challenges`, `Ui/ChallengesPage`, `LevelRewardsController` | tested solo |
| Shop: one page with Featured, Cases, Bundles, Outfits, Deaths, Stars; everything can be bought or, for Robux, bought as a free test in Studio. Skins and deaths are locked until owned | `StarterGui.Shop`, `ShopController`, `Ui/ShopArt`, `Ui/ShopDeaths`, `Ui/RobuxPrice`, `Shared/Products`, `Config/Shop`, `ShopService`, `LoadoutService` | on GitHub; its 8 developer products exist since 2026-12-25 (own icons since 2026-12-28), the 4 for outfits and 4 for Stars since 2026-12-28; still needs a completed test purchase and the maturity questionnaire (docs/CASES.md) |
| Bots, milestone 1: they join a team, spawn, hold a gun, die, respawn and score like players | `Shared/Participants`, `Config/Bots`, `BotService`; small edits in every file that listed players; `DeathEffects` in Studio | tested solo; a real two-player match with them not tested yet |
| Bots, milestone 2: they walk, climb, jump and roll around any map | `Server/Bots/Navigation`, `Walker`, `Debug`, `Config/Bots` | tested solo on Outpost, the saloon and a small made-up map |
| Bots, milestone 3: they fight, with human-like mistakes and four playstyles | `Server/Bots/Brain`, `Config/Bots` | tested solo; difficulty not yet judged by a person |
| Bots, milestone 4: matches fill themselves to 8; bots make room and step in | `BotService`, `SpawnService`, `Config/Bots` | tested with 2-3 real clients in Studio; server size is 8 since 2026-12-27 |
| Bots, milestone 5: they vote for maps; match rewards need a kill | `Bots/Voter`, `MapService`, `ProgressService`, `Config/Progress` | tested with 2 real clients and 3 test maps in Studio |
| Bots, milestone 6: names, levels, guns, chat, difficulty that follows the players | `Bots/Identity`, `Chat`, `Difficulty`, `Config/BotPeople`, `BotChatController` | tested solo in Studio |
| Nameplates, a red glow on dying bodies, 25 s in the saloon between matches | `NameplateController`, `StarterGui.Nameplates`, `DeathController`, `Config/Match` | seen in Studio; not on a phone |
| Admin menu for the owner alone: cases, Stars, reset, opening previews, bots; the owner can equip every gun | `Shared/Admin`, `AdminService`, `AdminController`, `ServerStorage.AdminMenu` | tested in Studio; two made-up players were refused everything |
| Killstreak auras at 5, 10, 15, 20 kills, also on bots; hand and gun glow in first person | `AuraController`, `Ui/Auras`, `Config/Auras`, attribute `Streak` | tested in Studio with bots |
| Kill screen changes with the killstreak: colours and a full-cylinder animation at 5, 10, 15, 20 | `StarterGui.KillEffects` (`Wheel`, `Edges`), `KillEffectsController`, `Ui/KillCylinder` | tested in Studio with simulated kills |
| Eight outfits, red for Cowboys and blue for Sheriffs: Loadout tab, saved, worn in the saloon, in matches, on the winner screen and the poster. Sold in the shop's Outfits section: four for Stars, four for Robux | `Assets.Outfits`, `Assets.Characters`, `Shared/Outfits`, `LoadoutService`, `SpawnService`, `Ui/ShopOutfits`, `Config/Shop` | tested solo in Studio; still to do: the four Robux products (`Product = 0`) and the shop pictures |
| Free-for-All, all 3 steps: rules, bots, vote, pay by place, screens | `Shared/Standings`, `Round`, `Participants.enemies`, `RoundService`, `MapService`, `SpawnService`, `ProgressService` | long tests done 2026-12-27; **phones have no way to shoot, roll or look yet**; a real controller not tested |
| Settings menu and Leave match | `StarterGui.Settings`, `Config/Settings`, `SettingsService`, `SettingsController`, `SoundController`, `Ui/PlayerSettings` | tested in Studio; a controller not tested; lobby and match music in |
| Fix: XP, Level and quests stopped reaching the screen once there were 28 items to own (Roblox's 1024-byte limit on a player's attributes) | `Shared/Owned`, `LoadoutService`, `LoadoutController`, `ShopController` | tested solo |
| Shared button effect | `src/client/Ui/ButtonFx.luau` | on GitHub |
| Saloon lobby (one closed room, Blender models) | `Workspace.Lobby` | in Studio |
| Outpost moved out of Workspace | `ServerStorage.Maps.Outpost` | in Studio |
| Second map, Timber Falls | `ServerStorage.Maps.TimberFalls`, `ServerStorage.TimberFallsBuilder`, `Config/Looks` | in Studio; tested solo with bots in Teams and Free for All; vote picture uploaded; sawmill rebuilt as a proper barn after user feedback |

Everything was synced into Studio on 2026-12-24 and the test copies are gone. The old `OpenButton` in `StarterGui.Loadout` and `StarterGui.Cases` can go then too.

## For vrzxc, in this order

**M1 - Sync** - done 2026-12-23 (vrzxc): pulled, merged with his removals kept, synced; Loadout (L), vote sign + vote, scoreboard list checked in Studio, no errors. Kill feedback and in-match scoreboard are checked in the M2 two-player test. adamtoal can delete `LoadoutTest`.
- Pull, sync, and check that the Loadout, vote sign, scoreboard and kill feedback work.
- adamtoal's push deletes `KillFeedbackController` and removes `CrosshairController.hitMarker()`: `KillEffectsController` replaces both. Keep those removals when merging.
- Tell adamtoal once synced, so `LoadoutTest` can be deleted.

**M2 - Lobby and map loading** - done 2026-12-23 (vrzxc), two-player Team Test passed: saloon without gun, vote, Outpost loads, play, round end, back to the saloon, map removed. Fallbacks, MapVoteTestController and HitDebug.MapVoteKey removed. The vote opens only when the countdown starts (enough players); Match.Countdown is 10 s. Invisible own character not seen.
- `Workspace.Lobby.Spawns` and `ServerStorage.Maps.Outpost` now exist, and MapService already uses both.
- Two-player test: join in the lobby without a gun, vote, load the map, play, return to the lobby, map removed.
- Watch for: once in five solo joins, the player's own character was not drawn in third person after joining (camera and room were fine). Cause unknown, not seen again.
- Remove what is no longer needed: `MapVoteTestController`, `HitDebug.MapVoteKey`, and the `Workspace.Outpost` and "no lobby yet" fallbacks in MapService.
- Suggestion, his call: `Match.Countdown` from 5 to 10-15 seconds, so there is time to vote.

**M2b - Winner screen support** - done 2026-12-23 (vrzxc), two-player Team Test passed: RoundService sets `RoundKills`, `RoundDeaths`, `RoundStreak` (0 on join and at round start, counted only while Playing, kept until the next round) and streams `WinnerSpot` in for everyone when a round ends. Intermission stays 8 s.
- Keep `Match.IntermissionDuration` at 8 seconds (adamtoal's decision).
- Player attributes `RoundKills`, `RoundDeaths`, `RoundStreak` (best kills in a row without dying), numbers: set all three to 0 for everyone when a
  round starts and when someone joins, count only while Playing, and keep them until the next round. The board uses them as soon as they exist.
  Until then each client counts for itself, so someone who joined mid-round sees too few.
- When a round ends, call `player:RequestStreamAroundAsync(spot.Position)` for everyone, `spot` being the CFrame attribute `WinnerSpot` on `Workspace.Map`,
  so the map is loaded there on weak devices too.
- Check with two players: both see the same board, and the last kill of the round is counted.

**M3 - Death animations in matches** - done 2026-12-23 (vrzxc): `Client/Controllers/DeathController` plays `DeathEffects.play` on every client when `Eliminated` fires (name nil = Dramatic until M4); once per body; the real body stays hidden until the respawn removes it; CameraController leaves visibility alone while dead. All five checked in Studio. **For adamtoal:** the camera while dead (it now follows the hidden real head, which sinks with Timber) is yours to design. Done: `DeathCameraController`, on top of `CameraController` (render step Camera + 2), which is unchanged.
- On every client, when `Eliminated` fires, call `DeathEffects.play(victimCharacter, killerPosition, deathName)` (docs/ASSETS.md).
  Use `nil` for the name until M4.
- Check that it still plays when the victim's character is replaced, and that the body is not shown twice.

**M4 - Equipping** - done 2026-12-23 (vrzxc), two-player Team Test passed: `Equip` remote checked by `LoadoutService` (one ownership function, `LoadoutService.owns`, allows everything until adamtoal decides), attributes `EquippedRevolvers` / `EquippedEliminations` (defaults Base / Dramatic), saved by `PlayerDataService` (key `User_<UserId>`, session claim, retries, saves on autosave, leave and shutdown; a failed load plays on defaults and never saves). RevolverService gives the equipped skin at spawn; `Eliminated` sends the killer's death. Settings in `Config/Data`. For RTBF, register `User_{UserId}` in Creator Hub > Data Stores Manager.
- The Loadout menu's side is finished and tested against a stand-in server. It needs exactly this from the server:
  - A RemoteEvent named `Equip` (add it to `Remotes.luau`). The client sends `(tab, itemName)`: tab is `Revolvers` or `Eliminations`,
    itemName is a child of `Assets.Revolvers` or of `Effects.DeathEffects`. Check both, and that the player owns the item.
  - Player attributes `EquippedRevolvers` and `EquippedEliminations` (item names), set on join and after an accepted request.
    The menu shows whatever these say, so a refused request needs no reply.
- The server saves both.
- `RevolverService` uses the equipped skin instead of the fixed `Base`; `Eliminated` also sends the killer's death name.

**M5 - Play and the lobby** - done 2026-12-24 (adamtoal), simulated players: everyone gets a team before a match, evened out; someone who joins mid-match has none and sees Play, which puts them in it; the lobby is always third person.
- adamtoal's decision: players join whenever they want, also while a round is running. So nobody is put in a round by themselves any more:
  they stay in the lobby until they press Play, and Play during a round spawns them into it.
- The HUD needs a way to ask for it (a remote) and something to read back (for example a player attribute). Tell adamtoal the names; `HudController.pressPlay` is the only place to change.
- The HUD shows while the character's `Armed` attribute is false. Please keep setting it.
- Someone who ends a round in first person comes back to the saloon with the mouse locked and can't click the HUD. Please switch to third person in the lobby.

**M6 - Levels, Stars, daily quests, daily case** - adamtoal builds this, server code included (decided 2026-12-24). Nothing to write for vrzxc, but `ProgressService` relies on:
- `RoundKills` and `RoundDeaths` on players, set to 0 at round start, and `State` and `Winner` on `ReplicatedStorage.Round`, `Winner` set before `State` becomes `Ended`. Please keep these.
- With M5: a player who stays in the lobby must keep `RoundKills` and `RoundDeaths` at 0, because one kill or death is what counts as having played.
- To check together after the sync, with two players: a finished round pays XP and Stars, the winner gets more, quests move, and it is all still there after rejoining.

## Waiting on adamtoal's decisions
- Which skins and deaths are free, their rarities and prices, and whether coins exist.
- Characters: does Equip pick a look only? Teams already decide Cowboy or Sheriff.
- Whether the Loadout can be opened during a match.

## Still to come from adamtoal
- The final lobby, the second and third maps.
