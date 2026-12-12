-- SoundPlayer (ModuleScript, ReplicatedStorage) — used by LocalScripts only.
-- SoundPlayer.Play("Hit") or SoundPlayer.Play("Hit", position) for a 3D sound.
-- Volume follows the player's SFX setting (attribute "Setting_SFXVolume", 0 to 1).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local SoundConfig = require(ReplicatedStorage:WaitForChild("SoundConfig"))

local SoundPlayer = {}

function SoundPlayer.ToId(id)
	if type(id) == "number" then
		id = tostring(id)
	end
	local digits = type(id) == "string" and id:match("%d+")
	return digits and ("rbxassetid://" .. digits) or nil
end

local function sfxVolume()
	local player = Players.LocalPlayer
	local volume = player and player:GetAttribute("Setting_SFXVolume")
	return type(volume) == "number" and volume or 0.7
end

function SoundPlayer.Play(name, position)
	local id = SoundPlayer.ToId(SoundConfig.SFX[name])
	if not id then
		return
	end
	local volume = sfxVolume()
	if volume <= 0 then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume
	if typeof(position) == "Vector3" then
		local holder = Instance.new("Part")
		holder.Anchored = true
		holder.CanCollide = false
		holder.CanQuery = false
		holder.CanTouch = false
		holder.Transparency = 1
		holder.Size = Vector3.one * 0.2
		holder.Position = position
		holder.Parent = workspace
		sound.RollOffMaxDistance = 150
		sound.Parent = holder
		sound:Play()
		Debris:AddItem(holder, 6)
	else
		sound.Parent = SoundService
		sound:Play()
		Debris:AddItem(sound, 6)
	end
end

return SoundPlayer
