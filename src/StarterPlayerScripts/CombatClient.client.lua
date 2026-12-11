-- CombatClient (LocalScript) — put in StarterPlayer > StarterPlayerScripts
-- Controls, animations, HUD, hit effects and damage numbers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Your block animation. Used if CombatConfig's Block slot is empty.
local DEFAULT_BLOCK_ANIMATION = "rbxassetid://90170401709296"

---------------------------------------------------------------------
-- ON-SCREEN ERRORS (so you don't need the Output window)
---------------------------------------------------------------------
local errorGui = Instance.new("ScreenGui")
errorGui.Name = "CombatErrors"
errorGui.ResetOnSpawn = false
errorGui.DisplayOrder = 200
errorGui.Parent = playerGui

local errorList = Instance.new("Frame")
errorList.Position = UDim2.fromOffset(16, 60)
errorList.Size = UDim2.new(0.5, 0, 0.5, 0)
errorList.BackgroundTransparency = 1
errorList.Parent = errorGui
local errorLayout = Instance.new("UIListLayout")
errorLayout.Padding = UDim.new(0, 4)
errorLayout.Parent = errorList

local function showError(message)
	warn("[Combat] " .. message)
	local label = Instance.new("TextLabel")
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.Size = UDim2.fromScale(1, 0)
	label.BackgroundColor3 = Color3.fromRGB(60, 0, 0)
	label.BackgroundTransparency = 0.2
	label.TextColor3 = Color3.fromRGB(255, 120, 120)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 15
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = "  COMBAT ERROR: " .. message
	label.Parent = errorList
end

---------------------------------------------------------------------
-- CONFIG + SERVER CONNECTION
---------------------------------------------------------------------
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
	showError(configProblem)
end

local remote = ReplicatedStorage:WaitForChild("CombatRemote", 10)
if not remote then
	showError("The combat Script in ServerScriptService isn't running. Check it's a Script (not LocalScript) and that it's in ServerScriptService. Punches won't do damage.")
end

local function fireServer(...)
	if remote then
		remote:FireServer(...)
	end
end

local character, humanoid, root
local tracks = {}
local connections = {}

-- Client-side copy of combo timing (the server checks it again for real)
local combo, lastM1, nextM1 = 0, 0, 0
local nextDash = 0
local m1Held = false

local function inMenu()
	return playerGui:FindFirstChild("LoadingScreen") ~= nil
end

local function isStunned()
	return character ~= nil and (character:GetAttribute("StunnedUntil") or 0) > workspace:GetServerTimeNow()
end

local function canAct()
	return character ~= nil and humanoid ~= nil and humanoid.Health > 0 and not inMenu() and not isStunned()
end

---------------------------------------------------------------------
-- UI HELPER
---------------------------------------------------------------------
local function create(className, props)
	local inst = Instance.new(className)
	for key, value in props do
		if key ~= "Parent" then
			inst[key] = value
		end
	end
	inst.Parent = props.Parent
	return inst
end

---------------------------------------------------------------------
-- HUD
---------------------------------------------------------------------
local hud = create("ScreenGui", {
	Name = "CombatHUD",
	ResetOnSpawn = false,
	Enabled = false,
	Parent = playerGui,
})

local panel = create("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -20),
	Size = UDim2.fromOffset(420, 74),
	BackgroundTransparency = 1,
	Parent = hud,
})

local infoLabel = create("TextLabel", {
	Size = UDim2.new(1, 0, 0, 20),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextColor3 = Color3.fromRGB(210, 200, 235),
	TextStrokeTransparency = 0.5,
	Text = "",
	Parent = panel,
})

local function makeBar(y, height, color)
	local back = create("Frame", {
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = Color3.fromRGB(20, 16, 30),
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Parent = panel,
	})
	create("UICorner", { CornerRadius = UDim.new(0, 6), Parent = back })
	create("UIStroke", { Color = Color3.fromRGB(60, 50, 80), Thickness = 1, Parent = back })
	local fill = create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Parent = back,
	})
	create("UICorner", { CornerRadius = UDim.new(0, 6), Parent = fill })
	local text = create("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = math.min(height - 4, 15),
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0.6,
		ZIndex = 2,
		Parent = back,
	})
	return back, fill, text
end

local _, healthFill, healthText = makeBar(26, 24, Color3.fromRGB(220, 50, 70))
local ceBack, ceFill, ceText = makeBar(56, 16, Color3.fromRGB(140, 60, 255))

create("TextLabel", {
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -16, 1, -16),
	Size = UDim2.fromOffset(300, 20),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	TextSize = 14,
	TextColor3 = Color3.fromRGB(180, 170, 200),
	TextStrokeTransparency = 0.6,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = ("Click  Attack   %s  Block   %s  Dash"):format(Config.Keys.Block.Name, Config.Keys.Dash.Name),
	Parent = hud,
})

local function updateInfo()
	local clan = player:GetAttribute("Clan") or "No Clan"
	local technique = player:GetAttribute("Technique") or "No Technique"
	infoLabel.Text = clan .. "  ·  " .. technique
