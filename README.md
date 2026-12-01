# Zombie Apocalypse

2.5D side-view shelter barricade defense shooter built with **Godot 4.7** (GDScript).

## Play Online
Hosted via GitHub Pages (WebAssembly / WebGL2):
- **https://muhammetarbag.github.io/zombie-apocalypse/**

## Controls
- `W` / `S` (or Arrow Up/Down): Move behind barricade
- `Mouse` + `Left Click`: Aim & fire
- `R`: Reload
- `Q` / Mouse Wheel: Swap between 2 equipped weapon slots
- `Space` / `F`: Emergency melee strike (works at 0 ammo)
- `Esc`: Pause

## Run Locally
```bash
godot --path .
```

## Headless Verification
```bash
godot --headless --path . --import
godot --headless --path . --script res://tests/verify_headless.gd
```
