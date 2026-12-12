-- CombatServer (Script, ServerScriptService)
-- M1 combo, block, Z/X/C/V cursed technique moves, domain expansions, PvP rewards, training dummies.
-- The damage maths lives in CombatCore; move numbers live in ReplicatedStorage.AbilityConfig.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local Core = require(ServerScriptService:WaitForChild("CombatCore"))
local PlayerData = require(ServerScriptService:WaitForChild("PlayerData"))
local AbilityConfig = require(ReplicatedStorage:WaitForChild("AbilityConfig"))
local Progression = require(ReplicatedStorage:WaitForChild("ProgressionConfig"))

local Config = Core.Config
local remote = Core.Remote

local effectsFolder = workspace:FindFirstChild("AbilityEffects") or Instance.new("Folder")
effectsFolder.Name = "AbilityEffects"
effectsFolder.Parent = workspace

local states = {} -- [Player] = { Combo, LastM1, NextM1, Cooldowns = {}, Busy }

---------------------------------------------------------------------
-- HELPERS
---------------------------------------------------------------------
local function flat(vector)
	local v = vector * Vector3.new(1, 0, 1)
	return v.Magnitude > 0.001 and v.Unit or Vector3.new(0, 0, -1)
end

local function knockbackFrom(fromPosition, targetHumanoid, power)
	local root = targetHumanoid.Parent:FindFirstChild("HumanoidRootPart")
	if not root or not power or power == 0 then
		return nil
	end
	local direction = flat(root.Position - fromPosition)
	return direction * power + Vector3.new(0, math.abs(power) * 0.3, 0)
end

local function ultimateUnlocked(player)
	if Progression.UnlockEverythingInStudio and RunService:IsStudio() then
		return true
	end
	return Core.GetLevel(player) >= Progression.UltimateUnlockLevel
end

-- Plain glowing part used for effects; fades out and deletes itself
local function effectPart(props)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = props.Material or Enum.Material.Neon
	part.Shape = props.Shape or Enum.PartType.Block
	part.Color = props.Color or Color3.new(1, 1, 1)
	part.Transparency = props.Transparency or 0.2
	part.Size = props.Size or Vector3.one
	part.CFrame = props.CFrame or CFrame.new()
	part.Parent = effectsFolder
	if props.Life then
		local tween = TweenService:Create(part, TweenInfo.new(props.Life), {
			Transparency = 1,
			Size = props.EndSize or part.Size,
		})
		tween:Play()
		Debris:AddItem(part, props.Life + 0.05)
	end
	return part
end

local function burst(position, radius, color, life)
	effectPart({
		Shape = Enum.PartType.Ball,
		Color = color,
		Size = Vector3.one * 2,
		EndSize = Vector3.one * radius * 2,
		CFrame = CFrame.new(position),
		Transparency = 0.35,
		Life = life or 0.35,
	})
end

---------------------------------------------------------------------
-- MOVE TYPES
-- each gets (player, character, root, move) and runs after the wind-up
---------------------------------------------------------------------
local function source(player, character, move, kind)
	return { Player = player, Character = character, Kind = kind or "Ability", Tags = move.Tags }
end

local MoveTypes = {}

function MoveTypes.Melee(player, character, root, move)
	local range, width = move.Range or 7, move.Width or 5
	local boxCFrame = root.CFrame * CFrame.new(0, 0, -range / 2)
	effectPart({
		Color = move.Color,
		Size = Vector3.new(width, 0.4, range),
		EndSize = Vector3.new(width * 1.3, 0.1, range * 1.1),
		CFrame = boxCFrame * CFrame.Angles(0, 0, math.rad(math.random(-35, 35))),
		Transparency = 0.15,
		Life = 0.25,
	})
	for _, target in Core.TargetsInBox(boxCFrame, Vector3.new(width, 6, range), character) do
		local knock = move.Knockback and root.CFrame.LookVector * move.Knockback + Vector3.new(0, move.Knockback * 0.3, 0)
		Core.DealDamage(source(player, character, move), target, move.Damage, { Stun = move.Stun, Knockback = knock })
	end
end

function MoveTypes.AoE(player, character, root, move)
	local center = root.Position + root.CFrame.LookVector * (move.Offset or 0)
	burst(center, move.Radius, move.Color, 0.45)
	for _, target in Core.TargetsInRadius(center, move.Radius, character) do
		Core.DealDamage(source(player, character, move), target, move.Damage, {
			Stun = move.Stun,
			Knockback = knockbackFrom(center, target, move.Knockback),
		})
	end
