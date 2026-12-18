---
title: Home
layout: home
nav_order: 1
---

# Media Composer Template Manager (MCTM)

MCTM is a collection of Reaper scripts designed to make working with large orchestral templates easier. It is tailored to a workflow using Vienna Ensemble Pro (VEpro) as a plugin host, which (without this proposed workflow) leads to a lot of visual clutter in Reaper due to the need of separate tracks to handle MIDI sequencing and audio return.

It is designed to be operated with stereo or four-channel (4.0) instrument-audio, since quad (Left, Right, Surround Left, Surround Right) is my preferred way of delivering a surround sound music mix to a film production.[^1]

## Design Philosophy
1. Use CSV files as a single source of truth for template creation.
2. Store track type and status in a prefix that is human readable and can influence script logic. 
3. Be interoperable with other community scripts (e.g. Reaticulate).

## State of the project

MCTM is currently under active development during my free time inbetween music projects. I actually use it on a daily basis, but I would **not** encourage adoption just yet.
I consider myself still in the research phase for the best way to set certain standards, especially when it comes to the global unified template CSV.
But if you somehow stumbled upon this now, have a read through and please do give me feedback on what you see and on how useful you imagine the functionality to be like.

[^1]: 4.0 in this case is not to be confused with "Quadraphonic" or "Higher Order Ambisonics". The four channels map exactly to a standard 5.1 surround setup. The center channel is reserved for dialogue, the LFE for, well, Low Frequency Effects. Do note that in a 5.1 setup, the "surrounds" are not behind the listener, but more or less just "next to their ears". True "rears" are only introduced with 7.1. What this means is that you can use what in e.g. Orchestral Tools libraries is literally called "surround" mics perfectly for your surround channels, without switching around the panning or anything. Left is still left, right is still right, it's just that the speakers are placed at a more extreme position.
