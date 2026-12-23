-- All the tuning numbers live here. Change them and press Play again.
local Config = {}

Config.ORIGIN = Vector3.new(0, 500, 0) -- the lounge is built up here, clear of your map
Config.CELL = 0.25 -- size of one dirt cell in studs
Config.ROOM_BONUS = 100 -- for finishing every piece in the lounge
Config.PIECE_BONUS = 25
Config.ROUND_SECONDS = 720 -- guests arrive after this long
Config.COMBO_STEP = 3 -- seconds of non-stop scrubbing for each combo level
Config.COMBO_GAP = 0.8 -- stop longer than this and the combo resets
Config.TREASURE_COINS = 30
Config.Treasures = { "Dad's watch", "a lost coin jar", "the TV remote", "Nan's earring", "a toy car", "a golden button" }
Config.CLUTTER_VALUE = 3
Config.CLEAN_AT = 0.97 -- fraction removed that counts as spotless
Config.RESET_DELAY = 14 -- seconds before the lounge gets dirty again
Config.RINSE_SECONDS = 1.5
Config.STROKE_INTERVAL = 0.05 -- client sends 20 strokes a second
Config.MAX_REACH = 26
Config.SAVE_STORE = "FurnitureSave_v1"

Config.Upgrades = {
	Speed = { label = "Scrub Speed", values = { 3.4, 4.4, 5.6, 7.0, 8.8, 11 }, costs = { 20, 60, 140, 300, 600 } },
	Power = { label = "Sponge Size", values = { 0.8, 1.0, 1.2, 1.45, 1.75, 2.1 }, costs = { 30, 75, 160, 350, 700 } },
	Capacity = { label = "Soak Capacity", values = { 30, 40, 52, 66, 84, 110 }, costs = { 15, 50, 110, 240, 500 } },
}
Config.UpgradeOrder = { "Speed", "Power", "Capacity" }

-- Placeholder sounds that ship with Roblox. Swap in your own "rbxassetid://..." ids.
Config.Sounds = {
	Scrub = "rbxasset://sounds/action_swim.mp3",
	Coin = "rbxasset://sounds/electronicpingshort.wav",
	Rinse = "rbxasset://sounds/impact_water.mp3",
	Done = "rbxasset://sounds/electronicpingshort.wav",
}

return Config
