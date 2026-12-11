-- CombatConfig (ModuleScript) — put in ReplicatedStorage
-- All combat numbers, keybinds and animation IDs live here.

local CombatConfig = {}

---------------------------------------------------------------------
-- ANIMATIONS: paste your animation IDs here, e.g. "rbxassetid://1234567890"
-- Leave a slot as "" and that move just plays no animation (nothing breaks).
---------------------------------------------------------------------
CombatConfig.Animations = {
	M1_1 = "", -- first punch
	M1_2 = "", -- second punch
	M1_3 = "", -- third punch
	M1_4 = "", -- final hit (knockback)
	Block = "rbxassetid://90170401709296", -- plays once, then holds its last frame while block is held
	Dash = "",
	Hit = "", -- plays when you get hit
}

---------------------------------------------------------------------
-- KEYBINDS (M1 is always left click)
---------------------------------------------------------------------
CombatConfig.Keys = {
	Block = Enum.KeyCode.F,
	Dash = Enum.KeyCode.Q,
}

---------------------------------------------------------------------
-- BASE STATS
---------------------------------------------------------------------
CombatConfig.BaseHealth = 100
CombatConfig.WalkSpeed = 16
CombatConfig.JumpHeight = 7.2
CombatConfig.MaxCE = 100 -- cursed energy
CombatConfig.CERegen = 5 -- cursed energy per second

---------------------------------------------------------------------
-- M1 COMBO
---------------------------------------------------------------------
CombatConfig.ComboLength = 4
CombatConfig.M1Damage = 5 -- hits 1-3
CombatConfig.FinalHitDamage = 9 -- hit 4
CombatConfig.M1Cooldown = 0.35 -- time between punches
CombatConfig.FinalHitCooldown = 1.1 -- pause after the 4th hit before you can start again
CombatConfig.ComboResetTime = 1.0 -- stop punching this long and the combo starts over
CombatConfig.HitDelay = 0.12 -- wind-up before the punch lands
CombatConfig.HitboxSize = Vector3.new(5, 5, 5)
CombatConfig.HitboxOffset = 3.5 -- studs in front of you

CombatConfig.HitStun = 0.5 -- stun from hits 1-3
CombatConfig.FinalHitStun = 1.0 -- stun from hit 4
CombatConfig.StunWalkSpeed = 4
CombatConfig.KnockbackSpeed = 55
CombatConfig.KnockbackUp = 18

---------------------------------------------------------------------
-- BLOCK
---------------------------------------------------------------------
CombatConfig.BlockReduction = 0.75 -- blocks 75% of damage (only from the front)
CombatConfig.BlockWalkSpeed = 7
CombatConfig.GuardBreakStun = 1.4 -- the 4th hit breaks block and stuns this long

---------------------------------------------------------------------
-- DASH
---------------------------------------------------------------------
CombatConfig.DashSpeed = 70
CombatConfig.DashDuration = 0.22
CombatConfig.DashCooldown = 1.5

---------------------------------------------------------------------
-- CLAN AND CURSED TECHNIQUE BONUSES
-- Numbers are multipliers: 1.2 = +20%. Clans not listed have no combat bonus yet.
---------------------------------------------------------------------
CombatConfig.ClanBonuses = {
	Maki = { M1Damage = 1.15 },
	Panda = { MaxHealth = 1.2 },
	Todo = { M1Damage = 1.2 },
	Nanami = { LowHPDamage = 1.25 }, -- below 30% health
	Inumaki = { CERegen = 1.2 },
}

CombatConfig.TechniqueBonuses = {
	["Heavenly Restriction"] = { M1Damage = 1.25, WalkSpeed = 1.15, NoCE = true },
}

---------------------------------------------------------------------
-- TRAINING DUMMIES (spawned automatically so you can test combat)
---------------------------------------------------------------------
CombatConfig.SpawnTrainingDummies = true
CombatConfig.DummyHealth = 200
CombatConfig.DummyPositions = {
	Vector3.new(0, 5, -20),
	Vector3.new(12, 5, -20),
	Vector3.new(-12, 5, -20),
}

return CombatConfig
