-- EnemyServer (Script, ServerScriptService)
-- Spawns cursed spirits, runs their AI, and pays XP + Yen to everyone who helped kill them.
-- Numbers live in ReplicatedStorage.EnemyConfig.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Core = require(ServerScriptService:WaitForChild("CombatCore"))
local PlayerData = require(ServerScriptService:WaitForChild("PlayerData"))
local EnemyConfig = require(ReplicatedStorage:WaitForChild("EnemyConfig"))

local AI_STEP = 0.2
local LEASH_MULTIPLIER = 2.2 -- chase this many times the aggro range from home before giving up
local MIN_SHARE = 0.1 -- deal at least 10% of a curse's health to get rewards (the killer always does)

local folder = workspace:FindFirstChild("Curses") or Instance.new("Folder")
folder.Name = "Curses"
folder.Parent = workspace

local enemies = {} -- [Model] = enemy state
local byHumanoid = {} -- [Humanoid] = enemy state

---------------------------------------------------------------------
-- HELPERS
---------------------------------------------------------------------
local function toAnimationId(id)
	if type(id) == "number" then
		return "rbxassetid://" .. id
	end
	if type(id) ~= "string" then
		return nil
	end
	local digits = string.match(id, "%d+")
	return digits and "rbxassetid://" .. digits or nil
end

local function loadAnimation(humanoid, id)
	local fullId = toAnimationId(id)
	if not fullId then
		return nil
	end
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local animation = Instance.new("Animation")
	animation.AnimationId = fullId
	local ok, track = pcall(animator.LoadAnimation, animator, animation)
	return ok and track or nil
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

local function groundAt(position)
	groundParams.FilterDescendantsInstances = { folder }
	local result = workspace:Raycast(position + Vector3.new(0, 60, 0), Vector3.new(0, -300, 0), groundParams)
	return result and result.Position or position
end

