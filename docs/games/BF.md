# Blox Fruits module — TEST

UniverseId: 994732206. Current ScriptNow observation: the user's active Third Sea place reported PlaceId 100117331123089. The module matches the universe, so it is not limited to that one sea.

## Live discovery

- Player data folder: `Players.LocalPlayer.Data`.
- Observed values: `Level`, `Beli`, `Fragments`, `Race`, `DevilFruit`, `SpawnPoint`, `SeaEventsCleared`.
- Stat folders: `Data.Stats.Melee`, `Defense`, `Sword`, `Gun`, `Demon Fruit`; each exposes a `Level` value.
- Combat tools are in the local Backpack and Character. Observed tool examples included Sanguine Art, Dark-Dark, Soul Cane, Acidum Rifle, Pilot Helmet, Agility and Summon Sea Beast.
- Quest catalog: `ReplicatedStorage.Quests`, a read-only ModuleScript organized by quest series with `LevelReq`, `Name`, `Task` and `Reward` entries.
- Standard PvE attacks route through `ReplicatedStorage.Controllers.CombatController:Attack`; this module does not forge `RegisterHit` payloads or call hit-registration remotes directly.

## Implemented module scope

- Player overview and refreshable player snapshot.
- Quest recommendation from the game's own quest catalog, filtered by the detected Sea.
- Auto Farm Level / Beli: finishes an already-active quest rather than discarding its progress, then chooses the best eligible repeatable quest in the current Sea. It accepts through the observed `OnTalkToNPC` → `CommF_:InvokeServer("StartQuest", series, index)` client flow.
- Beli Priority mode ranks eligible repeatable quests by Beli per required NPC. At level 2800+, normal EXP is capped but the loop continues completing repeatable quests for Beli.
- Farm routing uses `GuideModule.Data.NPCList` level entries and their live NPC positions; it does not infer the Sea from player level. It moves to the quest giver, then to live quest targets or their real `Workspace._WorldOrigin.EnemySpawns` positions and waits for respawns.
- Weapon selector supports Melee, Sword, Blox Fruit and Gun. Melee/Sword/Fruit use the game's `CombatController:Attack(tool)` path; Gun uses normal executor click input. The actual game hit validation remains in place.
- Attack Range is approach distance only; it does not expand hitboxes. The movement controller uses local BodyVelocity/BodyGyro and stops on unload or when the farm is stopped.
- Local inventory listing and mastery display.
- Stat allocation reference and progression summary.
- ESP for Players, Fruits, Chests, Berries, Flowers, Islands and Mobs, with max distance, distance labels and through-wall outlines. Berries/Flowers depend on collectible instances being present in the current region.
- Local Walk Speed, Fly, NoClip, Low Graphics, Full Bright, Remove Fog and FPS Cap controls, with cleanup/restoration when the module unloads.

## Pending implementation

- Farm extensions: Auto Farm Nearest/selected mob, boss selection and farming, mastery modes, chest collection, Stop When Rare Item and additional stop conditions.
- Combat expansion: normal M1 only for the selected weapon is implemented. Fruit skill rotations, gun aim assistance, grouped mob pulling, hitbox expansion and forced impacts are not implemented.
- Events: gift box breaking/delivery, stockings, Candy Corn, Santa/Gacha and raid-chip flows remain pending. Christmas Auto Deliver Gifts now has an isolated TEST integration for chimney entry, Ring, scene/objective tracking, objective-matched prompts and breakable props, enemy combat, low-health retreat and candy-confirmed ExitZone exit. Scene-specific Delta validation is still required; it does not claim every one of the 41 house scripts is proven.
- Local settings still needing exact controller mapping: camera shake, damage numbers, ally effects, attack effects, reduced motion and black screen.
- ESP collectible folders for berries/flowers must be confirmed when those collectibles are actually spawned in the current region.

## Explicit exclusions

No silent aim, aimbot, PvP target selection or anti-cheat bypass/tampering. Do not assume undocumented remote arguments. No purchases, trades, fruit eating, reward claims or other irreversible actions without a separate explicit test approval.

All changes remain isolated on `test/bf-auto-deliver-gifts` targeting `test/bf-module-migration`; no merge or deployment was performed. UBG is preserved. The previous RCU branch remains intact as a rollback/archive.


## Sea detection and repeatable quest rewards
- The active Sea is read from the live `Workspace:GetAttribute("MAP")` value (verified in-game as `Sea3`); it is never inferred from player level.
- The module matches the Blox Fruits universe `GameId` so it can load in Sea 1, Sea 2 and Sea 3. A Sea-specific PlaceId pin was removed to avoid excluding other seas.
- Home, Quest Planner and Farming show the detected Sea and refresh when `MAP` changes.
- Quest Planner filters quest series by their level band and the detected Sea, so an over-levelled player in Sea 1/2 is not routed to Sea 3 quests.
- At level 2800, ordinary NPC quest grinding stops granting normal EXP; repeatable quests can still be used for their Beli rewards. Secret levels from 2800 to 3000 are obtained through First Sea Island Secrets (40 total, +5 each), not standard NPC EXP quests.
- Live TEST observation at level 2875 / Sea 3: Guide NPC data includes the 2700 quest route at Submerged Quest Giver 3. The catalog maps it to `SubmergedQuest3`, quest index 2, Grand Devotee ×8, reward 15,700 Beli. This confirms the intended post-EXP-cap Beli loop can use normal repeatable NPC quests.


