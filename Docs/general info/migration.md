---
title: Migration note
layout: default
nav_order: 90
---

# Migration note

The old `/Disable` envelope scripts were removed:

- `jg_MCTM_Set all CTRL envelopes active.lua`
- `jg_MCTM_Toggle VEPro Activation depending on D Prefix.lua`

If either is still in your REAPER Action List, remove it. The VE Pro API path is deterministic, verifies its writes, and does not rely on plugin parameter envelopes.
