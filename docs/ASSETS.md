# Asset agreement (draft)

The names scripts and art both rely on. adamtoal builds these, vrzxc codes against them.
Draft until both agree. Change a name here first, then in the game.
None of these assets are in Studio yet.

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
- A skin may recolour, retexture or replace parts and add effects. It must keep `Frame`, `Grip` and `Muzzle`,
  with `Grip` and `Muzzle` in the same place as on `Base`, so every skin plays the same.

## Animations
R15, uploaded under adamtoal's account because it owns the game.
IDs will go in one shared config module that vrzxc sets up.

| Name | Loops | Notes |
|---|---|---|
| `Hold` | yes | upper body only |
| `Fire` | no | marker `Shot` when the gun fires |
| `DoubleJump` | no | |
| `RollForward` | no | the original's roll lasts about 0.75 s |
| `DodgeLeft`, `DodgeRight` | no | |

- Animations play in place. **Code moves the character**, so distance and cooldown stay tunable.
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
