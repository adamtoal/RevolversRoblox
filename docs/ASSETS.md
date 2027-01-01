# Asset agreement (draft)

The names scripts and art both rely on. adamtoal builds these, vrzxc codes against them.
Draft until both agree. Change a name here first, then in the game.
In Studio so far: `Revolvers.Base`, both characters, the shot effects and the Outpost map. Uploaded: all seven animations below.

## Revolvers: `ReplicatedStorage.Assets.Revolvers.<SkinName>`
Each skin is a Model. The first one is `Base`.

- **Parts (MeshParts):** `Frame` (invisible: the root every joint and effect hangs on), `Body` (what you see of the
  frame), `Barrel`, `Cylinder`, `Crane` (invisible), `TriggerGuard`, `Trigger`, `Hammer`, `Grip`.
- **PrimaryPart:** `Frame`. All parts are non-colliding, massless and ignored by raycasts (`CanQuery` off).
- **Attachments:**
  - `Grip`: goes in the right hand
  - `Muzzle`: where the flash and tracer start (visual only, never used to decide hits)
  - `CylinderAxis`, `HammerPivot`, `TriggerPivot`, `CranePivot`: points the moving parts turn around
- The barrel points along the model's -Z.
- **Attaching it to a character:** clone the revolver into the character, then add a `Motor6D` named `Frame` in `RightHand`:
  `Part0 = RightHand`, `Part1 = Revolver.Frame`, `C0 = RightHand.RightGripAttachment.CFrame`, `C1 = Revolver.Frame.Grip.CFrame`.
  It must be a Motor6D, because the animations move the gun's parts through it.
- A skin may recolour, retexture or replace parts and add effects. It must keep `Frame`, `Grip` and `Muzzle`,
  with `Grip` and `Muzzle` in the same place as on `Base`, so every skin plays the same.

### Skins with effects
`Singularity`, `Hellmouth`, `Overcharge`, `HighRoller`, `IronHorse`, `ShortFuse`, `Sidewinder`, `ColdSnap`, `Boneyard`, `PricklyPear`, `Longhorn`, `Prospector`, `QueenBee`, `Ragtime`, `Twister`, `HighNoon`, `TinStar`, `Barbwire`, `SnowGlobe`, `Timberwolf`, `Sideshow`, `Timekeeper`, `Greenhorn`, `Lamplighter`, `Riverboat`, `ElDorado` (the last four only from levels: `Config/LevelRewards`). Give one to a player exactly like `Base`: clone it from `Assets.Revolvers`.
- Their moving parts, firing reactions and tracers run by themselves (`Assets.Effects.SkinFx`), in third person and on the first-person `Viewmodel`.
- `Assets.Holster`: the leather for the saloon (plain parts, no collision). Attribute `Hip` = where its `Pouch` goes, seen from the LowerTorso; attachment `Pouch.Gun` = where the gun's `Frame` goes. RevolverService puts it on. Keep the gun at its own size, or `SkinFx` parts don't fit.
  Code keeps calling `ShotEffects.play` as before; it picks the skin's shot.
- **What a gun does on a kill:** only Mythic guns and the Portal gun may have their own kill scene. All others stop at a small hit effect; what happens to the body is the death animation's job.
- This relies on: the held gun being named `Revolver` in the character, the viewmodel being `CurrentCamera.Viewmodel` with a part named `Frame`,
  and the viewmodel being updated before `RenderPriority.Camera + 4`. Tell adamtoal before changing any of these.
- Some parts of these guns have `Transparency = 1` on purpose. Do not reset it.
- Card pictures (Loadout, cases, roulette) come from the `Icon` attribute on the skin. New look for a gun = new picture too.
- Keep `Description` under 50 characters: Roblox dropped longer ones when the game started.
- Reload animations fit themselves to `Config.Combat.FireCooldown`, so that module and name must stay where they are.
- Visual only: same muzzle, fire rate and hit checks as `Base`.

### Gifts
`Rift` (players see "Skygosh's Rift", rarity `Secret`): made for one player. The attribute `OnlyFor` on the model holds their user IDs, with commas between.
- Only they and the game's owner can equip it (`LoadoutService.owns`); nobody else sees it in the Loadout.
- Set `OnlyFor` before publishing: a gun in no case and without it is free for everyone.
- Its armour plates are in `Effects.Skins.Rift`, moved by `SkinFx.Rift`. Keep the part names.

### Wraps
`Supernova`, `Meltdown`, `Prism`, `Stormcaller`, `Toxic`, `Glitch`, `Blackout`, `Whiteout`, `Leviathan`, `Wyrm`, `Aurora`, `Quicksilver`, `Phantom`, `Sundown`, `Toon`, `Blossom`, `Koi`, `Porcelain`, `Morpho`, `Cathedral`, `ThinIce`, `Frostfire`, `Knitwear`, `Waddle`, `JackFrost`, `FairyLights`, `HotRod`, `EvilEye`, `Wanted`, `Bandana`, `Denim`, `Cowhide`, `BigMoney`, `Tuxedo`, `BigCat`, `ArtDeco`, `Brilliant`, `Oasis`, `Dunes`, `MagicCarpet`, `Mosaic`, `Kaleidoscope`: `Base`'s own meshes with a new surface.
- Moving parts of the 45 newest Outlaw, High Roller and Mirage guns are together in `SkinFx.OutlawGuns`, `HighRollerGuns`, `MirageGuns`, their shots in `OutlawShots`, `HighRollerShots`, `MirageShots`; each skin's own module only points there.
- `Chameleon`'s body parts have a SurfaceAppearance that is recoloured while it moves.
- A gun's `Description` stays under 50 characters, or Roblox drops it.
- The pictures in the shots of Leviathan to Blossom and Koi to Cathedral are listed in `Effects.SkinFx.Pics`.
- Each visible part has a SurfaceAppearance `Wrap` (glows through `EmissiveStrength`) and Textures `Flow`, one for each side, that slide over it. Keep those names: `SkinFx.Wrap` moves them.
- `Flow` must be a Texture, not a Decal (only Textures repeat). Its saved offsets line the parts up with each other.
- A part's Textures don't hide with `LocalTransparencyModifier`; `SkinFx.Wrap` copies it to them, for your own gun in first person.
- Made by `Assets/guns_design6.py` (`bake`, `tile`); a new wrap needs a gun picture, a repeating picture and an icon, no mesh.

## Animations
R15, uploaded under adamtoal's account because it owns the game.
IDs will go in one shared config module that vrzxc sets up.

