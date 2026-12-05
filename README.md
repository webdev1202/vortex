# VORTEX RACING — BEYOND THE LIMIT
Premium 3D arcade racing for Android. Developed by Vayora Ltd, published by Vayora Gaming.
Godot 4.3 · GDScript · Mobile renderer · landscape.

## Status
**Phase 1** - menu, driving, nitro, drift, touch controls, chase camera, countdown, laps, results.
**Phase 2** - 5 AI opponents (3 difficulties), 3 tracks (Neon Metropolis, Coastal Velocity, Desert Storm),
6 original cars with different stats and shapes, Quick Race setup (car / track / difficulty), race position,
minimap, full standings table, car-to-car collisions, Car Collection viewer.
**Phase 3** - Career (12 events, stars, rewards, car unlocks), Garage (rotate, paint, engine/handling/nitro upgrades,
buy cars), Time Trial with medals, credits economy, saved progress.
Not yet: audio, bridges, final polish (Phase 4).

## Controls
Touch: left/right arrows (steer), GAS, BRAKE, NITRO, pause. Hold BRAKE + steer at speed to drift.
Keyboard (testing): arrows/WASD, Space = nitro.

## Updating from your phone
Upload `phaseN.patch` to the repo root. The workflow applies it, commits it and builds the APK.

## Folder layout
project.godot · export_presets.cfg · scenes/{menus,racing} · scripts/{gameplay,vehicles,menus,systems,ui} ·
tests/ (headless tests, also run in CI) · .github/workflows/android-build.yml

## Build the APK from your phone (GitHub only)
1. Create a GitHub repo (branch `main`).
2. Repo -> Add file -> Create new file. Name it `.github/workflows/android-build.yml`, paste the workflow file, commit.
3. Repo -> Add file -> Upload files -> upload `VortexRacing.zip` (unchanged) to the repo root, commit.
4. Actions tab -> "Android build" runs: unpacks the zip, runs tests, exports. (If it skipped, run it again with "Run workflow".)
5. Open the finished run -> Artifacts -> `VortexRacing-debug-apk` -> download, unzip, install the APK.
   (Allow "install unknown apps" for your browser/file manager.)
