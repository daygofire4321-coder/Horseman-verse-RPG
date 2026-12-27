# Optional creator audio pack

The public source tree does not redistribute stock sound recordings or the creator's private songs. The game runs without the pack, using its existing baked combat effects and intentionally silent music/ambience. With the creator's private pack installed, it uses normalized copies of those supplied recordings.

## Install for a local playtest

1. Pull the latest Godot project.
2. Extract the privately supplied **Pale_Horseman_Sound_Pack.zip** into the same folder as `project.godot` (the zip contains `assets/audio_pack`).
3. Open the project in Godot and let Godot import the audio. Run with F5. Pause → Options has separate Music and Sound effects volume controls.

The sound folder is intentionally gitignored, so normal updates keep your installed local pack. A mobile Godot project can use the same folder structure. If sharing/distributing the game, verify the original sources' license terms, any required credits, and whether source-file redistribution is allowed; the package's source_manifest.json records the creator-supplied filenames and source digests. The sound pack is not a new license.

## Cue direction

- Blades: Calysta's "I Know How to Rise" on her opening heroic choice and first confrontation, Clover's "I Know How to Stand" on his grocery-store turning point and later battles; Tournament of Heroes for ordinary battles/Hydra; Arena of Heroes for practice; Somber Reflections after the savings reveal. The Chapter 14 Bond ultimate layers wing, magic, launch, impact and rubble cues timed to its animation. Blade strikes, kicks, claws, transformations, guards, and the hydra's breath each have their own sounds.
- Love Beyond: Tempest of the Fallen during Episode 0; Tournament of Heroes during party battles and other encounters; supplied effect cues where appropriate for black ice, arrows, fire, grabs, gravity, healing and Bond Ultimates. Existing sound effects serve as fallback.
- The audio context follows the current screen and does not restart on viewport changes. Music is not written into a campaign save. Moving between screens stops or crossfades the previous track. Story effects are keyed by authored page.
- Quiet scenes retain silence or subtle ambience. Ordinary Magic is included as a reserved cue until its intended placement is decided. Nell's song remains in the original creator archive for a future campaign.

## Audiovisual polish pass

- Public-source fallback effects now cover authored page sounds, menu selection, victory/defeat, impacts, and several formerly silent actions, without bundling the optional soundtrack.
- New original, deterministic non-musical foley (cached at runtime) supplies splashes, gardening contacts, reel clicks, chiseling, rasping and polishing. Contacts sound only when accepted; repeat strokes are throttled, and all new cues use the existing Sound effects slider.
- Blades Chapters 22–25 use selected effects on authored impact, lightning, flight and magical beats. Deliberate silence at Clover's final sacrifice is preserved. Chapter 26 and the epilogue use the creator's already supplied Somber Reflections, if installed. The five Camelot Bond Ultimates have distinct supplementary sword/magic cues.
- Fictional action sounds are not a substitute for songs: missing private music remains silent. The private pack's licenses and original sources still need review before redistribution.
- The public Guardian/Twin cinematic recordings were noticeably lower in decoded amplitude than the other bonds, so their baked playback gain was lifted by 6 dB. Raw recordings remain untouched, with sufficient headroom before the effects slider.
- Decode QA (FFmpeg) passed all 40 public audio assets (16 WAV, 24 OGG) and all 59 creator-pack tracks/effects/ambiences from a separate private workspace. No decoded samples clipped. Private music ranged from -24.0 to -19.6 dBFS mean, and individual effects from -35.7 to -10.6 dBFS mean; existing volume and per-cue trims leave appropriate default headroom. This is an objective decode/level check rather than a physical listening test.

## Audio attribution

See [audio credits](audio_credits.md) for the verified source listings and attribution requirements. The two required CC BY 4.0 attributions are accessible from the title Credits → Audio credits and Blades ending credits. The remaining unverified sources and music permissions still require clearance before public release.