end
player:GetAttributeChangedSignal("Clan"):Connect(updateInfo)
player:GetAttributeChangedSignal("Technique"):Connect(updateInfo)
updateInfo()

local function updateHealth()
	if not humanoid then
		return
	end
	local ratio = humanoid.MaxHealth > 0 and math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) or 0
	TweenService:Create(healthFill, TweenInfo.new(0.15), { Size = UDim2.fromScale(ratio, 1) }):Play()
	healthText.Text = ("%d / %d"):format(math.ceil(humanoid.Health), math.floor(humanoid.MaxHealth))
end

local function updateCE()
	if not character then
		return
	end
	local maxCE = character:GetAttribute("MaxCE") or 0
	local ce = character:GetAttribute("CE") or 0
	if maxCE <= 0 then
		ceFill.Size = UDim2.fromScale(0, 1)
		ceText.Text = "NO CURSED ENERGY"
		ceBack.BackgroundTransparency = 0.5
		return
	end
	ceBack.BackgroundTransparency = 0.2
	ceFill.Size = UDim2.fromScale(math.clamp(ce / maxCE, 0, 1), 1)
	ceText.Text = ("CE  %d / %d"):format(math.floor(ce), math.floor(maxCE))
end

-- Show the HUD (and hide Roblox's own health bar) once the menu is gone
task.spawn(function()
	playerGui:WaitForChild("LoadingScreen", 5) -- give the menu a moment to appear
	while inMenu() do
		task.wait(0.2)
	end
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Health, false)
	hud.Enabled = true
end)

---------------------------------------------------------------------
-- ANIMATIONS
---------------------------------------------------------------------
local function playTrack(name, fadeTime)
	local track = tracks[name]
	if track then
		track:Play(fadeTime or 0.05)
	end
	return track
end

local function toAnimationId(id)
	if type(id) == "number" then
		id = tostring(id)
	end
	-- Accept "123" or "rbxassetid://123"; "" and "rbxassetid://" count as empty
	local number = type(id) == "string" and id:match("%d+")
	return number and ("rbxassetid://" .. number) or nil
end

local function loadTracks(animator)
	tracks = {}
	local animations = table.clone(Config.Animations or {})
	if not toAnimationId(animations.Block) then
		animations.Block = DEFAULT_BLOCK_ANIMATION
	end

	for name, rawId in animations do
		local id = toAnimationId(rawId)
		if id then
			local animation = Instance.new("Animation")
			animation.AnimationId = id
			local ok, track = pcall(animator.LoadAnimation, animator, animation)
			if ok then
				track.Priority = Enum.AnimationPriority.Action
				track.Looped = false
				tracks[name] = track
				-- A track that never gets a length means Roblox refused to load the animation
				task.delay(6, function()
					if track.Length == 0 then
						showError(
							("'%s' animation (%s) didn't load. Check: it was published by the SAME account or group "
								.. "that owns this game, it was made on an R6 rig (game must be R6 Only), "
								.. "and the ID is from 'Save to Roblox'."):format(name, id)
						)
					end
				end)
			else
				showError("Couldn't load the '" .. name .. "' animation: " .. tostring(track))
			end
		end
	end
end

---------------------------------------------------------------------
-- BLOCK (animation + slowdown happen instantly on your side)
---------------------------------------------------------------------
local blocking = false
local stopBlock

local function startBlock()
	if blocking or not canAct() then
		return
	end
	blocking = true
	humanoid.WalkSpeed = Config.BlockWalkSpeed or 7
	fireServer("Block", true)

	local blockTrack = tracks.Block
	if blockTrack then
		-- Play once, then freeze on the last frame while F is held
		blockTrack:Play(0.1, 1, 1)
		task.spawn(function()
			while blocking and blockTrack.IsPlaying do
				if blockTrack.Length > 0 and blockTrack.TimePosition >= blockTrack.Length - 0.05 then
					blockTrack:AdjustSpeed(0)
					break
				end
				task.wait()
			end
		end)
	end
end

stopBlock = function(tellServer)
	if not blocking then
		return
	end
	blocking = false
	if humanoid and not isStunned() then
		humanoid.WalkSpeed = (character and character:GetAttribute("BaseWalkSpeed")) or Config.WalkSpeed or 16
	end
	if tellServer ~= false then
		fireServer("Block", false)
	end
	local blockTrack = tracks.Block
	if blockTrack then
		blockTrack:Stop(0.1)
		blockTrack:AdjustSpeed(1)
	end
end

