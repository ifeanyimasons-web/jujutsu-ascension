# Jujutsu Ascension

A Roblox anime RPG. The code lives here and is synced into Roblox Studio with [Rojo](https://rojo.space).
The map, animations and other assets are built directly in Studio.

## Where each script ends up in Studio

| File | In Studio | Type |
|---|---|---|
| `src/ReplicatedFirst/LoadingScreen.client.lua` | ReplicatedFirst → LoadingScreen | LocalScript |
| `src/ReplicatedStorage/ClanConfig.lua` | ReplicatedStorage → ClanConfig | ModuleScript |
| `src/ReplicatedStorage/CTConfig.lua` | ReplicatedStorage → CTConfig | ModuleScript |
| `src/ReplicatedStorage/CombatConfig.lua` | ReplicatedStorage → CombatConfig | ModuleScript |
| `src/ServerScriptService/ClanServer.server.lua` | ServerScriptService → ClanServer | Script |
| `src/ServerScriptService/CTServer.server.lua` | ServerScriptService → CTServer | Script |
| `src/ServerScriptService/CombatServer.server.lua` | ServerScriptService → CombatServer | Script |
| `src/StarterPlayerScripts/CombatClient.client.lua` | StarterPlayer → StarterPlayerScripts → CombatClient | LocalScript |

`default.project.json` lists each script on its own, so Rojo only manages these scripts.
Anything else you build in Studio (map, parts, GUIs, animations) is left alone.

## Syncing into Studio

1. Pull the latest code (GitHub Desktop → **Fetch origin** → **Pull origin**).
2. In a terminal in this folder, run `rojo serve`.
3. In Studio, open the **Rojo** plugin and click **Connect**.

## Animation IDs

Animation IDs go in `src/ReplicatedStorage/CombatConfig.lua` under `CombatConfig.Animations`.
