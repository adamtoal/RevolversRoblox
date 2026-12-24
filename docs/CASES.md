# Cases

Owned by adamtoal, server code included. Milestones 1 to 5 (backend, roulette, the 3D case,
reward reveal, final testing) passed solo on 2026-12-23; a real controller, a real phone and the synced version are still to be checked. Developers only until real purchases are designed.

## Where things are
| What | File |
|---|---|
| Cases, skins, odds, Stars for duplicates | `src/shared/Config/Cases.luau` |
| Exact chance of every skin (server picks with it, client shows it) | `src/shared/CaseOdds.luau` |
| Opening, ownership, duplicates, saving | `src/server/Services/CaseService.luau` |
| Wheel, result screen, input, Studio test buttons | `src/client/Controllers/CaseController.luau` |
| The openings, grouped by rarity | `src/client/Ui/CaseOpenings.luau` |
| The case itself: lid, clasps, effects, the screen inside it | `src/client/Ui/CaseBox.luau` |
| The case models | `ReplicatedStorage.Assets.Cases` (Studio only) |
| 3D stage: real gun, real shot, target, rays, coins | `src/client/Ui/CaseStage.luau` |
| Every sound but the gunshots | `src/client/Ui/CaseSounds.luau` |
| The look of the screen | `StarterGui.Cases` (Studio only) |

To add a case, add an entry to `Config/Cases`; `Model` names its look. Models made so far: Outlaw, HighRoller, Hellfire, Frostbite, Mirage
(only Outlaw is a real case yet). A new model also needs its colours in `LIGHT` and its effects in `dress`, both in `CaseBox`. A skin's rarity is the `Rarity` attribute on its model.

## How an opening works
1. The client sends `OpenCase(caseId, method, requestId)`: method `Stars` or `Robux`, requestId new for every opening.
2. The server picks the skin and writes the reward and the opening into the player's data in one step, saves, then answers
   `CaseOpened(requestId, opening?, problem?)`. The animation only shows this answer.
3. The same requestId always gives the same result back, never a second reward (the last 20 are remembered).

Problems: `Busy`, `NotLoaded` (the player's data isn't saving, so a reward would be lost), `NotSaved` (recorded; ask again with the
same requestId), `OwnsEverything` (Robux method). Requests that come too fast or are malformed get no answer.

- `Stars`: can give a skin the player owns; `opening.duplicate` and `opening.stars` say so. Stars are not paid out yet.
- `Robux`: skins the player owns, and Classic, are taken out first and the others share their odds. No charge exists yet.

Saved in the player's record: `data.owned.Revolvers[skin] = true` and `data.openings`. The Loadout still allows every skin
(`LoadoutService.owns`).

## The case on screen
It drops in while the server answers, then the clasps flip, the front falls open and the camera pushes into the screen inside, where
the wheel spins. When the wheel stops the camera goes through the screen to the reward. A click, Space or A skips to the wheel.
The light is the case's colour, never the reward's. The lid stays shut until the reward is saved.

## Openings
A random one for the reward's rarity, never the same twice in a row. To add one, write a function in `CaseOpenings` and list it in `tiers`.
- Common, Rare: `strike`, `twirl`, `drop` (short)
- Epic: `sixShots`, `blackout`, `vortex`
- Legendary, Mythic: `highNoon`, `jackpot`, `dynamite` (longest)

Then the gun shoots a pop-up target three times with the skin's own shot and impact; the star button fires it again.

## Studio test buttons (bottom left)
`Open` is a real opening like a Stars case. `Rare`, `Epic`, `Legendary` show that tier's openings in turn and save nothing (the
second one is shown as a duplicate). `Cases` plays the next case model with a made-up reward and saves nothing. `Forget` forgets every skin won.

## Still undecided
Final odds, Stars for duplicates, the case's name, Common skins (none exist, so 67.5 / 25 / 7.5 now), and what a Robux case does when
everything is owned.

## Before real purchases (Roblox rules, checked 2026-12-23)
- Show every outcome's exact % before buying, for the skins that player can still win. Counts for Stars too if Stars can be bought with Robux.
- `PolicyService:GetPolicyInfoForPlayerAsync`: no paid random items when `ArePaidRandomItemsRestricted`; no trading them unless `IsPaidItemTradingAllowed`.
- Declare paid random items in the maturity questionnaire.
- Rules: https://create.roblox.com/docs/production/monetization/paid-random-items
