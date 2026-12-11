-- CombatServer (Script) — put in ServerScriptService
-- Damage, hitboxes, stun, block and stats all happen here so exploiters can't fake them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

-- Built-in copy of CombatConfig, used if the real one is missing or broken
local function defaultConfig()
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
end

-- Load CombatConfig, falling back to the built-in settings if it's missing or broken
local configProblem = nil
local function loadConfig()
	local Defaults = defaultConfig()
	local found = {}
	for _, child in ReplicatedStorage:GetChildren() do
		if child.Name == "CombatConfig" then
			table.insert(found, child)
		end
	end
	if #found == 0 then
		local waited = ReplicatedStorage:WaitForChild("CombatConfig", 10)
		if waited then
			found = { waited }
		end
	end
	if #found == 0 then
		configProblem = "No ModuleScript named 'CombatConfig' in ReplicatedStorage. Using built-in settings."
		return Defaults
	end
	if #found > 1 then
		configProblem = ("There are %d things named 'CombatConfig' in ReplicatedStorage. Delete all but one. "
			.. "Using built-in settings until then."):format(#found)
		return Defaults
	end
	local module = found[1]
	if not module:IsA("ModuleScript") then
		configProblem = "'CombatConfig' in ReplicatedStorage is a " .. module.ClassName .. ", it must be a ModuleScript. Using built-in settings."
		return Defaults
	end
	local ok, result = pcall(require, module)
	if not ok or type(result) ~= "table" then
		configProblem = "CombatConfig has a mistake in it, so built-in settings are being used (combat still works). "
			.. "To find the mistake: open CombatConfig and look for red underlines."
		return Defaults
	end
	-- Fill in anything missing from the real config with the built-in values
	for key, value in Defaults do
		if result[key] == nil then
			result[key] = value
		end
	end
	return result
end

local Config = loadConfig()
if configProblem then
	warn("[Combat] " .. configProblem)
end

local remote = Instance.new("RemoteEvent")
remote.Name = "CombatRemote"
remote.Parent = ReplicatedStorage

local states = {} -- [Player] = { Combo, LastM1, NextM1 }

local function serverNow()
	return workspace:GetServerTimeNow()
end

---------------------------------------------------------------------
-- STATS
---------------------------------------------------------------------
local function getModifiers(player)
	local mods = { M1Damage = 1, MaxHealth = 1, WalkSpeed = 1, CERegen = 1, MaxCE = 1, LowHPDamage = 1, NoCE = false }
	if not player then
		return mods
	end
	local sources = {
		Config.ClanBonuses[player:GetAttribute("Clan") or ""],
		Config.TechniqueBonuses[player:GetAttribute("Technique") or ""],
	}
	for _, source in sources do
		for key, value in source do
			if type(value) == "number" then
				mods[key] = (mods[key] or 1) * value
			else
				mods[key] = value
			end
		end
	end
	return mods
end

local function isStunned(character)
	return (character:GetAttribute("StunnedUntil") or 0) > serverNow()
end

local function refreshMovement(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	if isStunned(character) then
		humanoid.WalkSpeed = Config.StunWalkSpeed
		humanoid.JumpHeight = 0
	elseif character:GetAttribute("Blocking") then
		humanoid.WalkSpeed = Config.BlockWalkSpeed
		humanoid.JumpHeight = 0
	else
		humanoid.WalkSpeed = character:GetAttribute("BaseWalkSpeed") or Config.WalkSpeed
		humanoid.JumpHeight = Config.JumpHeight
	end
end

local function applyStats(player, character, fullHeal)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local mods = getModifiers(player)

	local newMax = Config.BaseHealth * mods.MaxHealth
	local ratio = humanoid.MaxHealth > 0 and humanoid.Health / humanoid.MaxHealth or 1
	humanoid.MaxHealth = newMax
	humanoid.Health = fullHeal and newMax or newMax * ratio

	character:SetAttribute("BaseWalkSpeed", Config.WalkSpeed * mods.WalkSpeed)

	local maxCE = mods.NoCE and 0 or Config.MaxCE * mods.MaxCE
	character:SetAttribute("MaxCE", maxCE)
	local currentCE = character:GetAttribute("CE")
	character:SetAttribute("CE", (fullHeal or currentCE == nil) and maxCE or math.min(currentCE, maxCE))

	refreshMovement(character)
end

---------------------------------------------------------------------
-- COMBAT HELPERS
---------------------------------------------------------------------
local function stun(character, duration)
	local untilTime = math.max(character:GetAttribute("StunnedUntil") or 0, serverNow() + duration)
	character:SetAttribute("StunnedUntil", untilTime)
	refreshMovement(character)
	task.delay(duration + 0.05, function()
		if character.Parent then
			refreshMovement(character)
		end
	end)
end

local function setBlocking(character, blocking)
	character:SetAttribute("Blocking", blocking)
	refreshMovement(character)
end

local function knockback(targetRoot, direction)
	local attachment = Instance.new("Attachment")
	attachment.Parent = targetRoot
	local velocity = Instance.new("LinearVelocity")
	velocity.Attachment0 = attachment
	velocity.MaxForce = math.huge
	velocity.VectorVelocity = direction * Config.KnockbackSpeed + Vector3.new(0, Config.KnockbackUp, 0)
	velocity.Parent = targetRoot
	Debris:AddItem(velocity, 0.2)
	Debris:AddItem(attachment, 0.2)
end

local function getTargets(character, root)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local boxCFrame = root.CFrame * CFrame.new(0, 0, -Config.HitboxOffset)
	local parts = workspace:GetPartBoundsInBox(boxCFrame, Config.HitboxSize, params)

	local seen, targets = {}, {}
	for _, part in parts do
		local model = part:FindFirstAncestorOfClass("Model")
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 and not seen[humanoid] and model:FindFirstChild("HumanoidRootPart") then
			seen[humanoid] = true
			table.insert(targets, humanoid)
		end
	end
	return targets
end

local function hitTarget(attacker, attackerChar, attackerRoot, targetHumanoid, isFinal)
	local targetChar = targetHumanoid.Parent
	local targetRoot = targetChar:FindFirstChild("HumanoidRootPart")
	if not targetRoot then
		return
	end

	-- Damage with clan/CT bonuses
	local mods = getModifiers(attacker)
	local damage = (isFinal and Config.FinalHitDamage or Config.M1Damage) * mods.M1Damage
	local attackerHumanoid = attackerChar:FindFirstChildOfClass("Humanoid")
	if attackerHumanoid and attackerHumanoid.Health / attackerHumanoid.MaxHealth < 0.3 then
		damage *= mods.LowHPDamage
	end

	-- Blocking only works if the target is facing the attacker
	local toAttacker = attackerRoot.Position - targetRoot.Position
	local facing = toAttacker.Magnitude > 0 and targetRoot.CFrame.LookVector:Dot(toAttacker.Unit) > 0
	local kind

	if targetChar:GetAttribute("Blocking") and facing then
		if isFinal then
			kind = "GuardBreak"
			setBlocking(targetChar, false)
			stun(targetChar, Config.GuardBreakStun)
		else
			kind = "Block"
			damage *= 1 - Config.BlockReduction
		end
	else
		kind = isFinal and "Final" or "Hit"
		stun(targetChar, isFinal and Config.FinalHitStun or Config.HitStun)
		if isFinal then
			local direction = (targetRoot.Position - attackerRoot.Position) * Vector3.new(1, 0, 1)
			direction = direction.Magnitude > 0 and direction.Unit or attackerRoot.CFrame.LookVector
			knockback(targetRoot, direction)
		end
	end

	damage = math.floor(damage * 10 + 0.5) / 10
	targetHumanoid:TakeDamage(damage)
	remote:FireAllClients("HitFX", targetRoot.Position, kind)
	remote:FireClient(attacker, "Damage", targetRoot.Position, damage, kind)
end

---------------------------------------------------------------------
-- ACTIONS FROM THE CLIENT
---------------------------------------------------------------------
local function getAliveCharacter(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return character, humanoid, root
	end
	return nil
end

local function onM1(player)
	local character, _, root = getAliveCharacter(player)
	local state = states[player]
	if not character or not state or isStunned(character) or character:GetAttribute("Blocking") then
		return
	end

	local now = os.clock()
	if now < state.NextM1 then
		return
	end
	if now - state.LastM1 > Config.ComboResetTime or state.Combo >= Config.ComboLength then
		state.Combo = 0
	end
	state.Combo += 1
	state.LastM1 = now
	local isFinal = state.Combo == Config.ComboLength
	state.NextM1 = now + (isFinal and Config.FinalHitCooldown or Config.M1Cooldown)

	task.delay(Config.HitDelay, function()
		-- Getting hit during the wind-up cancels the punch
		if not getAliveCharacter(player) or player.Character ~= character or isStunned(character) then
			return
		end
		for _, target in getTargets(character, root) do
			hitTarget(player, character, root, target, isFinal)
		end
	end)
end

local function onBlock(player, wantsBlock)
	if type(wantsBlock) ~= "boolean" then
		return
	end
	local character = getAliveCharacter(player)
	if not character then
		return
	end
	if wantsBlock and isStunned(character) then
		return
	end
	setBlocking(character, wantsBlock)
end

remote.OnServerEvent:Connect(function(player, action, ...)
	if action == "M1" then
		onM1(player)
	elseif action == "Block" then
		onBlock(player, ...)
	end
end)

---------------------------------------------------------------------
-- PLAYERS
---------------------------------------------------------------------
local function onCharacterAdded(player, character)
	character:WaitForChild("Humanoid")
	states[player] = { Combo = 0, LastM1 = 0, NextM1 = 0 }
	applyStats(player, character, true)
end

local function onPlayerAdded(player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	end
	-- Clan / CT can load or change after spawning
	for _, attribute in { "Clan", "Technique" } do
		player:GetAttributeChangedSignal(attribute):Connect(function()
			if player.Character then
				applyStats(player, player.Character, false)
			end
		end)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
end)

-- Cursed energy regeneration
task.spawn(function()
	while true do
		local dt = task.wait(0.1)
		for _, player in Players:GetPlayers() do
			local character = player.Character
			if character then
				local maxCE = character:GetAttribute("MaxCE") or 0
				local ce = character:GetAttribute("CE") or 0
				if ce < maxCE then
					local regen = Config.CERegen * getModifiers(player).CERegen
					character:SetAttribute("CE", math.min(maxCE, ce + regen * dt))
				end
			end
		end
	end
end)

---------------------------------------------------------------------
-- TRAINING DUMMIES
---------------------------------------------------------------------
local dummyFolder

local function spawnDummy(position)
	local ok, model = pcall(
		Players.CreateHumanoidModelFromDescription,
		Players,
		Instance.new("HumanoidDescription"),
		Enum.HumanoidRigType.R15
	)
	if not ok then
		warn("[Combat] Couldn't create training dummy:", model)
		return
	end

	model.Name = "Training Dummy"
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	humanoid.MaxHealth = Config.DummyHealth
	humanoid.Health = Config.DummyHealth
	model:PivotTo(CFrame.lookAt(position, position + Vector3.new(0, 0, 1)))
	model.Parent = dummyFolder

	local root = model:FindFirstChild("HumanoidRootPart")
	if root then
		pcall(root.SetNetworkOwner, root, nil)
	end

	-- Heal back to full after 3 seconds without being hit
	local lastHit = 0
	humanoid.HealthChanged:Connect(function(health)
		if health < humanoid.MaxHealth then
			lastHit = os.clock()
		end
	end)
	task.spawn(function()
		while model.Parent and humanoid.Health > 0 do
			task.wait(1)
			if humanoid.Health > 0 and os.clock() - lastHit > 3 then
				humanoid.Health = humanoid.MaxHealth
			end
		end
	end)

	humanoid.Died:Connect(function()
		task.wait(3)
		model:Destroy()
		spawnDummy(position)
	end)
end

if Config.SpawnTrainingDummies then
	dummyFolder = workspace:FindFirstChild("TrainingDummies") or Instance.new("Folder")
	dummyFolder.Name = "TrainingDummies"
	dummyFolder.Parent = workspace
	for _, position in Config.DummyPositions do
		task.spawn(spawnDummy, position)
	end
end
