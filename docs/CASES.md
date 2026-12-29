# Cases

Owned by adamtoal, server code included. Milestones 1 to 5 (backend, roulette, the 3D case,
reward reveal, final testing) passed solo on 2026-12-23; a real controller, a real phone and the synced version are still to be checked. Milestone 6, the cases menu (built 2026-12-24), waits for the user's test. Everyone can open cases they own.

## Where things are
| What | File |
|---|---|
| Cases, skins, odds, Stars for extra copies | `src/shared/Config/Cases.luau` |
| Exact chance of every skin (server picks with it, client shows it) | `src/shared/CaseOdds.luau` |
| Daily punch card, buying with Stars, opening, ownership, duplicates, saving | `src/server/Services/CaseService.luau` |
| The menu: list of cases, what's inside, how many to open | `src/client/Ui/CaseMenu.luau` |
| Several at once: the reels side by side | `src/client/Ui/CaseReels.luau` |
| A skin's card: name, picture, rarity colours | `src/client/Ui/CaseCards.luau` |
| Opening and closing, wheel, result screen, input, previews for the admin menu | `src/client/Controllers/CaseController.luau` |
| The openings, grouped by rarity | `src/client/Ui/CaseOpenings.luau` |
| The case itself: lid, clasps, effects, the screen inside it | `src/client/Ui/CaseBox.luau` |
| The case models | `ReplicatedStorage.Assets.Cases` (Studio only) |
| 3D stage: real gun, real shot, target, rays, coins | `src/client/Ui/CaseStage.luau` |
| Every sound but the gunshots | `src/client/Ui/CaseSounds.luau` |
| The look of the screen | `StarterGui.Cases` (Studio only) |

To add a case, add an entry to `Config/Cases`; `Model` names its look. Models made so far: Outlaw, HighRoller, Hellfire, Frostbite, Mirage, Mythic
(names, odds and prices are stand-ins, but for Mythic). A new model also needs its colours in `LIGHT` and its effects in `dress`, both in `CaseBox`, and the attributes `Icon`, `CardLight` and `CardDark` on it for the menu. A skin's rarity is the `Rarity` attribute on its model.

## How an opening works
1. The client sends `OpenCase(caseId, method, requestId, count?)`: method `Owned`, requestId new for every request,
   count 1, 3 or 5.
2. The server takes the cases, picks the skins and writes it all into the player's data in one step, saves, then answers
   `CaseOpened(requestId, openings?, problem?)`, openings being a list. The animation only shows this answer.
3. The same requestId always gives the same result back, never a second reward (the last 20 are remembered).

`CaseState(cases, skins)` tells a player how many of each case they own and which skins they won: on join and after every change.

Problems: `NoCase` (not enough of that case), `Busy`, `NotLoaded` (the player's data isn't saving, so a reward would be lost), `NotSaved` (recorded; ask again with the
same requestId). Requests that come too fast or are malformed get no answer.

- `Owned`: uses up cases the player has. What the menu does. Can give a skin the player owns; `opening.duplicate` says so and `opening.copies` how many they have now.

Extra copies are kept (since 2026-12-29): `data.spares[skin]` = copies besides the first. `SellGun(skin)` in the Loadout sells one for Stars (`CaseOdds.sellPrice`), never the last one. Only guns from cases have copies.

Saved in the player's record: `data.cases[caseId]` = how many, `data.owned.Revolvers[skin] = true` and `data.openings`. A skin that is in a case can only be equipped once
won (`LoadoutService.owns`; the menus read `Shared/Owned`).

## Getting cases
- `PunchCard()`: today's punch (UTC day) on the daily punch card, paid at once: Stars, or cases of `Progress.PunchCase` (`Progress.PunchCard`).
- `BuyCase(caseId)`: one case for its price in Stars. Refused without an answer when the player has too few; the menu says how many are missing.
- Robux (`BuyItem(id)`, `ShopService`): gives the case itself, like the other ways, so it opens the same. Bundles give several.
- Stars come from `ProgressService` (kills, matches, wins and quests; amounts in `Config/Progress`) and from selling extra copies.
- Since 2026-12-28 Stars are also sold for Robux (user), which makes a case for Stars a paid random item too (rules below). Where those are restricted (`PaidRandom` false), Stars aren't sold,
  and whoever ever bought some (`data.paidStars`) gets no case for Stars. Stars that were earned still buy cases there.