end

function MoveTypes.Dash(player, character, root, move)
	local duration = 0.25
	local direction = flat(root.CFrame.LookVector)
	Core.Push(root, direction * ((move.Distance or 25) / duration), duration)
	-- Trail while dashing
	local trail = effectPart({
		Shape = Enum.PartType.Ball,
		Color = move.Color,
		Size = Vector3.one * 4,
		CFrame = root.CFrame,
		Transparency = 0.5,
	})
	local start = os.clock()
	while os.clock() - start < duration and root.Parent do
		trail.CFrame = root.CFrame
		task.wait()
	end
	trail:Destroy()
	if not root.Parent then
		return
	end
	MoveTypes.AoE(player, character, root, {
		Radius = move.Radius or 8,
		Offset = 2,
		Damage = move.Damage,
		Stun = move.Stun,
		Knockback = move.Knockback,
		Color = move.Color,
		Tags = move.Tags,
	})
end

function MoveTypes.Buff(_, character, _, move)
	Core.AddBuff(character, move, move.Duration or 10, move.Color)
	burst(character:GetPivot().Position, 7, move.Color, 0.5)
end

function MoveTypes.Swap(player, character, root, move)
	local best, bestDistance = nil, move.Range or 60
	for _, target in Core.TargetsInRadius(root.Position, move.Range or 60, character) do
		local targetRoot = target.Parent.HumanoidRootPart
		local offset = targetRoot.Position - root.Position
		if offset.Magnitude < bestDistance and root.CFrame.LookVector:Dot(offset.Unit) > 0.4 then
			best, bestDistance = target, offset.Magnitude
		end
	end
	if not best then
		return
	end
	local targetChar = best.Parent
	local myCFrame, theirCFrame = character:GetPivot(), targetChar:GetPivot()
	burst(myCFrame.Position, 4, move.Color, 0.25)
	burst(theirCFrame.Position, 4, move.Color, 0.25)
	character:PivotTo(theirCFrame)
	targetChar:PivotTo(myCFrame)
	Core.DealDamage(source(player, character, move), best, move.Damage, { Stun = move.Stun, IgnoreBlock = true })
end

local function fireProjectile(player, character, move, origin, direction)
	local speed, range, radius = move.Speed or 120, move.Range or 100, move.Radius or 1
	local part = effectPart({
		Shape = Enum.PartType.Ball,
		Color = move.Color,
		Size = Vector3.one * radius * 2,
		CFrame = CFrame.new(origin),
		Transparency = 0.1,
	})
	local light = Instance.new("PointLight")
	light.Color = move.Color or Color3.new(1, 1, 1)
	light.Range = radius * 6 + 4
	light.Parent = part

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { character, effectsFolder }

	local position, travelled, hit = origin, 0, {}
	local function explode(at)
		burst(at, move.Explosion or radius * 2, move.Color, 0.35)
		if move.Explosion then
			for _, target in Core.TargetsInRadius(at, move.Explosion, character) do
				if not hit[target] then
					hit[target] = true
					Core.DealDamage(source(player, character, move), target, move.Damage, {
						Stun = move.Stun,
						Knockback = knockbackFrom(at, target, move.Knockback),
					})
				end
			end
		end
	end

	while travelled < range do
		local dt = RunService.Heartbeat:Wait()
		local step = math.min(speed * dt, range - travelled)
		local wall = workspace:Raycast(position, direction * step, rayParams)
		local nextPosition = wall and wall.Position or position + direction * step
		travelled += step

		local stop = false
		for _, target in Core.TargetsInRadius(nextPosition, radius + 1, character) do
			if not hit[target] then
				if move.Explosion then
					explode(nextPosition)
					stop = true
					break
				end
				hit[target] = true
				local knock = move.Knockback and direction * move.Knockback + Vector3.new(0, move.Knockback * 0.3, 0)
				Core.DealDamage(source(player, character, move), target, move.Damage, { Stun = move.Stun, Knockback = knock })
				if not move.Pierce then
					stop = true
					break
				end
			end
		end

		position = nextPosition
		part.CFrame = CFrame.new(position)
		if stop then
			break
		end
		if wall and not (wall.Instance and wall.Instance.Parent and wall.Instance.Parent:FindFirstChildOfClass("Humanoid")) then
			if move.Explosion then
				explode(position)
			end
			break
		end
	end
	if travelled >= range and move.Explosion then
		explode(position)
	end
	part:Destroy()
