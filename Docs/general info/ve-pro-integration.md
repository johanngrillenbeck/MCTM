---
title: VE Pro integration
layout: default
nav_order: 3
---

# VE Pro integration

MCTM can enable and disable VE Pro channels directly through the VE Pro 8 local API. This replaces the old `/Disable` envelope automation, which was fragile and could crash VE Pro when many instruments were activated at once.

## Requirements

- Vienna Ensemble Pro 8 or newer, with the local API enabled.
- The VE Pro API CLI at `C:\ProgramData\VSL\Vienna Ensemble Pro\mcp\vepro-api-cli.exe`.
- The API reachable on `127.0.0.1:7200`.
- REAPER on Windows. The CLI invocation and default path are Windows-specific for now.

## How the channel is found

- Each `M` track has a MIDI send to its `CTRL` track. The send's destination bus is the same number as the VE Pro channel's `midiPort`.
- The `CTRL` track name identifies the instance: `CTRLVE1` matches `CTRLVE1 - OTBW / OTBB / ...`.
- MCTM finds the instrument-bearing channel on that `midiPort` and mutates it by `channelId`.
- Channel titles are diagnostics only. They may be renamed, drop a library prefix, abbreviate a name, or contain tabs/newlines.
- Nested folder channels such as `3[3]` are supported. The address means "child 3 of top-level channel 3". The instrument-bearing child carries the `midiPort`; folder and mic/output siblings do not.

## Enable and disable

- **Enable:** `channel/forceenable`. It un-gates ancestor folders, enables disabled buses on the output chain, and suppresses conflicting sibling instruments. Mic/output children under the same folder are left alone.
- **Disable:** `channel/patch` with `enabled=false`.
- Every write is verified by re-reading the channel by `channelId`.

## Instance online/offline

Separately from the VE Pro channel API, MCTM can unload whole VE Pro instances by switching the `Vienna Ensemble Pro` plugin on `CTRLVE` tracks offline/online through REAPER's FX offline state. Offline drops an instance to 0% CPU; bringing it online reconnects the preserved instance by name. Active `M` tracks (without the `D` prefix) determine which `CTRLVE` tracks are needed via their sends. `Choose Tracks`, the `D` prefix toggle, and `Sync vepro online` reconcile this automatically, and do not require the CLI or local API for that part.

## Configuration

The module reads these REAPER ExtState values from the `MCTM` section:

| Key | Default | Purpose |
|---|---|---|
| `vepro_cli` | `%ProgramData%\VSL\Vienna Ensemble Pro\mcp\vepro-api-cli.exe` | Path to the VE Pro API CLI |
| `vepro_host` | `127.0.0.1` | API host; loopback by default |
| `vepro_port` | `7200` | API port |
| `vepro_dry_run` | `0` | Set to `1` to resolve and report without writing |
| `vepro_allow_remote` | `0` | Allow a non-loopback host when set to `1` |
| `vepro_timeout_ms` | `60000` | Fallback CLI timeout for calls without an explicit timeout |

Reads use short internal timeouts. Enabling a channel uses 180 s and disabling uses 30 s. `vepro_timeout_ms` is the fallback for API calls that do not pass an explicit timeout.

Temporary dry run:

```lua
-- plan only; no VE Pro writes
reaper.SetExtState("MCTM", "vepro_dry_run", "1", true)

-- return to normal
reaper.DeleteExtState("MCTM", "vepro_dry_run", true)
```

## Security

The VE Pro API binds `0.0.0.0` and has no authentication. Keep `vepro_host` on loopback and firewall port `7200`. The module refuses non-loopback hosts unless `vepro_allow_remote=1`.

## Troubleshooting

- **Large responses are truncated through `reaper.ExecProcess`.** REAPER's stdout pipe cuts off large output at roughly 4–5 KB. The module redirects the CLI's stdout to a temporary file and reads that file instead, so the 400–700 KB routing summary is safe.
- **Channel IDs can change after a VE Pro reload.** Never persist a `channelId` across sessions. Resolve fresh from the MIDI bus each run, and use `channelId` only for the current operation.
- **Nested addresses are positional.** `3[3]` changes if you insert, reorder, or delete children of folder `3`. Do not use the address as a persistent identity.
- **`forceenable` reports side effects.** The sync report includes `ungated`, `routed`, and `suppressed` channels. Inspect it if a folder behaves unexpectedly.
- **A large Apply Selection can block REAPER.** Cold instruments may take several seconds to load. Test with a modest selection first.
- **The API is unreachable.** Check that VE Pro is running, the local API is enabled, the CLI path is correct, and port `7200` is reachable. The error message includes the failing command and the CLI's stderr.
