-- LeaderboardServer (Script, ServerScriptService)
-- Global top-player boards (all servers) for Level and Kills.
--
-- WHERE THE BOARDS GO: put a Part in Workspace named "LevelBoard" and one named "KillsBoard"
-- (a flat wall-shaped part works best; the board shows on its Front face).
-- If those parts don't exist, boards are made near the middle of the map for testing.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerData = require(ServerScriptService:WaitForChild("PlayerData"))

local UPDATE_INTERVAL = 120 -- seconds between refreshes (DataStores have limits)
local SHOW_TOP = 10

local BOARDS = {
	{
		Key = "Level",
		Title = "TOP LEVELS",
		StoreName = "JJA_TopLevel_v1",
		PartName = "LevelBoard",
		Default = CFrame.new(-30, 9, -45) * CFrame.Angles(0, math.rad(30), 0),
		Color = Color3.fromRGB(255, 215, 90),
		Value = function(data)
			-- Level first, XP breaks ties
			return data.Level * 10000000 + math.min(data.XP, 9999999)
		end,
		Display = function(value)
			return "Lv " .. (value // 10000000)
		end,
	},
	{
		Key = "Kills",
		Title = "TOP EXORCISTS",
		StoreName = "JJA_TopKills_v1",
		PartName = "KillsBoard",
		Default = CFrame.new(30, 9, -45) * CFrame.Angles(0, math.rad(-30), 0),
		Color = Color3.fromRGB(255, 90, 110),
		Value = function(data)
			return data.Kills or 0
		end,
		Display = function(value)
			return tostring(value) .. " kills"
		end,
	},
}

local function makeBoardPart(board)
	local part = workspace:FindFirstChild(board.PartName)
	if part and part:IsA("BasePart") then
		return part
	end
	part = Instance.new("Part")
	part.Name = board.PartName
	part.Anchored = true
	part.Size = Vector3.new(14, 16, 1)
	part.CFrame = board.Default
	part.Color = Color3.fromRGB(15, 10, 25)
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = workspace
	return part
end

local function buildGui(board, part)
	local old = part:FindFirstChild("LeaderboardGui")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "LeaderboardGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = part

	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(12, 8, 20)
	back.Parent = gui

	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 0.12)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.TextColor3 = board.Color
	title.Text = board.Title
	title.Parent = back

	local list = Instance.new("Frame")
	list.Position = UDim2.fromScale(0.04, 0.14)
	list.Size = UDim2.fromScale(0.92, 0.84)
	list.BackgroundTransparency = 1
	list.Parent = back
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local rows = {}
	for i = 1, SHOW_TOP do
		local row = Instance.new("TextLabel")
		row.LayoutOrder = i
		row.Size = UDim2.fromScale(1, 1 / SHOW_TOP)
		row.BackgroundTransparency = 1
		row.Font = Enum.Font.GothamBold
		row.TextScaled = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = i <= 3 and board.Color or Color3.fromRGB(220, 220, 230)
		row.Text = ""
		row.Parent = list
		rows[i] = row
	end
	return rows
end

local nameCache = {}
local function nameOf(userId)
	if nameCache[userId] then
		return nameCache[userId]
	end
	local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	name = ok and name or "Player"
	nameCache[userId] = name
	return name
end

local boards = {}
for _, board in BOARDS do
	local ok, store = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, board.StoreName)
	if ok then
		board.Store = store
		board.Rows = buildGui(board, makeBoardPart(board))
		table.insert(boards, board)
	else
		warn("[Leaderboard] DataStores unavailable: " .. tostring(store))
	end
end

local function saveScores(player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	for _, board in boards do
		pcall(board.Store.SetAsync, board.Store, tostring(player.UserId), board.Value(data))
	end
end

local function refresh()
	for _, board in boards do
		local ok, pages = pcall(board.Store.GetSortedAsync, board.Store, false, SHOW_TOP)
		if ok then
			local entries = pages:GetCurrentPage()
			for i, row in board.Rows do
				local entry = entries[i]
				if entry then
					local userId = tonumber(entry.key)
					row.Text = ("%d.  %s   %s"):format(i, userId and nameOf(userId) or "?", board.Display(entry.value))
				else
					row.Text = ""
				end
			end
		end
	end
end

Players.PlayerRemoving:Connect(saveScores)

task.spawn(function()
	task.wait(10)
	while true do
		for _, player in Players:GetPlayers() do
			saveScores(player)
			task.wait(0.5)
		end
		refresh()
		task.wait(UPDATE_INTERVAL)
	end
end)
