# Prepared overworld artwork validation

The focused API suite uses the actual `src/sprites.lua` resolver, actual source
catalogs, supplied PNG dimensions, and the actual Gen1Recomp GameVersion,
Runtime and Hooks modules. Recorded graphics calls check full standing-frame
and Crystal split-OAM bounds for G9, EE and Companion Chansey, including each
direction, native scale and anchors. The public entry point is loaded while
unrelated movement/music controllers are isolated with fixtures.

The suite covers all eleven supported games under Lua 5.1, Lua 5.3 and
LuaJIT 2.1. It verifies cached preparation, zero warm file reads/image loads/quad
creation, independent resident and follower style settings, art access with the
simulation disabled, direct and event-driven style changes, loader rollback,
replaced hook buses, public disposal, invalid requests and missing-art fallback.
The original public status, clearAll and disposal entry points remain covered.
Resident-source override checks cover Companion-to-EE Chansey, all four complete
facing/OAM slices, coexisting default/overridden resident caches, unchanged
ordinary wild/follower selectors, ignored invalid override values, and raw
selection invalidation even when both requests resolve to EE.

```powershell
python tools/test_overworld_sprites.py --engine PATH/TO/ENGINE --lupa-path PATH/TO/LUPA --report provider-unit-report.json
```

This suite records graphics calls and reads actual PNG dimensions; it does not
claim a complete interactive playthrough or GPU pixel comparison. TileShift's
separate integration checks exercise the prepared provider with actual native
clinic scenes and nurse-facing/OAM behavior. Existing artwork and unrelated
runtime modules are byte-identical to release 3.4.7.
