---
title: jg_MCTM_Helper.lua
layout: default
nav_order: 1
parent: Helper Scripts
---

# `jg_MCTM_Helper.lua`

Track parsing, identification, and group logic.

Key functions:

- `parse(label)` -> { prefixes = {...}, name = "..." }
- `findPairs(tracks, opts)` -> table with key = canonical name -> { name=..., audio=label?, midi=label?, ctrl=label?, disabled=bool }
- `is_audio(parsed)`, `is_midi(parsed)`, `is_ctrl(parsed)`, `is_disabled(parsed)`
- `is_native(parsed)`, `is_bus(parsed)`, `is_fx(parsed)`
- `format_label(prefixes, name)`

Examples:

1) Parsing:

- `M Violin` -> prefixes = {"M"}, name = "Violin"
- `D M Viola` -> prefixes = {"D","M"}, name = "Viola" (normally ignored)
- `N Violin` -> prefixes = {"N"}, name = "Violin"
- `B Strings` -> prefixes = {"B"}, name = "Strings"
- `FX Reverb` -> prefixes = {"FX"}, name = "Reverb"
- `CTRL VEHost` -> prefixes = {"CTRL"}, name = "VEHost"

2) findPairs:
Returns a table that, for each instrument, provides the existing track labels for audio/MIDI/CTRL and indicates whether it is `disabled`.
