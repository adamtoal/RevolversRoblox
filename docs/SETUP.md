# Setup

## First time
1. Install [Rokit](https://github.com/rojo-rbx/rokit), then in this folder run `rokit install`.
   `rojo --version` should print 7.8.1.
2. Install the Rojo plugin in Studio (Plugins tab, or `rojo plugin install`).
3. Open Revolvers (place 135538148047894) in Studio through Team Create.
4. Game Settings > Other: Collaborative Editing for scripts stays **off**.

## Every session
1. `git pull`
2. `rojo serve`
3. Studio > Rojo plugin > Connect (localhost, port 34872).
4. Before accepting, check the listed changes are only inside `ReplicatedStorage.Shared`,
   `ServerScriptService.Server`, `StarterPlayer.StarterPlayerScripts.Client` and `ReplicatedFirst.First`. Anything else: Cancel.
5. When done: commit and push, then stop `rojo serve` (Ctrl+C).

## Who works where
- Code (vrzxc): `src/` only, through Rojo and Git. Never edit those scripts in Studio.
- Art (adamtoal): models, maps and animations in Studio only, under the names in `docs/ASSETS.md`.
  Never put anything inside the four Rojo folders above; a sync would delete it.

## Until vrzxc can push
vrzxc commits locally and runs `git bundle create revolvers.bundle --all`, then sends the file to adamtoal,
who runs:
```
git pull path/to/revolvers.bundle main
git push
```

## Two-player test
Studio > Test tab > Clients and Servers: set 2 players, Start. Check Output on the server and both clients.
