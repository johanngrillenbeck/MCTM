---
title: VEPro sync selected
layout: default
nav_order: 4
parent: VE Pro Scripts
---

# VEPro sync selected

Select one or more `M` tracks. The action shows a dry-run plan, asks for confirmation, then enables channels for `M` tracks and disables channels for `D M` tracks. It writes a TSV to:

`<REAPER resource>\Scripts\jg_MCTM_vepro_sync_test.tsv`

This is also useful as a maintenance action after a crash or a project reload. `Choose Tracks` and the `D` prefix shortcut perform the same sync automatically.
