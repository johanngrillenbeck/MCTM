---
title: Sync vepro online
layout: default
nav_order: 2
parent: VE Pro Scripts
---

# Sync vepro online

Reconciles the online/offline state of the `Vienna Ensemble Pro` plugin on every `CTRLVE` track against the active `M` tracks in the project. No track selection is required.

- An `M` track is active when it does not have the `D` prefix.
- The `CTRLVE` instance an `M` track needs is found from the `M` track's sends to its `CTRLVE` track.
- If at least one active `M` track sends to a `CTRLVE` track, that track's plugin is brought online.
- If no active `M` track sends to a `CTRLVE` track, that track's plugin is taken offline.
- Plugins already in the desired state are left alone.

Offline unloads the plugin completely and drops the instance to 0% CPU. Bringing it online makes VE Pro search for its preserved instance again and reconnect. This uses REAPER's FX offline/online state only and does not call the VE Pro API or CLI.

`Choose Tracks` and the `D` prefix toggle perform the same reconciliation automatically after their changes. Use this action as a standalone sync after routing edits, project reloads, or startup.
