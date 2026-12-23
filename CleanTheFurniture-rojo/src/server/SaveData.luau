-- Coins, upgrades and tutorial progress. Never overwrites a save that failed to load.
local DataStoreService = game:GetService("DataStoreService")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("FurnitureShared"):WaitForChild("Config"))

local SaveData = {}

local ok, store = pcall(function()
	return DataStoreService:GetDataStore(Config.SAVE_STORE)
end)
if not ok then
	store = nil
	warn("[Furniture] Saving is off. Publish the game and enable API access to turn it on.")
end

local function try(action: () -> any): (boolean, any)
	for attempt = 1, 3 do
		local success, result = pcall(action)
		if success then
			return true, result
		end
		if attempt == 3 then
			warn("[Furniture] Save system:", result)
		else
			task.wait(attempt)
		end
	end
	return false, nil
end

-- returns (loadedSafely, data or nil)
function SaveData.load(player: Player): (boolean, any)
	if not store then
		return false, nil
	end
	return try(function()
		return store:GetAsync("p_" .. player.UserId)
	end)
end

function SaveData.save(player: Player, data: any): boolean
	if not store then
		return false
	end
	local success = try(function()
		store:SetAsync("p_" .. player.UserId, data)
		return true
	end)
	return success
end

return SaveData
