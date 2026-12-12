-- CodesConfig (ModuleScript, ServerScriptService)
-- Redeem codes. This is on the server only, so players can't peek at the list.
--
-- How to add a code:
--   ["CODENAME"] = { Rewards = { ClanSpins = 5, CTSpins = 5, Yen = 1000, XP = 500 } },
--   Items work too: Rewards = { Items = { ["XP Scroll"] = 1, ["Healing Talisman"] = 5 } }
--
-- Optional extras:
--   Expires = { Year = 2027, Month = 1, Day = 31 },   -- stops working after this day (UTC)
--   Active = false,                                   -- turn a code off without deleting it
--
-- Codes are not case sensitive: "release", "RELEASE" and "Release" all work.
-- Each player can redeem each code once.

return {
	-- Example code: replace or delete it when you give me your real codes
	["RELEASE"] = { Rewards = { ClanSpins = 5, CTSpins = 5, Yen = 500 } },
}