| Name | ID | Loops | Notes |
|---|---|---|---|
| `Hold` | `99063724363764` | yes | right arm only, priority Action |
| `Fire` | `130763799177145` | no | 0.75 s, with the cylinder whirl after the kick (`Revolver_Fire_Whirl` in `tools/gun_animations.py`), priority Action2. Play with fade 0: `track:Play(0)`. Marker `Shot` on the first frame. After loading set `track.Priority = Enum.AnimationPriority.Action3`, so it shows during rolls |
| `DoubleJump` | `138793581152070` | no | 0.55 s, priority Action2. Leaves the right arm alone, so the gun keeps aiming |
| `RollForward` | `72958491244758` | no | 0.75 s, 14 studs, priority Action2 |
| `RollBackward` | `131215033140776` | no | 0.75 s, priority Action2. First person only, when rolling backward |
| `DodgeLeft` | `135403957001086` | no | side roll, 0.85 s, 14 studs, priority Action2 |
| `DodgeRight` | `96838673077147` | no | side roll, 0.85 s, 14 studs, priority Action2 |
| `Spawn` (six) | in `Config/Animations.Spawn` | no | 0.8-1.35 s, priority Action2, right arm and gun parts. Played on every spawn in a match; source `tools/spawn_moves.luau` (PC only). `Length` in the config must match the clip |
| `Inspect` (six) | in `Config/Animations.Inspect` | no | 2.45-3.1 s, like `Spawn`. Played with F, or X on a controller; source `tools/inspect_moves.luau` (PC only) |
| `Inspect`: `Vanish` | `131477769302134` | no | 3.6 s, only for the gun `RedCloud` (`Skin` in the config; such moves go last in the list). Its times must match `GO, GONE, COME, BACK` in `SkinFx.RedCloud`. Source `tools/vanish_move.luau`, baked by `tools/vanish_build.py` (PC only) |
| `Inspect`: `Shards` | `116535737976932` | no | 4.1 s, only for the gun `Rift`. The plates float off and come back in `SkinFx.Rift` (`OFF`, `SHUT`), before the gun is spun at 2.4 s. Source `tools/shards_move.luau`, baked by `tools/shards_build.py` (PC only) |
| `Run` | Roblox default | yes | Both characters use Roblox's own run, already set in `Animate.run`, so code does not play it |

- Animations play in place. **Code moves the character**, so distance and cooldown stay tunable.
- Movement time in `Config/Movement` must match the animation length: `RollDuration = 0.75`, `DodgeDuration = 0.85` (side rolls). Distance now comes from `RollSpeed` (28 studs/s, playtest choice), so the roll is no longer exactly 14 studs.
- The server never waits on an animation or marker to decide anything.

## Characters: `ReplicatedStorage.Assets.Characters`
`Cowboy` and `Sheriff`, finished and in Studio. Standard R15 rigs with identical body sizes, so hitboxes match.
- **Using one:** clone it, name it after the player, set `player.Character`, then parent it to Workspace. Players' own avatars are not used.
- New look since 2026-12-28. The pair before it is in `ServerStorage.OldCharacters`.
- Every model's `Animate` has our own block "Revolvers: keeps the animation alive" (all the same script). Copy it to a new outfit, and leave out `WrapTarget`s.
- **Outfits** (2026-12-28): `<Id>_Cowboy` (red) and `<Id>_Sheriff` (blue) sit next to them for Prospector, Engineer, BountyHunter, Bandit, RodeoStar, Vaquero, BoneRider, StarRider, and for the level rewards RanchHand, Trapper, GrandMarshal. `ReplicatedStorage.Assets.Outfits` has one Configuration each, plus `Default`: `DisplayName`, `Rarity`, `Description`, `Order`, `Cowboy`, `Sheriff` (model names), and on the level outfits `Picture` (the large one on the Level Rewards screen). Get a model with `Shared/Outfits.model(outfit, side)`; anything unknown gives the default.
- The choice is the player attribute `EquippedCharacters`. In the saloon it changes on the spot, in a match at the next spawn. Give one with `LoadoutService.unlock(player, "Characters", id)`.
- **Every outfit must keep the default body sizes and a part named `Hat` with the default's exact box (2.36 x 0.90531 x 2.68)**: it can be shot. The engineer's is invisible; the cap you see is `HatBand`.
- `Hat` can be hit, so it must keep its size and place (2.36 x 0.905 x 2.68) in every outfit. `Hat` and `HatBand` must keep their names (death animations).
- After `MeshPart:ApplyMesh`, set `TextureID` again: it is cleared.
- `Outfit` holds the hat, face, hair, boots and so on, each welded to one body part. They have `CanQuery`, `CanCollide` and `CanTouch` off,
  so rays pass through them and hit the body. Keep it that way: hats must not count as headshots.
- The real `Head` is invisible on purpose (`Transparency = 1`) and is still the headshot hitbox. The visible head is `Outfit.Face`.
  Code that hides or fades a character must not reset `Head.Transparency` to 0.
- The revolver is not included. Attach it with the steps above.

## Shot effects: `ReplicatedStorage.Assets.Effects`
Muzzle flash, bullet tracer and impacts. Built by adamtoal in Studio; code only calls one function, on the client:

`require(ReplicatedStorage.Assets.Effects.ShotEffects).play(muzzle, hitPosition, hitNormal, hitPart)`

- `muzzle`: the gun's `Frame.Muzzle` attachment. In first person the real gun is hidden, so pass a CFrame from the viewmodel instead:
  `viewFrame.CFrame * revolver.Frame.Muzzle.CFrame`.
- `hitNormal` and `hitPart` are `nil` on a miss. Pass the end of the ray as `hitPosition`; only the impact is skipped.
- It picks the impact itself: a bright pop on characters, dust in the surface's colour on the map.
- Visual only, it decides nothing. Call it once per shot and from outside the simulation, or a resimulated step replays it.
- Play it on every client, so other players see the tracer too.
- **Gun sounds** are built in: `ShotEffects.play` also plays one of three shot sounds at random (`Assets.Effects.ShotSounds`), so code must not add its own. All guns share them for now. Loudness is `VOLUME` in that module. At most 4 shots sound at once (the nearest), and a gun's new shot fades out its last. They play through the SoundGroup `SoundService.Shots` (don't rename it), which `src/client/Ui/QuietShots` turns down for a moment under the kill and death sounds.

## Death animations: `ReplicatedStorage.Assets.Effects.DeathEffects`
Built by adamtoal in Studio; code only calls one function, on every client, when someone is eliminated:

`require(ReplicatedStorage.Assets.Effects.DeathEffects).play(victimCharacter, killerPosition, deathName)`

