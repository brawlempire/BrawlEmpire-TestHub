# Blox Fruits Expansion — Maintenance Roadmap

**Status:** Planned / maintenance backlog  
**Working base:** `test/bf-module-migration`  
**Tracking branch:** `maintenance/bf-expansion-roadmap`  
**Implementation policy:** one feature group at a time, TEST only, with source audit and runtime verification before marking complete.

This document is the source of truth for the planned Blox Fruits expansion. It records the full requested scope so work can continue incrementally without losing tasks. It does **not** imply that planned controls already work.

## Status legend

- [x] Existing — already present in the audited BF module; preserve and reuse.
- [ ] Pending — requested but not yet implemented or not yet verified.
- [~] Audit — investigate game support, existing implementation, and safe integration before deciding whether to implement.
- [!] Blocked — do not expose a live control until the required game API, data source, or backend contract is verified.

## Existing functionality to preserve

- [x] BF Home — basic player snapshot (level, sea, fruit, race, Beli, fragments).
- [x] Farming — Auto Farm Level/Beli, Auto Quest, travel speed presets.
- [x] Fast Attack and Bring Mob — existing farm integration; retain working behavior and lifecycle cleanup.
- [x] Quest Planner — level/sea-based quest recommendations.
- [x] Inventory — inventory and mastery visibility/reference.
- [x] Build Planner — stat distribution reference.
- [x] Progression — player progression summary.
- [x] Visuals / ESP — Players, Fruits, Chests, Berries, Flowers, Islands and Mobs.
- [x] ESP settings — max distance, show distance, outline through walls.
- [x] System / movement — Walk Speed, Fly, NoClip, Low Graphics, Full Bright, Remove Fog and FPS Cap.
- [x] Settings — module configuration and mastery display.

Existing features must be integrated into the expanded navigation rather than recreated. A feature is only marked existing if its current implementation is preserved and its behavior remains verified.

---

## 1. Home / Dashboard

- [ ] Upgrade the current basic Home into a complete dashboard.
- [ ] Player profile card: level, sea, race, fruit, Beli, fragments and relevant progression.
- [ ] System overview using real values only (no fabricated ping, FPS, region or status).
- [ ] Pinned / quick-access panel for selected features.
- [ ] Active Features tracker showing currently enabled automations and their actual states.
- [ ] Quick navigation to frequently used sections.
- [ ] Keep layout compact, responsive and mobile-first.

## 2. Farm

### Farm / Shop navigation
- [ ] Add clean Farm and Shop subtabs without duplicating the existing Farming controls.
- [ ] Christmas / Santa event farm — audit current event availability and controllers first.

### Main farming
- [x] Preserve existing Auto Farm Level/Beli, Auto Quest, Fast Attack and Bring Mob.
- [ ] Materials farming with material selection and verified drop routes.
- [ ] Mob farming with target selection and verified spawn/quest routing.
- [ ] Boss farming with boss selection, spawn/respawn handling and quest integration.
- [ ] Tyrant farming — identify the exact in-game target/mechanic before implementation.
- [ ] Chest farming with chest discovery and route handling.
- [ ] Farm settings: target distance, movement/flight options, safety/cleanup and relevant farm behavior.
- [ ] Farm status surfaced in the Active Features tracker.

## 3. Sub-Farm

- [ ] Quest automation expansion beyond the existing Auto Quest and Quest Planner.
- [ ] Item farming and collection routes.
- [ ] Mastery farming (reuse existing inventory/mastery data).
- [ ] Fighting Style progression and mastery routes.
- [ ] Misc Farm tasks.
- [ ] Other Farm utilities requested by the user.
- [ ] Audit overlaps with Farm before adding any duplicate toggle.

## 4. Sea Events, Leviathan & Fishing

- [ ] Mirage Island detection / route / interaction audit.
- [ ] Kitsune Island and event automation audit.
- [ ] Leviathan discovery, party/ship requirements and encounter flow audit.
- [ ] Sea Event farming and boat/navigation integration.
- [ ] Chef Cook / Sea-related farming tasks.
- [ ] Fishing system and catch workflow.
- [ ] FishSlap integration.
- [ ] Event controls remain hidden or marked unavailable until the live game controllers are confirmed.

## 5. Player

- [ ] Player information and relevant character controls.
- [x] Preserve existing ESP categories and ESP settings.
- [ ] Expand ESP only for verified entity types and avoid duplicate render loops.
- [~] PvP feature audit, including Aim Lock / Aimbot requests; verify current module scope and game behavior before any implementation.
- [ ] Server information from real Roblox/session data.
- [ ] Player-related settings and cleanup.

## 6. Dragon Update / Prehistoric / Dojo

