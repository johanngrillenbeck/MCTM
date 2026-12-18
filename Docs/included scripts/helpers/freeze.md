---
title: jg_MCTM_Freeze.lua
layout: default
nav_order: 2
parent: Helper Scripts
---

# `jg_MCTM_Freeze.lua`

Shared freeze/unfreeze logic used by the unified actions and the external-group compatibility wrappers.

Key functions:

- `freeze_selected()` / `unfreeze_selected()` -> unified A/M + native paths
- `freeze_external_selected()` / `unfreeze_external_selected()` -> external-group-only compatibility path
- `set_debug(enabled)` -> toggles routine console output
