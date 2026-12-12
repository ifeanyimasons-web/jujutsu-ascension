-- Remotes (ModuleScript, ServerScriptService)
-- One RemoteFunction ("GameRemotes.Request") and one RemoteEvent ("GameRemotes.Push") shared by
-- the inventory, shop, quests, daily rewards, store, trading and settings systems.
--
--   Remotes.On("BuyItem", function(player, itemName) return { Ok = true } end)
--   Remotes.Push(player, "TradeInvite", { From = "Name" })

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = {}

local folder = ReplicatedStorage:FindFirstChild("GameRemotes")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "GameRemotes"
	folder.Parent = ReplicatedStorage
end

local request = Instance.new("RemoteFunction")
request.Name = "Request"
request.Parent = folder

local push = Instance.new("RemoteEvent")
push.Name = "Push"
push.Parent = folder

local handlers = {}
local budget = {} -- [Player] = { Tokens, Last }
local MAX_PER_SECOND = 12

local function allowed(player)
	local now = os.clock()
	local entry = budget[player]
	if not entry then
		entry = { Tokens = MAX_PER_SECOND, Last = now }
		budget[player] = entry
	end
	entry.Tokens = math.min(MAX_PER_SECOND, entry.Tokens + (now - entry.Last) * MAX_PER_SECOND)
	entry.Last = now
	if entry.Tokens < 1 then
		return false
	end
	entry.Tokens -= 1
	return true
end

function Remotes.On(action, handler)
	if handlers[action] then
		warn("[Remotes] Two scripts handle '" .. action .. "'")
	end
	handlers[action] = handler
end

function Remotes.Push(player, kind, payload)
	if player and player.Parent == Players then
		push:FireClient(player, kind, payload)
	end
end

function Remotes.PushAll(kind, payload)
	push:FireAllClients(kind, payload)
end

request.OnServerInvoke = function(player, action, ...)
	if type(action) ~= "string" then
		return { Ok = false, Message = "Bad request" }
	end
	local handler = handlers[action]
	if not handler then
		return { Ok = false, Message = "Not available right now" }
	end
	if not allowed(player) then
		return { Ok = false, Message = "Slow down!" }
	end
	local ok, result = pcall(handler, player, ...)
	if not ok then
		warn("[Remotes] '" .. action .. "' errored: " .. tostring(result))
		return { Ok = false, Message = "Something went wrong" }
	end
	return result
end

Players.PlayerRemoving:Connect(function(player)
	budget[player] = nil
end)

return Remotes
