# Core audit — Premium to Free transition

Branch: `test/rcu-module-sync`
Audited source before correction: `testhub.lua` at Core Stability commit `c4f4390f4bb7ff031c0cddcfaa6898bd25898cf2`.
Correction applied: `testhub.lua` commit `9bd64cc4541906928a212c6c505fa94590ba9580`.

## Finding: Free fallback was not resolved after Premium deactivation

**Verified by source inspection; correction now applied.**

In the Key System's `deactivate(code)` function, the previous flow changed `Auth.tier` to `free` and unloaded active Premium modules without asking the Core resolver to choose a compatible Free module.

The Core resolver already enforces compatibility against the real GameId/PlaceId and current tier. It rejects a selected module that is no longer authorized and searches for the first compatible, authorized module.

## Correction applied

After unloading active Premium modules, `deactivate(code)` now calls:

```lua
pcall(Core.Modules.resolve) -- al volver a Free, activa el primer modulo compatible y autorizado
```

This is deliberately protected with `pcall` so a resolver failure does not interrupt the remaining Key System state/notification handling.

The change is one inserted line in `testhub.lua`. The existing Premium protocol, UI, provider implementation, module definitions, and RCU files were not changed.

## Verification status

- [x] Exact insertion context matched once before editing.
- [x] Updated `testhub.lua` blob verified in GitHub: `db43dca1ede0919bde5e96c73c0d1be9e594fe08`.
- [x] Exactly one occurrence of the new resolver call verified.
- [x] Reversing the one-line insertion reproduces the pre-change file content.
- [x] `main` remains unchanged; its `testhub.lua` blob is `cd853482d1adf801f05aae363967b6264c4d6615`.
- [ ] Runtime regression test in Delta is pending.

## Required runtime regression

1. Activate a Premium session and select a Premium module.
2. Confirm a compatible Free module is available in that experience.
3. Allow the Premium session to expire or revoke it from the authorized backend/admin flow.
4. Confirm the Premium module unloads and the compatible Free module becomes active.
5. Repeat with no compatible Free module: no incompatible module should load.
6. Simulate a transient recheck/network failure: Premium should remain active and no fallback should occur.

## Scope

- Only `test/rcu-module-sync` was changed.
- No changes to `main`.
- No changes to `Modules/RCU.module.lua` or `Modules/RCU.loader.lua`.
- No deployment or release was performed.
