---
title: Toggle D Prefix and Visibility for track pair
layout: default
nav_order: 2
parent: Workflow Scripts
---

# Toggle D Prefix and Visibility for track pair

Best used as a shortcut in your main toolbar to deactivate a track group.
You only have to select one track of the group, it will toggle activation and visibility for all of them.
It also enables or disables the corresponding VE Pro channel for the selected groups.

After toggling, it reconciles the `CTRLVE` plugins: `CTRLVE` tracks needed by an active `M` track (found through the `M` track's sends) are brought online, and `CTRLVE` tracks with no active `M` track referencing them are taken offline. This uses REAPER's FX offline/online state and does not call the VE Pro API or CLI.
