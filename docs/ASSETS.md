# Asset agreement (draft)

The names scripts and art both rely on. adamtoal builds these, vrzxc codes against them.
Draft until both agree. Change a name here first, then in the game.
In Studio so far: `Revolvers.Base`. Uploaded: all six animations below.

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

## Animations
R15, uploaded under adamtoal's account because it owns the game.
IDs will go in one shared config module that vrzxc sets up.

| Name | ID | Loops | Notes |
|---|---|---|---|
| `Hold` | `99063724363764` | yes | right arm only, priority Action |
| `Fire` | `108977478060232` | no | 0.5 s, priority Action2. Play with fade 0: `track:Play(0)`. Marker `Shot` on the first frame. After loading set `track.Priority = Enum.AnimationPriority.Action3`, so it shows during rolls |
| `DoubleJump` | `138793581152070` | no | 0.55 s, priority Action2. Leaves the right arm alone, so the gun keeps aiming |
| `RollForward` | `72958491244758` | no | 0.75 s, 14 studs, priority Action2 |
| `DodgeLeft` | `135403957001086` | no | side roll, 0.85 s, 14 studs, priority Action2 |
| `DodgeRight` | `96838673077147` | no | side roll, 0.85 s, 14 studs, priority Action2 |

- Animations play in place. **Code moves the character**, so distance and cooldown stay tunable.
- Movement time in `Config/Movement` must match the animation length. For the dodges: `DodgeDistance = 14`, `DodgeDuration = 0.85`.
- The server never waits on an animation or marker to decide anything.

## Characters: `ReplicatedStorage.Assets.Characters`
`Cowboy` and `Sheriff`. Standard R15 rigs with identical body sizes, so hitboxes match.

## Maps: `ServerStorage.Maps.<MapName>`
Each map is a Model with:
- `Geometry`: everything visible or solid
- `Spawns`: invisible, non-colliding Parts facing the way the player should look.
  String attribute `Team` = `Cowboys`, `Sheriffs` or `Any`
- `Bounds`: one invisible Part around the playable area

First map: `Town`.

## Open questions
- Double jump height and roll distance. Map heights and gaps depend on these, so they are needed before Town is laid out.
- Shared cooldown: the brief says 2.5-3 s. In gameplay footage the original's forward roll repeats every 1.2-1.5 s. Test both.
- Who builds the UI.
