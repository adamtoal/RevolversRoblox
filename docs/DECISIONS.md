# Decisions and milestones

Newest first within each section. Values marked "tunable" live in `src/shared/Config/`.

## Milestone status
- **0 - Project foundation:** built, waiting for Studio test and approval (2026-12-21).
- 1 - Core combat prototype: not started.

## Decided
- 2026-12-21: The game is an original revolver arena shooter. Maps, models, art and name are original
  designs, not copies of another game.
- 2026-12-21: vrzxc owns all code in `src/`; adamtoal owns models, animations and maps and writes no code.
- 2026-12-21: Asset names are in `docs/ASSETS.md`; changing one needs both developers.
- 2026-12-21: Systems are one ModuleScript each in `Server/Services` or `Client/Controllers`, started
  by the `Main` scripts. All tunables in `Shared/Config`. All remotes declared in `Shared/Remotes`.
- 2026-12-21: Animations play in place; code moves the character. The server never waits on animations.

## Open (decide before the milestone that needs it)
- Before Milestone 1: use Roblox's Server Authority mode and the Character Controller Library?
  Both are Roblox's current recommendation and would change how movement, abilities and anti-cheat work.
- Before Milestone 1: one animation graph (driven by parameters) instead of separate clips? Roblox now
  recommends graphs; it changes what adamtoal builds.
- Before adamtoal lays out maps: double jump height and roll distance (placeholders in Config/Movement).
- Shared ability cooldown: 2.5-3 s in the brief vs a faster roll. Test both.
- FFA score cap, tie rules, minimum players.
- Who builds the UI.
- Milestone 3: lobby and matches on one server, or separate places.
