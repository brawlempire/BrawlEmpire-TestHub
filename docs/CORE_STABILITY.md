# Core Stability Patch — test branch

Branch: `test/rcu-module-sync`
Base: `f34a5a51375b94a25bb0394f5dc9153e104ce50b`
Applied commit: `c4f4390f4bb7ff031c0cddcfaa6898bd25898cf2`
Target: `testhub.lua`, Core block (`<CORE:BEGIN>` to `<CORE:END>`).
Patch artifact: `Modules/patches/Core_stability.patch`.

## Changes applied

- Adds a per-module loading guard and checks `Core.closed` before returning an already-active module.
- Runs `OnUnload` when `OnLoad` or `Tabs.Build` fails, then runs registered cleanups and destroys partial UI.
- Keeps the active module when selecting a compatible Premium-locked module.
- Boot resolution chooses only modules matching real GameId/PlaceId and current authorization.
- `describe()` returns copies of GameIds/PlaceIds.
- Listener notification iterates a snapshot, safe when subscriptions change during callbacks.
- Api metadata, when supplied, must be a positive integer no newer than Core.API.
- Shutdown unload iterates a snapshot of module order.

## Validation

- **Applied:** verified in GitHub on `test/rcu-module-sync`; `testhub.lua` blob at the applied commit was `0cc13b403c7da4544bea949248f30dff017fd06b`.
- **Runtime:** user tested the integrated Hub in Roblox/Delta and confirmed it works.
- The 12 regression scenarios below are the detailed test matrix; individual per-case logs/results were not stored in the repository.

## Regression matrix

1. Free module active; select matching Premium while tier is free: returns false/locked and Free remains active.
2. Premium authorized; select matching Premium: previous module unloads and Premium becomes active.
3. Boot with selected Premium while tier is free and another matching Free module: resolver chooses Free.
4. OnLoad throws after registering cleanup and OnUnload: both cleanup paths run; state becomes error; no module tabs remain.
5. Concurrent/reentrant load for same id: second call returns already-loading; only one instance is created.
6. Mutating describe().GameIds/PlaceIds does not change registry arrays or compatibility.
7. Listener removes itself/another listener during notification: remaining listeners are called at most once; removed listeners are not called later.
8. Api 0, negative, fractional, string, or newer than Core.API is rejected; Api=1 is accepted.
9. Core close unloads all active modules.
10. Load after Core.closed returns false, including for a previously active module.
11. Close the Core while OnLoad is yielding: the finishing load must run OnUnload/cleanup and must not become active.
12. Unregister a module while OnLoad is yielding: the finishing load must clean up and must not resurrect the unregistered entry.

## Follow-up audit

A separate source-inspection finding is documented in `docs/CORE_AUDIT_NEXT.md`: after Premium deactivation, the Key System unloads Premium modules but does not call `Core.Modules.resolve()` to restore a compatible Free module. A minimal patch artifact exists at `Modules/patches/Core_premium_fallback.patch`; it is **not applied** pending authorization.

## Scope

No edits to `main`, `Modules/RCU.module.lua`, or `Modules/RCU.loader.lua`. Linkvertise remains deferred.
