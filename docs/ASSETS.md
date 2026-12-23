# Asset agreement (draft)

The names scripts and art both rely on. adamtoal builds these, vrzxc codes against them.
Draft until both agree. Change a name here first, then in the game.
In Studio so far: `Revolvers.Base`, both characters, the shot effects and the Outpost map. Uploaded: all seven animations below.

## Revolvers: `ReplicatedStorage.Assets.Revolvers.<SkinName>`
Each skin is a Model. The first one is `Base`.

- **Parts (MeshParts):** `Frame`, `Barrel`, `Cylinder`, `Cartridges`, `Crane`, `TriggerGuard`, `Trigger`,
  `Hammer`, `Sights`, `Grip`, `Trim`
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
`Singularity`, `Hellmouth`, `Overcharge`, `HighRoller`. Give one to a player exactly like `Base`: clone it from `Assets.Revolvers`.
- Their moving parts, firing reactions and tracers run by themselves (`Assets.Effects.SkinFx`), in third person and on the first-person `Viewmodel`.
  Code keeps calling `ShotEffects.play` as before; it picks the skin's shot.
- This relies on: the held gun being named `Revolver` in the character, the viewmodel being `CurrentCamera.Viewmodel` with a part named `Frame`,
  and the viewmodel being updated before `RenderPriority.Camera + 4`. Tell adamtoal before changing any of these.
- Some parts of these guns have `Transparency = 1` on purpose. Do not reset it.
- Reload animations fit themselves to `Config.Combat.FireCooldown`, so that module and name must stay where they are.
- Visual only: same muzzle, fire rate and hit checks as `Base`.

## Animations
R15, uploaded under adamtoal's account because it owns the game.
IDs will go in one shared config module that vrzxc sets up.

| Name | ID | Loops | Notes |
|---|---|---|---|
| `Hold` | `99063724363764` | yes | right arm only, priority Action |
| `Fire` | `108977478060232` | no | 0.5 s, priority Action2. Play with fade 0: `track:Play(0)`. Marker `Shot` on the first frame. After loading set `track.Priority = Enum.AnimationPriority.Action3`, so it shows during rolls |
| `DoubleJump` | `138793581152070` | no | 0.55 s, priority Action2. Leaves the right arm alone, so the gun keeps aiming |
| `RollForward` | `72958491244758` | no | 0.75 s, 14 studs, priority Action2 |
| `RollBackward` | `131215033140776` | no | 0.75 s, priority Action2. First person only, when rolling backward |
| `DodgeLeft` | `135403957001086` | no | side roll, 0.85 s, 14 studs, priority Action2 |
| `DodgeRight` | `96838673077147` | no | side roll, 0.85 s, 14 studs, priority Action2 |
| `Run` | Roblox default | yes | Both characters use Roblox's own run, already set in `Animate.run`, so code does not play it |

- Animations play in place. **Code moves the character**, so distance and cooldown stay tunable.
- Movement time in `Config/Movement` must match the animation length: `RollDuration = 0.75`, `DodgeDuration = 0.85` (side rolls). Distance now comes from `RollSpeed` (28 studs/s, playtest choice), so the roll is no longer exactly 14 studs.
- The server never waits on an animation or marker to decide anything.

## Characters: `ReplicatedStorage.Assets.Characters`
`Cowboy` and `Sheriff`, finished and in Studio. Standard R15 rigs with identical body sizes, so hitboxes match.
- **Using one:** clone it, name it after the player, set `player.Character`, then parent it to Workspace. Players' own avatars are not used.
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
- **Gun sounds** are built in: `ShotEffects.play` also plays one of three shot sounds at random (`Assets.Effects.ShotSounds`), so code must not add its own. All guns share them for now. Loudness is `VOLUME` in that module.

## Death animations: `ReplicatedStorage.Assets.Effects.DeathEffects`
Built by adamtoal in Studio; code only calls one function, on every client, when someone is eliminated:

`require(ReplicatedStorage.Assets.Effects.DeathEffects).play(victimCharacter, killerPosition, deathName)`

- `deathName`: the death the **killer** has equipped, which is the name of a module inside `DeathEffects`. `nil` = the default, `Dramatic`.
- Built so far: `Dramatic` (the default), `Blowback`, `Spinout`, `Timber`, `Undertaker` (premium: a coffin takes them). Players will equip and buy these later; more will be added as modules here.
- Once deaths can be equipped, the server sends the killer's death name along with `Eliminated`, so every player sees the same one.
- Nothing to upload or load: it hides the real character on that screen and animates a copy, so a respawn does not cut it short. Lasts 2-2.6 s.
- Needs the character cloned from `Assets.Characters` (attribute `Template`) and its gun named `Revolver`. Visual only, it decides nothing.

## Loadout menu: `StarterGui.Loadout`
Built by adamtoal: the look is in Studio, the code is `src/client/Controllers/LoadoutController`. Opens with L or the button on the left.
- Every model in `Assets.Revolvers` and `Assets.Characters`, and every module in `DeathEffects`, becomes a card by itself. Attributes on it:
  `DisplayName`, `Rarity` (Common, Rare, Epic, Legendary, Mythic), `Description`, `Order`, `Icon` (without one, the card shows the model).
- **Text attributes must be 50 characters or less.** Longer ones never reach the client while Server Authority is on.
- Rarities and the coin counter are placeholders. Equip only changes the menu until the server can store what a player owns and wears.
- The preview is client-only, on a stage at (0, 3000, 0). It uses `ShotEffects.play`, `DeathEffects.play` and `SkinFx`, never remotes.

## Maps: `ServerStorage.Maps.<MapName>`
Each map is a Model with:
- `Geometry`: everything visible or solid
- `Spawns`: invisible, non-colliding Parts facing the way the player should look.
  String attribute `Team` = `Cowboys`, `Sheriffs` or `Any`
- `Bounds`: one invisible Part around the playable area

First map: `Outpost`. For the first playtest it is still at `Workspace.Outpost` (same `Geometry`, `Spawns`, `Bounds` layout), centred on (0, 0, -1200).
It moves to `ServerStorage.Maps.Outpost` once map loading exists. Every indoor floor is 16 studs tall, which fits a normal 7.2 stud jump.

## Open questions
- Double jump height and roll distance. Map heights and gaps depend on these, so they are needed before the next map is laid out.
- Shared cooldown: the brief says 2.5-3 s. In gameplay footage the original's forward roll repeats every 1.2-1.5 s. Test both.
- ~~Who builds the UI.~~ Decided 2026-12-22: adamtoal, including the UI code.
