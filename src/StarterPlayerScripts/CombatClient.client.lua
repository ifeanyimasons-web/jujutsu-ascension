-- CombatClient (LocalScript, StarterPlayer > StarterPlayerScripts)
-- Controls, animations, HUD (health, CE, level, XP, Yen, ability bar), notifications,
-- hit effects and damage numbers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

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
errorList.Position = UDim2.fromOffset(16, 130)
errorList.Size = UDim2.new(0.5, 0, 0.5, 0)
errorList.BackgroundTransparency = 1
errorList.Parent = errorGui
Instance.new("UIListLayout", errorList).Padding = UDim.new(0, 4)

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
	Debris:AddItem(label, 30)
end

local function requireModule(name)
	local module = ReplicatedStorage:WaitForChild(name, 15)
	if not module then
		showError("'" .. name .. "' is missing from ReplicatedStorage. Is Rojo connected?")
		return nil
	end
	local ok, result = pcall(require, module)
	if not ok then
		showError("'" .. name .. "' has a mistake in it: " .. tostring(result))
		return nil
	end
	return result
end

local Config = requireModule("CombatConfig")
local AbilityConfig = requireModule("AbilityConfig")
local Progression = requireModule("ProgressionConfig")
if not Config or not AbilityConfig or not Progression then
	return
end
local SoundPlayer = requireModule("SoundPlayer") or { Play = function() end }

local remote = ReplicatedStorage:WaitForChild("CombatRemote", 15)
if not remote then
	showError("CombatServer isn't running (no CombatRemote). Check the Output window for a red error.")
end
local gameRemotes = ReplicatedStorage:WaitForChild("GameRemotes", 15)

local function fireServer(...)
	if remote then
		remote:FireServer(...)
	end
end

local character, humanoid, root
local tracks = {}
local abilityTracks = {}
local connections = {}

local combo, lastM1, nextM1 = 0, 0, 0
local nextDash = 0
local m1Held = false
local cooldownEnds = {} -- [slot] = os.clock() time

-- The menu (LoadingScreen) sets this attribute
local function inMenu()
	return player:GetAttribute("MenuOpen") == true
end

local function isStunned()
	return character ~= nil and (character:GetAttribute("StunnedUntil") or 0) > workspace:GetServerTimeNow()
end

local function canAct()
	return character ~= nil and humanoid ~= nil and humanoid.Health > 0 and not inMenu() and not isStunned()
end

local function ultimateUnlocked()
	if Progression.UnlockEverythingInStudio and RunService:IsStudio() then
		return true
	end
	return (player:GetAttribute("Level") or 1) >= Progression.UltimateUnlockLevel
end

local function formatNumber(n)
	local text = tostring(math.floor(n))
	local formatted = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (formatted:gsub("^,", ""))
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

local function corner(parent, radius)
	return create("UICorner", { CornerRadius = UDim.new(0, radius or 6), Parent = parent })
end

---------------------------------------------------------------------
-- HUD
---------------------------------------------------------------------
local hud = create("ScreenGui", {
	Name = "CombatHUD",
	ResetOnSpawn = false,
	IgnoreGuiInset = false,
	Enabled = false,
	Parent = playerGui,
})

-- Bottom: info + health + CE
local panel = create("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -16),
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

local function makeBar(parent, y, height, color)
	local back = create("Frame", {
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = Color3.fromRGB(20, 16, 30),
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Parent = parent,
	})
	corner(back)
	create("UIStroke", { Color = Color3.fromRGB(60, 50, 80), Thickness = 1, Parent = back })
	local fill = create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Parent = back,
	})
	corner(fill)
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

local _, healthFill, healthText = makeBar(panel, 26, 24, Color3.fromRGB(220, 50, 70))
local ceBack, ceFill, ceText = makeBar(panel, 56, 16, Color3.fromRGB(140, 60, 255))

-- Ability bar (above health)
local abilityBar = create("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -100),
	Size = UDim2.fromOffset(4 * 96 + 3 * 8, 70),
	BackgroundTransparency = 1,
	Parent = hud,
})
create("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Padding = UDim.new(0, 8),
	Parent = abilityBar,
})