- [ ] Berry collection and berry-related progression.
- [ ] Belt unlock progression and requirements.
- [ ] Prehistoric event detection and event workflow.
- [ ] Prehistoric event subareas / objectives.
- [ ] Draco Race progression and unlock requirements.
- [ ] Verify each controller, remote and prerequisite in the live game before adding controls.

## 7. Dungeon & Fruits

- [ ] Raid automation and raid selection.
- [ ] Lair / Dungeon discovery and progression.
- [ ] Fruit discovery, collection and storage workflows.
- [ ] Fruit-related inventory integration.
- [ ] Do not add fruit consumption, spending or irreversible actions without a separate explicit confirmation flow.

## 8. Trials V4

- [ ] Race V4 progression overview.
- [ ] Trial availability / requirements detection.
- [ ] Trial-specific navigation and teleports.
- [ ] Trial miscellaneous utilities.
- [ ] Verify party, moon, gear and other live prerequisites before implementing automation.

## 9. Travel / Server Hop

- [ ] World / Sea travel.
- [ ] Island and NPC teleport directory.
- [ ] Server travel and standard server hop.
- [ ] Filtered server hop (criteria must use real server metadata).
- [ ] AFK server hop / reconnect workflow.
- [ ] Premium API server browser through the authorized Brawl Empire backend.
- [ ] Share existing teleport and server-session utilities; avoid duplicate implementations.
- [!] Premium API browser requires a verified backend contract and Premium entitlement check.

## 10. Shop & Crafting

- [ ] Selection Shop and item selection UI.
- [ ] Fruit Dealer status / stock view.
- [ ] Race progression and fragments-related shop routes.
- [ ] Crafting recipes, materials and crafting availability.
- [ ] Display costs and prerequisites before any purchase/craft action.
- [ ] Keep irreversible or currency-spending actions behind explicit user interaction.

## 11. Misc

- [ ] Team switch.
- [ ] Menu openers / utility shortcuts.
- [ ] Performance and display options.
- [x] Preserve existing Low Graphics, Full Bright, Remove Fog and FPS Cap controls.
- [ ] Redeem Codes — verify code sources and redemption response handling.
- [ ] Fog / FPS / fast flags / console utilities; reuse existing settings and only expose supported executor/game APIs.
- [ ] Separate BF-specific Misc from global Hub configuration.

## 12. Webhook

- [ ] General webhook configuration.
- [ ] Discord bot integration, if supported by the chosen delivery contract.
- [ ] World event notifications.
- [ ] Fruit event notifications.
- [ ] Farm progress / completion logs.
- [ ] Ping / mention configuration.
- [ ] Store webhook URLs and IDs securely; never print secrets in logs, UI diagnostics or public issue comments.
- [!] Do not enable webhook delivery until payload format, user consent, storage and secret handling are verified.

---

## Delivery order

Work through these groups sequentially. Each group gets its own focused implementation and validation before the next group begins.

1. [ ] Phase 1 — Home Dashboard and Active Features tracker.
2. [ ] Phase 2 — Farm expansion (materials, mobs, bosses, Tyrant, chests and settings).
3. [ ] Phase 3 — Sub-Farm.
4. [ ] Phase 4 — Player, ESP expansion and Server Info.
5. [ ] Phase 5 — Sea Events, Leviathan and Fishing.
6. [ ] Phase 6 — Dragon Update, Prehistoric and Dojo.
7. [ ] Phase 7 — Dungeon, Raids and Fruits.
8. [ ] Phase 8 — Trials V4.
9. [ ] Phase 9 — Travel and Server Hop.
10. [ ] Phase 10 — Shop and Crafting.
11. [ ] Phase 11 — Misc.
12. [ ] Phase 12 — Webhook.

## Definition of done for each feature

- [ ] Audit current BF source and shared Hub systems before editing.
- [ ] Confirm the actual game controller/data/remote and prerequisites; do not invent APIs.
- [ ] Reuse existing systems where possible; avoid duplicate tabs, loops, connections and state.
- [ ] Add real UI behavior only; no placeholder toggles presented as working.
- [ ] Add English-first labels and concise, clean mobile layout.
- [ ] Ensure toggles stop cleanly and disconnect all event connections on disable/unload.
- [ ] Run relevant static tests, type/build checks and generated-artifact verification.
- [ ] Test in Delta / live game and verify actual in-game result before marking [x].
- [ ] Update this roadmap and the matching tracker issue.
- [ ] Keep all work on TEST. Never merge to main, Release or deploy production without separate explicit authorization.

## Current next task

**Phase 1 — Home Dashboard and Active Features tracker** is the next task. No implementation of the pending feature groups has been performed by creating this roadmap.
