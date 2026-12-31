# Blox Fruits module — TEST

UniverseId: 994732206. Current ScriptNow observation: the user's active Third Sea place reported PlaceId 100117331123089. The module matches the universe, so it is not limited to that one sea.

## Live discovery

- Player data folder: `Players.LocalPlayer.Data`.
- Observed values: `Level`, `Beli`, `Fragments`, `Race`, `DevilFruit`, `SpawnPoint`, `SeaEventsCleared`.
- Stat folders: `Data.Stats.Melee`, `Defense`, `Sword`, `Gun`, `Demon Fruit`; each exposes a `Level` value.
- Combat tools are in the local Backpack and Character. Observed tool examples included Sanguine Art, Dark-Dark, Soul Cane, Acidum Rifle, Pilot Helmet, Agility and Summon Sea Beast.
- Quest catalog: `ReplicatedStorage.Quests`, a read-only ModuleScript organized by quest series with `LevelReq`, `Name`, `Task` and `Reward` entries.
- Moveset routing is handled by `ReplicatedStorage.MovesetClientRunner`; this module does not call its remotes or emulate combat inputs.

## Implemented module scope

- Player overview and refreshable player snapshot.
- Quest recommendation from the game's own quest catalog (planner only; no quest acceptance yet).
- Farming route inspector: reads `GuideModule:GetNearestNPC`, the best available Guide level, standard quest targets and live NPC counts; includes a Melee/Sword/Blox Fruit/Gun preference selector. This is route reconnaissance only, not combat automation.
- Local inventory listing and mastery display.
- Stat allocation reference and progression summary.
- ESP for Players, Fruits, Chests, Berries, Flowers, Islands and Mobs, with max distance, distance labels and through-wall outlines. Berries/Flowers depend on collectible instances being present in the current region.
- Local Walk Speed, Fly, NoClip, Low Graphics, Full Bright, Remove Fog and FPS Cap controls, with cleanup/restoration when the module unloads.

## Pending implementation

- Farm: quest acceptance, Auto Farm Level/Nearest/selected mob, boss selection and farming, mastery modes, chest collection and stop conditions. The new route inspector is read-only; it does not teleport, move NPCs, expand hitboxes or generate attacks. The standard quest catalog ends at level requirement 2700 (Grand Devotee), so level 2875/secret progression needs a separate live Guide/NPC discovery path.
- Events: Christmas gift routes, gift box breaking/delivery, stockings, Candy Corn, Santa/Gacha and raid-chip flows.
- Local settings still needing exact controller mapping: camera shake, damage numbers, ally effects, attack effects, reduced motion and black screen.
- ESP collectible folders for berries/flowers must be confirmed when those collectibles are actually spawned in the current region.

## Explicit exclusions

No silent aim, aimbot, PvP target selection or anti-cheat bypass/tampering. Do not assume undocumented remote arguments. No purchases, trades, fruit eating, reward claims or other irreversible actions without a separate explicit test approval.

All changes remain on `test/bf-module-migration`. UBG is preserved. The previous RCU branch remains intact as a rollback/archive.


## Sea detection and repeatable quest rewards
- The active Sea is read from the live `Workspace:GetAttribute("MAP")` value (verified in-game as `Sea3`); it is never inferred from player level.
- The module matches the Blox Fruits universe `GameId` so it can load in Sea 1, Sea 2 and Sea 3. A Sea-specific PlaceId pin was removed to avoid excluding other seas.
- Home, Quest Planner and Farming show the detected Sea and refresh when `MAP` changes.
- Quest Planner filters quest series by their level band and the detected Sea, so an over-levelled player in Sea 1/2 is not routed to Sea 3 quests.
- At level 2800, ordinary NPC quest grinding stops granting normal EXP; repeatable quests can still be used for their Beli rewards. Secret levels from 2800 to 3000 are obtained through First Sea Island Secrets (40 total, +5 each), not standard NPC EXP quests.
- Farming route display is read-only at this stage; full quest acceptance/combat automation remains pending.