local slots = {}
for i = 1, 4 do
	local frame = create("Frame", {
		Size = UDim2.fromOffset(96, 70),
		BackgroundColor3 = Color3.fromRGB(18, 14, 28),
		BackgroundTransparency = 0.15,
		LayoutOrder = i,
		Parent = abilityBar,
	})
	corner(frame, 8)
	local stroke = create("UIStroke", { Color = Color3.fromRGB(70, 55, 100), Thickness = 1.5, Parent = frame })
	create("TextLabel", {
		Position = UDim2.fromOffset(6, 3),
		Size = UDim2.fromOffset(20, 18),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 16,
		TextColor3 = Color3.fromRGB(255, 215, 90),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = AbilityConfig.KeyNames[i],
		ZIndex = 3,
		Parent = frame,
	})
	local cost = create("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 4),
		Size = UDim2.fromOffset(50, 16),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = Color3.fromRGB(170, 120, 255),
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		ZIndex = 3,
		Parent = frame,
	})
	local name = create("TextLabel", {
		Position = UDim2.fromOffset(4, 22),
		Size = UDim2.new(1, -8, 1, -26),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextWrapped = true,
		TextColor3 = Color3.new(1, 1, 1),
		Text = "",
		ZIndex = 3,
		Parent = frame,
	})
	local shade = create("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		ZIndex = 4,
		Parent = frame,
	})
	corner(shade, 8)
	local timer = create("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 22,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0.4,
		Text = "",
		ZIndex = 5,
		Parent = frame,
	})
	-- Tap / click the slot to use the move (for phones)
	local tap = create("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 6,
		Parent = frame,
	})
	tap:SetAttribute("Slot", i)
	slots[i] = { Frame = frame, Stroke = stroke, Cost = cost, Name = name, Shade = shade, Timer = timer, Tap = tap }
end

-- Top-left: level, grade, XP, Yen, menu button
local statsPanel = create("Frame", {
	Position = UDim2.fromOffset(16, 16),
	Size = UDim2.fromOffset(250, 100),
	BackgroundColor3 = Color3.fromRGB(14, 10, 22),
	BackgroundTransparency = 0.25,
	Parent = hud,
})
corner(statsPanel, 8)
create("UIStroke", { Color = Color3.fromRGB(70, 55, 100), Thickness = 1, Parent = statsPanel })

local levelLabel = create("TextLabel", {
	Position = UDim2.fromOffset(12, 8),
	Size = UDim2.new(1, -24, 0, 22),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 20,
	TextColor3 = Color3.new(1, 1, 1),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "LEVEL 1",
	Parent = statsPanel,
})
local gradeLabel = create("TextLabel", {
	Position = UDim2.fromOffset(12, 8),
	Size = UDim2.new(1, -24, 0, 22),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "",
	Parent = statsPanel,
})
local xpHolder = create("Frame", {
	Position = UDim2.fromOffset(12, 36),
	Size = UDim2.new(1, -24, 0, 16),
	BackgroundTransparency = 1,
	Parent = statsPanel,
})
local _, xpFill, xpText = makeBar(xpHolder, 0, 16, Color3.fromRGB(255, 200, 60))
local yenLabel = create("TextLabel", {
	Position = UDim2.fromOffset(12, 60),
	Size = UDim2.new(1, -110, 0, 30),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 20,
	TextColor3 = Color3.fromRGB(120, 230, 140),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "¥0",
	Parent = statsPanel,
})
local menuButton = create("TextButton", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -12, 0, 60),
	Size = UDim2.fromOffset(84, 30),
	BackgroundColor3 = Color3.fromRGB(110, 50, 200),
	Font = Enum.Font.GothamBlack,
	TextSize = 15,
	TextColor3 = Color3.new(1, 1, 1),
	Text = "MENU",
	AutoButtonColor = true,
	Parent = statsPanel,
})
corner(menuButton, 6)
menuButton.Activated:Connect(function()
	player:SetAttribute("MenuOpen", true)
end)

create("TextLabel", {
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -16, 1, -16),
	Size = UDim2.fromOffset(360, 20),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	TextSize = 14,
	TextColor3 = Color3.fromRGB(180, 170, 200),
	TextStrokeTransparency = 0.6,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = ("Click Attack   %s Block   %s Dash   Z X C V Moves"):format(Config.Keys.Block.Name, Config.Keys.Dash.Name),
	Parent = hud,
})

local function currentMoves()
	return AbilityConfig.GetMoves(player:GetAttribute("Technique"))
end

local function updateAbilityBar()
	local moves = currentMoves()
	for i, slot in slots do
		local move = moves and moves[i]
		slot.Frame.Visible = move ~= nil or (i == 1 and moves == nil)
		if move then
			slot.Name.Text = move.Name
			slot.Cost.Text = (move.CE or 0) > 0 and (math.floor(move.CE) .. " CE") or ""
			local locked = move.Ultimate and not ultimateUnlocked()
			slot.Stroke.Color = move.Ultimate and Color3.fromRGB(255, 80, 120) or Color3.fromRGB(70, 55, 100)
			slot.Frame:SetAttribute("Locked", locked)
		elseif i == 1 then
			slot.Name.Text = "Spin a Cursed Technique"
			slot.Cost.Text = ""
			slot.Frame:SetAttribute("Locked", false)
		end
	end
