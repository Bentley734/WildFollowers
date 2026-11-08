## 3.4.8

- Expose a versioned prepared-art API for other mods' stationary Pokemon.
- Reuse the selected Wild sprites source, native anchors and complete standing
  frames, with prebuilt Crystal OAM slices and cached image ownership.
- Revoke stale artwork leases on selection changes, runtime unloading or
  disposal. Existing follower/wild behavior and every supplied image are retained.
- Allow a consumer to override one resident's source for a selected style,
  without changing ordinary wild Pokemon, followers or saved preferences.

## 3.4.7

- Remove the upper Gen1Recomp launcher-version bound while retaining the 0.3.54 minimum and existing preferences.

## 3.4.5

- Automatically use the game music when the PC audio helper is missing, stopped, stale or unavailable.
- Analyze the game BGM buffers at playback position; all music effects and sensitivity settings remain available.
- Return to PC audio when the helper recovers. Pausing the helper explicitly still pauses the visualizer.
- Ignore sound effects and muted or paused game music; release audio hooks when the mod is disposed.
