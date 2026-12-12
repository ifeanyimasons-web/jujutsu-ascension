-- LoadingScreen (LocalScript) — put in ReplicatedFirst
-- Jujutsu Ascension loading screen + main menu + clan/CT spins + codes.
-- The menu can be reopened from the in-game MENU button (it sets the player's "MenuOpen" attribute).

local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ContentProvider = game:GetService("ContentProvider")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

ReplicatedFirst:RemoveDefaultLoadingScreen()
player:SetAttribute("MenuOpen", true) -- tells the combat HUD and controls to wait
pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, false)

---------------------------------------------------------------------
-- SETTINGS (change these however you like)
---------------------------------------------------------------------
local GAME_TITLE = "JUJUTSU ASCENSION"
local MIN_LOAD_TIME = 4 -- seconds; stops the screen from flashing by too fast
local ACCENT = Color3.fromRGB(140, 60, 255) -- cursed energy purple
local ACCENT_2 = Color3.fromRGB(255, 70, 140) -- pink highlight
local TIPS = {
	"Tip: Higher grade curses drop more XP.",
	"Tip: Blocking reduces incoming damage.",
	"Tip: Watch your cursed energy before using techniques.",
	"Tip: Reach level 45 (Grade 1) to unlock your ultimate on V.",
	"Tip: Earn Yen by exorcising curses, then buy more spins.",
	"Tip: Check the CODES tab for free spins.",
	"Tip: The 4th hit of an M1 combo breaks blocks.",
	"Tip: Dash to escape when a curse is about to hit you.",
}

---------------------------------------------------------------------
-- UI HELPERS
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
	return create("UICorner", { CornerRadius = radius or UDim.new(1, 0), Parent = parent })
end

-- A dark button with a glowing outline that grows when you hover it
local function makeButton(text, position, size, strokeColor, hoverColor, parent)
	local button = create("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = size,
		BackgroundColor3 = Color3.fromRGB(25, 15, 40),
		AutoButtonColor = false,
		Text = text,
		Font = Enum.Font.GothamBlack,
		TextColor3 = Color3.new(1, 1, 1),
		TextSize = 24,
		Parent = parent,
	})
	corner(button, UDim.new(0, 10))
	local stroke = create("UIStroke", {
		Color = strokeColor,
		Thickness = 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = button,
	})
	local bigSize = UDim2.new(size.X.Scale, size.X.Offset + 15, size.Y.Scale, size.Y.Offset + 4)
	button.MouseEnter:Connect(function()
		TweenService:Create(button, TweenInfo.new(0.15), { Size = bigSize }):Play()
		TweenService:Create(stroke, TweenInfo.new(0.15), { Color = hoverColor, Thickness = 3 }):Play()
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(button, TweenInfo.new(0.15), { Size = size }):Play()
		TweenService:Create(stroke, TweenInfo.new(0.15), { Color = strokeColor, Thickness = 2 }):Play()
	end)
	return button
end

---------------------------------------------------------------------
-- BUILD THE LOADING SCREEN
---------------------------------------------------------------------
local gui = create("ScreenGui", {
	Name = "LoadingScreen",
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	DisplayOrder = 100,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
})

local root = create("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(8, 6, 14),
	BorderSizePixel = 0,
	Parent = gui,
})
create("UIGradient", {
	Rotation = 90,
	Color = ColorSequence.new(Color3.fromRGB(35, 12, 60), Color3.fromRGB(5, 3, 10)),
	Parent = root,
})

local particleLayer = create("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	ClipsDescendants = true,
	Parent = root,
})

local title = create("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.4),
	Size = UDim2.new(0.85, 0, 0, 90),
	BackgroundTransparency = 1,
	Text = GAME_TITLE,
	Font = Enum.Font.GothamBlack,
	TextColor3 = Color3.new(1, 1, 1),
	TextScaled = true,
	Parent = root,
})
create("UITextSizeConstraint", { MaxTextSize = 80, Parent = title })
local titleGlow = create("UIStroke", {
	Color = ACCENT,
	Thickness = 3,
	Transparency = 0.6,
	Parent = title,
})

local barBack = create("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.7),
	Size = UDim2.new(0.45, 0, 0, 8),
	BackgroundColor3 = Color3.fromRGB(30, 22, 48),
	BorderSizePixel = 0,
	Parent = root,
})
corner(barBack)