end

local function updateInfo()
	local clan = player:GetAttribute("Clan") or "No Clan"
	local technique = player:GetAttribute("Technique") or "No Technique"
	infoLabel.Text = clan .. "  ·  " .. technique
	updateAbilityBar()
end

local function updateStats()
	local level = player:GetAttribute("Level") or 1
	local xp = player:GetAttribute("XP") or 0
	local needed = player:GetAttribute("XPToNext") or Progression.XPForLevel(level)
	local grade = Progression.GetGrade(level)
	levelLabel.Text = "LEVEL " .. level
	gradeLabel.Text = string.upper(grade.Name)
	gradeLabel.TextColor3 = grade.Color
	if level >= Progression.MaxLevel then
		xpFill.Size = UDim2.fromScale(1, 1)
		xpText.Text = "MAX LEVEL"
	else
		xpFill.Size = UDim2.fromScale(math.clamp(xp / math.max(needed, 1), 0, 1), 1)
		xpText.Text = ("XP %s / %s"):format(formatNumber(xp), formatNumber(needed))
	end
	yenLabel.Text = "¥" .. formatNumber(player:GetAttribute("Yen") or 0)
	updateAbilityBar()
end

for _, attribute in { "Clan", "Technique" } do
	player:GetAttributeChangedSignal(attribute):Connect(updateInfo)
end
for _, attribute in { "Level", "XP", "XPToNext", "Yen" } do
	player:GetAttributeChangedSignal(attribute):Connect(updateStats)
end
updateInfo()
updateStats()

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

-- Cooldown overlays
RunService.RenderStepped:Connect(function()
	if not hud.Enabled then
		return
	end
	local now = os.clock()
	local moves = currentMoves()
	for i, slot in slots do
		local move = moves and moves[i]
		if slot.Frame:GetAttribute("Locked") then
			slot.Shade.Size = UDim2.fromScale(1, 1)
			slot.Timer.TextSize = 13
			slot.Timer.Text = "LV " .. Progression.UltimateUnlockLevel
		elseif move and (cooldownEnds[i] or 0) > now then
			local left = cooldownEnds[i] - now
			slot.Shade.Size = UDim2.fromScale(1, math.clamp(left / (move.Cooldown or 1), 0, 1))
			slot.Timer.TextSize = 22
			slot.Timer.Text = left >= 10 and tostring(math.ceil(left)) or ("%.1f"):format(left)
		else
			slot.Shade.Size = UDim2.fromScale(1, 0)
			slot.Timer.Text = ""
		end
	end
end)

-- Show the HUD only while the menu is closed
local function refreshHud()
	hud.Enabled = not inMenu()
	if hud.Enabled then
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Health, false)
	end
end
player:GetAttributeChangedSignal("MenuOpen"):Connect(refreshHud)
refreshHud()

---------------------------------------------------------------------
-- NOTIFICATIONS (level ups, rewards, codes, rare spins...)
---------------------------------------------------------------------
local toastGui = create("ScreenGui", {
	Name = "Notifications",
	ResetOnSpawn = false,
	DisplayOrder = 150,
	Parent = playerGui,
})
local toastList = create("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 70),
	Size = UDim2.fromOffset(520, 300),
	BackgroundTransparency = 1,
	Parent = toastGui,
})
create("UIListLayout", {
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Padding = UDim.new(0, 6),
	Parent = toastList,
})

local function toast(text, color, sound)
	if sound then
		SoundPlayer.Play(sound)
	end
	local label = create("TextLabel", {
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 32),
		BackgroundColor3 = Color3.fromRGB(12, 8, 20),
		BackgroundTransparency = 0.2,
		Font = Enum.Font.GothamBlack,
		TextSize = 18,
		TextColor3 = typeof(color) == "Color3" and color or Color3.new(1, 1, 1),
		TextStrokeTransparency = 0.5,
		Text = tostring(text),
		Parent = toastList,
	})
	corner(label, 6)
	create("UIPadding", {
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 6),
		Parent = label,
	})
	task.delay(3.5, function()
		local fade = TweenService:Create(label, TweenInfo.new(0.5), {
			TextTransparency = 1,
			TextStrokeTransparency = 1,
			BackgroundTransparency = 1,
		})
		fade:Play()
		fade.Completed:Wait()
		label:Destroy()
	end)
	while #toastList:GetChildren() > 7 do -- layout + 6 toasts max
		for _, child in toastList:GetChildren() do
			if child:IsA("TextLabel") then
				child:Destroy()
				break
			end
		end
	end