- `deathName`: the death the **killer** has equipped, which is the name of a module inside `DeathEffects`. `nil` = the default, `Dramatic`.
- Built so far: `Dramatic` (the default), `Blowback`, `Spinout`, `Timber`, `Undertaker` (premium: a coffin takes them). Players will equip and buy these later; more will be added as modules here.
- Once deaths can be equipped, the server sends the killer's death name along with `Eliminated`, so every player sees the same one.
- Nothing to upload or load: it hides the real character on that screen and animates a copy, so a respawn does not cut it short. Lasts 2-2.6 s.
- Needs the character cloned from `Assets.Characters` (attribute `Template`) and its gun named `Revolver`. Visual only, it decides nothing.
- `SmokingBoots`, `Tumbleweed` and `DustDevil` (level rewards) draw their props from `Assets.Effects.DeathProps` (meshes, plus the module `Tools`). Those props sit in a `Workspace.DeathProps` folder, not in the body, so they don't glow red; they go when the body goes.
- A death whose body leaves can put a part named `Watch` in the body: `DeathCameraController` looks at that instead.
- Returns the animated copy. Matches can ignore it; the Loadout preview destroys it to stop a death early.

## Loadout menu: `StarterGui.Loadout`
Built by adamtoal: the look is in Studio, the code is `src/client/Controllers/LoadoutController`. Opens with L or the button on the left.
- Every model in `Assets.Revolvers` and `Assets.Characters`, and every module in `DeathEffects`, becomes a card by itself. Attributes on it:
  `DisplayName`, `Rarity` (Common, Rare, Epic, Legendary, Mythic, Secret), `Description`, `Order`, `Icon` (without one, the card shows the model).
- **Text attributes must be 50 characters or less.** Longer ones never reach the client while Server Authority is on.
- Since 2026-12-29 a grid that scrolls down: `Canvas.Case` is the panel, `Tabs` its three categories (each with `Picture` and `Worn`), `Row` the grid,
  `Filters` one button per rarity plus `All` (named after them; attribute `Off` = colour when not chosen), `Heading` and `OwnedCount`.
  Order: worn, owned, not owned; the rarest first in each. Rarities a category doesn't have get no filter.
- On something locked, `Canvas.Get` and the line `Where` take Equip's place. `Ui/Source` says where it comes from (level, pack, shop or case); `HudController`
  opens that place at the item, and closing it goes back to the Loadout. `Fire` then stands at its attribute `Beside`.
- Card sizes are attributes on `Templates.Card`: `Columns`, and as fractions of the grid `Gap`, `Edge`, `Bar` (room for the scroll bar), `Height`.
- Equip sends `(tab, itemName)` on the `Equip` remote and shows the player attributes `EquippedRevolvers`, `EquippedCharacters` and `EquippedEliminations`.
- The preview is client-only, on a stage at (0, 3000, 0). It uses `ShotEffects.play`, `DeathEffects.play` and `SkinFx`, never remotes.

## Map vote sign: `StarterGui.MapVote`
Built by adamtoal: the look is in Studio, the code is `src/client/Controllers/MapVoteController`. Shows while a vote is open.
- Reads `MapOption1..3`, `MapVotes1..3`, `State` and `EndsAt` on `ReplicatedStorage.Round`, and sends the map's name on the `MapVote` remote.
  Both come from vrzxc's MapService, so this needs that code too. `MapVoteTestController` can go once it is synced.
- Vote by clicking, tapping or pressing 1, 2, 3. N shows or hides the sign; when it is away, Play in the lobby HUD says "Voting in progress" and brings it back.
- A map's picture and shown name: attributes `Icon` and `DisplayName` on `ReplicatedStorage.Assets.MapCards.<MapName>` (same name as the map).
  `Loading` is its big picture (2048 x 1152) for the loading screen.

## Loading screen: `ReplicatedFirst.LoadingScreen`
Next to the Rojo folder `First`, not in it. Code: `src/first` (screen, facts and times) and `Client/Controllers/LoadingController`.
- `Canvas` (a plain Frame: a CanvasGroup blurs everything in it) > `Zoom` (grows when it opens) > `Join` (orange), `Picture` (attribute `Saloon`; `Shade`), `Logo`;
  `Text` > `Map` (`Label`, a tag per mode), `Fact`; `Flash`. The code fades each piece itself.
- `Logo` attributes `Place` and `MatchPlace`: how far down, and how big. `Western`, `RoV` and `lvers` are the name without its second o; `Cylinder` is that o
  (`Plate`, `Rotor` with `Hole1`-`6`, `Bullet1`-`6`, `Streak`, `Smear` for a fast turn); `Burst` is behind the letters (`Glow`, `Ring`, `Arm1`-`16` with a `Spark`, attribute `Reach`).
- Mockup `Assets/UI/Loading mockup/Loading 3.html`; picture ids `Assets/Export/loading/ids.json`. The saloon sign (`Workspace.Lobby.Geometry.Sign`: `SignLetters`, `SignBack`) comes from `Assets/sign_design.py`, version B.
  Without them the card shows a plain sunset and the map's own name.

## Lobby HUD: `StarterGui.Hud`, `StarterGui.HudMessage`
Driven by `HudController`. `Root` holds the blocks `Money`, `Next`, `Quests`, `PlayRow` (`Play`, and your party: `Spot1` to `Spot4`, each with `Person`, `Empty`, `Plus`) and `Bar` (one button per menu,
each with `Icon`, `Label`, `Badge`). `Play.Top.Match` is the strip in the Play button: `Dot`, `Ring`, `Map`, `Time`, or only `Say`; `Next` is for the rest (`Waiting for players`). Every block has the attributes `DesignSize` and `DesignPosition` (what the code uses: change these, not Size and Position),
and optionally `PhonePosition`. `Quests` always shows in the saloon; the map vote sign moves over and shrinks to fit between it and the list of players (`MapVoteController`). `Templates.Quest` is one quest row; attributes on `Templates` with a quest's Id are its picture.
`HudMessage.Pill`: short messages, above every menu. Settings and Shop in the top bar use the pictures of the same buttons in `Bar`.
Pictures: Loadout 74452456453609, Cases 113505069442559, Quests 78241270684110, Ranked 125750249660284, Shop 107328765909458, Settings 134833050363778, Wins 124221285914035, Stars coin 99275480082336.

## Match fuse: `StarterGui.MatchFuse`
Burns along the bottom edge for the last seconds of the countdown while a menu is open (`MatchFuseController`, numbers in `Config/UiMotion.Fuse`). `Strip` with `Rope` (filled with copies of `Templates.Twist`), `Burnt`, `Spark` (`Glow`, `Star`, `Core`), `Label`. The lowest 2.4 % of the screen must stay free in every menu.

