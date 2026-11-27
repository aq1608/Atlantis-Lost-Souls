# Audio credits

Every third-party sound in this folder. All sources are CC0 (public domain), so attribution is not
required, but it is given here for disclosure. Effects are baked into the files offline, because the
web build cannot use audio bus effects.

| File | Author | Source URL | Licence | Modifications |
|---|---|---|---|---|
| ambience_deep_water.ogg | gmason | https://opengameart.org/content/underwater-or-space-engine-rumble (deep_rumble.ogg) | CC0 | Resampled 96 kHz to 44.1 kHz, 25 Hz high-pass, 4 s equal-power crossfade for a seamless loop, normalized to -6 dBFS peak |
| drip_01.ogg | Independent.nu (submitted by qubodup) | https://opengameart.org/content/dripping-water-loop (atmosbasement.mp3_.flac) | CC0 | One isolated drip cut from the loop, mono, 120 Hz high-pass, short metal-room reverb baked in, normalized to -3 dBFS peak |
| hull_groan_01.ogg | AntumDeluge (from a recording by Department64) | https://opengameart.org/content/tree-creaking (tree_creak.ogg) | CC0 | Pitched down one octave, 40 Hz to 2.5 kHz band-limit, long steel-room reverb baked in, normalized to -3 dBFS peak |
| stalker_step_01.ogg | Thimras | https://opengameart.org/content/metal-footsteps-on-concrete (metal_steps_19.wav and metal_steps_25.wav from metal_steps_48k24b.7z) | CC0 | Two-hit "ti-tak" step: a light scuff (metal_steps_19, pitched to 0.78x, 150 Hz high-pass, 9 dB down) then the heavy footfall 180 ms later (metal_steps_25, pitched to 0.6x, low-end body added). Resampled to 44.1 kHz, mono, one shared corridor reverb baked in, normalized to -1 dBFS peak |

Processing was done with Python (numpy, scipy, soundfile).