## The menu
The Cases button under Loadout, or K. One case plays the whole opening; ×3 and ×5 play quick reels side by side, with Skip and
"Open again". The count buttons show from two cases up. The Robux button buys one case; it is hidden for players whose country restricts paid random items.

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

## Admin menu (the game's owner only, `Shared/Admin`)
The `Admin` button in the top bar, or P (the mouse is locked in first person). `Give cases & Stars`: 5 of every case and 5,000 Stars. `Reset my progress` (press twice): forgets cases, skins and deaths won or
bought, level, Stars, quests and the punch card. `Rare`, `Epic`, `Legendary`: that tier's openings in turn; `Case models`: the next case; nothing is won or saved.
The owner can also equip every gun; that is not saved as owned, so a case still counts a new skin as new.

## Decided 2026-12-24 (user)
The menu stays as it is: cases are owned and can pile up, and both buy buttons stay. Each case has one price, Robux or the in-game currency.
What goes in each case: `Skins` in `Config/Cases`, approved by adamtoal 2026-12-25. Each Mythic is in one case only: Hellmouth in Hellfire, High Noon in Mirage, the twenty wraps in Mythic.

## 20 guns in every case (user, 2026-12-29)
The goal: 20 guns in each case, all fitting its theme, each gun in one case only. Frostbite is first and full: 3 Legendary, 8 Epic, 9 Rare; Overcharge and Singularity taken out, odds Rare 55, Epic 30, Legendary 15 (as High Roller, which costs the same).
Hellfire is complete with 20: 1 Mythic, 4 Legendary, 7 Epic, 8 Rare, odds unchanged; Overcharge, Singularity, High Roller and Twister taken out (they stay in their other cases).
Outlaw, High Roller and Mirage are complete too: every case has 20 guns and no gun is in two cases.

## The Mythic case (user, 2026-12-28)
Only the twenty wraps (Koi, Porcelain, Morpho and Cathedral last, 2026-12-29), each 1 in 20; 499 Robux or 25,000 Stars; an extra copy sells for 2,000 Stars (`Duplicate` in `Config/Cases`, instead of `DuplicateStars`).
First in the case list and the wide card on top of the shop's Cases, the only card with both prices (`Buy` and `BuyStars`). Also the first Featured slide (`Hero.Slide1`; the shop makes a slide for every dot in `Hero.Dots`).
Model: parts named `..._NeonPrism...` have a SurfaceAppearance `Wrap` that `CaseBox` makes glow, `Shard1` to `Shard10` float and burst, `Emblem...` must stay DoubleSided.
Made by `Assets/cases_design2.py` (`Mythic`), backdrop by `Assets/shop_mythic_land.py`.
A gun that is in no case is free for everyone: add new guns to a case before publishing.

## Still undecided
Prices, what is in each case, final odds, Stars for extra copies, the cases' names.

## Before real purchases (Roblox rules, checked 2026-12-25)
Built: chances before every Robux purchase, the PolicyService check, saved receipts, the developer products (ids in `Product` in `Config/Cases` and
`Config/Shop`; on sale at the placeholder prices, own icons since 2026-12-28; a price change must be made both there and on Roblox). Roblox's purchase window opens for the
right product and price; in Studio it is a free test purchase, but pressing Buy in it hasn't been tested. Left: that, the maturity questionnaire, one real purchase.
- Show every outcome's exact % before buying, for the skins that player can still win. Counts for Stars too, now that they can be bought.
- `PolicyService:GetPolicyInfoForPlayerAsync`: no paid random items when `ArePaidRandomItemsRestricted`; no trading them unless `IsPaidItemTradingAllowed`.
- Declare paid random items in the maturity questionnaire.
- Rules: https://create.roblox.com/docs/production/monetization/paid-random-items