local function makeBillboard(model, info)
	local head = model:FindFirstChild("Head")
	local gui = Instance.new("BillboardGui")
	gui.Name = "CurseInfo"
	gui.Size = UDim2.fromOffset(160, 42)
	gui.StudsOffset = Vector3.new(0, 2.5, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = info.IsBoss and 250 or 90
	gui.Adornee = head
	gui.Parent = model

	local name = Instance.new("TextLabel")
	name.Size = UDim2.new(1, 0, 0, 20)
	name.BackgroundTransparency = 1
	name.Font = Enum.Font.GothamBlack
	name.TextScaled = true
	name.TextColor3 = info.Glow
	name.TextStrokeTransparency = 0.3
	name.Text = info.DisplayName .. "  [Lv " .. info.Level .. "]"
	name.Parent = gui

	local back = Instance.new("Frame")
	back.Position = UDim2.fromOffset(10, 26)
	back.Size = UDim2.new(1, -20, 0, 10)
	back.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	back.BorderSizePixel = 0
	back.Parent = gui
	Instance.new("UICorner", back).CornerRadius = UDim.new(1, 0)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(220, 50, 60)
	fill.BorderSizePixel = 0
	fill.Parent = back
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
	return fill
end

---------------------------------------------------------------------
-- SPAWNING
---------------------------------------------------------------------
local spawnCurse

local function buildModel(info)
	local ok, model = pcall(
		Players.CreateHumanoidModelFromDescription,
		Players,
		Instance.new("HumanoidDescription"),
		Enum.HumanoidRigType.R6
	)
	if not ok then
		warn("[Curses] Couldn't create curse model:", model)
		return nil
	end
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Color = info.Color
			item.Material = Enum.Material.SmoothPlastic
		elseif item:IsA("Decal") then
			item.Color3 = info.Glow -- glowing face
		elseif item:IsA("Accessory") or item:IsA("Clothing") or item:IsA("ShirtGraphic") then
			item:Destroy()
		end
	end
	local glow = Instance.new("Highlight")
	glow.FillTransparency = 0.85
	glow.FillColor = info.Glow
	glow.OutlineColor = info.Glow
	glow.OutlineTransparency = 0.2
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Parent = model
	if info.Scale and info.Scale ~= 1 then
		model:ScaleTo(info.Scale)
	end
	return model
end

-- curseName "Raid" spawns the raid boss (no respawn)
spawnCurse = function(curseName, home)
	local isRaid = curseName == "Raid"
	local info = isRaid and EnemyConfig.Raid.Boss or EnemyConfig.Curses[curseName]
	if not info then
		warn("[Curses] Unknown curse type '" .. tostring(curseName) .. "' (check the Curse attribute)")
		return
	end
	local model = buildModel(info)
	if not model then
		return
	end
	model.Name = info.DisplayName

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.MaxHealth = info.MaxHealth
	humanoid.Health = info.MaxHealth
	humanoid.WalkSpeed = info.WalkSpeed
	humanoid.BreakJointsOnDeath = false
	model:SetAttribute("BaseWalkSpeed", info.WalkSpeed)
	model:SetAttribute("IsCurse", true)
	model:SetAttribute("Level", info.Level)

	local ground = groundAt(home)
	model:PivotTo(CFrame.new(ground + Vector3.new(0, 3 * (info.Scale or 1), 0)))
	model.Parent = folder
	pcall(root.SetNetworkOwner, root, nil)

	local enemy = {
		Model = model,
		Humanoid = humanoid,
		Root = root,
		Info = info,
		Name = curseName,
		Home = ground,
		Target = nil,
		NextAttack = 0,
		NextWander = 0,
		Attacking = false,
		HealthFill = makeBillboard(model, info),
		WalkTrack = loadAnimation(humanoid, EnemyConfig.Animations.Walk),
		AttackTrack = loadAnimation(humanoid, EnemyConfig.Animations.Attack),
		NextSlam = os.clock() + (info.SlamCooldown or 0),
	}
	if enemy.WalkTrack then
		enemy.WalkTrack.Looped = true
	end
	if enemy.AttackTrack then
		enemy.AttackTrack.Priority = Enum.AnimationPriority.Action
	end
	enemies[model] = enemy
	byHumanoid[humanoid] = enemy

	humanoid.HealthChanged:Connect(function(health)
		enemy.HealthFill.Size = UDim2.fromScale(math.clamp(health / humanoid.MaxHealth, 0, 1), 1)
	end)

	humanoid.Died:Connect(function()
		enemies[model] = nil
		task.delay(1, function()
			byHumanoid[humanoid] = nil
		end)
		task.delay(2.5, function()
			model:Destroy()
		end)
		if not isRaid then
			task.delay(info.RespawnTime or 20, spawnCurse, curseName, home)
		end
	end)

	if info.IsBoss then
		PlayerData.NotifyAll("A " .. info.DisplayName .. " has appeared!", info.Glow)
	end
	return model
end

---------------------------------------------------------------------
-- AI
---------------------------------------------------------------------
local function findTarget(enemy)
	local best, bestDistance = nil, enemy.Info.AggroRange
	for _, player in Players:GetPlayers() do
		local character, _, root = Core.GetAlive(player)
		if character and not character:FindFirstChildOfClass("ForceField") then
			local distance = (root.Position - enemy.Root.Position).Magnitude
			if distance < bestDistance then
				best, bestDistance = character, distance
			end
		end
	end
	return best
end

local function attack(enemy, targetCharacter)
	local info = enemy.Info
	enemy.Attacking = true
	enemy.NextAttack = os.clock() + info.AttackCooldown
	enemy.Humanoid:MoveTo(enemy.Root.Position)
	if enemy.AttackTrack then
		enemy.AttackTrack:Play()
	end
	task.wait(0.35)
	enemy.Attacking = false
	if enemy.Humanoid.Health <= 0 or Core.IsStunned(enemy.Model) then
		return
	end
	local targetHumanoid = targetCharacter:FindFirstChildOfClass("Humanoid")
	local targetRoot = targetCharacter:FindFirstChild("HumanoidRootPart")
	if not targetHumanoid or not targetRoot then
		return
	end
	local offset = targetRoot.Position - enemy.Root.Position
	if offset.Magnitude > info.AttackRange + 2 then
		return -- they moved away
	end
	local direction = (offset * Vector3.new(1, 0, 1))
	direction = direction.Magnitude > 0 and direction.Unit or Vector3.zero
	Core.DealDamage({ Character = enemy.Model, Kind = "Enemy" }, targetHumanoid, info.Damage, {
		Stun = info.IsBoss and 0.8 or 0.4,
		Knockback = info.IsBoss and direction * 50 + Vector3.new(0, 20, 0) or nil,
	})
end

-- Bosses: a telegraphed ground smash that hits everyone nearby
local function slam(enemy)
	local info, root = enemy.Info, enemy.Root
	local radius = info.AttackRange * 1.8
	enemy.Attacking = true
	enemy.Humanoid:MoveTo(root.Position)
	local center = root.Position - Vector3.new(0, 2.5 * (info.Scale or 1), 0)

	-- Warning circle on the ground
	local warning = Instance.new("Part")
	warning.Shape = Enum.PartType.Cylinder
	warning.Anchored = true
	warning.CanCollide = false
	warning.CanQuery = false
	warning.CanTouch = false
	warning.Material = Enum.Material.Neon
	warning.Color = info.Glow
	warning.Transparency = 0.6
	warning.Size = Vector3.new(0.2, radius * 2, radius * 2)
	warning.CFrame = CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90))
	warning.Parent = workspace
	if enemy.AttackTrack then
		enemy.AttackTrack:Play()
	end
	task.wait(1)
	warning:Destroy()
	enemy.Attacking = false
	if enemy.Humanoid.Health <= 0 then
		return
	end

	local blast = Instance.new("Part")
	blast.Shape = Enum.PartType.Ball
	blast.Anchored = true
	blast.CanCollide = false
	blast.CanQuery = false
	blast.CanTouch = false
	blast.Material = Enum.Material.Neon
	blast.Color = info.Glow
	blast.Transparency = 0.3
	blast.Size = Vector3.one * 4
	blast.Position = center
	blast.Parent = workspace
	TweenService:Create(blast, TweenInfo.new(0.4), { Size = Vector3.one * radius * 2, Transparency = 1 }):Play()
	Debris:AddItem(blast, 0.45)

	for _, player in Players:GetPlayers() do
		local character, humanoid, playerRoot = Core.GetAlive(player)
		if character and (playerRoot.Position - center).Magnitude <= radius + 2 then
			local away = (playerRoot.Position - root.Position) * Vector3.new(1, 0, 1)
			away = away.Magnitude > 0 and away.Unit or Vector3.zero
			Core.DealDamage({ Character = enemy.Model, Kind = "Enemy" }, humanoid, info.Damage * 1.5, {
				Stun = 1,
				Knockback = away * 70 + Vector3.new(0, 35, 0),
			})
		end
	end
