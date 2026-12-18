# Core audit — Premium to Free transition

Branch: `test/rcu-module-sync`
Audited source: `testhub.lua` at the Core Stability commit `c4f4390f4bb7ff031c0cddcfaa6898bd25898cf2`.
Follow-up artifact commit: `ee681d31508a231a7717da9df3a60a30e0465b1f`.

## Finding: Free fallback is not resolved after Premium deactivation

**VERIFIED — static control-flow finding.**

In the Key System's `deactivate(code)` function:

1. `Auth.tier` is changed to `free`.
2. Active Premium modules are unloaded.
3. The function does not call `Core.Modules.resolve()`.

The Core resolver already implements the desired policy: it rejects a selected module that is no longer authorized, searches the registry for the first module compatible with the real GameId/PlaceId and current tier, unloads other active modules, and loads the selected fallback. Therefore invoking it after Premium modules are unloaded restores a compatible Free module when one exists.

Impact: if a Premium module was active when a session expires or is revoked, a compatible Free module may remain registered but inactive until the user manually selects it or another resolver call occurs.

## Proposed minimal correction

Patch artifact: `Modules/patches/Core_premium_fallback.patch`.

It adds one protected call to `Core.Modules.resolve()` after Premium unload and before the expiration notification. It does not alter the Key System protocol, UI, module definitions, or RCU files.

**Not applied to `testhub.lua`.** This is a reviewable patch artifact only; the source remains unchanged pending explicit authorization to integrate it.

## Regression checks after integration

1. Free module A active; Premium module B selected and activated: B becomes active and A unloads.
2. Premium session expires: B unloads and A becomes active again.
3. Premium session is revoked: B unloads and A becomes active again.
4. No compatible Free module exists: B unloads and no incompatible module is activated.
5. Transient network failure during recheck: Premium remains active; no Free fallback occurs.

## Scope

- No changes to `main`.
- No changes to `Modules/RCU.module.lua` or `Modules/RCU.loader.lua`.
- No runtime test has been performed for this finding; it is verified by source inspection only.