end

if gameRemotes then
	local notify = gameRemotes:WaitForChild("Notify", 10)
	if notify then
		notify.OnClientEvent:Connect(toast)
	end
end

---------------------------------------------------------------------
-- ANIMATIONS
---------------------------------------------------------------------
local function toAnimationId(id)
	if type(id) == "number" then
		id = tostring(id)
	end
	-- Accept "123" or "rbxassetid://123"; "" and "rbxassetid://" count as empty
	local number = type(id) == "string" and id:match("%d+")
	return number and ("rbxassetid://" .. number) or nil
end

local function loadOne(animator, label, rawId)
	local id = toAnimationId(rawId)
	if not id then
		return nil
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local ok, track = pcall(animator.LoadAnimation, animator, animation)
	if not ok then
		showError("Couldn't load the '" .. label .. "' animation: " .. tostring(track))
		return nil
	end
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = false
	-- A track that never gets a length means Roblox refused to load the animation
	task.delay(6, function()
		if track.Length == 0 then
			showError(
				("'%s' animation (%s) didn't load. Check: it was published by the SAME account or group "
					.. "that owns this game, it was made on an R6 rig, and the ID is from 'Save to Roblox'."):format(
					label,
					id
				)
			)
		end
	end)
	return track
end

local function loadTracks(animator)
	tracks = {}
	local animations = table.clone(Config.Animations or {})
	if not toAnimationId(animations.Block) then
		animations.Block = DEFAULT_BLOCK_ANIMATION
	end
	for name, rawId in animations do
		tracks[name] = loadOne(animator, name, rawId)
	end
end

local function loadAbilityTracks()
	abilityTracks = {}
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	local moves = currentMoves()
	if not animator or not moves then
		return
	end
	for i, move in moves do
		local id = move.Animation
		if move.Type == "Domain" and not toAnimationId(id) then
			id = AbilityConfig.SharedDomainAnimation
		end
		abilityTracks[i] = loadOne(animator, move.Name, id)
	end
end
player:GetAttributeChangedSignal("Technique"):Connect(loadAbilityTracks)

local function playTrack(name, fadeTime)
	local track = tracks[name]
	if track then
		track:Play(fadeTime or 0.05)
	end
	return track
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
	loadAbilityTracks()

	table.insert(connections, humanoid.HealthChanged:Connect(updateHealth))
	table.insert(connections, humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(updateHealth))
	table.insert(connections, newCharacter:GetAttributeChangedSignal("CE"):Connect(updateCE))
	table.insert(connections, newCharacter:GetAttributeChangedSignal("MaxCE"):Connect(updateCE))

	-- If the server ends your block (guard break), drop the guard here too
	table.insert(
		connections,
		newCharacter:GetAttributeChangedSignal("Blocking"):Connect(function()
			if not newCharacter:GetAttribute("Blocking") and blocking then
				stopBlock(false)
			end
		end)
	)

	table.insert(
		connections,
		newCharacter:GetAttributeChangedSignal("StunnedUntil"):Connect(function()
			if isStunned() then
				playTrack("Hit")
			end
		end)
	)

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

local function tryAbility(slot)
	if not canAct() or blocking then
		return
	end
	local moves = currentMoves()
	local move = moves and moves[slot]
	if not move then
		if not moves then
			toast("Spin a Cursed Technique first!", Color3.fromRGB(255, 120, 120))
		end
		return
	end
	if move.Ultimate and not ultimateUnlocked() then
		toast("Ultimate unlocks at level " .. Progression.UltimateUnlockLevel, Color3.fromRGB(255, 120, 120))
		return
	end
	if (cooldownEnds[slot] or 0) > os.clock() then
		return
	end
	fireServer("Ability", slot)
end

local abilityKeys = {}
for i, key in AbilityConfig.Keys do
	abilityKeys[key] = i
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
	elseif abilityKeys[input.KeyCode] then
		tryAbility(abilityKeys[input.KeyCode])
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		m1Held = false
	elseif input.KeyCode == Config.Keys.Block then
		stopBlock(true)
	end
end)

-- Tapping ability slots
for i, slot in slots do
	slot.Tap.Activated:Connect(function()
		tryAbility(i)
	end)
end

