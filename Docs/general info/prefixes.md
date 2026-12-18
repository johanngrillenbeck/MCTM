---
title: Track Prefixes
layout: default
nav_order: 2
---

# Track Prefixes

## Prefix Overview

- `CTRL`: Track that hosts something like a VEPro instance (VSTi). Routed to and from a CTRL track are tracks with the prefixes
    - `A`: Audio track -> shown only in Mixer by default but can be shown in TCP via script (e.g. when you have bounced MIDI to Audio)
    - `M`: MIDI track -> never shown in Mixer
- `N`: Native track (VSTi hosted on an FX slot in Reaper -> traditional setup without using VEpro)
- `D`: Disabled track (ignored by the MCTM scripts, such as "show all M tracks")
- My CURSE script collection already introduces the following prefixes, which MCTM also relies on:
    - `B`: Bus track (instrument groups for STEM-Export)
    - `FX`: Send FX track (ideally routed to the same Bus as the source track to keep STEM export tidy)

## Why even bother with Prefixes?
- Reaper does not distinguish between track types. In other DAWs, there are "Instrument" tracks (for VSTi), Send FX tracks, Bus tracks, and so on.
- This behavior of Reaper is actually great, because it's flexible. But this script collection was born out of a frustration that arises once you try to pair Reaper (or any DAW for that matter!) with Vienna Ensemble: The track count explodes! For VEpro in Reaper, we need a Midi Track to sequence and at least one return audio track per Instrument.
- So this collection aims to offer smart visibility actions to help you navigate your projects that are based on a template with a humongous track count (I have 800+ tracks).
- For this to work, we need to store the type and status of a track in a format that is both human readable and script-logic-ready. Introducing: Prefixes.
- For VEpro specifically: each virtual instrument exists as a group of tracks: one or more audio tracks and one MIDI track. The `D` prefix tells the system that the user does not need that track pair; display/filter functions ignore such tracks. There is a script that allows you to "disable" a track. This hides it from view and applies the D Prefix.
- Same goes for tracks that the user designates FX Sends and Busses.
- Same goes for the occasional "native" track ("N" prefix: a VSTi where Midi Sequencing and Audio return from the plugin should live on the same track). This allows us e.g. to use the same script to freeze a track for a complex multitrack VEpro Instrument (e.g. Drums with multiple return audio tracks) and a simple VSTi that lives directly on a track. Just one keyboard shortcut to memorize, and it should also handle all types of "multi-selections" so you can freeze tracks in parallel, which Reaper allows to be very fast, because it is able to render in parallel.

## Why not just use the Track Manager (Ctrl + Shift + M)
- The selection you make in the Track Manager must be applied to the tracks with an additional click that cannot be scripted.
    - The track manager shows any and all tracks in the project, which might be very cluttered
	- Although I coded the scripts to work regardless of which of the track pairs you select, being shown all tracks in the track manager doubles the list of entries to be even more humongous than it already is with a huge temple
	- The custom GUI allows me to introduce usability improvements such as
		- Select all
		- Deselect all
		- Filter by instrument groups or libraries or VST Instances, etc. 
		- Apply certain commands 
