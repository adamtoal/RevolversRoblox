# Codes

Settings > Codes. Each code works once per player, unless it says `Unlimited`; capitals and spaces don't matter. Code: `CodeService`, `SettingsController`; screen: `StarterGui.Settings.Root.Sign.Codes` (Studio only).

**Never write a real code in this repo: it is public.** The codes are in the live configs of the game (Creator Dashboard > the game > Configs),
one JSON value with the key `Codes`. A published change reaches running servers within about 5 minutes, without publishing the place.

```json
{
  "EXAMPLE1": { "Stars": 500, "Cases": { "Outlaw": 1 } },
  "EXAMPLE2": { "Outfits": ["Bandit"], "Ends": "2027-01-31" }
}
```

| Field | Gives |
|---|---|
| `Stars`, `XP` | a whole number |
| `Cases` | how many of each, by id (`Config/Cases`) |
| `Guns`, `Outfits`, `Deaths` | names as in `Assets.Revolvers`, `Assets.Outfits`, `Assets.Effects.DeathEffects` |
| `Ends` | gives nothing: the last day the code works (UTC). Without it the code always works |
| `Only` | gives nothing: a list of user IDs, like `[123, 456]`. To everyone else the code doesn't exist |
| `Unlimited` | gives nothing: `true` lets the same player use the code again and again |

A code with a mistake gives nothing, isn't used up, and is named with the mistake in the server Output when a server starts.
Take a code away by removing it. Don't use an old name again: whoever used it can't use the new one.
Test in Studio (server, playtest): `game:GetService("ConfigService"):SetTestingValue("Codes", { TEST = { Stars = 5 } })`.