## Lobby rewards: `StarterGui.LobbyRewards`
The sign with what was earned (`LobbyRewardsController`). `Sign` (`Board`, `Badge`, `Title`, `Bar`, `Next`, `UIScale`) and `Templates.Card` (`Rim`, `Face`, `Icon`, `Amount`, `Note`). Sizes are pixels of a screen 900 high. Attributes of `Sign` make its width: `Cards` (where the first starts), `Card`, `Gap`, `Edge`, and `Bare` without cards. `Stars` on the ScreenGui is the coin, `Big` on `Icon` its size for cases and items.

## Match dynamite: `StarterGui.MatchDynamite`
The countdown for who stands in the saloon (`MatchDynamiteController`, numbers in `Config/UiMotion.Dynamite`). `Stage` with `Bundle` (`Number`), `Cord` and `CordBack` (the fuse: beads `1`, at the dynamite, and up; the same names in both), `Spark`, `Flash`, `Label`, and `Blast` for when it blows up (`Puffs` with their dark `Back`s, `Bits`, `Ring`; attributes say where each one flies). `Stage`, `Bundle` and `Number` each have a `UIScale`. `Hud.Root.Next` only shows outside the countdown.

## Match started sign: `StarterGui.MatchStarted`
For who was in a menu when a match began (`MatchStartedController`, numbers in `Config/UiMotion.Started`). `Canvas.Swing` turns around the top edge of the screen; in it `Rope1`, `Rope2` and `Board` with `Title`, `Close`, `Join` and `Card`, a copy of the vote's `MapCard` (`Label`, `Picture`, `Modes`).

## Party: `StarterGui.Party`, `StarterGui.PartyAsk`
Driven by `PartyController`. `Party.Canvas.Board`: `Spot1` to `Spot4` (`Person` with `Portrait`, `Label`, `Text`, `Kick`, on the first `Crown`; `Free` with `Plus`, `Add`),
`Roblox.Invite`, `Leave`, `Alone`, `List.Rows`; `Party.Templates.Row` is one player. `PartyAsk` is the invite that pops up. `Profile.Canvas.Board.Party` invites from a profile.
`StarterGui.PartyNews`: what happens in the party (`Ui/PartyNews`). `Bubble` over a spot in the saloon; `Canvas.Card` in a match or over a menu, with one of `Card.Badges` (`Out`, `No`, `Host`).
Small portraits (party, party news, trade, both invites): `View` is a CanvasGroup, which cuts the round corners, with the ViewportFrame `Picture` in it.

## Level Rewards: `StarterGui.LevelRewards`
Driven by `LevelRewardsController`: `Menu` (every reward on a rail, opened with Rewards in the bar) and `Moment` ("Level up!", in the lobby, once per item). What each level gives: `Config/LevelRewards`; `RewardService` gives it.
- An item needs only its normal place in `Assets` with the name in that config; until then the screen leaves it out. Attribute `Picture` = its large picture, else `Icon` is used.
- `Templates.Card`: attributes `Width`, `Gap`, `Edge` (pixels of a 1600 wide screen) and size, place and rim colour for `Small`, `Big` and `Chosen`. `Row` is made as wide as the screen by code.
- Items here are never sold and never put in a case.

## Shop: `StarterGui.Shop`
Driven by `ShopController` (page, tabs, buying), `Ui/ShopArt` (scenery, what each case does), `Ui/ShopDeaths` (the real deaths, live in a ViewportFrame) and `Ui/ShopOutfits` (each outfit's own act; it changes team colour halfway, and `Teams` on the card shows which side is on). Both draw on `Ui/ShopStage`: one ViewportFrame per section, because Roblox redraws only one or two of them per frame. It splits each of those cards in two at the start (`<Name>Front` holds name, `Rarity` (filled in from the item's own attribute), rim and button) and the card's own `Film` only marks the place.
Everything is a card in `Menu.Page.List` with the attributes `Section`, `Kind` (Case, Pass, Outfit, Death, Stars), `Theme` and `Column`; its name is the id in `Config/Cases` or `Config/Shop`. Featured is three cards of the same kinds: `VIP` (the pass itself; `Perks` has a `UIScale`), `HeroBone` and `HeroMythic`; the attribute `Item` of the last two is the id, and `CutBelow` cuts the figure off at the card's floor (only for a card that is alone in its section). `Open` on a case is the whole card: it opens that case in the Cases menu, and closing that comes back to the shop. On something that only costs Robux it asks to buy it, like the green button (once owned: nothing).
The attributes `Design` (size, or for `Prize` the place and size, in pixels of a 1600 x 900 screen) and `Page.Tall` are what the code uses: update them when resizing. The Stars section must stay last: where it may not be sold the page ends at `Page.TallNoStars`.
Gifts (`GiftController`, `GiftService`, `Ui/GiftCard`, `Config/Gifts`): a card with a button `Gift` can be given away. `StarterGui.Gift` is the board over the shop (`Pick`: who, `Done`: note and price, `Templates`: rows) and the box that flies off (`Moment`); `StarterGui.GiftOpen` is the box that lands in the saloon. Both in pixels of 1920 x 879 under a `UIScale`; `Floor` in a box is where the dust comes from. Pictures: box 77977902028187, lid 77939380043352, icons 129645423164005; sources `Assets/UI/pieces/Gift_*.png` (PC), the box is `Assets/UI/Gift mockup/box.py`.
Star packs: `Shop_Stars_<Pack>.png` (`Assets/shop_stars.py`, icons and board `Renders/shop_scenes/stars.py`, export `cards_export.py -- stars`), PC only.
Pictures: attributes `Sprites` (4 x 3 small ones) and `Swirl` on the ScreenGui; `Land_<Theme>`, `Curtain`, `Frame` (9-slice), `Ice`, `Coffin` in the images themselves. Sources: `Assets/UI/pieces/Shop_*.png` (PC), ids in `ids.json` next to them. The eight outfit cards have rendered 3D scenes, `Shop_Card_<Outfit>.png` (`Assets/shop_cards.py`, Bandit and Prospector from `shop_scenes.py`; export: `Renders/shop_scenes/cards_export.py`); the moving bits in `Ui/ShopArt` are lined up with them (chimney, lantern, arch).
Outfit backgrounds and tab icon: `Assets/shop_outfit_lands.py` and `hud_icons.py -- Outfits` (PC). The shop before the outfits is in `ServerStorage.OldShop`.
The two case bundles' cards and their window (`Confirm`) are in `ServerStorage.OldShop.Bundles` (not used). In the Loadout, `Templates.Card.Lock` shows on what isn't owned.

