# Jalan Pulang - Phase 8 (UNTESTED: not run, no benchmark, no Android build)

## Changes
- world.gd: no main-thread terrain build while riding; underfoot chunk goes first as a high-priority task;
  priority follows the 6 s path, then player and camera; empty result retried once; job/commit timing.
  Rollback: STREAM_ASINKRON = false.
- view.gd: camera probe tests reordered (assumes solid_tall() has no side effects). 9 points unchanged.
- perf_log.gd: PERF4 line, optional A/B mode (UJI_AB, default false).
- spion.gd: mirror viewports added to a group for the A/B test.

## Not done
- One job at a time kept: thread safety of code called by chunk_data() could not be checked (files missing).
- No stale cancellation or unloading: chunks are all kept, as before.
- No shader changes: no measurements, and tanah.gd was not in the upload.

## Risk
If a chunk under the player is not ready, it can be missing for a moment instead of causing a stall.
belum_jadi_di_bawah in PERF4 counts those frames. Also check teleports/spawns and seams.

## Benchmark (same phone, same preset, renderer unchanged, statistics on)
1. Export Phase 7 and Phase 8. `adb logcat -s godot | grep PERF`
2. Run for both: still, steady ride, fast ride, towards unbuilt terrain (right after start), dense forest,
   mountain, lakeside, 20+ minutes. Note first-person vs chase camera.
3. Then set UJI_AB = true and ride one loop for 3+ minutes in each camera view.
   Compare PERF/PERF2 lines per `fase`. tanpa_ao also removes the haze.
