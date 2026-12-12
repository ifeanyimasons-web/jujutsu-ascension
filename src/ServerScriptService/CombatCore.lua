-- CombatCore (ModuleScript, ServerScriptService)
-- The combat engine shared by CombatServer (players) and EnemyServer (curses):
-- damage, block, stun, knockback, buffs, stats, clan/CT bonuses and kill tracking.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage:WaitForChild("CombatConfig"))
local Progression = require(ReplicatedStorage:WaitForChild("ProgressionConfig"))
local PlayerData = require(ServerScriptService:WaitForChild("PlayerData"))
local ItemConfig = require(ReplicatedStorage:WaitForChild("ItemConfig"))
local Monetization = require(ReplicatedStorage:WaitForChild("MonetizationConfig"))

local Core = {}
Core.Config = Config

local remote = ReplicatedStorage:FindFirstChild("CombatRemote")
if not remote then
	remote = Instance.new("RemoteEvent")
	remote.Name = "CombatRemote"
	remote.Parent = ReplicatedStorage
end
Core.Remote = remote

local killedEvent = Instance.new("BindableEvent")
Core.Killed = killedEvent.Event -- (victimHumanoid, killerPlayer or nil, contributions {[Player] = damage})

---------------------------------------------------------------------
-- HIDDEN: Heavenly Restriction evolution (kills needed for each stage)
---------------------------------------------------------------------
local EVOLUTION_TECHNIQUE = "Heavenly Restriction"
local EVOLUTION_STAGES = { 30, 120, 350 }
local EVOLUTION_MESSAGES = {
	"Your body feels a little stronger...",
	"Your body is changing. You feel unstoppable.",
	"Your restriction has fully awakened.",
}

function Core.GetEvolutionStage(player)
	local data = PlayerData.Get(player)
	if not data or data.Technique ~= EVOLUTION_TECHNIQUE then
		return 0
	end
	local stage = 0
	for i, needed in EVOLUTION_STAGES do
		if (data.Evolution or 0) >= needed then
			stage = i
		end
	end
	return stage
end

function Core.AddEvolutionKill(player)
	local data = PlayerData.Get(player)
	if not data or data.Technique ~= EVOLUTION_TECHNIQUE then
		return
	end
	local before = Core.GetEvolutionStage(player)
	PlayerData.Increment(player, "Evolution", 1)
	local after = Core.GetEvolutionStage(player)
	if after > before then
		PlayerData.Notify(player, EVOLUTION_MESSAGES[after], Color3.fromRGB(230, 230, 230))
		if player.Character then
			Core.ApplyStats(player, player.Character, false)
		end
	end
end

---------------------------------------------------------------------
-- MODIFIERS (clan + technique + evolution)
---------------------------------------------------------------------
local ADDITIVE = { BlackFlashChance = true, JackpotChance = true, Lifesteal = true }

function Core.GetModifiers(player)
	local mods = {
		M1Damage = 1,
		AbilityDamage = 1,
		MaxHealth = 1,
		WalkSpeed = 1,
		MaxCE = 1,
		CERegen = 1,
		CECost = 1,
		DamageTaken = 1,
		LowHPDamage = 1,
		YenGain = 1,
		XPGain = 1,
		Tag_Gun = 1,
		Tag_Ranged = 1,
		Tag_Summon = 1,
		BlackFlashChance = 0,
		JackpotChance = 0,
		Lifesteal = 0,
		NoCE = false,
	}
	if not player then
		return mods
	end

	local sources = {
		Config.ClanBonuses[player:GetAttribute("Clan") or ""],
		Config.TechniqueBonuses[player:GetAttribute("Technique") or ""],
	}
	-- Equipped cursed tool
	local tool = ItemConfig.GetItem(player:GetAttribute("EquippedTool"))
	if tool and tool.Bonuses then
		table.insert(sources, tool.Bonuses)
	end
	-- Game passes
	for key, bonuses in Monetization.PassBonuses do
		if player:GetAttribute("Pass_" .. key) then
			table.insert(sources, bonuses)
		end
	end
	-- XP / Yen boosts from items
	local data = PlayerData.Get(player)
	if data and data.Boosts then
		local now = os.time()
		if (data.Boosts.XP or 0) > now then
			table.insert(sources, { XPGain = 2 })
		end
		if (data.Boosts.Yen or 0) > now then
			table.insert(sources, { YenGain = 2 })
		end
	end
	for _, source in sources do
		for key, value in source do
			if type(value) ~= "number" then
				mods[key] = value
			elseif ADDITIVE[key] then
				mods[key] = (mods[key] or 0) + value
			else
				mods[key] = (mods[key] or 1) * value
			end
		end
	end

	local stage = Core.GetEvolutionStage(player)
	if stage > 0 then
		mods.M1Damage *= 1 + 0.12 * stage
		mods.AbilityDamage *= 1 + 0.1 * stage
		mods.MaxHealth *= 1 + 0.1 * stage
		mods.WalkSpeed *= 1 + 0.04 * stage
	end
	return mods
