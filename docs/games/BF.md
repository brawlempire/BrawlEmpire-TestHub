# Blox Fruits module — TEST

UniverseId: 994732206. Current ScriptNow observation: the user's active Third Sea place reported PlaceId 100117331123089. The module matches the universe, so it is not limited to that one sea.

## Read-only discovery

- Player data folder: `Players.LocalPlayer.Data`.
- Observed values: `Level`, `Beli`, `Fragments`, `Race`, `DevilFruit`, `SpawnPoint`, `SeaEventsCleared`.
- Stat folders: `Data.Stats.Melee`, `Defense`, `Sword`, `Gun`, `Demon Fruit`; each exposes a `Level` value.
- Combat tools are in the local Backpack and Character. Observed tool examples included Sanguine Art, Dark-Dark, Soul Cane, Acidum Rifle, Pilot Helmet, Agility and Summon Sea Beast.
- Quest catalog: `ReplicatedStorage.Quests`, a read-only ModuleScript organized by quest series with `LevelReq`, `Name`, `Task` and `Reward` entries.
- Moveset routing is handled by `ReplicatedStorage.MovesetClientRunner`; this module does not call its remotes or emulate combat inputs.

## Implemented module scope

- Player overview and refreshable read-only snapshot.
- Quest recommendation from the game's own quest catalog.
- Local inventory listing and mastery display.
- Stat allocation reference.
- Progression summary (spawn point, race, sea-event count and currencies).

## Explicit exclusions

No silent aim, aimbot, PvP target selection, automated attacks, autofarm combat loops, remote abuse, anti-cheat bypass or anti-cheat tampering. No spending, respec, purchases, trades, fruit eating, quest acceptance, teleporting, reward claims or other state-changing actions.

All changes remain on `test/bf-module-migration`. UBG is preserved. The previous RCU branch remains intact as a rollback/archive.
