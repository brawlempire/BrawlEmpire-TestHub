# Hub V2 native migration — implementation record

## Scope and protected files
All implementation changes are confined to `test/rcu-module-sync`. The following were not changed:
- `main` or `Release`
- `testhub.lua` (legacy hub backup)
- `Modules/Universal.loader.lua`
- `Modules/RCU.loader.lua`
- `Modules/UntitledBoxing.loader.lua`
- The original RCU and UBG module source files
- Worker/Cloudflare production or TEST configuration

The native artifact and builder are additive. The legacy files remain available for rollback and comparison.

## Changes made
### 1. `HubV2.native.lua`
Created a standalone generated entrypoint. It contains:
- The complete pinned hub body with the existing 19 anchored Hub V2 edits.
- Native UI integration: `Modules/UI/Shell.lua`, `Polish.lua`, and `Panels.lua` are embedded and installed through the Hub V2 bridge.
- RCU source embedded from the pinned base module, with the complete overlay folded into the source at build time.
- UBG source embedded from its pinned module commit.
- A native module registration stage that replaces the old runtime Universal loader download.

### 2. RCU overlay folded into the artifact
Sources:
- Base module commit: `cc6f27b82f7b88d17f5df6df777ff9ac6ee3726b`
- Overlay loader commit: `b95d9af1490ffe5acf23bc21374b277c11288ced`

The build applies the exact `MapNav.activate` replacement and **all 13** exact-string edits from the pinned RCU overlay. Each anchor must occur exactly once. The generator aborts on a missing, duplicated, or unexpected anchor. No RCU gameplay logic was rewritten by hand.

### 3. UBG embedded
Source commit: `de8500f6f80d3ad43a63a0ddbcc181ac89785ebf`. The module source is embedded without rewriting its registration or feature logic.

### 4. Registration and boot ordering
- RCU is considered compatible when GameId is `7178032757` or PlaceId is `74260430392611`.
- UBG is considered compatible when GameId is `4730278139` or PlaceId is `13621938427`.
- Each matching module is compiled and executed in an isolated `pcall`.
- Registration is verified against the expected `Core.Modules.registry` ID.
- The `modulesReady` gate remains. `Core.Modules.boot()` is called only after the embedded registration task finishes.
- This preserves the original Universal loader's OR matching policy and the original delayed boot behavior.

### 5. Reproducible builder
Updated `tools/build_hubv2.py` to pin all source commits, read the original RCU overlay definitions, apply exact Hub and RCU edits at build time, embed the module source using collision-safe Lua long brackets, and generate `HubV2.native.lua`.

Run from the repository root:
```sh
python -m pip install lupa==2.4
python tools/build_hubv2.py
```

The generated file is an artifact; edit the builder and source files rather than hand-editing the artifact.

## Static verification performed
- Confirmed all 19 Hub V2 edit anchors were unique when generating the artifact.
- Confirmed the RCU overlay contains and applies 13 edits, with unique anchors.
- Confirmed the legacy Universal loader block was replaced by embedded registration.
- Confirmed the artifact contains no references to `testhub.lua`, `Universal.loader.lua`, `RCU.loader.lua`, or `UntitledBoxing.loader.lua`.
- Confirmed one `modulesReady` gate and one `Core.Modules.boot()` call in the generated artifact.
- Confirmed the generated artifact embeds the pinned RCU and UBG source bodies.
- Kept original hub, loaders, and module files intact.

## Validation status — TEST only; do not treat as production-ready
- The generated artifact was compiled successfully with the official Luau CLI 0.751 in GitHub Actions run 51151722728. This checks Luau syntax and compiler-enforced local/upvalue limits.
- The same CI run passed builder generation and static artifact guards.
- It has **not** been executed in Roblox/Delta.
- No claim is made that runtime behavior, UI rendering, module initialization, Key System denial presentation, or the RCU native teleport overlay has passed a live test.
- The final loadstring still requires the user's Delta test in the RCU experience; UBG module runtime behavior also remains unverified.
- Do not deploy this artifact to production or replace any production loader as part of this TEST task.

## Rollback
Use the existing `HubV2.lua` loader or the untouched `testhub.lua` backup. The old loaders and original modules are also preserved. No production switch is part of this migration.


## Implementation references
- Native artifact initially added in commit `d2be17a95ff7c7a54e1ad63272388ffbdfd9bcbc`; its comment-only cleanup followed in `716aa57dff112519e5c5bd1d244f77bd27c70d7f`.
- Builder integration and corrections are in `4ec50e95fb67caf676aa111e3cd1c48815d05efc`, `9aa4d8240e87baebd89635c65a2a4dd45f2104d1`, and `11fe4b5f147fc7c5ccaf6923867c811dba56ca38`.
- This document is maintained on `test/rcu-module-sync`; it does not authorize a production switch.

## Selector refinements — 2026-12-22

The native builder patches the existing selector implementation rather than creating a parallel selector:

- Compact 68 px rows with a 44 px game thumbnail, title, version/plan, numeric presence count, and compatibility badge.
- `OTHER GAME` / `OTRO JUEGO` is shown for metadata-only entries outside their supported GameId/PlaceId. The existing centered `LOAD` button remains disabled for incompatible entries.
- Presence count lookup uses `games[moduleId][gameId]` first, then `counts[moduleId]`; a numeric or per-game map value is accepted. Missing, malformed, or unavailable counts render as `0`, never an Offline/unavailable message.
- The existing five-second selector refresh remains; the request-side cooldown means an actual successful request may be less frequent.
- The existing ring transition is skipped when `Settings.Animations == false`.
- The loading caption and selector actions use English/Spanish localization keys.

### Presence backend contract / limitation

The client expects the configured backend to expose `GET /presence/counts` with a JSON object shaped like:

```json
{
  "counts": {
    "rebirth-champions-ultimate": 12,
    "untitled-boxing-game": 4
  },
  "games": {
    "rebirth-champions-ultimate": {
      "7178032757": 12
    },
    "untitled-boxing-game": {
      "4730278139": 4
    }
  }
}
```

The per-module `counts[moduleId]` value is the fallback; `games[moduleId][gameId]` is the more specific value. Missing values are displayed as zero.

**Backend verification status:** the inspected `brawlempire/brawl-empire-api` branches `main`, `test/deploy-isolated-worker`, `test/lootlabs-anti-bypass`, and `security/hardening-test` do not currently declare `/presence/counts`. No Worker or D1 changes were made for this UI task. Until a presence route is implemented and deployed to the TEST Worker, the numeric client counter will correctly fall back to `0`; it is not evidence of a live population count.

### Blocked access presentation

The native Key System maps explicit server denial statuses `revoked`, `mismatch`, `blocked`, `hwid_invalid`, and `hwid_mismatch` to the red **Access blocked / Acceso bloqueado** state, retaining a reason-specific localized detail. It does not bypass or weaken server validation. The existing close control remains available. The currently inspected API client payload does not send an HWID, and the inspected API branches do not implement HWID validation; HWID-specific text is forward-compatible only and must not be represented as an active server feature until the Worker implements that contract.

### Validation status

GitHub Actions regenerates `HubV2.native.lua`; no Termux command is required from the user. The latest CI run validates generation, static artifact guards, and Luau 0.751 compilation (including compiler-enforced local/upvalue limits). It does not validate Roblox runtime behavior or Delta compatibility. The final loadstring still requires the user's Delta test before this revision can be called runtime-verified.