end

function Core.GetLevel(player)
	return player and (player:GetAttribute("Level") or 1) or 1
end

---------------------------------------------------------------------
-- BUFFS
---------------------------------------------------------------------
local buffs = setmetatable({}, { __mode = "k" }) -- [character] = { {DamageMult, SpeedMult, DamageTaken, Expires} }

function Core.BuffMult(character, key)
	local list = buffs[character]
	if not list then
		return 1
	end
	local now = os.clock()
	local mult = 1
	for _, buff in list do
		if buff.Expires > now then
			mult *= buff[key] or 1
		end
	end
	return mult
end

---------------------------------------------------------------------
-- STATE HELPERS
---------------------------------------------------------------------
local function serverNow()
	return workspace:GetServerTimeNow()
end

function Core.IsStunned(character)
	return (character:GetAttribute("StunnedUntil") or 0) > serverNow()
end

function Core.RefreshMovement(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	if Core.IsStunned(character) then
		humanoid.WalkSpeed = Config.StunWalkSpeed
		humanoid.JumpHeight = 0
	elseif character:GetAttribute("Blocking") then
		humanoid.WalkSpeed = Config.BlockWalkSpeed
		humanoid.JumpHeight = 0
	else
		local base = character:GetAttribute("BaseWalkSpeed") or Config.WalkSpeed
		humanoid.WalkSpeed = base * Core.BuffMult(character, "SpeedMult")
		humanoid.JumpHeight = Config.JumpHeight
	end
end

function Core.AddBuff(character, buff, duration, color)
	buffs[character] = buffs[character] or {}
	local entry = {
		DamageMult = buff.DamageMult,
		SpeedMult = buff.SpeedMult,
		DamageTaken = buff.DamageTaken,
		Expires = os.clock() + duration,
	}
	table.insert(buffs[character], entry)
	Core.RefreshMovement(character)

	local aura = Instance.new("Highlight")
	aura.Name = "BuffAura"
	aura.FillColor = color or Color3.new(1, 1, 1)
	aura.OutlineColor = color or Color3.new(1, 1, 1)
	aura.FillTransparency = 0.75
	aura.OutlineTransparency = 0.1
	aura.Parent = character
	Debris:AddItem(aura, duration)

	task.delay(duration + 0.05, function()
		local list = buffs[character]
		if list then
			local index = table.find(list, entry)
			if index then
				table.remove(list, index)
			end
		end
		if character.Parent then
			Core.RefreshMovement(character)
		end
	end)
end

function Core.Stun(character, duration)
	if duration <= 0 then
		return
	end
	local untilTime = math.max(character:GetAttribute("StunnedUntil") or 0, serverNow() + duration)
	character:SetAttribute("StunnedUntil", untilTime)
	Core.RefreshMovement(character)
	task.delay(duration + 0.05, function()
		if character.Parent then
			Core.RefreshMovement(character)
		end
	end)
end

function Core.SetBlocking(character, blocking)
	character:SetAttribute("Blocking", blocking)
	Core.RefreshMovement(character)
end

-- Pushes a character with the given velocity for a moment
function Core.Push(root, velocity, duration)
	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local mover = Instance.new("LinearVelocity")
	mover.Attachment0 = attachment
	mover.MaxForce = math.huge
	mover.VectorVelocity = velocity
	mover.Parent = root
	Debris:AddItem(mover, duration or 0.2)
	Debris:AddItem(attachment, duration or 0.2)
end

function Core.GetAlive(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return character, humanoid, root
	end
	return nil
end

---------------------------------------------------------------------
-- STATS
---------------------------------------------------------------------
function Core.ApplyStats(player, character, fullHeal)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local mods = Core.GetModifiers(player)
	local level = Core.GetLevel(player)

	local newMax = (Config.BaseHealth + (level - 1) * Progression.HealthPerLevel) * mods.MaxHealth
	local ratio = humanoid.MaxHealth > 0 and humanoid.Health / humanoid.MaxHealth or 1
	humanoid.MaxHealth = newMax
	humanoid.Health = (fullHeal and newMax) or math.max(1, newMax * ratio)

	character:SetAttribute("BaseWalkSpeed", Config.WalkSpeed * mods.WalkSpeed)

	local maxCE = mods.NoCE and 0 or (Config.MaxCE + (level - 1) * Progression.CEPerLevel) * mods.MaxCE
	character:SetAttribute("MaxCE", maxCE)
	local currentCE = character:GetAttribute("CE")
	character:SetAttribute("CE", (fullHeal or currentCE == nil) and maxCE or math.min(currentCE, maxCE))

	Core.RefreshMovement(character)
end

function Core.SpendCE(player, character, amount)
	local mods = Core.GetModifiers(player)
	if mods.NoCE then
		return true -- Heavenly Restriction uses no cursed energy
	end
	local cost = amount * mods.CECost
	local ce = character:GetAttribute("CE") or 0
	if ce < cost then
		return false
	end
	character:SetAttribute("CE", ce - cost)
	return true
end

---------------------------------------------------------------------
-- TARGETING
---------------------------------------------------------------------
local function collectHumanoids(parts, exclude)
	local seen, list = {}, {}
	for _, part in parts do
		local model = part:FindFirstAncestorOfClass("Model")
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		if
			humanoid
			and model ~= exclude
			and not model:GetAttribute("IsNPC")
			and humanoid.Health > 0
			and not seen[humanoid]
			and model:FindFirstChild("HumanoidRootPart")
		then
			seen[humanoid] = true
			table.insert(list, humanoid)
		end
	end
	return list
end

local function overlapParams(exclude)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude and { exclude } or {}
	return params
end

function Core.TargetsInBox(cframe, size, exclude)
	return collectHumanoids(workspace:GetPartBoundsInBox(cframe, size, overlapParams(exclude)), exclude)
end

function Core.TargetsInRadius(position, radius, exclude)
	return collectHumanoids(workspace:GetPartBoundsInRadius(position, radius, overlapParams(exclude)), exclude)
end

---------------------------------------------------------------------
-- KILL TRACKING
---------------------------------------------------------------------
local contributions = setmetatable({}, { __mode = "k" }) -- [Humanoid] = { [Player] = damage }
local lastHitter = setmetatable({}, { __mode = "k" }) -- [Humanoid] = Player
local watching = setmetatable({}, { __mode = "k" })

local function watchDeath(humanoid)
	if watching[humanoid] then
		return
	end
	watching[humanoid] = true
	humanoid.Died:Connect(function()
		local credit = contributions[humanoid] or {}
		local killer = lastHitter[humanoid]
		contributions[humanoid] = nil
		lastHitter[humanoid] = nil
		killedEvent:Fire(humanoid, killer, credit)
	end)
end

---------------------------------------------------------------------
-- EFFECTS
---------------------------------------------------------------------
function Core.FX(...)
	remote:FireAllClients(...)
end

---------------------------------------------------------------------
-- DAMAGE
---------------------------------------------------------------------
--[[
	source = {
		Player = Player or nil,        -- who is attacking (nil for curses)
		Character = Model,              -- attacker's character / curse model
		Kind = "M1" | "Ability" | "Domain" | "Enemy",
		Tags = { "Gun", ... } or nil,
		IsFinal = true/false,           -- M1 4th hit: breaks block
	}
	opts = {
		Stun = seconds,
		Knockback = Vector3 velocity or nil,
		IgnoreBlock = true/false,
	}
]]
function Core.DealDamage(source, targetHumanoid, baseDamage, opts)
	opts = opts or {}
	if not targetHumanoid or targetHumanoid.Health <= 0 then
		return 0
	end
	local targetChar = targetHumanoid.Parent
	local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
	if not targetRoot or targetChar == source.Character then
		return 0
	end
	if targetChar:FindFirstChildOfClass("ForceField") then
		return 0
	end

	local attackerRoot = source.Character and source.Character:FindFirstChild("HumanoidRootPart")
	local attacker = source.Player
	local damage = baseDamage
	local kind = source.IsFinal and "Final" or "Hit"
	local stun = opts.Stun or 0
	local knockback = opts.Knockback

	-- Attacker bonuses
	if attacker then
		local mods = Core.GetModifiers(attacker)
		damage *= 1 + (Core.GetLevel(attacker) - 1) * Progression.DamagePerLevel
		if source.Kind == "M1" then
			damage *= mods.M1Damage
			if mods.BlackFlashChance > 0 and math.random() < mods.BlackFlashChance then
				damage *= 2.5
				kind = "BlackFlash"
				stun = math.max(stun, 1)
				if attackerRoot then
					knockback = (targetRoot.Position - attackerRoot.Position).Unit * 60 + Vector3.new(0, 15, 0)
				end
			end
		else
			damage *= mods.AbilityDamage
			for _, tag in source.Tags or {} do
				damage *= mods["Tag_" .. tag] or 1
			end
		end
		local attackerHumanoid = source.Character and source.Character:FindFirstChildOfClass("Humanoid")
		if attackerHumanoid and attackerHumanoid.Health / attackerHumanoid.MaxHealth < 0.3 then
			damage *= mods.LowHPDamage
		end
	end
	if source.Character then
		damage *= Core.BuffMult(source.Character, "DamageMult")
	end

	-- Target defenses
	local targetPlayer = Players:GetPlayerFromCharacter(targetChar)
	if targetPlayer then
		damage *= Core.GetModifiers(targetPlayer).DamageTaken
	end
	damage *= Core.BuffMult(targetChar, "DamageTaken")

	-- Block (only from the front)
	local blocked = false
	if not opts.IgnoreBlock and targetChar:GetAttribute("Blocking") and attackerRoot then
		local toAttacker = attackerRoot.Position - targetRoot.Position
		if toAttacker.Magnitude > 0 and targetRoot.CFrame.LookVector:Dot(toAttacker.Unit) > 0 then
			if source.IsFinal then
				kind = "GuardBreak"
				Core.SetBlocking(targetChar, false)
				Core.Stun(targetChar, Config.GuardBreakStun)
			else
				kind = "Block"
				blocked = true
				damage *= 1 - Config.BlockReduction
			end
		end
	end

	if not blocked and kind ~= "GuardBreak" then
		Core.Stun(targetChar, stun)
		if knockback and knockback.Magnitude > 0 then
			Core.Push(targetRoot, knockback, 0.2)
		end
	end

	damage = math.floor(damage * 10 + 0.5) / 10
	targetHumanoid:TakeDamage(damage)

	-- Kill credit
	if attacker then
		watchDeath(targetHumanoid)
		contributions[targetHumanoid] = contributions[targetHumanoid] or {}
		contributions[targetHumanoid][attacker] = (contributions[targetHumanoid][attacker] or 0) + damage
		lastHitter[targetHumanoid] = attacker
	elseif targetPlayer then
		watchDeath(targetHumanoid)
	end

	-- Healing bonuses
	if attacker and source.Character then
		local attackerHumanoid = source.Character:FindFirstChildOfClass("Humanoid")
		local mods = Core.GetModifiers(attacker)
		if attackerHumanoid and attackerHumanoid.Health > 0 then
			if mods.Lifesteal > 0 then
				attackerHumanoid.Health = math.min(attackerHumanoid.MaxHealth, attackerHumanoid.Health + damage * mods.Lifesteal)
			end
			if mods.JackpotChance > 0 and math.random() < mods.JackpotChance then
				attackerHumanoid.Health = math.min(attackerHumanoid.MaxHealth, attackerHumanoid.Health + attackerHumanoid.MaxHealth * 0.12)
				remote:FireClient(attacker, "Damage", attackerRoot and attackerRoot.Position or targetRoot.Position, 0, "Jackpot")
			end
		end
	end

	remote:FireAllClients("HitFX", targetRoot.Position, kind)
	if attacker then
		remote:FireClient(attacker, "Damage", targetRoot.Position, damage, kind)
	end
	return damage
end

---------------------------------------------------------------------
-- PLACING MODELS ON THE GROUND (curses, NPCs, dummies)
---------------------------------------------------------------------
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true -- see-through spawn markers don't count as ground

-- Returns the ground position under `position`, or nil if there's nothing below
function Core.FindGround(position, ignore)
	local list = {}
	for _, name in { "Curses", "NPCs", "TrainingDummies", "AbilityEffects" } do
		local folder = workspace:FindFirstChild(name)
		if folder then
			table.insert(list, folder)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	if ignore then
		table.insert(list, ignore)
	end
	groundParams.FilterDescendantsInstances = list
	local result = workspace:Raycast(position + Vector3.new(0, 100, 0), Vector3.new(0, -1000, 0), groundParams)
	return result and result.Position or nil
end

-- Moves a model so its feet stand on the ground under `position`. Returns the ground position.
function Core.PlaceOnGround(model, position, rotation)
	rotation = rotation or CFrame.identity
	model:PivotTo(CFrame.new(position) * rotation)
	local ground = Core.FindGround(position, model)
	if not ground then
		return position
	end
	local boxCFrame, size = model:GetBoundingBox()
	local feetToPivot = model:GetPivot().Position.Y - (boxCFrame.Position.Y - size.Y / 2)
	model:PivotTo(CFrame.new(ground.X, ground.Y + feetToPivot + 0.05, ground.Z) * rotation)
	return ground
end

return Core
