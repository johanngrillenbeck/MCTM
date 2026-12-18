---
title: Unfreeze tracks
layout: default
nav_order: 4
parent: Workflow Scripts
---

# Unfreeze tracks

Unfreeze selected external groups and native tracks.

- Selecting an `A` or `M` track unfreezes the group's frozen `A` return track(s), unmutes and unlocks the `M` items, hides the `A` track, and shows the `M` track in the TCP.
- Selecting an `N`, unprefixed, or `B`/`FX` track unfreezes it if it is currently frozen. Unfrozen native targets are skipped.
- `D` and `CTRL` tracks are skipped.

The previous `Unfreeze A and restore M` action remains available as an external-group-only compatibility wrapper. It uses the same D/CTRL and frozen-state skip rules as the unified action.

> **Debug output:** All four freeze/unfreeze actions have `DEBUG = false` at the top of the script. Set it to `true` for console diagnostics. Errors and the actionable warnings (`N` track without instrument, group without an `A` return) are always printed.
