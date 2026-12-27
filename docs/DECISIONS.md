# Decisions and milestones

Newest first within each section. Values marked "tunable" live in `src/shared/Config/`.

## Milestone status
- **1B - Shoulder camera, first person, crosshair:** passed (2026-12-21).
- **1C - Teams, characters, spawns, shooting, shot effects, kill feedback:** passed (2026-12-21).
- **1A - Server Authority setup, revolver in hand, Hold, walk speed:** passed (2026-12-21).
- **0 - Project foundation:** passed (2026-12-21).
- **1D - Double jump, roll, shared cooldown:** passed (2026-12-22).
- **2A - Round loop (Waiting, Countdown, Playing, Ended):** passed (2026-12-22, two-player test). Players spawn and can fight during Waiting as a warm-up (kills will not score); firing and new abilities are frozen while Ended.
- **1E - Two-player playtest:** passed (2026-12-22). Remote animations (idle, run, fall, double jump, rolls incl. first-person side rolls, Hold, Fire), one-shot hits and controller buttons all worked; no missed hits reported, so no lag compensation for now.
- Other players are animated on each screen by `Client/Controllers/RemoteAnimationController` (2026-12-22; confirmed in 1E).
- **2B - Score to win:** passed (2026-12-22, two-player test). One point per kill to the killer's team, only while Playing; the cap ends the round at once; on timeout more kills wins, equal is a Draw. The result is printed in the server Output until the UI shows it.
- **2C - Spawn protection:** passed (2026-12-22, two-player test). A ForceField for Match.SpawnProtection (2 s) after every spawn, timer only; shots on a protected player stop there but don't eliminate or score; protected players can still shoot. Default bubble look until Adam replaces it.
- **2D - HUD, kill feed, kill and death feedback, sounds:** passed (2026-12-23, two-player test). At most 4 gunshots sound at once; the kill sound overrides the shot that killed; Roblox's default walk, jump, landing and death sounds are off.
- Milestone 2 done (2A-2D).
- **Cases 1 - Backend:** passed (2026-12-23, solo). Cases are adamtoal's, server code included. Details in docs/CASES.md.
- **Cases 3 - The case:** five models approved for upload by the user (2026-12-23); passed (2026-12-23, solo). The camera pushes into the open case like a monitor and the wheel plays on it (user's idea).
- **Cases 2 and 4 - Roulette and reward reveal:** passed (2026-12-23, solo); all nine openings approved by the user (2026-12-23). Several openings per rarity, bigger for rarer skins; the gun shows its own shot effects (user's request).
- **Cases 5 - Final testing:** done solo in Studio (2026-12-23): tablet, upright phone, Xbox size, ultrawide, about 15 fps, repeated and malformed requests. Controller actions were fired from a script, not from a real controller. Still to do: a real controller, a real phone, and a check of the synced version.
- **Bots 1 - Foundation (2026-12-25):** built and tested solo in Studio. `Shared/Participants` is the one list of players and bots; loop over it for anything in a match, and over `Players` for anything that saves or pays. A bot is a Folder in `ReplicatedStorage.Bots`, runs through the same Simulation (its `GameplayContext` is Fired by the server) and the same shot, spawn and round code. They stand still; developers add them with the `Bots 7` / `No bots` test buttons. A match always needs one real player.
  - Decided by the user: players are not told about bots (a bot still never claims to be a person); Free-for-All after Team Deathmatch bots work; server size to 8 once bots work; mid-match joiners keep pressing Play, which will replace a bot.
  - **2 - Navigation and movement (2026-12-25):** tested solo. `Server/Bots/Navigation` finds places to go on any map by itself, `Walker` follows PathfindingService routes, climbs, jumps, double jumps, rolls on straight stretches, walks around others and gets unstuck; `Debug` draws it (test button `Paths`). All 7 bots together cost about 0.1 ms per frame. Strafing and side rolls come with combat.
  - **3 - Combat (2026-12-25):** approved by the user (difficulty: not too hard, not too easy). `Server/Bots/Brain` sees (range, angle, walls) and hears shots, picks a target, aims with a delay and a mistake made before the shot, then presses the same fire button as a player. Strafes, side rolls, jumps, takes cover. Playstyles Aggressive, Defensive, Balanced, Mobile and every skill number: `Config/Bots`. All 7 bots cost about 0.16 ms per frame. Routes are planned before arriving, so bots no longer stop when they change direction.
  - **4 - Filling matches (2026-12-25):** approved by the user. `BotService` keeps every casual match at `Match.MaxPlayers`: bots arrive within seconds, a player who presses Play takes a bot's place (the farthest one, teams stay even), a player who leaves is replaced after 1-3 s. Scores belong to the team; nobody takes over stats. Tested with real joining and leaving clients (StudioTestService). There is no ranked mode yet; it must not use `Bots.Fill`. Also: bots no longer circle around a route point, and run less straight.
  - Server size set to 8 by the user (2026-12-27).
  - **5 - Votes and rewards (2026-12-25):** approved by the user. Afterwards aim a little worse, and every turn goes through one capped heading (`MaxTurn`), so no more snapping round. Bots vote for maps (`Bots/Voter`): they follow the players' choice, only settle a tie between players, and pick anything if no player voted. Finishing or winning a match pays only with `Progress.MatchKills` (1) kill, also for the quests. Bots shoot sooner: `OnTarget` was too strict for moving targets, and a blink of lost sight restarted their reaction. Prices checked: about 1,000-1,500 Stars an hour at 10-15 kills a match (estimate), the cheapest case is 1,200; nothing changed.
  - **6 - Personality (2026-12-26):** approved by the user ("fights are a lot better now"). `Bots/Identity` (made-up names checked against Roblox accounts, a level near the players', Classic/Common/Rare guns only), `Bots/Chat` (few fixed lines, only for players who may chat, never answers), `Bots/Difficulty` (one small step after a match, at most 20 % quicker or slower), some bots leave after a match. Names, lines and chances: `Config/BotPeople`.
  - **7 - Long tests (2026-12-26):** pushed at the user's request. 12 minutes and 3 full matches solo, then 8 short matches with 2-4 real clients in Studio (7 joins, 6 leaves): always 4v4, no leftover characters, memory flat after the first matches. Found and fixed a rounding error in `ShopController` on small windows. Not tested: a real phone or controller, the published game, two real people.
- **Free-for-All (2026-12-27, user):** chosen on the vote sign ("Outpost, Teams" or "Outpost, Free for All"), no separate queue. First to 30 kills or 5 minutes; a tie for first place is a draw. The top 3 are paid, a better place more: 75/50/25 XP and 25/15/10 Stars on top of the match reward (`Progress.Places`); each counts as a win for the quests; a shared first place is paid as second. Cowboy and Sheriff are only outfits there. Mockup approved: `Assets/UI/Free for All mockup`.
  - **1 - Rules and bots:** `Round.mode()` says which mode runs. Everyone keeps a team, in Free-for-All only as an outfit, so always ask `Participants.enemies`, never compare teams. `Shared/Standings` ranks people. The vote offers a map with a mode ("Outpost|FreeForAll"). A spawn point counts as taken for `Match.SpawnReuse` seconds. Tested in Studio (2026-12-27): a full 5-minute match (first place 25 kills, nobody appeared within 38 studs of an enemy), the kill cap, a tie, pay by place, joining mid-match, then a Teams match as before.
  - **2 - Screens (2026-12-27):** built from the mockup and looked at in Studio: vote cards with a mode tag, top bar with your kills and the best other one's, ranked list, winner screen with the best three. Everyone is shown in red (`Participants.colors`). Teams looks as before.
  - Next: 3 long tests.
  - **3 - Long tests (2026-12-27):** 11 short matches in both modes with 2-6 real clients in Studio (9 joins, 7 leaves), then a full Free-for-All (won at 30 kills after 4:49) and a full Teams match (3:30): results, pay, rewards panel and live screens right, no errors, memory level. The user played the published game with 3 friends: worked well. A small phone in the simulator showed two bugs, fixed: whoever was dead when a match ended respawned in the saloon and saw only sky behind the winners (now nobody respawns during Ended); long winner names ran over the board.
  - **The game cannot be played on a phone; phone support is on hold (user, 2026-12-27).** There is no touch way to shoot, roll or look around (`Simulation/Combat`, `PlayerMovement` and `CameraController` only know mouse, keys and gamepad), and the top bar buttons cover the match score there.
- **Settings menu (2026-12-27, user approved the mockup):** mouse sensitivity, roll key, field of view (both views), crosshair colour, names, kill feed, music and sound effects each with a slider and a switch, Reset all, and Leave match. `Config/Settings` says what is valid; `SettingsService` saves it; `Ui/PlayerSettings` is what screens follow. Leaving a match pays nothing for finishing; Play brings you back on the same side. If the last real player leaves, the match ends. Every Sound joins the `Effects` group by itself (`SoundController`); music must be put in `SoundService.Music`. Music (user picks, `Config/Music`), songs take turns: matches "Saloon Lights Are Dancing" and "Frontier Sunset", quiet; saloon "Saloon Piano Nights" and "Saddlebag Dreams". Silent during the winner screen. Roblox shift lock is off, so Shift can be the roll key. Tested in Studio with a real mouse and two clients; not with a controller.
- **Between matches (2026-12-26, user):** the saloon countdown is 25 s (was 10); the winner screen before it stays 8 s.
- **Nameplates and deaths (2026-12-26, user):** teammates' names show through walls, enemies' only while in sight; a dying body glows red.
- **Admin menu (2026-12-26, user):** replaces the Studio test buttons. Only the account that owns the game gets it (`Shared/Admin`, checked on the server for every request), also in the published game; the same account may equip every gun. In a multi-client Studio test the made-up players don't get it.
- **Cases 6 - Menu:** mockup approved and built (2026-12-24), tested solo; waiting for the user's test. Cases on the left, contents and odds on the right, open 1, 3 or 5 at once.
- **Play (2026-12-24):** everyone is in the next match automatically (user). The Play button only shows for someone who joined while a match runs: it puts them in it. If they don't press it they wait in the saloon and are in the next match.
- **Shop (built 2026-12-25):** one scrolling page (user). Cases never show or hint at a gun, no rarities or chances there (they are in the Cases menu), bundles hold only cases. Sounds: muffled wood for tabs, cloth swish for the arrows, nothing else. Skins that are in a case and deaths that are in the shop are locked until owned (needed for the shop to mean anything; the user hasn't confirmed it). A Robux case is just one more owned case. Undecided: every price and the bundles' names.
- **Ownership (2026-12-24):** vrzxc stepped back; adamtoal takes over all code, including the gameplay code and the Rojo sync.
- **HUD (built in Studio, 2026-12-24):** Play lets a player join at any time, also mid-round. Ranked, Daily Quests and Daily Case are shown from the start; the Pass button was removed (user, 2026-12-24). Levels, daily quests and a free daily case: server side built by adamtoal (2026-12-24). Quests pay out by themselves. Stars are the currency players earn; levels come from XP only, and a new level pays no Stars. A kill pays 5 Stars and 10 XP, shown next to the crosshair in Luckiest Guy (user's choice). What a round paid counts up under the winner screen's scoreboard (user, 2026-12-24). All amounts in `Config/Progress` are placeholders. The HUD hides in a match; Settings and Shop stay in the top bar (TopbarPlus).
- **Hit registration (H1 diagnostics, H2 lag compensation):** passed (2026-12-22, Team Test, both players: "shots felt really good").
  - Measured: other players are drawn 17-58 ms in the past in Team Test (~80 ms + one-way delay in a Studio server), and a shot reaches the server ~93 ms after it fires (Team Test, ~27 ms ping). Without rewind the server counted 1 of 6 shots that hit on the shooter's screen; the server's copy of a moving shooter's gun was up to 2.1 studs from the client's, so its ray ran parallel but off.
  - Now: the shooter's client sends a ShotReport per shot (fire time, gun position, where it drew others; never what it hit). ShotService rewinds each target (Server/Services/HitHistory) to when the shooter saw it, at most Combat.MaxRewind (0.4 s), casts from the client's gun if within Combat.MaxOriginGap (4 studs) of the server's with no wall between, along the simulation's ShotDirection, against Combat.HitboxParts boxes (16 incl. the hat), then checks live walls. No report within 0.3 s: server gun + ping estimate. HitboxPadding 0 (no extra forgiveness).
  - Studio dummy, same body part as the client every time: 10/10 at 100 ms ping, 9/9 at 200 ms +-20 ms jitter (before: 7/10, 6/9).
  - Fixed on the way: weak tables keyed by Instances in ShotService/SpawnService let old shots be handled twice.
  - Dev tools: Config/HitDebug (Studio, the game owner, or IDs in the ServerStorage attribute `HitDebugUserIds`, kept out of Git). Per-shot Output line + drawings in Workspace.HitDebug; Workspace attributes HitDebugDummy / HitDebugTestAim in Studio. Set HitDebug.Enabled = false before release.
  - Not done: 60 Hz simulation test (no dropped clicks seen); a standing target can match the oldest view time (rewinds ~0.3 s; harmless while still, revisit if moving-from-still shots miss).
- **3A - Lobby:** passed (2026-12-22, two-player Team Test). Round states Lobby -> Countdown -> Playing -> Ended -> Lobby. In the lobby players have no revolver and no abilities (Round.frozen is true outside Playing); at match start everyone respawns at team map spawns with a revolver and spawn protection; after Ended everyone respawns in the lobby. Mid-match joiners spawn straight into the match. Lobby spawns: `Workspace.Lobby.Spawns` (adamtoal to build), falling back to the map spawns until then (Server/Services/MapService). Match.MinPlayers renamed LobbyMinPlayers.
- **3B - Map vote and map loading:** passed (2026-12-23, two-player Team Test; HANDOFF M2). The vote opens only during the countdown (Match.Countdown 10 s). MapService offers up to Match.MapVoteOptions maps from ServerStorage.Maps (the last map can win again), takes votes on the MapVote remote (validated, one per player, rate-limited), loads the winner to Workspace.Map at countdown end and removes it back in the lobby. Round attributes MapOption1-3, MapVotes1-3, Map for the UI. Spawns stream the map in first (Match.SpawnStreamTimeout).
- 1D controls (changed in playtest): double jump = jump again in the air (Space / A); roll = Ctrl / B, toward where you move (facing if standing). No separate dodge keys. Third person turns to face the roll; first person plays the side rolls when rolling sideways. Rolls only on the ground. Shared cooldown 1.5 s (brief 2.5-3 s).
- 1D: the roll keeps normal walking control (steer mid-roll, keep running after) and adds speed on top up to RollSpeed (28 studs/s); the extra is moved by position each step with a box check ahead for walls, because the Humanoid slowed any speed we set. First-person viewmodel ignores the arm while rolling (2026-12-22; solo playtest: 28 studs/s, 20.4 studs, steering works, running continues, gun steady in first person).
- Tracers draw instantly (hitscan look); vrzxc changed the tracer in Adam's ShotEffects in Studio (2026-12-21); tell Adam.
- Fire cooldown 0.75 s (tunable), chosen in playtest instead of the brief's 1.5 s. The cooldown ring replaces the crosshair until the revolver is ready (2026-12-21).
- 1C: hits are decided only on the server: a ray from the shooter's gun muzzle (not the head or camera) along the aim; a gun clipping into a wall or corner (anything between the upper torso and the muzzle) hits that surface instead, one hit on any body part of a living enemy eliminates. Hits are checked against where players are now (no lag compensation yet; measure in 1E).

## Decided
- 2026-12-22: The hat counts as a hit (`Outfit.Hat` in each character, part of Combat.HitboxParts); other cosmetics and the revolver never block shots. Adding the hat to docs/ASSETS.md needs adamtoal's OK.
- 2026-12-22: Hits use server-side lag compensation with a client ShotReport (see milestone status). The client never says what it hit.
- 2026-12-22: adamtoal builds the UI and the code that goes with it, once the game logic is in place. vrzxc keeps all other code in `src/` and exposes what the UI needs (round attributes on `ReplicatedStorage.Round`, the `Eliminated` remote) and does no UI work. Milestone 2D (HUD, kill feed) moves to adamtoal.
- 2026-12-21: Third person is free aim: the mouse cursor is the crosshair, you shoot where you click, and
  holding right mouse turns the camera. The character turns toward where it walks (Roblox default), not
  toward the cursor. Scroll zooms 5-16 studs; scrolling in past 5 switches to first person.
  First person locks the mouse, aims at the screen centre, and the character faces the camera.
  A controller always aims at the screen centre.
- 2026-12-21: First person uses a local viewmodel (`Client/Controllers/Viewmodel`): the real body is hidden
  and a copy of the right arm and revolver is drawn in front of the camera. Under Server Authority a script
  can't change the real character's pose (Roblox re-applies the animated pose before drawing), so damping
  the real arm had no effect. Sway = Config.Camera.FirstPersonSway (share of the live animation shown).
- 2026-12-21: Crosshair is four short lines around a gap plus a centre dot (Reference images/image.png).
  The gap widens briefly on each shot (`CrosshairController.kick()`, wired up in 1C).
- 2026-12-21: Custom camera (`Client/Controllers/CameraController`): shoulder view, V / R3 / scroll for first
  person. It sends the camera's look direction through the `AimAction` input; the
  simulation turns the character to face it (Roblox's AutoRotate is forced off inside the simulation,
  because writes from outside it get reset on predicted characters).
- 2026-12-21: Server Authority is on (`Workspace.AuthorityMode = Server`). All gameplay that must be
  predicted and checked (movement, abilities, firing, cooldowns) lives in `Shared/Simulation` groups
  (`PlayerMovement`, `Combat`) and follows Roblox's Simulation template. Gameplay input goes through
  InputActions in each player's `GameplayContext`, not UserInputService. Services/Controllers are
  for everything outside the simulation (spawning the revolver, rounds, UI, effects).
- 2026-12-21: Character Controller Library not used for now: roll and dodge would need its Studio beta.
  Movement abilities are built in `Simulation/PlayerMovement` instead.
- 2026-12-21: Separate animation clips (not an animation graph). adamtoal has already uploaded them.
- 2026-12-21: The revolver is cloned into the character as a Model named `Revolver`, attached by a
  Motor6D `Frame` in `RightHand` (docs/ASSETS.md). Everyone uses the `Base` skin until Milestone 5.
- 2026-12-21: The game is an original revolver arena shooter. Maps, models, art and name are original
  designs, not copies of another game.
- 2026-12-21: vrzxc owns all code in `src/`; adamtoal owns models, animations and maps, and (from 2026-12-22) UI and its code.
- 2026-12-21: Asset names are in `docs/ASSETS.md`; changing one needs both developers.
- 2026-12-21: Systems are one ModuleScript each in `Server/Services` or `Client/Controllers`, started
  by the `Main` scripts. All tunables in `Shared/Config`. All remotes declared in `Shared/Remotes`.
- 2026-12-21: Animations play in place; code moves the character. The server never waits on animations.

## Open (decide before the milestone that needs it)
- Avatar accessories (hats, back items) still show on players. The brief wants standard silhouettes;
  decide before Cowboy/Sheriff characters go in.
- Before adamtoal lays out maps: double jump height (placeholder in Config/Movement).
- Shared ability cooldown: 2.5-3 s in the brief vs a faster roll. Test both.
- (TDM: tie at timeout = Draw, minimum 2 players with one per team, decided 2026-12-22.)
- (Decided 2026-12-22: Milestone 3 runs the lobby and the match on one server; separate match places can come later.)