## Scoreboard: `StarterGui.Scoreboard`
In the lobby each row shows `Level`; the badge pictures are the attributes `Level1`, `Level2`, `Level3` on `Templates` (green from 1, blue from 25, purple from 50: `Config/Progress`).
Built by adamtoal: the look is in Studio, the code is `src/client/Controllers/ScoreboardController`. Replaces Roblox's player list.
- Right side, only in the saloon: one "Players" list with levels. In a match the board on Tab replaces it (below).
- Top centre, only while Playing or Ended: the timer, both team scores and the score to win (`Match.ScoreCap.TeamDeathmatch`).
- Reads `State`, `Mode`, `EndsAt`, `CowboysScore`, `SheriffsScore` on `ReplicatedStorage.Round`.

## Keeping it fast
New map parts: `CanTouch` off (nothing uses touch), `CastShadow` off on small things. New gun and character meshes: `RenderFidelity` Automatic. Guns are about 20,000 triangles; don't go higher.
`Assets.Effects.SkinFx` doesn't move the extra parts of a gun nobody can see, except while it reloads.

## Match scoreboard: `StarterGui.MatchBoard`
Built by adamtoal, driven by `MatchBoardController`. Shows in a match while Tab (L1 on a controller) is held; on phones the Players button switches it.
- `Board`, for teams: `Left` and `Right`, each with a header and `Rows`. `AloneBoard`, for Free-for-All: `List`, one list of everyone by place. `Templates` are cloned (`AloneRow` and `AloneOwnRow` for the second, with `Place`); keep them invisible.
- `Map`, on both: looks like a vote card; picture and name from `Assets.MapCards.<Map>`, `Modes` has one tag per mode, named like the modes in `Config/Match`.
- `Stats`, on both: your own `Kills`, `Deaths`, `Ratio`, `Best`, `Place` (each with `Value`).

## Maps: `ServerStorage.Maps.<MapName>`
Each map is a Model with:
- `Geometry`: everything visible or solid
- `Spawns`: invisible, non-colliding Parts facing the way the player should look, spread over the whole map: about 40, 17 studs or more
  apart, on the ground or an indoor floor, many of them behind something. The game picks the one farthest from enemies and out of their sight (SpawnService).
  String attribute `Team` = `Cowboys`, `Sheriffs` or `Any`
- `Bounds`: one invisible Part around the playable area
- Attributes `FlyFrom` and `FlyTo` (CFrames) on the Model: the camera glides from one to the other before a match, then dives to the player. About 45 studs up, looking down at the middle of the map. Without them there is only the countdown.
- Attribute `WinnerSpot` (CFrame) on the Model: where the winners pose, a point on the ground facing the camera. Needs about 11 studs free in front
  and 11 to the left as the camera sees it. It is in world space, so set it again if the map moves. Without it only the board is shown.

First map: `Outpost`, in `ServerStorage.Maps` since 2026-12-22, centred on (0, 0, -1200). The server copies the winner of the vote to `Workspace.Map`.
The model in `ServerStorage.Maps` is the finished one: cleaned up by hand on 2026-12-28. `ServerStorage.OutpostBuilder` still makes the version before that, so don't run it over the map.

Second map: `TimberFalls` (2026-12-28), centred on (0, 0, -1700), about 5,200 plain parts. `ServerStorage.TimberFallsBuilder` returns a fresh copy of the whole map (`require` a clone of it); that copy is out of date since the clean-up of 2026-12-29, so don't run it over the map. Its light is in `Config/Looks`, its name on the vote in `Assets.MapCards.TimberFalls` (picture 135309926263315, also used by the Tab scoreboard).

Third map: `TradingPost` (2026-12-30), shown as "Trading Post", centred on (0, 0, -2200), about 4,300 instances, plain parts. `ServerStorage.TradingPostBuilder` returns a fresh copy (`require` a clone of it); hand edits to the map are not in there. Its light is in `Config/Looks`, its name in `Assets.MapCards.TradingPost` (picture 112905807459847).
Cabins with lanterns at the doorway can be entered; the others are shut for good (shutters, barred doors) and solid inside. Nobody can get on a roof: an invisible `Barrier` part sits on each one and hangs 1.5 studs past its edge (flush, feet still catch the ledge); shots pass through it. There are no ladders here. On every map only a `TrussPart` can be climbed (`LadderBox` in `Config/Movement`), so a new ladder needs one.
To edit it in Studio, move it to Workspace and put it back afterwards. Every indoor floor is 16 studs tall, which fits a normal 7.2 stud jump.

## Lobby: `Workspace.Lobby`
Built by adamtoal from Blender models. The inside of a saloon: one closed room with a bar, stage and balcony, centred on (0, 0, 2400), far from the maps.
- `Geometry`: the models have no collision and ignore raycasts; the invisible Parts in `Geometry.Collision` do both.
- `Workspace.SaloonTown`: the town outside the entrance, about 750 plain parts without collision, only the sides you can see. Kept out of `Lobby`: bots work out their ways over the size of that model. Door and town come from `Assets/town_concepts.py` (`Row export open`, and `shut` for the frame with loose doors), models 138823220798424 (wallpaper) and 104636604227390 (`Entrance`, `DoorLeft`, `DoorRight`; the hinges are at x -4.45 and 4.45, z 2423.35).
- `Spawns`: 10 invisible Parts with `Team` = `Any` where players appear, scattered over the open floor and turned a little differently, clear of the bots' spots in `Nav`, with room for the camera behind them. Nobody gets one that is taken. Keep that name; MapService looks for `Workspace.Lobby.Spawns`.
- `Leaderboards` (streaming Persistent): the stage with the best players, one model per list (`Kills`, `Wins`; `Config/Leaderboards`). `Face.Gui.Board` is the board (`Row1` to `Row7` and `You`, each `Place`, `Player`, `Score`, rows also `Face`), `Plate.Gui.Player` the name on the plinth, `Stand` where the soles of the best player go, looking the way they look, `Body` what you bump into while someone stands there. `LeaderboardController` fills it in. Meshes: `Assets/leaderboard_concepts.py` (`Stage room export`), model 128549843181919. Faces: image 118544695792216 from `Assets/Renders/leaderboards/faces.html`; a new outfit needs a place in it.
- `IdeaDesk` (streaming Persistent): desk, idea box and sign beside the stage, from the same model. `Block.Prompt` has the keys and the distance, `Block.Hint` is where `StarterGui.IdeaHint` hangs. `IdeaController` opens Roblox's own feedback window.
- `Geometry`: everything else. Two faces in the same plane flicker when the camera moves, so these stand a little off the places in `Saloon.json`: `Ceiling` is upside down (its dark layer lay flush with the planks), `SignLetters` and `SignBack` are 0.07 lower and further into the room than the balcony's edge, and `EntranceSide`, `Stair`, `BackBar` and `Fireplace` are moved or stretched up to 0.04. Keep that after a new export.

