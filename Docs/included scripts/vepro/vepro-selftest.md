---
title: VEPro selftest
layout: default
nav_order: 3
parent: VE Pro Scripts
---

# VEPro selftest

Read-only diagnostic. Scans every `M` track and resolves its VE Pro instance, MIDI bus, instrument channel, title, and enabled state. It reports confidence classes such as `MATCH`, `PREFIX-DROPPED`, `RENAMED`, `NO_SEND`, `NO_CHANNEL`, and `AMBIGUOUS_CHANNEL`.

Use it before trusting a new template or after major VE Pro changes. It writes a TSV to:

`<REAPER resource>\Scripts\jg_MCTM_vepro_selftest.tsv`
