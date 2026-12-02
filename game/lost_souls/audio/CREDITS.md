# Audio credits

Every third-party sound in this folder. All sources are CC0 (public domain) except one: the thunder
source (InspectorJ) is CC-BY 3.0 and needs the attribution in its row below. The other credits are
given for disclosure. Effects are baked into the files offline, because the
web build cannot use audio bus effects.

| File | Author | Source URL | Licence | Modifications |
|---|---|---|---|---|
| ambience_deep_water.ogg | gmason | https://opengameart.org/content/underwater-or-space-engine-rumble (deep_rumble.ogg) | CC0 | Resampled 96 kHz to 44.1 kHz, 25 Hz high-pass, 4 s equal-power crossfade for a seamless loop, normalized to -6 dBFS peak |
| drip_01.ogg | Independent.nu (submitted by qubodup) | https://opengameart.org/content/dripping-water-loop (atmosbasement.mp3_.flac) | CC0 | One isolated drip cut from the loop, mono, 120 Hz high-pass, short metal-room reverb baked in, normalized to -3 dBFS peak |
| hull_groan_01.ogg | AntumDeluge (from a recording by Department64) | https://opengameart.org/content/tree-creaking (tree_creak.ogg) | CC0 | Pitched down one octave, 40 Hz to 2.5 kHz band-limit, long steel-room reverb baked in, normalized to -3 dBFS peak |
| door_close_01.ogg | rubberduck | https://opengameart.org/content/100-cc0-metal-and-wood-sfx (metal_slam_01.ogg and wood_slam_03.ogg from 100-CC0-wood-metal-SFX.zip) | CC0 | The player shutting the exit door: metal_slam_01 pitched to 0.7x with wood_slam_03 (0.6x, 400 Hz low-pass) layered under it for weight. Resampled to 44.1 kHz, mono, steel-room reverb with low hull resonances baked in, 30 Hz high-pass, normalized to -1 dBFS peak |
| door_bang_01.ogg | rubberduck | https://opengameart.org/content/100-cc0-metal-and-wood-sfx (metal_slam_01.ogg and wood_slam_03.ogg from 100-CC0-wood-metal-SFX.zip) | CC0 | The stalker hitting the closed door from the other side: metal_slam_01 pitched to 0.42x with added low-end body and low-passed at 1.8 kHz (muffled through steel), a quieter copy at 0.65x for the clang, wood_slam_03 at 0.35x underneath, a synthesized 42 Hz sub thump for weight, and a quiet rattle from metal_slam_01 at 0.55x 160 ms later. Resampled to 44.1 kHz, mono, 3 s hull reverb baked in, 28 Hz high-pass, gentle saturation, normalized to -1 dBFS peak |
| stalker_step_01.ogg | Thimras | https://opengameart.org/content/metal-footsteps-on-concrete (metal_steps_19.wav and metal_steps_25.wav from metal_steps_48k24b.7z) | CC0 | Two-hit "ti-tak" step: a light scuff (metal_steps_19, pitched to 0.78x, 150 Hz high-pass, 9 dB down) then the heavy footfall 180 ms later (metal_steps_25, pitched to 0.6x, low-end body added). Resampled to 44.1 kHz, mono, one shared corridor reverb baked in, normalized to -1 dBFS peak |
| prologue_waves.ogg | RandomMind | https://opengameart.org/content/sea-and-river-wave-sounds (VistulaShort.mp3) | CC0 | A 12 s steady window, mono, 1.0 s equal-power crossfade into a 10.0 s seamless loop, normalised to the RMS of the Day 1 bed |
| prologue_surf.ogg | RandomMind | https://opengameart.org/content/sea-and-river-wave-sounds (VistulaShort.mp3) | CC0 | Loudest steady 12 s window, mono, +6 dB low shelf at 250 Hz, 1.0 s equal-power crossfade into a 10.0 s loop, normalised to the RMS of the Day 1 bed |
| prologue_rain.ogg, prologue_thunder.ogg | InspectorJ | https://opengameart.org/content/thunder-very-close-rain-01 (thunder_very_close_rain_01.wav) | CC-BY 3.0 | "Thunder, Very Close, Rain, 01" by InspectorJ (www.jshaven.com), CC-BY 3.0, https://creativecommons.org/licenses/by/3.0/, edited (trimmed, looped, mono). Rain is the rain-only tail looped to 3.0 s with a 0.5 s crossfade. Thunder is 6.0 s with the crack 1.0 s in, a soft limiter and a 1.0 s fade-out |
| prologue_underwater.ogg | bretbernhoft | https://opengameart.org/content/droning-sound-effects (drone53.wav) | CC0 | Mono, 400 Hz low-pass baked in, 10.0 s seamless loop |
| prologue_horn.ogg | Kinoton | https://freesound.org/people/Kinoton/sounds/352374/ ("Cruise Ship Horn, 3x", Freesound HQ preview 352374_kinoton_cruise_ship_horn_3x_hq.mp3) | CC0 | First blast only, 4.5 s, 0.5 s fade-out, mono, resampled to 44.1 kHz |

Processing was done with Python (numpy, scipy, soundfile) by `tools/audio/process_prologue_audio.py`.
The source files are not in the repository.
