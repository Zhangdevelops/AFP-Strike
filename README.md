# AFP STRIKE — Godot Remake

A self-contained Godot 4 tactical FPS with procedural 3D art, weapons, maps, physics, AI, audio, blood effects, and HUD customization.

## Run

1. Open `project.godot` in Godot 4.2 or newer.
2. Press F5 to run the game.

No external assets or plugins are required.

## Controls

- **WASD**: move
- **Mouse**: aim
- **Left mouse**: fire
- **Right mouse**: aim down sights
- **R**: reload
- **Shift**: sprint
- **C**: slide while sprinting
- **Ctrl**: crouch
- **Space**: jump
- **E (hold)**: pick up, plant, or defuse the bomb
- **1–6**: switch weapons
- **H**: cycle the current weapon's available optics
- **Esc**: pause

The pause menu includes HUD scale, color theme, weapon optic selection, and X/Y position controls for HUD elements, touch buttons, and the joystick.

## Remake features

- GTA-style momentum movement with sprint, crouch, and slide
- Physical reload animation with magazine movement and HUD progress
- Zoom-aware ADS sensitivity and movement spread
- Directional blood mist, droplets, gravity, and brief surface stains
- Cinematic Forward+ lighting, shadows, fog, and color grading
- Touch sprint and slide buttons with a fixed-base, customizable joystick
- Distinct AFP and Vesper soldier variants with tactical gear and faction markings
- Two maps, Search & Destroy and Team Deathmatch modes
- Six weapons with distinct handling and weapon-specific optics
- Reference-inspired AK, M4, and pistol models with distinct furniture and sights
- Circular, icon-only touch buttons with customizable positions
- NPC navigation, target memory, separation, and obstacle avoidance

## V2 upgrades

- Match series: Search & Destroy is first to 5 round wins, Team Deathmatch is first to 3; the round panel shows the match score and offers a new match when it ends
- Health regeneration for player and AI 5 seconds after taking damage
- In-game HUD health bar with color states and a match score readout
- Redetailed main menu (logo, labeled mode/difficulty selectors) and styled buttons; pause menu gains touch-control and fullscreen toggles
- Kill feed shows player eliminations by name
- Performance: weapon stats are cached instead of rebuilt every AI frame, world materials no longer mutate shared cached materials, redundant per-frame HUD redraws removed
- Android: landscape orientation locked, MSAA/SSAA/anisotropic filtering reduced on mobile, particle counts scaled down on mobile devices

## Tests

Headless smoke tests (Godot 4.2+, no display needed):

```bash
godot --headless --path . --script tests/smoke_test.gd
godot --headless --path . --script tests/smoke_test_v2.gd
godot --headless --path . --script tests/smoke_test_soak.gd
```

They cover menu/round flow, combat, bomb plant/defuse/explosion, match progression, regeneration, and a full AI round simulation.