end

local function step(enemy)
	local humanoid, root, info = enemy.Humanoid, enemy.Root, enemy.Info
	if humanoid.Health <= 0 or not root.Parent or enemy.Attacking then
		return
	end
	if Core.IsStunned(enemy.Model) then
		humanoid:MoveTo(root.Position)
		return
	end

	if info.SlamCooldown and enemy.Target and os.clock() >= enemy.NextSlam then
		local targetRoot = enemy.Target:FindFirstChild("HumanoidRootPart")
		if targetRoot and (targetRoot.Position - root.Position).Magnitude < info.AttackRange * 2.5 then
			enemy.NextSlam = os.clock() + info.SlamCooldown
			task.spawn(slam, enemy)
			return
		end
	end

	local fromHome = (root.Position - enemy.Home).Magnitude
	if fromHome > info.AggroRange * LEASH_MULTIPLIER then
		-- Too far from home: give up, walk back and heal
		enemy.Target = nil
		enemy.Returning = true
	end
	if enemy.Returning then
		humanoid:MoveTo(enemy.Home)
		if fromHome < 6 then
			enemy.Returning = false
			humanoid.Health = humanoid.MaxHealth
		end
		return
	end

	local target = enemy.Target
	local targetRoot = target and target:FindFirstChild("HumanoidRootPart")
	local targetHumanoid = target and target:FindFirstChildOfClass("Humanoid")
	if not targetRoot or not targetHumanoid or targetHumanoid.Health <= 0 then
		target = findTarget(enemy)
		enemy.Target = target
		targetRoot = target and target:FindFirstChild("HumanoidRootPart")
	end

	if targetRoot then
		local distance = (targetRoot.Position - root.Position).Magnitude
		if distance > info.AggroRange * 1.6 and os.clock() > (enemy.ChaseUntil or 0) then
			enemy.Target = nil
			return
		end
		if distance <= info.AttackRange and os.clock() >= enemy.NextAttack then
			task.spawn(attack, enemy, target)
		else
			humanoid:MoveTo(targetRoot.Position)
		end
	elseif os.clock() >= enemy.NextWander then
		enemy.NextWander = os.clock() + math.random(3, 7)
		local angle = math.random() * math.pi * 2
		local radius = math.random(4, 14)
		humanoid:MoveTo(enemy.Home + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius))
	end

	if enemy.WalkTrack then
		local moving = humanoid.MoveDirection.Magnitude > 0.1 or root.AssemblyLinearVelocity.Magnitude > 2
		if moving and not enemy.WalkTrack.IsPlaying then
			enemy.WalkTrack:Play()
		elseif not moving and enemy.WalkTrack.IsPlaying then
			enemy.WalkTrack:Stop(0.2)
		end
	end