local barFill = create("Frame", {
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = Color3.new(1, 1, 1),
	BorderSizePixel = 0,
	Parent = barBack,
})
corner(barFill)
create("UIGradient", { Color = ColorSequence.new(ACCENT, ACCENT_2), Parent = barFill })

local status = create("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0.7, 14),
	Size = UDim2.new(0.45, 0, 0, 20),
	BackgroundTransparency = 1,
	Text = "Gathering cursed energy... 0%",
	Font = Enum.Font.GothamMedium,
	TextColor3 = Color3.fromRGB(200, 190, 230),
	TextSize = 16,
	Parent = root,
})

local tipLabel = create("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -30),
	Size = UDim2.new(0.8, 0, 0, 22),
	BackgroundTransparency = 1,
	Text = TIPS[math.random(#TIPS)],
	Font = Enum.Font.Gotham,
	TextColor3 = Color3.fromRGB(150, 140, 175),
	TextSize = 16,
	Parent = root,
})

-- Main menu buttons (hidden until loading finishes)
local playButton = makeButton("PLAY", UDim2.fromScale(0.5, 0.6), UDim2.fromOffset(240, 56), ACCENT, ACCENT_2, root)
local spinClanButton = makeButton(
	"SPIN CLAN",
	UDim2.new(0.5, 0, 0.6, 70),
	UDim2.fromOffset(240, 50),
	Color3.fromRGB(255, 200, 60),
	Color3.fromRGB(255, 240, 150),
	root
)
spinClanButton.TextSize = 20
local spinCTButton = makeButton(
	"SPIN CT",
	UDim2.new(0.5, 0, 0.6, 132),
	UDim2.fromOffset(240, 50),
	Color3.fromRGB(255, 70, 90),
	Color3.fromRGB(255, 160, 170),
	root
)
spinCTButton.TextSize = 20
local codesButton = makeButton(
	"CODES",
	UDim2.new(0.5, 0, 0.6, 194),
	UDim2.fromOffset(240, 50),
	Color3.fromRGB(90, 220, 140),
	Color3.fromRGB(180, 255, 200),
	root
)
codesButton.TextSize = 20
codesButton.Visible = false
playButton.Visible = false
spinClanButton.Visible = false
spinCTButton.Visible = false

---------------------------------------------------------------------
-- EFFECTS
---------------------------------------------------------------------
-- Pulsing glow on the title
TweenService:Create(
	titleGlow,
	TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
	{ Transparency = 0, Thickness = 5 }
):Play()

-- Cursed energy particles floating upward
task.spawn(function()
	while gui.Parent do
		if not root.Visible then
			task.wait(0.5)
			continue
		end
		local size = math.random(3, 7)
		local startX = math.random()
		local particle = create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(startX, 1.05),
			Size = UDim2.fromOffset(size, size),
			BackgroundColor3 = math.random() < 0.75 and ACCENT or ACCENT_2,
			BackgroundTransparency = 0.2,
			BorderSizePixel = 0,
			Parent = particleLayer,
		})
		corner(particle)
		local duration = math.random(40, 75) / 10
		local tween = TweenService:Create(particle, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
			Position = UDim2.fromScale(startX + (math.random() - 0.5) * 0.15, -0.05),
			BackgroundTransparency = 1,
		})
		tween.Completed:Connect(function()
			particle:Destroy()
		end)
		tween:Play()
		task.wait(0.08)
	end
end)

