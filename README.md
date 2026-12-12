# Jujutsu Ascension

A Roblox anime RPG. The code lives here and is synced into Roblox Studio with [Rojo](https://rojo.space).
The map, animations and other assets are built directly in Studio.

## Where each script ends up in Studio

| File | In Studio | Type | What it does |
|---|---|---|---|
| `src/ReplicatedFirst/LoadingScreen.client.lua` | ReplicatedFirst | LocalScript | Loading screen, menu, clan/CT spins, codes |
| `src/ReplicatedStorage/ClanConfig.lua` | ReplicatedStorage | ModuleScript | Clans and spin chances |
| `src/ReplicatedStorage/CTConfig.lua` | ReplicatedStorage | ModuleScript | Cursed techniques and spin chances |
| `src/ReplicatedStorage/CombatConfig.lua` | ReplicatedStorage | ModuleScript | M1/block/dash numbers, clan bonuses, animation IDs |
| `src/ReplicatedStorage/AbilityConfig.lua` | ReplicatedStorage | ModuleScript | Every technique's Z/X/C/V moves (+ animation IDs) |
| `src/ReplicatedStorage/ProgressionConfig.lua` | ReplicatedStorage | ModuleScript | Levels, grades, Yen, spin prices |
| `src/ReplicatedStorage/EnemyConfig.lua` | ReplicatedStorage | ModuleScript | Curse enemies and where they spawn |
| `src/ServerScriptService/PlayerData.lua` | ServerScriptService | ModuleScript | Saving: level, XP, Yen, spins, clan, CT, codes |
| `src/ServerScriptService/CombatCore.lua` | ServerScriptService | ModuleScript | Damage, block, stun, buffs, bonuses |
| `src/ServerScriptService/CodesConfig.lua` | ServerScriptService | ModuleScript | The list of redeem codes |
| `src/ServerScriptService/SpinServer.server.lua` | ServerScriptService | Script | Clan/CT spins and buying spins |
| `src/ServerScriptService/CodesServer.server.lua` | ServerScriptService | Script | Redeeming codes |
| `src/ServerScriptService/CombatServer.server.lua` | ServerScriptService | Script | M1, block, moves, domains, PvP, dummies |
| `src/ServerScriptService/EnemyServer.server.lua` | ServerScriptService | Script | Curse spawning, AI and rewards |
| `src/StarterPlayerScripts/CombatClient.client.lua` | StarterPlayerScripts | LocalScript | Controls, HUD, ability bar, notifications |

`default.project.json` lists each script on its own, so Rojo only manages these scripts.
Anything else you build in Studio (map, parts, GUIs, animations) is left alone.

## Syncing into Studio

1. Pull the latest code (GitHub Desktop → **Fetch origin** → **Pull origin**).
2. In a terminal in this folder, run `rojo serve`.
3. In Studio, open the **Rojo** plugin and click **Connect**.

## Animation IDs

- M1 / block / dash / hit: `CombatConfig.lua` → `CombatConfig.Animations`
- Technique moves: `AbilityConfig.lua` → each move's `Animation = ""`
- Curses: `EnemyConfig.lua` → `EnemyConfig.Animations`

## Curse spawns

Make a Folder in Workspace called `CurseSpawns` with invisible Parts in it. Give each Part a string
attribute `Curse` set to `Grade4`, `Grade3`, `Grade2`, `Grade1` or `SpecialGrade`.
Without the folder, a test ring of spawns around the middle of the map is used.

## Codes

Codes live in `src/ServerScriptService/CodesConfig.lua`.
