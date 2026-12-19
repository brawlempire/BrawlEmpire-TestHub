# Core audit — Premium to Free transition

Branch: `test/rcu-module-sync`
Source correction: `testhub.lua` commit `9bd64cc4541906928a212c6c505fa94590ba9580`.
Current branch head when this document was updated: see Git history.

## Finding: Free fallback was not resolved after Premium deactivation

**Verified by source inspection; correction applied and runtime-tested by the user.**

In the previous flow, `deactivate(code)` changed `Auth.tier` to `free` and unloaded active Premium modules without asking the Core resolver to choose a compatible Free module.

## Correction applied

After unloading active Premium modules, `deactivate(code)` now calls:

```lua
pcall(Core.Modules.resolve) -- al volver a Free, activa el primer modulo compatible y autorizado
```

The call is protected so a resolver failure does not interrupt the remaining Key System state/notification handling.

The change is one inserted line in `testhub.lua`. The Premium protocol, UI, provider implementation, module definitions, and RCU files were not changed by this correction.

## Verification

- [x] Exact insertion context matched once before editing.
- [x] Updated `testhub.lua` blob verified in GitHub: `db43dca1ede0919bde5e96c73c0d1be9e594fe08`.
- [x] Exactly one occurrence of the new resolver call verified.
- [x] Reversing the one-line insertion reproduces the pre-change file content.
- [x] `main` remains unchanged; its `testhub.lua` blob is `cd853482d1adf801f05aae363967b6264c4d6615`.
- [x] User tested the Hub in Delta after the correction, reported no console errors, and confirmed everything worked.

## Remaining scope

The normal Premium-to-Free transition is considered validated. Do not reopen it without a concrete regression.

The separate deep audit found untested concurrency cases involving in-flight module loads, selection changes, unload/reload overlap, mutable registry definitions, and Universal Loader manifest validation. See `docs/CORE_DEEP_AUDIT.md` for evidence, certainty labels, and recommended regression tests.

## Repository constraints

- Only `test/rcu-module-sync` is used for test-branch work.
- No changes to `main`, `Modules/RCU.module.lua`, or `Modules/RCU.loader.lua`.
- No deployment, release, or merge was performed.