end

task.spawn(function()
	while true do
		task.wait(AI_STEP)
		for _, enemy in enemies do
			local ok, err = pcall(step, enemy)
			if not ok then
				warn("[Curses] AI error: " .. tostring(err))
			end
		end
	end
end)

-- Rewards for everyone who helped
Core.Killed:Connect(function(victimHumanoid, killer, credit)
	local enemy = byHumanoid[victimHumanoid]
	if not enemy then
		return
	end
	local info = enemy.Info
	local minShare = enemy.Name == "Raid" and EnemyConfig.Raid.MinShare or MIN_SHARE
	for player, damage in credit do
		if player.Parent == Players and (player == killer or damage >= info.MaxHealth * minShare) then
			local mods = Core.GetModifiers(player)
			local xp = math.floor(info.XP * mods.XPGain)
			local yen = math.floor(math.random(info.Yen[1], info.Yen[2]) * mods.YenGain)
			PlayerData.AddXP(player, xp)
			PlayerData.AddYen(player, yen)
			PlayerData.Notify(
				player,
				string.format("%s exorcised  +%d XP  +¥%d", info.DisplayName, xp, yen),
				info.Glow
			)
			-- Item drops (each helper rolls on their own)
			for _, drop in info.Drops or {} do
				if math.random() < drop.Chance then
					if PlayerData.AddItem(player, drop.Item, 1) then
						PlayerData.Notify(player, "DROP: " .. drop.Item, Color3.fromRGB(255, 215, 90), "Reward")
					end
				end
			end
			PlayerData.FireEvent(player, "KillCurse", enemy.Name)
			if player == killer then
				PlayerData.Increment(player, "Kills", 1)
				Core.AddEvolutionKill(player)
			end
		end
	end
	if info.IsBoss and killer then
		PlayerData.NotifyAll(killer.DisplayName .. " exorcised the " .. info.DisplayName .. "!", info.Glow)
	end
end)

