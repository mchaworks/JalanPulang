# Phase 9 (on top of Phase 8) - UNTESTED, no screenshots, benchmarks or builds

Added
- God rays inside the existing AO pass (no extra pass). Samples per preset 0-3: 6/8/12/16. Off at night, overcast, rain, fog.
- Height fog on the existing haze (beyond 60 m only).
- Shared wind direction with gusts for grass and the trees using tree_mats().
- A/B phase tanpa_sinar.

Already present, left alone: water fresnel/waves/reflection/shoreline, AO, bloom, colour adjustment, ACES.
Not done: terrain materials (tanah.gd missing), shadows, water, LUT, new quality profiles (the 4 existing presets are used).

Check on the phone, Compatibility first
1. Shaders compile (logcat for "SHADER ERROR").
2. Facing a low sun through trees: rays line up with the sun, not mirrored vertically.
3. Banding or flicker in the rays; washed-out sky; distant mountains too hazy.
4. Grass and tree sway all goes the same way.
5. GPU time with and without tanpa_sinar (UJI_AB = true). Height fog cost: compare with the Phase 8 build.
