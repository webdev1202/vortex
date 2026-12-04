# VORTEX RACING — BEYOND THE LIMIT
Premium 3D arcade racing for Android. Developed by Vayora Ltd, published by Vayora Gaming.
Godot 4.3 · GDScript · Mobile renderer · landscape.

## Phase 1 (this build)
Main menu (3D car, animated camera) · Quick Race · 1 car (VX-1 Apex) · 1 track (Neon Metropolis) ·
arcade driving, drift, nitro · chase camera · touch controls · countdown · checkpoints · 3 laps ·
results · pause · Low/Medium/High graphics · 30/60 FPS · best time saved.
Menu buttons for Career, Garage, Events, Car Collection show "arrives in Phase N".

## Controls
Touch: left/right arrows (steer), GAS, BRAKE, NITRO, pause. Hold BRAKE + steer at speed to drift.
Keyboard (testing): arrows/WASD, Space = nitro.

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