-- Rotate tips
task.spawn(function()
	while gui.Parent do
		task.wait(4)
		TweenService:Create(tipLabel, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
		task.wait(0.3)
		tipLabel.Text = TIPS[math.random(#TIPS)]
		TweenService:Create(tipLabel, TweenInfo.new(0.3), { TextTransparency = 0 }):Play()
	end
end)

---------------------------------------------------------------------
-- LOADING
---------------------------------------------------------------------
local startTime = os.clock()
local realProgress = 0
local shownProgress = 0

-- Smoothly animate the bar; it can't finish faster than MIN_LOAD_TIME
local barConnection = RunService.RenderStepped:Connect(function(dt)
	local timeCap = math.clamp((os.clock() - startTime) / MIN_LOAD_TIME, 0, 1)
	local target = math.min(realProgress, timeCap)
	shownProgress += (target - shownProgress) * math.min(dt * 8, 1)
	barFill.Size = UDim2.fromScale(shownProgress, 1)
	status.Text = ("Gathering cursed energy... %d%%"):format(math.floor(shownProgress * 100 + 0.5))
end)

if not game:IsLoaded() then
	game.Loaded:Wait()
end

-- Collect things that have images, sounds, meshes or animations to preload
local CONTENT_CLASSES = {
	Decal = true,
	Texture = true,
	ImageLabel = true,
	ImageButton = true,
	Sound = true,
	MeshPart = true,
	SpecialMesh = true,
	Animation = true,
	ParticleEmitter = true,
}
local assets = {}
for _, container in { workspace, ReplicatedStorage, game:GetService("Lighting"), StarterGui } do
	for _, descendant in container:GetDescendants() do
		if CONTENT_CLASSES[descendant.ClassName] then
			table.insert(assets, descendant)
		end
	end
end

local CHUNK = 10
local total = #assets
for i = 1, total, CHUNK do
	local last = math.min(i + CHUNK - 1, total)
	pcall(ContentProvider.PreloadAsync, ContentProvider, table.move(assets, i, last, 1, {}))
	realProgress = last / total
end
realProgress = 1

while shownProgress < 0.995 do
	task.wait()
end
barConnection:Disconnect()
barFill.Size = UDim2.fromScale(1, 1)
status.Text = "Ready"

-- Sounds (SoundConfig in ReplicatedStorage)
local soundPlayer = nil
local function playSound(name)
	if not soundPlayer then
		local module = ReplicatedStorage:FindFirstChild("SoundPlayer")
		local ok, result = pcall(require, module)
		soundPlayer = ok and result or { Play = function() end }
	end
	soundPlayer.Play(name)
end

---------------------------------------------------------------------
-- SPIN SCREENS (one design, used for both Clan and CT)
---------------------------------------------------------------------
local GRAY = Color3.fromRGB(120, 120, 130)
local BIG_REVEAL = { ["Special Grade"] = true, ["Disaster Grade"] = true, ["Calamity Grade"] = true }

local function formatChance(chance)
	if chance % 1 == 0 then
		return ("%d%%"):format(chance)
	end
	return ("%.1f%%"):format(chance)
end

--[[ spec fields:
	Title        text at the top
	YourLabel    text above the current item
	ConfigName   ModuleScript name in ReplicatedStorage
	ItemsKey     list of items inside the config (e.g. "Clans")
	GetItem      config function that finds an item by name (e.g. "GetClan")
	RowDetail    item field shown on the right of each side-list row
	RemotesName  folder name in ReplicatedStorage made by the server script
	GetFn        RemoteFunction that returns the player's data
	SpinFn       RemoteFunction that spins
	BuyFn        RemoteFunction that buys one spin with Yen
	Field        field in the server's reply holding the result (e.g. "Clan")
	ServerName   server script name, for the error message
	EmptyText    shown when the player has nothing yet
]]
local function createSpinScreen(spec)
	local screen = create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 10,
		Parent = gui,
	})

	local config, remotes
	local resolved = false
	local rows = {} -- [itemName] = row frame in the side lists
	local data = nil -- reply from the server
	local spinning = false

	local titleLabel = create("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 30),
		Size = UDim2.new(0.4, 0, 0, 50),
		BackgroundTransparency = 1,
		Text = spec.Title,
		Font = Enum.Font.GothamBlack,
		TextSize = 44,
		TextColor3 = Color3.new(1, 1, 1),
		Parent = screen,
	})
	create("UIStroke", { Color = ACCENT, Thickness = 2, Transparency = 0.3, Parent = titleLabel })

	local function centerLabel(position, height, text, font, size, color)
		return create("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = position,
			Size = UDim2.new(0.36, 0, 0, height),
			BackgroundTransparency = 1,
			Text = text,
			Font = font,
			TextSize = size,
			TextColor3 = color,
			TextWrapped = true,
			Parent = screen,
		})
	end

	centerLabel(UDim2.fromScale(0.5, 0.3), 24, spec.YourLabel, Enum.Font.GothamBold, 18, Color3.fromRGB(150, 150, 160))
	local nameLabel = centerLabel(UDim2.fromScale(0.5, 0.39), 80, "...", Enum.Font.GothamBlack, 56, Color3.new(1, 1, 1))
	nameLabel.TextScaled = true
	create("UITextSizeConstraint", { MaxTextSize = 60, Parent = nameLabel })
	local nameStroke = create("UIStroke", { Thickness = 2, Transparency = 0.5, Parent = nameLabel })
	local nameScale = create("UIScale", { Parent = nameLabel })
	local rarityLabel = centerLabel(UDim2.new(0.5, 0, 0.39, 55), 26, "", Enum.Font.GothamBold, 22, Color3.new(1, 1, 1))
	local descLabel = centerLabel(UDim2.new(0.5, 0, 0.39, 92), 44, "", Enum.Font.Gotham, 17, Color3.fromRGB(190, 190, 200))
	local spinsLabel = centerLabel(UDim2.fromScale(0.5, 0.64), 26, "", Enum.Font.GothamBold, 20, Color3.fromRGB(255, 200, 60))

	local spinButton = makeButton(
		"SPIN",
		UDim2.fromScale(0.5, 0.72),
		UDim2.fromOffset(220, 58),
		Color3.fromRGB(255, 200, 60),
		Color3.fromRGB(255, 240, 150),
		screen
	)
	spinButton.TextSize = 28
	local buyButton = makeButton(
		"BUY SPIN",
		UDim2.new(0.5, 0, 0.72, 62),
		UDim2.fromOffset(220, 42),
		Color3.fromRGB(90, 220, 140),
		Color3.fromRGB(180, 255, 200),
		screen
	)
	buyButton.TextSize = 17
	local backButton = makeButton(
		"BACK",
		UDim2.new(0.5, 0, 0.72, 116),
		UDim2.fromOffset(160, 44),
		Color3.fromRGB(90, 90, 100),
		Color3.fromRGB(200, 200, 210),
		screen
	)
	backButton.TextSize = 18

	-- Colored flash when you land something
	local flash = create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 20,
		Parent = screen,
	})

	local function getItem(name)
		return config and name and config[spec.GetItem](name)
	end

	local function colorOf(name)
		local item = getItem(name)
		local rarity = item and config.GetRarity(item.Rarity)
		return rarity and rarity.Color or GRAY
	end

	-- One side column listing grades and their items
	local function buildColumn(anchorX, positionX, rarities)
		local column = create("ScrollingFrame", {
			AnchorPoint = Vector2.new(anchorX, 0),
			Position = UDim2.fromScale(positionX, 0.12),
			Size = UDim2.fromScale(0.27, 0.82),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 4,
			ScrollBarImageColor3 = ACCENT,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			Parent = screen,
		})
		create("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = column })

		local order = 0
		for _, rarity in rarities do
			order += 1
			local header = create("TextLabel", {
				LayoutOrder = order,
				Size = UDim2.new(1, -8, 0, 30),
				BackgroundTransparency = 1,
				Text = string.upper(rarity.Name) .. "  ·  " .. formatChance(rarity.Chance),
				Font = Enum.Font.GothamBlack,
				TextSize = 19,
				TextColor3 = rarity.Color,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = column,
			})
			create("UIStroke", { Color = rarity.Color, Transparency = 0.75, Thickness = 1.5, Parent = header })

			for _, item in config[spec.ItemsKey] do
				if item.Rarity == rarity.Name then
					order += 1
					local row = create("Frame", {
						LayoutOrder = order,
						Size = UDim2.new(1, -8, 0, 28),
						BackgroundColor3 = rarity.Color,
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						Parent = column,
					})
					corner(row, UDim.new(0, 6))
					create("TextLabel", {
						Position = UDim2.fromOffset(12, 0),
						Size = UDim2.new(0.62, -12, 1, 0),
						BackgroundTransparency = 1,
						Text = item.Name,
						Font = Enum.Font.GothamBold,
						TextSize = 16,
						TextColor3 = Color3.new(1, 1, 1),
						TextXAlignment = Enum.TextXAlignment.Left,
						TextTruncate = Enum.TextTruncate.AtEnd,
						Parent = row,
					})
					create("TextLabel", {
						Position = UDim2.fromScale(0.62, 0),
						Size = UDim2.new(0.38, -10, 1, 0),
						BackgroundTransparency = 1,
						Text = item[spec.RowDetail] or "",
						Font = Enum.Font.Gotham,
						TextSize = 13,
						TextColor3 = Color3.fromRGB(150, 150, 160),
						TextXAlignment = Enum.TextXAlignment.Right,
						TextTruncate = Enum.TextTruncate.AtEnd,
						Parent = row,
					})
					rows[item.Name] = row
				end
			end

			order += 1
			create("Frame", { LayoutOrder = order, Size = UDim2.new(1, 0, 0, 10), BackgroundTransparency = 1, Parent = column })
		end
	end

	local function updateSpins()
		if not data then
			spinsLabel.Text = ""
			return
		end
		spinsLabel.Text = ("Spins left: %s     Yen: ¥%s"):format(tostring(data.Spins or 0), tostring(data.Yen or 0))
		buyButton.Text = data.Price and ("BUY SPIN  ¥" .. data.Price) or "BUY SPIN"
	end

	local function showItem(name)
		for rowName, row in rows do
			row.BackgroundTransparency = (rowName == name) and 0.75 or 1
		end
		if not name then
			nameLabel.Text = "NONE"
			nameLabel.TextColor3 = GRAY
			nameStroke.Color = Color3.fromRGB(60, 60, 70)
			rarityLabel.Text = ""
			descLabel.Text = spec.EmptyText
			return
		end
		local item = getItem(name)
		local color = colorOf(name)
		nameLabel.Text = string.upper(name)
		nameLabel.TextColor3 = color
		nameStroke.Color = color
		rarityLabel.Text = item and string.upper(item.Rarity) or ""
		rarityLabel.TextColor3 = color
		descLabel.Text = item and item.Description or ""
	end

	local function reveal(name)
		playSound("Reveal")
		local item = getItem(name)
		local big = item and BIG_REVEAL[item.Rarity]
		flash.BackgroundColor3 = colorOf(name)
		flash.BackgroundTransparency = big and 0 or 0.5
		TweenService:Create(flash, TweenInfo.new(big and 1.2 or 0.6), { BackgroundTransparency = 1 }):Play()
		nameScale.Scale = big and 1.8 or 1.35
		TweenService:Create(nameScale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end

	local function loadData()
		if not remotes then
			return
		end
		local remote = remotes:FindFirstChild(spec.GetFn)
		if not remote then
			return
		end
		local ok, result = pcall(remote.InvokeServer, remote)
		if ok and type(result) == "table" then
			data = result
		end
	end

	local function refresh()
		if not resolved then
			nameLabel.Text = "..."
			descLabel.Text = "Loading..."
			return
		end
		if not config or not remotes then
			nameLabel.Text = "ERROR"
			nameLabel.TextColor3 = Color3.fromRGB(255, 80, 80)
			descLabel.Text = ("Missing %s (ReplicatedStorage) or %s (ServerScriptService)"):format(spec.ConfigName, spec.ServerName)
			return
		end
		showItem(data and data[spec.Field])
		updateSpins()
	end

	spinButton.Activated:Connect(function()
		if spinning or not resolved or not config or not remotes then
			return
		end
		local remote = remotes:FindFirstChild(spec.SpinFn)
		if not remote then
			return
		end
		spinning = true
		spinButton.Text = "..."

		local ok, result = pcall(remote.InvokeServer, remote)
		if ok and type(result) == "table" and result.Spins ~= nil then
			data = data or {}
			data.Spins, data.Yen, data.Price = result.Spins, result.Yen, result.Price
		end
		if not ok or type(result) ~= "table" or not result.Ok then
			spinsLabel.Text = (ok and type(result) == "table" and result.Message) or "Spin failed, try again"
			task.wait(1.5)
			updateSpins()
			spinButton.Text = "SPIN"
			spinning = false
			return
		end

		-- Roulette: flick through random items, slowing down
		rarityLabel.Text = ""
		descLabel.Text = ""
		for _, row in rows do
			row.BackgroundTransparency = 1
		end
		local items = config[spec.ItemsKey]
		local delay = 0.04
		for _ = 1, 22 do
			local item = items[math.random(#items)]
			local color = colorOf(item.Name)
			nameLabel.Text = string.upper(item.Name)
			nameLabel.TextColor3 = color
			nameStroke.Color = color
			playSound("Spin")
			task.wait(delay)
			delay *= 1.11
		end

		data[spec.Field] = result[spec.Field]
		showItem(result[spec.Field])
		reveal(result[spec.Field])
		updateSpins()

		spinButton.Text = "SPIN"
		spinning = false
	end)

	local buying = false
	buyButton.Activated:Connect(function()
		if spinning or buying or not remotes then
			return
		end
		local remote = remotes:FindFirstChild(spec.BuyFn)
		if not remote then
			return
		end
		buying = true
		local ok, result = pcall(remote.InvokeServer, remote)
		if ok and type(result) == "table" then
			if result.Spins ~= nil then
				data = data or {}
				data.Spins, data.Yen, data.Price = result.Spins, result.Yen, result.Price
			end
			spinsLabel.Text = result.Message or ""
			if not result.Ok then
				task.wait(1.5)
			else
				task.wait(0.6)
			end
		end
		updateSpins()
		buying = false
	end)

	backButton.Activated:Connect(function()
		if not spinning then
			screen.Visible = false
		end
	end)

	-- Find the config + server remotes in the background, then build the side lists
	task.spawn(function()
		local module = ReplicatedStorage:WaitForChild(spec.ConfigName, 10)
		remotes = ReplicatedStorage:WaitForChild(spec.RemotesName, 10)
		if module then
			local ok, result = pcall(require, module)
			if ok then
				config = result
			else
				warn("[Menu] " .. spec.ConfigName .. " has an error: " .. tostring(result))
			end
		end
		if config then
			local half = math.ceil(#config.Rarities / 2)
			local left, right = {}, {}
			for i, rarity in config.Rarities do
				table.insert(i <= half and left or right, rarity)
			end
			buildColumn(0, 0.03, left)
			buildColumn(1, 0.97, right)
		end
		resolved = true
		loadData()
		if screen.Visible then
			refresh()
		end
	end)

	local function open()
		screen.Visible = true
		refresh()
		if resolved then
			task.spawn(function()
				loadData()
				if screen.Visible and not spinning then
					refresh()
				end
			end)
		end
	end

	return { Screen = screen, Open = open }
end

local clanScreen = createSpinScreen({
	Title = "CLAN SPIN",
	YourLabel = "YOUR CLAN",
	ConfigName = "ClanConfig",
	ItemsKey = "Clans",
	GetItem = "GetClan",
	RowDetail = "Description",
	RemotesName = "ClanRemotes",
	GetFn = "GetClanData",
	SpinFn = "SpinClan",
	BuyFn = "BuyClanSpin",
	Field = "Clan",
	ServerName = "SpinServer",
	EmptyText = "Spin to get your clan!",
})

local ctScreen = createSpinScreen({
	Title = "CURSED TECHNIQUE SPIN",
	YourLabel = "YOUR CURSED TECHNIQUE",
	ConfigName = "CTConfig",
	ItemsKey = "Techniques",
	GetItem = "GetTechnique",
	RowDetail = "User",
	RemotesName = "CTRemotes",
	GetFn = "GetCTData",
	SpinFn = "SpinCT",
	BuyFn = "BuyCTSpin",
	Field = "Technique",
	ServerName = "SpinServer",
	EmptyText = "Spin to get your cursed technique!",
})

---------------------------------------------------------------------
-- CODES SCREEN
---------------------------------------------------------------------
local codesScreen = create("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 10,
	Parent = gui,
})
local codesTitle = create("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 30),
	Size = UDim2.new(0.4, 0, 0, 50),
	BackgroundTransparency = 1,
	Text = "CODES",
	Font = Enum.Font.GothamBlack,
	TextSize = 44,
	TextColor3 = Color3.new(1, 1, 1),
	Parent = codesScreen,
})
create("UIStroke", { Color = ACCENT, Thickness = 2, Transparency = 0.3, Parent = codesTitle })
create("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.33),
	Size = UDim2.new(0.5, 0, 0, 24),
	BackgroundTransparency = 1,
	Text = "Enter a code for free rewards!",
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	TextColor3 = Color3.fromRGB(150, 150, 160),
	Parent = codesScreen,
})
local codeBox = create("TextBox", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.43),
	Size = UDim2.fromOffset(380, 56),
	BackgroundColor3 = Color3.fromRGB(25, 15, 40),
	ClearTextOnFocus = false,
	PlaceholderText = "Type code here...",
	PlaceholderColor3 = Color3.fromRGB(110, 100, 130),
	Text = "",
	Font = Enum.Font.GothamBold,
	TextSize = 24,
	TextColor3 = Color3.new(1, 1, 1),
	Parent = codesScreen,
})
corner(codeBox, UDim.new(0, 8))
create("UIStroke", { Color = ACCENT, Thickness = 2, Parent = codeBox })
local codeResult = create("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.43, 52),
	Size = UDim2.new(0.6, 0, 0, 26),
	BackgroundTransparency = 1,
	Text = "",
	Font = Enum.Font.GothamBold,
	TextSize = 19,
	TextWrapped = true,
	TextColor3 = Color3.new(1, 1, 1),
	Parent = codesScreen,
})
local redeemButton = makeButton(
	"REDEEM",
	UDim2.fromScale(0.5, 0.62),
	UDim2.fromOffset(220, 58),
	Color3.fromRGB(90, 220, 140),
	Color3.fromRGB(180, 255, 200),
	codesScreen
)
redeemButton.TextSize = 26
local codesBack = makeButton(
	"BACK",
	UDim2.new(0.5, 0, 0.62, 72),
	UDim2.fromOffset(160, 44),
	Color3.fromRGB(90, 90, 100),
	Color3.fromRGB(200, 200, 210),
	codesScreen
)
codesBack.TextSize = 18

