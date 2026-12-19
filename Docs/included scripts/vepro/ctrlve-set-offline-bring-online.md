---
title: CTRLVE set offline / bring online
layout: default
nav_order: 1
parent: VE Pro Scripts
---

# CTRLVE set offline / bring online

Vienna Ensemble Pro looks for its preserved instances only when the plugin starts up. If you start VEpro after REAPER, or open a template before the VEpro server is running, every `CTRLVE` track stays disconnected and you would normally have to connect each instance by hand.

These two actions give the plugins a fresh start without restarting anything:

- `CTRLVE set offline` takes the `Vienna Ensemble Pro` plugin on every `CTRLVE` track offline.
- `CTRLVE bring online` brings all of them back online.

Offline is not the same as bypass: REAPER fully unloads the plugin, and bringing it back online makes it search for its preserved instance again, just like a normal startup. So when the instances are disconnected, run `CTRLVE set offline` and then `CTRLVE bring online` once; they reconnect by themselves. No track selection is needed; both actions always scan every `CTRLVE` track in the project.

This is also useful for templates that are pre-wired for VEpro but not always needed. Keep the `CTRLVE` plugins offline and the project opens without trying to connect to VEpro at all. When you do need the external instruments, run `CTRLVE bring online` and everything hooks up again.

For day-to-day work, `Choose Tracks`, the `D` prefix toggle, and `Sync vepro online` manage this automatically per active `M` track: only the `CTRLVE` instances that are in use stay online.