## Open questions
- Double jump height and roll distance. Map heights and gaps depend on these, so they are needed before the next map is laid out.
- Shared cooldown: the brief says 2.5-3 s. In gameplay footage the original's forward roll repeats every 1.2-1.5 s. Test both.
- ~~Who builds the UI.~~ Decided 2026-12-22: adamtoal, including the UI code.

## Kill feedback: `StarterGui.KillEffects`
Built by adamtoal, driven by `KillEffectsController`. `Glow` is the light at the screen edges, `Aim` sits on the crosshair (hitmarker, ring, sparks),
`Words` holds the text, name and cylinder, `Reward` the Stars and XP the kill paid, next to the crosshair (font Luckiest Guy, only here; amounts from `Shared/KillPay`, driven by `Ui/KillReward`). `Death` is the sound you hear when you die (played by `DeathCameraController`). `CharacterSoundsController` silences Roblox's default walk, jump, landing and death sounds on every character.
The kill sound (a "da-ding" of a bullet on metal and an anvil) is made in `KillEffectsController` from two free Creator Store recordings, so code must not add its own. It starts 0.1 s after your shot and turns that shot down to about a third (`UNDER_KILL`, `ShotSounds.quietMine`); dying cuts it off.

The cylinder is `Words.Content.Wheel`, posed by `Ui/KillCylinder`: five chambers, so it is full at every 5th kill in a row. From 5 on everything takes the aura colour (`Config/Auras`), and each full cylinder has its own animation: 5 spins, 10 whirls, 15 stops dead and shatters, 20 opens a star and fires (again every 5 kills after that). The picture in `Glow` is gold and can't be tinted, so the coloured screen light is four gradients in `Edges`.

## Eliminated-by poster: `StarterGui.EliminatedBy`
Built by adamtoal, driven by `EliminatedByController`. Shows to the victim of `Eliminated` until they respawn. Reads the killer's `Team` and `EquippedRevolvers`,
and `Icon` and `DisplayName` on the skin in `Assets.Revolvers`.

## Nameplates: `StarterGui.Nameplates`
`Templates.Plate` (Frame with `Title` and `Icon`) is cloned for everyone by `NameplateController` and follows their head. The team icons are the attributes `Cowboys` and `Sheriffs` on `Templates`. Teammates: name and icon, also through walls. Enemies: only the name, only while in sight.

## Free-for-All pieces in the UI
- `StarterGui.Scoreboard`: `Score.You`, `Score.Rival` (`Who`, `Label`)
- `StarterGui.WinnerScreen`: `Templates.Alone`, `PlaceRow`, `OwnPlaceRow` (`Place`, `Medal1` to `Medal3`)
- `StarterGui.MapVote`: `Templates.MapCard.Modes`, one tag per mode, named like the modes in `Config/Match`

