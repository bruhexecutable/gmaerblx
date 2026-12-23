# Clean the Furniture for Mum

## Set up (once)
1. Install Rojo 7.5.1. Easiest: the "Rojo" extension in VS Code, or Rokit (https://github.com/rojo-rbx/rokit) then `rokit install` in this folder.
2. Install the Studio plugin: `rojo plugin install` (or from the VS Code extension), then restart Studio.

## Sync into your game
1. Save a backup copy of your place.
2. In a terminal in this folder: `rojo serve`
3. In Studio, open your game, open the Rojo plugin and press **Connect**. Accept the changes.
4. Press **Play**. Keep `rojo serve` running and edits to `src/` appear in Studio straight away.

Or build a fresh test place: `rojo build -o test.rbxlx`

## What goes where
| Folder | In Studio |
| --- | --- |
| src/shared | ReplicatedStorage > FurnitureShared |
| src/server | ServerScriptService > FurnitureGameServer |
| src/client | StarterPlayer > StarterPlayerScripts > FurnitureGameClient |

Tuning numbers are in `src/shared/Config.luau`.
The house is built by script when you press Play, high above your map, so it is not visible in edit mode.

## Settings to turn on
- Game Settings > Security > Allow Mesh / Image APIs (smooth dirt)
- Publish the game and enable API access to Studio services (saving)
