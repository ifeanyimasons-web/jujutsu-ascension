-- TradeServer (Script, ServerScriptService)
-- Player-to-player trading of items and Yen.
-- Safety: changing an offer un-readies both players; when both are ready there is a short
-- countdown, then everything is checked again and swapped in one go.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerData = require(ServerScriptService:WaitForChild("PlayerData"))
local Remotes = require(ServerScriptService:WaitForChild("Remotes"))
local ItemConfig = require(ReplicatedStorage:WaitForChild("ItemConfig"))

local COUNTDOWN = 3
local INVITE_TIMEOUT = 30
local MAX_ITEM_TYPES = 8

local invites = {} -- [target Player] = { From = Player, Expires = os.clock() }
local sessions = {} -- [Player] = session (both players point to the same session)

local function fail(message)
	return { Ok = false, Message = message }
end

local function other(session, player)
	return session.A == player and session.B or session.A
end

local function stateFor(session, player)
	local them = other(session, player)
	return {
		Partner = them.DisplayName,
		MyOffer = session.Offers[player],
		TheirOffer = session.Offers[them],
		MyReady = session.Ready[player],
		TheirReady = session.Ready[them],
		Countdown = session.CountdownEnds and math.max(0, session.CountdownEnds - os.clock()) or nil,
	}
end

local function pushState(session)
	for _, player in { session.A, session.B } do
		Remotes.Push(player, "TradeState", stateFor(session, player))
	end
end

local function closeSession(session, message)
	if session.Closed then
		return
	end
	session.Closed = true
	for _, player in { session.A, session.B } do
		if sessions[player] == session then
			sessions[player] = nil
		end
		Remotes.Push(player, "TradeClosed", { Message = message })
	end
end

local function hasOffer(player, offer)
	local data = PlayerData.Get(player)
	if not data then
		return false
	end
	if data.Yen < offer.Yen then
		return false
	end
	for name, amount in offer.Items do
		if (data.Inventory[name] or 0) < amount then
			return false
		end
	end
	return true
end

local function execute(session)
	local a, b = session.A, session.B
	local offerA, offerB = session.Offers[a], session.Offers[b]
	if not hasOffer(a, offerA) or not hasOffer(b, offerB) then
		closeSession(session, "Trade cancelled: someone no longer has what they offered")
		return
	end
	-- Take everything first, then give (all checked above, so nothing can fail halfway)
	for _, pair in { { a, offerA }, { b, offerB } } do
		local player, offer = pair[1], pair[2]
		if offer.Yen > 0 then
			PlayerData.AddYen(player, -offer.Yen)
		end
		for name, amount in offer.Items do
			PlayerData.AddItem(player, name, -amount)
		end
	end
	for _, pair in { { b, offerA }, { a, offerB } } do
		local player, offer = pair[1], pair[2]
		if offer.Yen > 0 then
			PlayerData.AddYen(player, offer.Yen)
		end
		for name, amount in offer.Items do
			PlayerData.AddItem(player, name, amount)
		end
	end
	PlayerData.SaveNow(a)
	PlayerData.SaveNow(b)
	closeSession(session, "Trade complete!")
	PlayerData.Notify(a, "Trade with " .. b.DisplayName .. " complete!", Color3.fromRGB(120, 255, 160), "Reward")
	PlayerData.Notify(b, "Trade with " .. a.DisplayName .. " complete!", Color3.fromRGB(120, 255, 160), "Reward")
end

local function startCountdownIfReady(session)
	if not (session.Ready[session.A] and session.Ready[session.B]) then
		session.CountdownEnds = nil
		return
	end
	session.Version += 1
	local version = session.Version
	session.CountdownEnds = os.clock() + COUNTDOWN
	pushState(session)
	task.delay(COUNTDOWN, function()
		if not session.Closed and session.Version == version and session.Ready[session.A] and session.Ready[session.B] then
			execute(session)
		end
	end)
end