end

function MoveTypes.Projectile(player, character, root, move)
	local count = move.Count or 1
	local spread = move.Spread or 0
	local origin = root.Position + root.CFrame.LookVector * 2.5
	for i = 1, count do
		local angle = count > 1 and (i - (count + 1) / 2) * spread / (count - 1) * 2 or 0
		local direction = (root.CFrame * CFrame.Angles(0, math.rad(angle), 0)).LookVector
		task.spawn(fireProjectile, player, character, move, origin, direction)
	end
end

local activeDomains = {} -- [character] = dome part

function MoveTypes.Domain(player, character, root, move)
	local center = root.Position
	local radius, duration = move.Radius or 40, move.Duration or 8

	-- Domain clash: casting inside someone else's domain shatters both
	for otherCharacter, otherDome in activeDomains do
		if otherCharacter ~= character and (otherDome.Position - center).Magnitude < radius then
			PlayerData.NotifyAll("DOMAIN CLASH!", Color3.fromRGB(255, 255, 255))
			otherDome:SetAttribute("Broken", true)
			burst(center, radius, move.Color, 0.8)
			return
		end
	end

	local dome = effectPart({
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.ForceField,
		Color = move.Color,
		Size = Vector3.one * 4,
		CFrame = CFrame.new(center),
		Transparency = 0,
	})
	TweenService:Create(dome, TweenInfo.new(0.6), { Size = Vector3.one * radius * 2 }):Play()
	local floor = effectPart({
		Shape = Enum.PartType.Cylinder,
		Color = move.Color,
		Size = Vector3.new(0.3, radius * 2, radius * 2),
		CFrame = CFrame.new(center - Vector3.new(0, 2.8, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Transparency = 0.4,
	})
	activeDomains[character] = dome
	Core.AddBuff(character, { DamageMult = move.DamageMult or 1.25 }, duration, move.Color)
	if player then
		PlayerData.NotifyAll(player.DisplayName .. ": DOMAIN EXPANSION — " .. string.upper(move.Name), move.Color)
	end

	local elapsed = 0
	while elapsed < duration and not dome:GetAttribute("Broken") do
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not character.Parent or not humanoid or humanoid.Health <= 0 then
			break
		end
		for _, target in Core.TargetsInRadius(center, radius, character) do
			Core.DealDamage(
				source(player, character, move, "Domain"),
				target,
				move.TickDamage or 8,
				{ Stun = (move.TickRate or 0.5) + 0.1, IgnoreBlock = true }
			)
		end
		elapsed += task.wait(move.TickRate or 0.5)
	end

	activeDomains[character] = nil
	TweenService:Create(dome, TweenInfo.new(0.5), { Transparency = 1 }):Play()
	TweenService:Create(floor, TweenInfo.new(0.5), { Transparency = 1 }):Play()
	Debris:AddItem(dome, 0.6)
	Debris:AddItem(floor, 0.6)
end

---------------------------------------------------------------------
-- ACTIONS FROM THE CLIENT
---------------------------------------------------------------------
local function onM1(player)
	local character, _, root = Core.GetAlive(player)
	local state = states[player]
	if not character or not state or state.Busy or Core.IsStunned(character) or character:GetAttribute("Blocking") then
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
		if player.Character ~= character or not Core.GetAlive(player) or Core.IsStunned(character) then
			return
		end
		local boxCFrame = root.CFrame * CFrame.new(0, 0, -Config.HitboxOffset)
		for _, target in Core.TargetsInBox(boxCFrame, Config.HitboxSize, character) do
			local knock = nil
			if isFinal then
				local targetRoot = target.Parent.HumanoidRootPart
				knock = flat(targetRoot.Position - root.Position) * Config.KnockbackSpeed
					+ Vector3.new(0, Config.KnockbackUp, 0)
			end
			Core.DealDamage(
				{ Player = player, Character = character, Kind = "M1", IsFinal = isFinal },
				target,
				isFinal and Config.FinalHitDamage or Config.M1Damage,
				{ Stun = isFinal and Config.FinalHitStun or Config.HitStun, Knockback = knock }
			)
		end
	end)
end

local function onBlock(player, wantsBlock)
	if type(wantsBlock) ~= "boolean" then
		return
	end
	local character = Core.GetAlive(player)
	if not character then
		return
	end
	if wantsBlock and Core.IsStunned(character) then
		return
	end
	Core.SetBlocking(character, wantsBlock)
end

local function fail(player, message)
	remote:FireClient(player, "AbilityFail", message)
end

local function onAbility(player, slot)
	if type(slot) ~= "number" or slot ~= slot then
		return
	end
	slot = math.floor(slot)
	local character, _, root = Core.GetAlive(player)
	local state = states[player]
	if not character or not state then
		return
	end

	local moves = AbilityConfig.GetMoves(player:GetAttribute("Technique"))
	if not moves then
		fail(player, "Spin a Cursed Technique first!")
		return
	end
	local move = moves[slot]
	if not move then
		fail(player, "Your technique has no move on that key.")
		return
	end
	local runner = MoveTypes[move.Type]
	if not runner then
		warn("[Combat] Unknown move type: " .. tostring(move.Type))
		return
	end
	if move.Ultimate and not ultimateUnlocked(player) then
		fail(player, "Ultimate unlocks at level " .. Progression.UltimateUnlockLevel)
		return
	end
	if state.Busy or Core.IsStunned(character) or character:GetAttribute("Blocking") then
		return
	end
	local now = os.clock()
	if (state.Cooldowns[slot] or 0) > now then
		return
	end
	if not Core.SpendCE(player, character, move.CE or 0) then
		fail(player, "Not enough cursed energy!")
		return
	end

	state.Cooldowns[slot] = now + (move.Cooldown or 5)
	state.Busy = true
	remote:FireClient(player, "AbilityStart", slot, move.Cooldown or 5)

	task.spawn(function()
		task.wait(move.Windup or 0.2)
		state.Busy = false
		-- Getting stunned during the wind-up cancels the move (ultimates can't be cancelled)
		if player.Character ~= character or not Core.GetAlive(player) then
			return
		end
		if Core.IsStunned(character) and not move.Ultimate then
			return
		end
		local ok, err = pcall(runner, player, character, root, move)
		if not ok then
			warn("[Combat] " .. move.Name .. " errored: " .. tostring(err))
		end
	end)
end

remote.OnServerEvent:Connect(function(player, action, ...)
	if action == "M1" then
		onM1(player)
	elseif action == "Block" then
		onBlock(player, ...)
	elseif action == "Ability" then
		onAbility(player, ...)
	end
end)

---------------------------------------------------------------------
-- PLAYERS
---------------------------------------------------------------------
local function onCharacterAdded(player, character)
	character:WaitForChild("Humanoid")
	local old = states[player]
	-- Cooldowns carry over through death so you can't reset them by resetting
	states[player] = { Combo = 0, LastM1 = 0, NextM1 = 0, Cooldowns = old and old.Cooldowns or {}, Busy = false }
	Core.ApplyStats(player, character, true)
end

local function onPlayerAdded(player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	end
	-- Clan / CT / level can load or change after spawning
	for _, attribute in { "Clan", "Technique", "Level", "EquippedTool" } do
		player:GetAttributeChangedSignal(attribute):Connect(function()
			if player.Character then
				Core.ApplyStats(player, player.Character, attribute ~= "Level")
			end
		end)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
end)

-- PvP rewards
Core.Killed:Connect(function(victimHumanoid, killer)
	local victim = Players:GetPlayerFromCharacter(victimHumanoid.Parent)
	if not victim or not killer or killer == victim or killer.Parent ~= Players then
		return
	end
	local mods = Core.GetModifiers(killer)
	local xp = (Progression.PvPKillXP + Progression.PvPKillXPPerLevel * Core.GetLevel(victim)) * mods.XPGain
	local yen = Progression.PvPKillYen * mods.YenGain
	PlayerData.AddXP(killer, xp)
	PlayerData.AddYen(killer, yen)
	PlayerData.Increment(killer, "Kills", 1)
	PlayerData.FireEvent(killer, "PvPKill", victim)
	Core.AddEvolutionKill(killer)
	PlayerData.Notify(
		killer,
		string.format("Defeated %s  +%d XP  +¥%d", victim.DisplayName, xp, yen),
		Color3.fromRGB(255, 120, 120)
	)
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
					local regen = Config.CERegen * Core.GetModifiers(player).CERegen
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
		Enum.HumanoidRigType.R6
	)
	if not ok then
		warn("[Combat] Couldn't create training dummy:", model)
		return
	end

	model.Name = "Training Dummy"
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	humanoid.MaxHealth = Config.DummyHealth
	humanoid.Health = Config.DummyHealth
	Core.PlaceOnGround(model, position, CFrame.lookAt(Vector3.zero, Vector3.new(0, 0, 1)))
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
