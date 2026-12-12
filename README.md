# Jujutsu Ascension

A Roblox anime RPG. The code lives here and is synced into Roblox Studio with [Rojo](https://rojo.space).
The map, animations and other assets are built directly in Studio.

## Where each script ends up in Studio

| File | In Studio | Type | What it does |
|---|---|---|---|
| `src/ReplicatedFirst/LoadingScreen.client.lua` | ReplicatedFirst | LocalScript | Loading screen, menu, spins, codes |
| `src/ReplicatedStorage/ClanConfig.lua` | ReplicatedStorage | ModuleScript | Clans and spin chances |
| `src/ReplicatedStorage/CTConfig.lua` | ReplicatedStorage | ModuleScript | Cursed techniques and spin chances |
| `src/ReplicatedStorage/CombatConfig.lua` | ReplicatedStorage | ModuleScript | M1/block/dash numbers, clan bonuses, animation IDs |
| `src/ReplicatedStorage/AbilityConfig.lua` | ReplicatedStorage | ModuleScript | Every technique's Z/X/C/V moves |
| `src/ReplicatedStorage/ProgressionConfig.lua` | ReplicatedStorage | ModuleScript | Levels, grades, Yen, spin prices |
| `src/ReplicatedStorage/EnemyConfig.lua` | ReplicatedStorage | ModuleScript | Curses, drops, raid boss |
| `src/ReplicatedStorage/ItemConfig.lua` | ReplicatedStorage | ModuleScript | Items, cursed tools, shop |
| `src/ReplicatedStorage/QuestConfig.lua` | ReplicatedStorage | ModuleScript | NPCs and quests |
| `src/ReplicatedStorage/DailyConfig.lua` | ReplicatedStorage | ModuleScript | Daily login rewards |
| `src/ReplicatedStorage/MonetizationConfig.lua` | ReplicatedStorage | ModuleScript | Game pass / Robux product IDs |
| `src/ReplicatedStorage/SoundConfig.lua` | ReplicatedStorage | ModuleScript | Music and sound effect IDs |
| `src/ReplicatedStorage/SoundPlayer.lua` | ReplicatedStorage | ModuleScript | Plays sounds (client) |
| `src/ServerScriptService/PlayerData.lua` | ServerScriptService | ModuleScript | Saving everything |
| `src/ServerScriptService/Remotes.lua` | ServerScriptService | ModuleScript | Shared client→server requests |
| `src/ServerScriptService/CombatCore.lua` | ServerScriptService | ModuleScript | Damage, block, stun, buffs, bonuses |
| `src/ServerScriptService/CodesConfig.lua` | ServerScriptService | ModuleScript | Redeem codes |
| `src/ServerScriptService/SpinServer.server.lua` | ServerScriptService | Script | Spins and buying spins |
| `src/ServerScriptService/CodesServer.server.lua` | ServerScriptService | Script | Redeeming codes |
| `src/ServerScriptService/CombatServer.server.lua` | ServerScriptService | Script | M1, block, moves, domains, PvP, dummies |
| `src/ServerScriptService/EnemyServer.server.lua` | ServerScriptService | Script | Curses, AI, drops, raid boss event |
| `src/ServerScriptService/StateServer.server.lua` | ServerScriptService | Script | Sends menu data, saves settings |
| `src/ServerScriptService/InventoryServer.server.lua` | ServerScriptService | Script | Use/equip items, shop |
| `src/ServerScriptService/QuestServer.server.lua` | ServerScriptService | Script | NPCs and quest progress |
| `src/ServerScriptService/DailyServer.server.lua` | ServerScriptService | Script | Daily rewards |
| `src/ServerScriptService/MonetizationServer.server.lua` | ServerScriptService | Script | Game passes and Robux purchases |
| `src/ServerScriptService/LeaderboardServer.server.lua` | ServerScriptService | Script | Global leaderboards |
| `src/ServerScriptService/TradeServer.server.lua` | ServerScriptService | Script | Trading |
| `src/ServerScriptService/AdminServer.server.lua` | ServerScriptService | Script | Admin/test chat commands |
| `src/StarterPlayerScripts/CombatClient.client.lua` | StarterPlayerScripts | LocalScript | Controls, HUD, ability bar, mobile buttons |
| `src/StarterPlayerScripts/GameUI.client.lua` | StarterPlayerScripts | LocalScript | Inventory, shop, quests, daily, store, trade, settings, music |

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

## Things you place in Studio (all optional)

| Name in Workspace / ReplicatedStorage | What it does |
|---|---|
| Workspace → `CurseSpawns` folder of parts (attribute `Curse`) | Where curses spawn |
| Workspace → `RaidSpawn` part | Where the raid boss spawns |
| Workspace → `NPCSpots` folder, parts named like each NPC | Where NPCs stand |
| Workspace → `LevelBoard` / `KillsBoard` parts | Leaderboard boards |
| ReplicatedStorage → `ToolModels` folder of models (with a `Handle` part) | Cursed tool models held in the hand |

## Admin commands (Studio, or the game owner)

`!level 50`, `!xp 1000`, `!yen 5000`, `!spins 10`, `!item Playful Cloud 1`, `!clan Gojo`, `!ct Limitless`,
`!raid`, `!heal`, `!resetdaily`