-- Phone / tablet buttons: ATTACK, BLOCK, DASH
if UserInputService.TouchEnabled then
	local touchFrame = create("Frame", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -20, 1, -190),
		Size = UDim2.fromOffset(200, 150),
		BackgroundTransparency = 1,
		Parent = hud,
	})
	local function touchButton(text, position, size, color)
		local b = create("TextButton", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = position,
			Size = size,
			BackgroundColor3 = color,
			BackgroundTransparency = 0.25,
			Font = Enum.Font.GothamBlack,
			TextSize = 15,
			TextColor3 = Color3.new(1, 1, 1),
			Text = text,
			Parent = touchFrame,
		})
		corner(b, 40)
		return b
	end
	local attackButton = touchButton("ATTACK", UDim2.fromScale(0.7, 0.6), UDim2.fromOffset(84, 84), Color3.fromRGB(200, 50, 70))
	local blockButton = touchButton("BLOCK", UDim2.fromScale(0.2, 0.75), UDim2.fromOffset(64, 64), Color3.fromRGB(60, 120, 220))
	local dashButton = touchButton("DASH", UDim2.fromScale(0.3, 0.15), UDim2.fromOffset(60, 60), Color3.fromRGB(110, 60, 200))
	attackButton.MouseButton1Down:Connect(function()
		m1Held = true
		tryM1()
	end)
	attackButton.MouseButton1Up:Connect(function()
		m1Held = false
	end)
	attackButton.MouseLeave:Connect(function()
		m1Held = false
	end)
	blockButton.MouseButton1Down:Connect(startBlock)
	blockButton.MouseButton1Up:Connect(function()
		stopBlock(true)
	end)
	blockButton.MouseLeave:Connect(function()
		stopBlock(true)
	end)
	dashButton.Activated:Connect(tryDash)
end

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
	BlackFlash = Color3.fromRGB(200, 0, 30),
	Jackpot = Color3.fromRGB(120, 255, 160),
}
local FX_TEXT = {
	GuardBreak = "GUARD BREAK",
	Jackpot = "JACKPOT!",
}

local HIT_SOUNDS = {
	Hit = "Hit",
	Final = "HeavyHit",
	Block = "Block",
	GuardBreak = "GuardBreak",
	BlackFlash = "BlackFlash",
}

local function particleBurst(position, color, count)
	local holder = create("Part", {
		Size = Vector3.one * 0.2,
		Position = position,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Transparency = 1,
		Parent = workspace,
	})
	local emitter = create("ParticleEmitter", {
		Color = ColorSequence.new(color),
		LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.2, 0.45),
		Speed = NumberRange.new(18, 34),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 6,
		Rate = 0,
		Parent = holder,
	})
	emitter:Emit(count)
	Debris:AddItem(holder, 1)
end

local function hitEffect(position, kind)
	SoundPlayer.Play(HIT_SOUNDS[kind] or "Hit", position)
	if player:GetAttribute("Setting_Effects") == false then
		return
	end
	local big = kind == "Final" or kind == "GuardBreak" or kind == "BlackFlash"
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
	local size = kind == "BlackFlash" and 12 or (big and 7 or 4)
	local tween = TweenService:Create(part, TweenInfo.new(big and 0.35 or 0.2, Enum.EasingStyle.Quad), {
		Size = Vector3.one * size,
		Transparency = 1,
	})
	tween.Completed:Connect(function()
		part:Destroy()
	end)
	tween:Play()
	particleBurst(position, FX_COLORS[kind] or FX_COLORS.Hit, kind == "BlackFlash" and 40 or (big and 20 or 8))
end

local function damageNumber(position, amount, kind)
	if kind == "Jackpot" then
		SoundPlayer.Play("Reward")
	end
	if player:GetAttribute("Setting_DamageNumbers") == false then
		return
	end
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
		Size = UDim2.fromOffset(180, 40),
		AlwaysOnTop = true,
		Parent = anchor,
	})
	local text = FX_TEXT[kind] or tostring(amount)
	if kind == "BlackFlash" then
		text = "BLACK FLASH " .. tostring(amount)
	end
	local label = create("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = (kind == "Hit" or kind == "Block") and 22 or 28,
		TextColor3 = FX_COLORS[kind] or FX_COLORS.Hit,
		TextStrokeTransparency = 0.3,
		Text = text,
		Parent = billboard,
	})
	TweenService:Create(billboard, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { StudsOffset = Vector3.new(0, 2.5, 0) })
		:Play()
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
		elseif action == "AbilityStart" then
			local slot, cooldown = ...
			cooldownEnds[slot] = os.clock() + cooldown
			local track = abilityTracks[slot]
			if track then
				track:Play(0.05)
			end
			local moves = currentMoves()
			local move = moves and moves[slot]
			SoundPlayer.Play(move and move.Type == "Domain" and "Domain" or "Ability")
		elseif action == "AbilityFail" then
			toast(..., Color3.fromRGB(255, 120, 120), "Error")
		end
	end)
end