---------------------------------------------------------------------
-- CHARACTER SETUP
---------------------------------------------------------------------
local function onCharacterAdded(newCharacter)
	for _, connection in connections do
		connection:Disconnect()
	end
	connections = {}

	character = newCharacter
	humanoid = newCharacter:WaitForChild("Humanoid")
	root = newCharacter:WaitForChild("HumanoidRootPart")
	combo, lastM1, nextM1 = 0, 0, 0
	blocking = false

	loadTracks(humanoid:WaitForChild("Animator"))

	table.insert(connections, humanoid.HealthChanged:Connect(updateHealth))
	table.insert(connections, humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(updateHealth))
	table.insert(connections, newCharacter:GetAttributeChangedSignal("CE"):Connect(updateCE))
	table.insert(connections, newCharacter:GetAttributeChangedSignal("MaxCE"):Connect(updateCE))

	-- If the server ends your block (guard break), drop the guard here too
	table.insert(connections, newCharacter:GetAttributeChangedSignal("Blocking"):Connect(function()
		if not newCharacter:GetAttribute("Blocking") and blocking then
			stopBlock(false)
		end
	end))

	table.insert(connections, newCharacter:GetAttributeChangedSignal("StunnedUntil"):Connect(function()
		if isStunned() then
			playTrack("Hit")
		end
	end))

	updateHealth()
	updateCE()
end

player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	task.spawn(onCharacterAdded, player.Character)
end

---------------------------------------------------------------------
-- ACTIONS
---------------------------------------------------------------------
local function tryM1()
	if not canAct() or blocking then
		return
	end
	local now = os.clock()
	if now < nextM1 then
		return
	end
	if now - lastM1 > Config.ComboResetTime or combo >= Config.ComboLength then
		combo = 0
	end
	combo += 1
	lastM1 = now
	local isFinal = combo == Config.ComboLength
	nextM1 = now + (isFinal and Config.FinalHitCooldown or Config.M1Cooldown)

	playTrack("M1_" .. combo)
	fireServer("M1")
end

local function tryDash()
	if not canAct() or blocking then
		return
	end
	local now = os.clock()
	if now < nextDash then
		return
	end
	nextDash = now + Config.DashCooldown

	local direction = humanoid.MoveDirection
	if direction.Magnitude < 0.1 then
		direction = root.CFrame.LookVector
	end
	direction = (direction * Vector3.new(1, 0, 1)).Unit

	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local velocity = Instance.new("LinearVelocity")
	velocity.Attachment0 = attachment
	velocity.MaxForce = math.huge
	velocity.VectorVelocity = direction * Config.DashSpeed
	velocity.Parent = root
	Debris:AddItem(velocity, Config.DashDuration)
	Debris:AddItem(attachment, Config.DashDuration)

	playTrack("Dash")
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or inMenu() then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		m1Held = true
		tryM1()
	elseif input.KeyCode == Config.Keys.Block then
		startBlock()
	elseif input.KeyCode == Config.Keys.Dash then
		tryDash()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		m1Held = false
	elseif input.KeyCode == Config.Keys.Block then
		stopBlock(true)
	end
end)

-- Holding left click keeps punching
RunService.Heartbeat:Connect(function()
	if m1Held then
		tryM1()
	end
end)

---------------------------------------------------------------------
-- HIT EFFECTS AND DAMAGE NUMBERS
---------------------------------------------------------------------
local FX_COLORS = {
	Hit = Color3.fromRGB(255, 255, 255),
	Final = Color3.fromRGB(255, 60, 80),
	Block = Color3.fromRGB(90, 170, 255),
	GuardBreak = Color3.fromRGB(255, 170, 40),
}

local function hitEffect(position, kind)
	local big = kind == "Final" or kind == "GuardBreak"
	local part = create("Part", {
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * (big and 1.5 or 1),
		Position = position,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.Neon,
		Color = FX_COLORS[kind] or FX_COLORS.Hit,
		Transparency = 0.15,
		Parent = workspace,
	})
	local tween = TweenService:Create(part, TweenInfo.new(big and 0.35 or 0.2, Enum.EasingStyle.Quad), {
		Size = Vector3.one * (big and 7 or 4),
		Transparency = 1,
	})
	tween.Completed:Connect(function()
		part:Destroy()
	end)
	tween:Play()
end

local function damageNumber(position, amount, kind)
	local anchor = create("Part", {
		Size = Vector3.one * 0.1,
		Position = position + Vector3.new(math.random(-10, 10) / 10, 2, math.random(-10, 10) / 10),
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Transparency = 1,
		Parent = workspace,
	})
	local billboard = create("BillboardGui", {
		Size = UDim2.fromOffset(120, 40),
		AlwaysOnTop = true,
		Parent = anchor,
	})
	local text = kind == "GuardBreak" and "GUARD BREAK" or tostring(amount)
	local label = create("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = (kind == "Final" or kind == "GuardBreak") and 28 or 22,
		TextColor3 = FX_COLORS[kind] or FX_COLORS.Hit,
		TextStrokeTransparency = 0.3,
		Text = text,
		Parent = billboard,
	})
	TweenService:Create(billboard, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { StudsOffset = Vector3.new(0, 2.5, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	Debris:AddItem(anchor, 0.85)
end

if remote then
	remote.OnClientEvent:Connect(function(action, ...)
		if action == "HitFX" then
			hitEffect(...)
		elseif action == "Damage" then
			damageNumber(...)
		end
	end)
end