## Auto Farm implementation notes
- An already-active quest is completed before selecting another; no automatic abandon is issued, so current mission progress is preserved.
- The active quest comes from `GuideModule.GuideData.Data.QuestData`, including `Info.Task` and `Progress`. Progress labels reflect server-updated quest state; Beli earned is measured from the player's `Data.Beli` value at the moment the toggle is enabled.
- Quest giver mapping matches each catalog `LevelReq` to `GuideModule.Data.NPCList[*].Levels`. The guide NPC metadata includes its `NPCName` and position.
- Quest acceptance follows the same client flow observed in the live game: `OnTalkToNPC:FireServer(npcModel)` followed by `CommF_:InvokeServer("StartQuest", series, index)`, only when the local character is within interaction distance.
- Combat is restricted to `Workspace.Enemies` models that match the active quest's task names. The module uses the native CombatController for Melee/Sword/Fruit and standard click input for Gun; no manual `RegisterAttack` or `RegisterHit` calls are authored.
- If no matching enemy is alive, the loop moves to a matching spawn part in `Workspace._WorldOrigin.EnemySpawns` and waits for respawn. It does not pull/group mobs or alter enemy hitboxes.
- Local movement uses BodyVelocity/BodyGyro at the configured travel speed. It pauses if the separate manual System Fly is already active; there is no noclip toggle or server validation bypass inside the farm controller.
- Live TEST data for the current Sea 3 session confirmed Grand Devotee (LevelReq 2700), `SubmergedQuest3` index 2, reward 15,700 Beli for 8 NPCs. At level 2800+ the farm continues for Beli even though ordinary EXP no longer advances.
- This is TEST code only. It has not been deployed or verified in a full Delta farming run yet.


### Auto Farm travel correction (TEST)
- Auto Farm now temporarily sets the local character's `BasePart.CanCollide` to false while traveling, allowing it to pass through map structures. The original per-part collision values are saved and restored on arrival, stop, character respawn, error/idle state, or module unload.
- Long-distance travel first climbs vertically, then crosses toward the destination at a cruise height of 85 studs above the destination's Y coordinate. It descends only near the destination, reducing time spent touching the sea.
- This is local character movement, not server-side invulnerability. Water damage can still occur if the destination itself is in water or if the game applies a server-side sea damage check independent of collision.
- Delta runtime verification is still required for the route height and collision restoration in each Sea.


## Christmas Auto Deliver Gifts (TEST integration, 2027-01-02)
- Added a dedicated Auto Deliver Gifts toggle and delivery-count slider inside the Blox Fruits Farm tab. The ScriptNow menu is not embedded.
- Reads the live Christmas client module `Players.LocalPlayer.PlayerScripts.ChristmasLocal.ChimneyTravel` and uses its `COMMANDS` table; the `ChristmasEvent` remote and RoomRing/RoomHouse/RoomScene command names were confirmed in the live client source. It captures the full RoomHouse scene/action payload and RoomScene Objective text dynamically, so scene names such as `Snowmen` are not restricted to a hard-coded list.
- Chimney selection uses the `ChristmasChimneyMouth` tag and `Open=true`; entry, Ring, room dialogue, enabled gift prompts, enemy presence and `ExitZone` follow the live client flow. Prompt selection scores against the active objective, and break/destroy objectives can select a matching nearby prop.
- Chimney enemy combat uses the same Fast Attack sender as Auto Farm (`RE/RegisterAttack` + `SendHitsToServer`) with the same 60-stud Head validation, and falls back to `CombatController:Attack(tool)` at close range. This is not a physical hitbox expansion.
- The movement routine is isolated and guarded against Auto Farm, Auto Boss, Chest Farm and manual Fly. Those toggles reject starting while gift delivery owns movement. Stop disconnects the room listener and restores the character's original collision values.
- User-reported source-script test: one full delivery in Zioles house version 2. This is not a Delta validation of the Hub integration.
- UNTESTED: each distinct scene variant in Delta, multi-choice dialogue, Give Gift prompt activation, enemy damage confirmation, RichMan vase destruction/unlocking the host prompt, North Pole travel, Stop mid-run and low-health retreat below 30%. The live client exposes many HouseFx scene handlers (including RichMan and Snowmen); the automation now captures their dynamic scene names/objectives and has a RichMan/Ming-vase handler plus a generic objective resolver, but that does not replace per-scene Delta validation. Unknown or unresolved objectives must never be counted as completed.
- Known failure to preserve: an earlier Inspector attempt entered the house but Give Gift remained disabled. Do not treat a prompt activation as a successful delivery unless the game confirms exit/next delivery.
