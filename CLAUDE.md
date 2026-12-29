# Revolvers

Roblox game, place 135538148047894. Two developers (adamtoal, vrzxc) edit it through Team Create,
each running their own Rojo server and Claude Code on their own PC.

## Where things live
- **Code: Git, under `src/`.** Rojo syncs it into Studio:
  - `src/shared` -> `ReplicatedStorage.Shared`
  - `src/server` -> `ServerScriptService.Server`
  - `src/client` -> `StarterPlayer.StarterPlayerScripts.Client`
  - `src/first` -> `ReplicatedFirst.First` (only the loading screen: it runs before the rest of the game is there)
- **Map, models, terrain, lighting, hand-built UI: Studio only** (Team Create). Not in Git.
- Never edit Rojo-managed scripts in Studio or through MCP; the next sync overwrites them.
- Never add Workspace, Lighting or other service properties to `default.project.json`; Rojo would
  push them over the live map.
- Collaborative Editing for scripts stays off in Game Settings.

## Workflow
Both Rojo servers push into one place, and the last sync wins with no warning.
1. `git pull` before `rojo serve`. First time only: `rokit install`.
2. Before accepting a sync in the Rojo plugin, check it only touches the four folders above.
3. Commit and push when done.
4. Split work by folder/system. Don't both edit the same files.

## Code conventions
- `--!strict` in every Luau file.
- Server-authoritative gameplay: validate every RemoteEvent/RemoteFunction argument on the server.
- Shared code goes in ModuleScripts in `src/shared`. No `_G`.
- Match code loops over `Shared/Participants` (players and bots), never `Players`; anything that saves or pays loops over `Players`.
- Entry points: `src/server/Main.server.luau` and `src/client/Main.client.luau`. They start every
  ModuleScript in `src/server/Services` and `src/client/Controllers` (calling `start()` if present).
  New systems go there, one module each; don't add more top-level scripts.
- Every tunable number lives in `src/shared/Config/` (Combat, Movement, Match, Animations).
  No magic numbers in systems.
- Every RemoteEvent is declared in `src/shared/Remotes.luau` (`Remotes.get(name)`).

## Docs
- `docs/ASSETS.md`: asset names code relies on.
- `docs/SETUP.md`: first-time setup and daily routine.
- `docs/DECISIONS.md`: decisions, open questions and milestone status. Update it when a decision is
  made or a milestone finishes.

## Ownership
Since 2026-12-24 adamtoal owns everything: all code, models, maps and UI. vrzxc stepped back and rarely contributes, but
still has access: pull before syncing or pushing, and vrzxc must pull before running Rojo, or an old copy overwrites the place.