local redeeming = false
local function redeem()
	if redeeming then
		return
	end
	local code = codeBox.Text
	if code:gsub("%s", "") == "" then
		codeResult.TextColor3 = Color3.fromRGB(255, 120, 120)
		codeResult.Text = "Type a code first"
		return
	end
	local remotes = ReplicatedStorage:FindFirstChild("CodesRemotes")
	local remote = remotes and remotes:FindFirstChild("RedeemCode")
	if not remote then
		codeResult.TextColor3 = Color3.fromRGB(255, 120, 120)
		codeResult.Text = "Codes are offline (CodesServer isn't running)"
		return
	end
	redeeming = true
	redeemButton.Text = "..."
	local ok, result = pcall(remote.InvokeServer, remote, code)
	if ok and type(result) == "table" then
		codeResult.TextColor3 = result.Ok and Color3.fromRGB(120, 255, 150) or Color3.fromRGB(255, 120, 120)
		codeResult.Text = tostring(result.Message or "")
		if result.Ok then
			codeBox.Text = ""
		end
	else
		codeResult.TextColor3 = Color3.fromRGB(255, 120, 120)
		codeResult.Text = "Something went wrong, try again"
	end
	redeemButton.Text = "REDEEM"
	redeeming = false
end
redeemButton.Activated:Connect(redeem)
codeBox.FocusLost:Connect(function(enterPressed)
	if enterPressed then
		redeem()
	end
end)
codesBack.Activated:Connect(function()
	codesScreen.Visible = false
end)