## Bounty pieces in the UI
Pictures `Wanted Poster`, `Cash` and the six medals come from `Assets/bounty_art.py` (on adamtoal's PC). Dollar labels need a `UIGradient`; `Ui/Cash` writes them and colours them green or red.
- A tag `Bounty` wherever there is a `FreeForAll` tag, also in `ReplicatedFirst.LoadingScreen`.
- `Scoreboard.Score`: `YouBounty` (`Who`, or `Poster` when you lead, and `Money`), `RivalBounty`. `Clock.Time` has a `UIScale`: it beats in the last 30 seconds.
- `Scoreboard.Wanted`, the top three (`WantedController`): `Back`, `Brass`, `Panel` (attributes `Full` and `Short`: their height with and without your own row below, `Width` and `Radius` in pixels of the design), `Header`, `Line`; attributes `Row1` to `Row4` are the rows' places. Templates: `WantedRow`, `WantedOwnRow`, `Bill` (flies to your bounty after a kill).
- `KillEffects.Reward`: `Cash`, `Extra` ("5 in a row"). `EliminatedBy.Poster.Bounty`: `Line` holds `Before` with its `Slash`, `Arrow`, `After`.
- `Nameplates.Templates.Plate.Wanted`, over the leader. `MatchStart.Rules`, the sign before the 3.
- `MatchBoard.BountyBoard`, `Templates.BountyRow`, `BountyOwnRow`. `WinnerScreen.Root.Money`, `Templates.Bounty`, `BountyRow`, `OwnBountyRow`, `Wanted` (over the winner).

## Admin menu: `ServerStorage.AdminMenu`
Hand-built. `AdminService` puts a copy in the owner's PlayerGui; it never goes to anyone else, so don't move it to StarterGui. `AdminController` uses the buttons by name:
`Board.Close`, `Board.Cases` (`Give`, `Forget`), `Board.Openings` (`Rare`, `Epic`, `Legendary`, `Models`), `Board.Bots` (`Fill`, `None`, `Paths`), each with `Top.Label` and `Top.Shade`.

## Death camera
`DeathCameraController` finds your falling body by the attribute `DeathOf` (UserId), which `DeathEffects.play` puts on the copy it animates. Nothing to call.

## Killstreak poster: `StarterGui.StreakPoster`
Driven by `StreakPosterController`, for everyone in the match. `Poster` (its position is where it stops): `PaperLeft` and `PaperRight` (two parts of one picture, the right one squeezed less wide), `Photo` (CanvasGroup with `Picture`, filled by `Ui/Portrait`), `PlayerName`, `Number`, `Word` (attributes `AfterOneDigit`, `AfterTwoDigits`: where it starts), `Medal` with a `UIScale`. The texts need a `UIGradient`. Times and colours: `Config/StreakPoster`. Picture: `Assets/poster_streak.py` (on adamtoal's PC).

## Medals: `StarterGui.Medals`
Built by adamtoal, driven by `MedalController`. `Row` sits under the score (its height on screen: `Templates` attribute `RowY`), `Templates.Medal` is cloned for each medal: `Picture` (`UIScale`, `UIGradient` for the shine), `Ring`, `Sparks.Spark`, `Title` (`Label`, `Shadow`, `UIScale`). Keep the template invisible: things in a folder of a ScreenGui are drawn.
Names, pictures and all numbers are in `Config/Medals`, the rules in `Shared/Medals`; the server hands them out (`MedalService`, remote `Medals`, only to the killer).

## Killstreak auras
Nothing in Studio to edit: `Ui/Auras` makes them from `Config/Auras` (one soft glow picture), `AuraController` puts them on. It reads the attribute `Streak` on each participant (kills without dying, set by `RoundService`). The first-person glow sits on the parts `RightHand`, `RightLowerArm`, `Body` and `Barrel` of the viewmodel, so keep those names in new gun skins.

## Match start: `StarterGui.MatchStart`
Built by adamtoal, driven by `MatchStartController`, times in `Config/MatchStart` and `Match.IntroTime`. `Count3`, `Count2`, `Count1` and `Draw` each hold `Scale`, `Label` and `Shade` (the dark copy behind it). `Ring` spreads from each. `Title` holds `Map` and `Tags` (`TeamDeathmatch`, `FreeForAll`, `Bounty`, `Goal`, `Cowboys`, `Sheriffs`: code shows the ones that apply); its attribute `Place` is where it stops sliding. Plain Frames, no CanvasGroup (blurry).

## Controls in a match: `StarterGui.Controls`
Built by adamtoal, driven by `ControlsController`, keys and numbers in `Config/Controls`. Bottom left for keyboard and controller, nothing on touch screens. `List` holds a `UIScale` and the rows `Shoot`, `Jump`, `Roll`, `View`, `Inspect`, `Board`, each with `Label`, `Pad` (controller button) and `Key` (`Shoot`: `Mouse`). The part called `Face` goes down when pressed. In `Pad.Face`, `Picture` is the button and the `Outline` copies behind it are its dark edge: Roblox gives the pictures white. `Jump.Twice` is the "x2"; its attributes `Keyboard` and `Gamepad` say where it stands.

## Kill feed: `StarterGui.KillFeed`
Built by adamtoal, driven by `KillFeedController`. One line per `Eliminated`, newest on top, four at most, 5 seconds each. `Line` is the template.
It sits at the top right, where the player list is in the saloon (under the button on phones), and hides whenever the scoreboard does.

## Case models: `ReplicatedStorage.Assets.Cases`
One Model per case, front facing -Z, middle at the origin. Every MeshPart has the attributes `Group` (what moves together: Back, Front,
ClaspL, ClaspR, Emblem, ...), `At` (its middle) and `Hinge` (what it turns around). Built by `Assets/Cases/build.luau` (adamtoal's PC).

| Case | Model | Texture |
|---|---|---|
| Outlaw | 80335075348822 | 88560272071715 |
| HighRoller | 96145568272496 | 132626980788371 |
| Hellfire | 76150694840837 | 122079910539070 |
| Frostbite | 140061022347165 | 131960102814546 |
| Mirage | 87005631834845 | 112452914591209 |

Attributes on each model, for the menu: `Icon` (picture), `CardLight` and `CardDark` (its card's colours).

## Cases menu and opening: `StarterGui.Cases`
`Menu`: `Dim`, `Drag`, `BarTop`, `BarBottom`, `Flash`, `Canvas` with `Preview`, `Fx`, `Wheel` (`Case`, `Window.Strip`,
`Notch`, `Bullet`, `Scale`) and `Result` (`ItemName`, `Tags.Rarity/New/Duplicate`, `Hint`, `Fire`, `Equip`, `Done`).
`Browse` (the menu): `Drag`, `Canvas` with `Preview`, `Close`, `Left.List`, `Right.List`, `Hint`, `ItemName`, `Own`, `Count1/3/5`, `Open`, `BuyStars`,
`BuyRobux`. `Reels` (several at once): `Canvas` with `Title`, `Box.List`, `Line`, `Skip`, `Again`, `Done`.
`Templates`: `Card`, `CaseCard`, `Section`, `SkinCard`, `Reel`, `Backdrop`. Positions, sizes and colours are free to change; names are not.

## Something was bought: `StarterGui.BuyMoment`
`Shade` (button, skips it), `Flash`, `Canvas` with `Glow`, `Card` (`Sky`, `Land`, `Label`), `Figure` (`Icon`, `Viewport`, `Count`), `ItemName`, `Word`, `Sign.Label`,
`Crate` (`Plank1`-`Plank6`, `Fragile`), `Target.New`. `Templates`: `Letter`, `Big` (`Label`, `Coin`; also the big number of Stars).
The big words have TextSize 100 and a `UIScale` the code sets: TextScaled stops at 100 pixels.

## Gun mastery: `StarterGui.GunMastery`, `Assets.Charms`
`Assets.Charms`: MeshParts `Bracket`, `Bullet`, `Horseshoe`, `Boot`, `Skull`, `Badge` (names = Ids in `Config/Charms`; pivot = the loop it hangs from; `Badge.Plate.Gui.Kills` shows the kills).
Every model in `Assets.Revolvers` has the attribute `CharmAt` (Vector3): x and y of the hanging point on its `Icon` picture, and how much of the picture's width is one stud. A new gun needs it too.
`Assets.Effects.DeathEffects` calls `Shared.Charm.hang` for the copy of the gun it drops. The Loadout's button is `Loadout.Menu.Canvas.Mastery`.

## Challenges tab: `StarterGui.LevelRewards.Menu.Canvas.Challenges`
Panels `Mastery`, `Quests` (`Tabs.Daily`, `Tabs.Weekly`; `Inner.Daily`, `Inner.Weekly` with the posters), `Medals`, `Punch`, each with `Inner`. Templates in `LevelRewards.Templates`: `Charm`, `Quest` (attribute `Step`), `Medal`, `Punch` (`Day`, `Last`). `Ui/ChallengesPage` fills them. `Quests.Spot` (rings with the attribute `Clear`) and `Dim` on the other three make the quests stand out.
- `BountyController`: `Poster1` to `Poster5` (`Icon`, `Label`, `Bar` with `Fill` and `Label`, `Reward`, `Check`). What each week has: `Config/Progress.Bounties`, picked by `Shared/Quests` (the daily quests too). Pictures: a medal's own, else the attribute on `Hud.Templates`. "BOUNTY" is the font Rye, 12187372175.
- `MedalCaseController`: `Medal` (`Icon`, `Count`) is copied for each medal in `Config/Medals.List`; its attributes `Across` and `Step` (parts of the board) lay them out.
- `PunchCardController`: `Punch.Day` (attribute `Step`: to the next one across and down) is copied for days 1 to 6, `Punch.Last` is day 7. Attributes `Stars` and `Case` on `Punch` are the pictures.

## Winner screen: `StarterGui.WinnerScreen`
Built by adamtoal, driven by `WinnerScreenController`. Shows 1.2 seconds after `State` becomes Ended, until it changes again.
- Reads `Winner`, `EndsAt`, `CowboysScore`, `SheriffsScore` on `ReplicatedStorage.Round`, and per player `RoundKills`, `RoundDeaths`, `RoundStreak`
  and `EquippedRevolvers`.
- `Board.Rewards` (hand-built, moved under the board by the code): what the round paid you, played by `Ui/RoundRewards`. `Back`, `Badge` (`Label`),
  `Glow`, `Why`, `Stars`, `Coin`, `Bar` (`Fill`, `Flash`, `Label`). Reads your attributes `XP`, `RoundKills`, `RoundBonus`, `RoundQuestStars` and `RoundBountyXP`.
  Hidden when the round paid nothing or your data isn't loaded. Everything shrinks together when it would not fit the screen.
- The best four of the winning team (two of each team in a draw; the best three without teams) put on a show with their equipped revolver. They are client-only copies.
- Shows: `Config/WinnerShows` (moves and times), `Ui/WinnerRig` (joints), `Ui/WinnerShow` (glass, hat, stars). `Round` attribute `Show` says whose turn it is, so everyone sees the same one. The hat trick needs three winners: otherwise the next one plays.
- `Root.Show.Stage` is the 1600 x 732 picture the shows are made for: `Holes`. `Root.Show.Flash`. `Templates.Ring`.
- `Root.Title` has the attributes `Middle` and `Corner` (UDim: how far down, and how tall in thousandths): the title goes to the corner when a hat or guns fly. `Root.Money` too (numbers: how far down).
- Particles in `Assets.Effects.WinnerShow`: `Smoke.Wisp`, `Blown`, `HatHit`, `HatOn`, `Stars` (attribute `Count`), `Rain` (a part, attribute `Place`). An outfit's hat is made of parts named `Hat` and `HatBand`.

## Bots on a map
Nothing is needed: bots find their own places and routes from the map's `Spawns`, `Bounds` and floors (`Server/Bots/Navigation`). Optional help, all inside the map model:
- `Nav` (Folder): invisible parts, not collidable, lying where bots should go besides what they find.
- `Workspace.Lobby.Nav`: the spots where bots appear and stand in the saloon (bar, card tables, fireplace, stage, balcony). They go nowhere else there, one bot per spot, and face the way the part's front looks. More spots than bots, please.
- A `PathfindingLink` labelled `DoubleJump` between two attachments: a jump only a double jump can make, at most about 12 studs up.
- `PathfindingModifier`: Roblox's own way to make a region cheaper, dearer or passable.

## Settings menu

`StarterGui.Settings` (`Enabled` off; `SettingsController` opens it). `Root.Sign.Board` has `Tabs` (a button per tab: Controls, Crosshair, Screen, Players, Sound), `Plate` with a page per tab (`ControlsPage`...; the rows are in a UIListLayout) and the buttons `Close`, `Reset`, `Codes`. The open tab looks like `Codes`, the others like `Reset`. A row is named after its setting in `Config/Settings`, and what is in it says what it does: a slider has `Track` (`Fill`, `Knob`), `Hit` (what the mouse grabs) and `Value`; a switch has `Switch` (`UIGradient`, `Knob`); a choice has `Pick1`, `Pick2`... (with a `Label` it is a button that turns green, without one a colour that gets a ring; the colours must match `Config/Settings`); `RollKey` has the button `Key`. A new setting needs a row, a default in `Config/Settings` and something that follows it. `CrosshairPage.Preview` shows the crosshair big, on `Middle`.
`Board.Window` is the picture of a match that shows what you change (`Ui/SettingsWindow`): `Edge` and `View`, with attributes `Tall` and `Wide` (their sizes; `Wide` on the Screen tab). `View` has `Scene`, `Enemy` and `Mate` (pictures, attributes `Left` and `Right` for the camera side; the outlines are white and get their colour there; `PictureWidth` is how wide Roblox keeps them, 1024), `EnemyName`, `MateName`, `Aim` and `Hud` (filled with copies of the Scoreboard, KillFeed, Medals, StreakPoster and Controls screens). How the pictures were made: `Assets/UI/Settings mockup 2/window/cut.py`.
Gunshots: `Assets.Effects.ShotSounds` plays in the SoundGroup `Gunshots`, which `SoundController` makes inside `SoundService.Shots`. The top bar's Leave Match has its picture in `Hud.Templates.LeaveIcon`; the key on a top bar button is `Hud.Templates.KeyBadge`.

Sounds: `SoundService.Shots` is in the place; `Music` and `Effects` are made at run time.

## Touch controls

`StarterGui.TouchControls` (`Enabled` off; `TouchController` turns it on). `Pad` is laid exactly over Roblox's own jump button, whatever the screen, so the buttons `Shoot` and `Roll` are placed and sized in jump buttons. Each has a `Scale` (UIScale) and an `Icon` (CanvasGroup of frames, dimmed while not ready).
`Scoreboard.PlayersButton` has a place for the saloon, a match on a phone and a match on a tablet: `DesignPosition`, `MatchPosition`, `TabletPosition`. `StarterGui.ScreenOrientation` is LandscapeSensor.

Menus on phones (`PhoneLayoutController`: Loadout, Cases, LevelRewards, GunMastery, Trade, Party, Settings): attributes `PhonePosition` and `PhoneSize` (UDim2) replace an object's own on a low screen. `Topbar` says what it does when it lies under Roblox's buttons: `Move`, `Shrink` or `Hide`. `Loadout.Templates.Card` also has `PhoneColumns` and `PhoneHeight`.

## Lighting

`Config/Looks` changes `Lighting` and its children `Atmosphere`, `Bloom`, `ColorCorrection` and `SunRays` by name; keep those names. A map needs its `Bounds` part (centre and size of the map) for its look to come on.

## Red Cloud (Studio)
The all black gun and its elimination, both called `RedCloud`. Players see "Jonah's Red Cloud" (the attribute `DisplayName`).
- `Assets.Revolvers.RedCloud`, `Assets.Effects.Skins.RedCloud`, `Assets.Effects.SkinFx.RedCloud`, `Assets.Effects.DeathEffects.RedCloud`; `SkinFx.RedClouds` draws the bending clouds and the ribbons for both.
- Not for sale: `OnlyFor` on the gun and the elimination, as with `Rift`.
- Rarity `Secret`, above Mythic: only its owners and the game's owner have it (saved as owned, or named in `OnlyFor`) and only they see it (`LoadoutService.owns`). Its filter in the Loadout (`Filters.Secret`) only shows to someone who owns one, and other people's profiles leave such guns out. Every filter button has the attribute `Home` (start and width); `Squeeze` on `Filters` makes room for the seventh.
- The elimination sets `NoGlow` on the body: `DeathController` then leaves out the red light of dead bodies, which would shine through the clouds.

## Portal gun (Studio)
A gun that isn't a revolver and its elimination, both rarity `Secret` and not for sale (sold as the Portal Pack until 2026-12-30; whoever bought it keeps both). Both are called `Portal`; the names players see are attributes.
- `Assets.Revolvers.Portal`, `Assets.Effects.Skins.Portal`, `Assets.Effects.SkinFx.Portal`, `Assets.Effects.DeathEffects.Portal`, `Assets.Effects.DeathProps.Portal`.
- The old shop cards and tab are in `ServerStorage.OldShop.Portal` (not used).
- A gun in no case and no level that isn't `Secret` is free for everyone.
