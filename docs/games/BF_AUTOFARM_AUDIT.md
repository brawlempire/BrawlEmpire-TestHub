# BF Auto Farm audit (TEST)

- `moveToward(..., preserveRig=true)` reported arrival at the climb waypoint (~85 studs above), so NPCs were marked visited without being approached.
- `lureSeen` was set on player arrival; NPC positions were never checked.
- `farmBringMob` / `farmFastAttack` have no UI control.
- Live probe (Ocean Prophet): after aggro, the NPC walked 47 studs and reached 8 studs from the player.