---------------------------------------------------------------------
-- REQUESTS
---------------------------------------------------------------------
Remotes.On("TradeRequest", function(player, targetUserId)
	local target = type(targetUserId) == "number" and Players:GetPlayerByUserId(targetUserId)
	if not target or target == player then
		return fail("That player isn't here")
	end
	if sessions[player] or sessions[target] then
		return fail("One of you is already trading")
	end
	if not PlayerData.Get(player) or not PlayerData.Get(target) then
		return fail("Still loading")
	end
	invites[target] = { From = player, Expires = os.clock() + INVITE_TIMEOUT }
	Remotes.Push(target, "TradeInvite", { From = player.DisplayName, FromId = player.UserId })
	return { Ok = true, Message = "Trade request sent to " .. target.DisplayName }
end)

Remotes.On("TradeAccept", function(player, fromUserId)
	local invite = invites[player]
	if not invite or invite.From.UserId ~= fromUserId or os.clock() > invite.Expires then
		return fail("That trade request expired")
	end
	invites[player] = nil
	local from = invite.From
	if from.Parent ~= Players then
		return fail("They left the game")
	end
	if sessions[player] or sessions[from] then
		return fail("One of you is already trading")
	end
	local session = {
		A = from,
		B = player,
		Offers = { [from] = { Items = {}, Yen = 0 }, [player] = { Items = {}, Yen = 0 } },
		Ready = { [from] = false, [player] = false },
		Version = 0,
	}
	sessions[from] = session
	sessions[player] = session
	pushState(session)
	return { Ok = true }
end)

Remotes.On("TradeDecline", function(player)
	local invite = invites[player]
	invites[player] = nil
	if invite and invite.From.Parent == Players then
		PlayerData.Notify(invite.From, player.DisplayName .. " declined your trade", Color3.fromRGB(255, 150, 150))
	end
	return { Ok = true }
end)

Remotes.On("TradeSetOffer", function(player, offer)
	local session = sessions[player]
	if not session then
		return fail("You're not trading")
	end
	if type(offer) ~= "table" then
		return fail("Bad offer")
	end
	local data = PlayerData.Get(player)
	local clean = { Items = {}, Yen = 0 }

	local yen = offer.Yen
	if type(yen) == "number" and yen == yen then
		clean.Yen = math.clamp(math.floor(yen), 0, data.Yen)
	end
	local types = 0
	if type(offer.Items) == "table" then
		for name, amount in offer.Items do
			local item = type(name) == "string" and ItemConfig.GetItem(name)
			if item and item.Tradeable ~= false and type(amount) == "number" and amount == amount then
				amount = math.clamp(math.floor(amount), 0, data.Inventory[name] or 0)
				-- Can't trade away the tool you're holding
				if data.EquippedTool == name then
					amount = math.min(amount, (data.Inventory[name] or 0) - 1)
				end
				if amount > 0 and types < MAX_ITEM_TYPES then
					clean.Items[name] = amount
					types += 1
				end
			end
		end
	end

	session.Offers[player] = clean
	-- Any change un-readies both players
	session.Ready[session.A] = false
	session.Ready[session.B] = false
	session.CountdownEnds = nil
	session.Version += 1
	pushState(session)
	return { Ok = true }
end)

Remotes.On("TradeReady", function(player, ready)
	local session = sessions[player]
	if not session then
		return fail("You're not trading")
	end
	session.Ready[player] = ready == true
	if not session.Ready[player] then
		session.Version += 1
		session.CountdownEnds = nil
	end
	pushState(session)
	startCountdownIfReady(session)
	return { Ok = true }
end)

Remotes.On("TradeCancel", function(player)
	local session = sessions[player]
	if session then
		closeSession(session, player.DisplayName .. " cancelled the trade")
	end
	return { Ok = true }
end)

Players.PlayerRemoving:Connect(function(player)
	invites[player] = nil
	local session = sessions[player]
	if session then
		closeSession(session, player.DisplayName .. " left the game")
	end
end)
