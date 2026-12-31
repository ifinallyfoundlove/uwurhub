# uwurhub

Isolated, deobfuscated, standard Luau modular build for Bee Swarm Simulator.

## Execute
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/ifinallyfoundlove/uwurhub/main/dist/script_readable.luau"))()
```

## Structure
- `src/` — 276 readable Luau modules + `src/entry.luau`
- `dist/script_readable.luau` — bundled single-file executable
- `build.py` — builds `dist/script_readable.luau` from `src/` using `modules_registry.json`
- `icon.png` — 128x128 webhook icon
