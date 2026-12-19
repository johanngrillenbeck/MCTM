---
title: jg_MCTM_CTRLVE.lua
layout: default
nav_order: 3
parent: Helper Scripts
---

# `jg_MCTM_CTRLVE.lua`

Shared offline/online switch for the `Vienna Ensemble Pro` plugin on `CTRLVE` tracks. All operations use REAPER's FX offline/online state only and do not require the VE Pro API or CLI.

Key functions:

- `set_offline()` / `bring_online()` -> take the plugin offline or bring it back online on every `CTRLVE` track
- `sync_active({ action_name = ... })` -> bring `CTRLVE` plugins online when an active `M` track sends to that track, and take tracks offline when no active `M` track references them. Active means an `M` track without the `D` prefix. The `M` track's sends identify the needed `CTRLVE` track.