-- Aggro onto whoever hits a curse (even from outside its aggro range)
task.spawn(function()
	local lastHealth = {}
	while true do
		task.wait(AI_STEP)
		for model, enemy in enemies do
			local health = enemy.Humanoid.Health
			if lastHealth[model] and health < lastHealth[model] and not enemy.Target and not enemy.Returning then
				-- Find the closest player as the likely attacker
				local closest, closestDistance = nil, math.huge
				for _, player in Players:GetPlayers() do
					local character, _, root = Core.GetAlive(player)
					if character then
						local distance = (root.Position - enemy.Root.Position).Magnitude
						if distance < closestDistance and distance < 220 then
							closest, closestDistance = character, distance
						end
					end
				end
				enemy.Target = closest
				enemy.ChaseUntil = os.clock() + 8
			end
			lastHealth[model] = health
		end
		for model in lastHealth do
			if not enemies[model] then
				lastHealth[model] = nil
			end
		end
	end
end)

---------------------------------------------------------------------
-- START
---------------------------------------------------------------------
local spawnFolder = workspace:FindFirstChild("CurseSpawns")
if EnemyConfig.SpawnCursesAtStart == false then
	-- Curses are turned off (EnemyConfig.SpawnCursesAtStart)
	if spawnFolder then
		for _, part in spawnFolder:GetDescendants() do
			if part:IsA("BasePart") then
				part.Transparency = 1
				part.CanCollide = false
			end
		end
	end
elseif spawnFolder then
	for _, part in spawnFolder:GetDescendants() do
		if part:IsA("BasePart") then
			part.Transparency = 1
			part.CanCollide = false
			part.CanQuery = false
			part.Anchored = true
			task.spawn(spawnCurse, part:GetAttribute("Curse") or "Grade4", part.Position)
		end
	end
else
	for _, spot in EnemyConfig.DefaultSpawns do
		task.spawn(spawnCurse, spot.Curse, spot.Position)
	end
end

---------------------------------------------------------------------
-- RAID BOSS EVENT
---------------------------------------------------------------------
local raid = EnemyConfig.Raid
local raidActive = false

local function startRaid()
	if raidActive or not raid or not raid.Boss then
		return
	end
	raidActive = true
	local spawnPart = workspace:FindFirstChild("RaidSpawn")
	local position = (spawnPart and spawnPart:IsA("BasePart")) and spawnPart.Position or raid.DefaultSpawn
	if spawnPart and spawnPart:IsA("BasePart") then
		spawnPart.Transparency = 1
		spawnPart.CanCollide = false
	end

	PlayerData.NotifyAll(
		("RAID: %s appears in %d seconds!"):format(raid.Boss.DisplayName, raid.WarningSeconds or 30),
		raid.Boss.Glow
	)
	workspace:SetAttribute("RaidStartsAt", workspace:GetServerTimeNow() + (raid.WarningSeconds or 30))
	task.wait(raid.WarningSeconds or 30)

	local model = spawnCurse("Raid", position)
	workspace:SetAttribute("RaidStartsAt", nil)
	if not model then
		raidActive = false
		return
	end
	workspace:SetAttribute("RaidActive", true)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local deadline = os.clock() + (raid.DespawnMinutes or 6) * 60
	while model.Parent and humanoid.Health > 0 and os.clock() < deadline do
		task.wait(1)
	end
	if model.Parent and humanoid.Health > 0 then
		PlayerData.NotifyAll("The raid boss escaped...", Color3.fromRGB(200, 200, 200))
		enemies[model] = nil
		byHumanoid[humanoid] = nil
		model:Destroy()
	end
	workspace:SetAttribute("RaidActive", nil)
	raidActive = false
end

-- AdminServer's !raid command
local raidSignal = ServerScriptService:FindFirstChild("StartRaid")
if not raidSignal then
	raidSignal = Instance.new("BindableEvent")
	raidSignal.Name = "StartRaid"
	raidSignal.Parent = ServerScriptService
end
raidSignal.Event:Connect(function()
	task.spawn(startRaid)
end)

if raid and raid.Enabled then
	task.spawn(function()
		while true do
			task.wait((raid.EveryMinutes or 20) * 60)
			startRaid()
		end
	end)
end
