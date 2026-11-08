# Prepared overworld artwork API, version 1

WildFollowers 3.4.8 exposes `mod.exports.overworldSprites`. Other mods can borrow
the selected normal-color artwork for stationary residents without creating a
wild encounter, party follower, movement controller, or collision object.

Find WildFollowers through Gen1Recomp's `mod.find('wildfollowers')` interface
after the mods have loaded. The handle can be absent. Check the API version and
use your own fallback when the API or requested artwork is unavailable.

```lua
local peer = mod.find('wildfollowers')
local api = peer and peer.exports.overworldSprites
local art = api and api.version == 1
  and api.prepare(113, {role='resident'}) or nil
```

`prepare(national, options)` accepts integer National numbers 1 through 1025.
The only supported role is `resident`; omitting it also selects that role.
Residents use **Wild sprites**, independently of **Follower sprites** and the
simulation's Enabled, Followers, and Visible wilds settings. The canonical
resolver supplies its existing G9, EE, or Companion artwork and normal fallback
rules. No Pokemon identity, party data, saved option, or gameplay state changes.

A consumer may request a different source for one resident when a particular
selected style does not fit its location. For example, TileShift's clinic
Chansey uses the compact EE counterpart only when Companion is selected:

```lua
local art = api.prepare(113, {
  role='resident', sourceOverrides={companion='ee'}
})
```

Override keys and values are `g9`, `ee` or `companion`. An invalid override value
is ignored; a non-table `sourceOverrides` option is rejected. The descriptor's
`selectedSource` records the selected Wild sprites style before this policy,
while `source` records the requested source after the policy. The resolved
`path` still follows the canonical source's missing-art fallback rules. Default
residents and overridden residents have independent cache entries and can
coexist. Other Pokemon, followers and saved sprite settings remain unchanged.

The returned read-only descriptor contains:

| Field | Meaning |
| --- | --- |
| `image` | Borrowed canonical image, with nearest filtering |
| `width`, `height` | Native frame dimensions in source-image pixels |
| `scale` | Canonical WildFollowers scale; retain this value |
| `anchorX`, `anchorY` | Native source-image anchor |
| `footY` | Native feet offset: 12 for GB hosts, 16 for GBA hosts |
| `quads[facing]` | Cached complete standing frame for down, left, right, or up |
| `oamQuads.top[facing]`, `oamQuads.bottom[facing]` | Prepared Crystal OAM slices; a zero-height slice is absent |
| `oamOffsetY.top`, `oamOffsetY.bottom` | Slice draw offset in source-image pixels |
| `oamHeight.top`, `oamHeight.bottom` | Slice height in source-image pixels |
| `splitY` | Native image-space boundary between the two OAM slices |
| `trueColor` | Always true: these sheets contain RGB artwork |
| `national`, `role`, `selectedSource`, `source`, `path`, `version` | Identity, selected/requested styles, resolved source path, and API version |
| `isValid()` | Cheap runtime-lifecycle and selected-art check |

Both dot and colon calls work for `prepare` and `isValid`. Repeated preparation
of the same species, selected style and requested source returns the same
descriptor. Image resolution
and all quad creation happen during preparation, including the Crystal slices.
Do not release or mutate the borrowed image or full quads: active followers and
wild Pokemon share them.

For actor position `(px,py)`, screen offset `(ox,oy)` and draw scale `s`, the
complete frame origin is:

```lua
local size = art.scale * s
local x = ox + (px + 8) * s - art.anchorX * size
local y = oy + (py + art.footY) * s - art.anchorY * size
```

Draw `art.quads[facing]` at `(x,y)` with scale `size`. For a native Crystal OAM
row, select `art.oamQuads[row][facing]` and add
`art.oamOffsetY[row] * size` to `y`. Draw nothing when that slice is absent.
This keeps the complete silhouette and the same feet used by WildFollowers.

Consumers must preserve graphics state, draw with a white tint, and clear an
indexed GB palette shader while drawing these RGB textures. When using the
engine's palette postprocessing, mark the exact drawn rectangle with
`src.render.PaletteFX.markTrueColor(x,y,width,height)`; use the selected slice's
height for split draws. A SpriteRenderer-compatible wrapper should also expose
the `trueColor` marker. WildFollowers does not install another renderer for a
consumer's resident.

Prewarm after map entry and after the selected Wild sprites option changes.
The `mod.options_changed` event for `wildfollowers` invalidates the old lease
when `wild_sprites` changes, even if an override happens to select the same
artwork under the new setting. Resolve after that event's dispatch, or order the
consumer after WildFollowers through an optional dependency. The runtime's
owner-hook removal, a replaced hook bus, a changed cartridge, or WildFollowers'
public `dispose` also invalidates old leases. A launcher choice awaiting reload
has the same pending behavior as existing WildFollowers actors.

Call `art.isValid()` immediately before drawing; it performs no file reads,
asset resolution, quad creation, or mod-handle allocation. If it returns false,
use an already prepared fallback and schedule preparation outside drawing.
Reacquire the public handle after a mod reload. The provider's `dispose` is
reserved for its owner; consumers must not dispose the shared API.