spinClanButton.Activated:Connect(clanScreen.Open)
spinCTButton.Activated:Connect(ctScreen.Open)

spinClanButton.Activated:Connect(clanScreen.Open)
spinCTButton.Activated:Connect(ctScreen.Open)
codesButton.Activated:Connect(function()
	codeResult.Text = ""
	codesScreen.Visible = true
end)

---------------------------------------------------------------------
-- MAIN MENU
---------------------------------------------------------------------
task.wait(0.3)
barBack.Visible = false
status.Visible = false
local menuButtons = { playButton, spinClanButton, spinCTButton, codesButton }
for _, button in menuButtons do
	button.Visible = true
	button.TextTransparency = 1
	TweenService:Create(button, TweenInfo.new(0.4), { TextTransparency = 0 }):Play()
end

local fader = create("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ZIndex = 50,
	Parent = gui,
})

local transitioning = false
local function fadeThrough(middle)
	transitioning = true
	local fadeIn = TweenService:Create(fader, TweenInfo.new(0.4, Enum.EasingStyle.Quad), { BackgroundTransparency = 0 })
	fadeIn:Play()
	fadeIn.Completed:Wait()
	middle()
	local fadeOut = TweenService:Create(fader, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 })
	fadeOut:Play()
	fadeOut.Completed:Wait()
	transitioning = false
end

-- PLAY / RESUME: fade into the game
playButton.Activated:Connect(function()
	if transitioning or not root.Visible then
		return
	end
	fadeThrough(function()
		root.Visible = false
		clanScreen.Screen.Visible = false
		ctScreen.Screen.Visible = false
		codesScreen.Visible = false
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, true)
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Health, false)
		player:SetAttribute("MenuOpen", false)
	end)
end)

-- MENU button in the game: bring the menu back
player:GetAttributeChangedSignal("MenuOpen"):Connect(function()
	if player:GetAttribute("MenuOpen") ~= true or root.Visible or transitioning then
		return
	end
	fadeThrough(function()
		playButton.Text = "RESUME"
		title.Visible = true
		tipLabel.Visible = true
		root.Visible = true
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, false)
	end)
end)
