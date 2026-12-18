---
title: Freeze tracks
layout: default
nav_order: 3
parent: Workflow Scripts
---

# Freeze tracks

Freeze selected external instrument groups and native tracks in one multichannel render pass.

- Selecting an `A` or `M` track freezes the group's `A` return track(s), mutes and locks the `M` items, hides the `M` track, and shows the `A` track in the TCP.
- Selecting an `N` track, an unprefixed track, or a `B`/`FX` track freezes it as a whole native track. `B`/`FX` tracks require one confirmation prompt first. An `N` track without an instrument is skipped with a console warning.
- `D` and `CTRL` tracks are skipped.
- Tracks that are already frozen are skipped.

The previous `Freeze M to A` action remains available as an external-group-only compatibility wrapper. It uses the same D/CTRL and frozen-state skip rules as the unified action.

## TODO: Optional "Keep FX online" smart freeze (not implemented)

The current unified freeze uses REAPER's native multichannel freeze (`40877`) for every target and renders the whole track, including its FX. The old Smart Freeze script additionally detected the last VST instrument in a native track's FX chain, moved all FX after that instrument to a temporary hidden track, froze the signal up to the instrument, and then restored those FX. That kept post-instrument processing such as EQ or reverb online and editable.

Future enhancement:

- Add a per-run confirmation: **"Keep FX online?" -> Yes / No**.
- **Yes:** before freezing, move post-instrument FX on native (`N`, no-prefix, confirmed `B`/`FX`) tracks to temporary tracks and restore them afterward. For external `A` returns, move the `A` track's entire FX chain aside before the `M` to `A` freeze and restore it afterward, so all FX on the `A` track stay online and editable. Then freeze all targets in one native multichannel pass.
- **No:** keep the current behavior and render the whole track, including FX.
- **Unfreeze:** verify the interaction with REAPER's saved frozen state. REAPER restores the track state captured at freeze time; if FX were moved aside and restored after freezing, that saved state may not include them. If necessary, move those FX aside again before unfreezing and restore them afterward.

This is intentionally deferred. The current implementation does not move FX or change render/tail settings.
