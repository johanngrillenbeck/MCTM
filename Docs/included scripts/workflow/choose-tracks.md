---
title: Choose Tracks
layout: default
nav_order: 1
parent: Workflow Scripts
---

# Choose Tracks

Choose your instruments in a more comfortable way compared to the track manager.
Buses are listed in an always-visible side menu; instruments within the selected bus (or All Buses) are grouped by Library Prefix.
Use the search bar to filter the instrument list instantly.
Select the instruments and `apply selection`.

Apply Selection also reconciles the corresponding VE Pro channels:

- checked groups are enabled,
- unchecked groups are disabled,
- already-correct channels are left alone.

The VE Pro work happens after the REAPER undo block and UI freeze, so track changes remain undoable and are not mixed with external state.
