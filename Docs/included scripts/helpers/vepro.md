---
title: jg_MCTM_VEPro.lua
layout: default
nav_order: 4
parent: Helper Scripts
---

# `jg_MCTM_VEPro.lua`

VE Pro API client, resolver, and state sync.

Key functions:

- `probe()` -> CLI path, host/port, API version
- `resolve(midi_track, base_name)` -> instance, bus, channel, enabled state
- `read_channel(instance_id, channel_id)` -> current title and enabled state
- `set_enabled(instance_id, channel_id, desired)` -> writes and verifies one channel
- `sync(jobs, { dry_run = true|false })` -> reconciles a list of M-track jobs

Minimal example:

```lua
local V = require("jg_MCTM_VEPro")
local track = reaper.GetSelectedTrack(0, 0)
local _, name = reaper.GetTrackName(track)
local result = V.resolve(track, require("jg_MCTM_Helper").parse(name).name)

if result then
  V.set_enabled(result.instance_id, result.channel_id, true)
end
```
