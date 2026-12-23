-- The server owns the dirt, the coins and the upgrades. Clients only ask.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("FurnitureShared")
local Config = require(Shared:WaitForChild("Config"))
local DirtGrid = require(Shared:WaitForChild("DirtGrid"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))
local SaveData = require(script.Parent:WaitForChild("SaveData"))

local oldRemote = ReplicatedStorage:FindFirstChild("FurnitureNet")
if oldRemote then
	oldRemote:Destroy()
end
local remote = Instance.new("RemoteEvent")
remote.Name = "FurnitureNet"
remote.Parent = ReplicatedStorage

local world = WorldBuilder.build()
local furniture = world:WaitForChild("Furniture")
local mumLabel = world.Mum.Head.Bubble.Text

type PieceState = { model: Instance, start: number, removed: number, done: boolean }
type Surface = { grid: DirtGrid.Grid, piece: PieceState, part: BasePart }

local pieces: { [string]: PieceState } = {}
local surfaces: { [string]: Surface } = {}
local roomDone = false
local round = 0
local deadline = 0
local treasures: { [string]: number } = {} -- surface -> hidden cell
local rng = Random.new()

type State = {
	coins: number,
	fraction: number,
	work: number,
	levels: { [string]: number },
	tutorialDone: boolean,
	canSave: boolean,
	tokens: number,
	tokenTime: number,
	comboTime: number,
	lastScrub: number,
	coinsValue: IntValue,
}
local states: { [Player]: State } = {}

local function statValue(s: State, key: string): number
	return Config.Upgrades[key].values[s.levels[key]]
end

local function sendStats(player: Player)
	local s = states[player]
	if not s then
		return
	end
	s.coinsValue.Value = s.coins
	remote:FireClient(player, "stats", {
		coins = s.coins,
		dirt = math.clamp(s.work / statValue(s, "Capacity"), 0, 1),
		levels = s.levels,
		tutorialDone = s.tutorialDone,
		combo = 1 + math.min(math.floor(s.comboTime / Config.COMBO_STEP), 4) * 0.25,
	})
end

local function pieceProgress(p: PieceState): number
	return p.done and 1 or math.clamp(p.removed / p.start, 0, 1)
end

local function progressTable(): { [string]: number }
	local t = {}
	for name, p in pieces do
		t[name] = pieceProgress(p)
	end
	return t
end

local function snapshot(): { [string]: buffer }
	local data = {}
	for id, surface in surfaces do
		data[id] = DirtGrid.encode(surface.grid)
	end
	return data
end

local function mum(text: string)
	mumLabel.Text = text
end

local function newRound()
	table.clear(surfaces)
	table.clear(pieces)
	table.clear(treasures)
	for _, model in furniture:GetChildren() do
		local state: PieceState = { model = model, start = 0, removed = 0, done = false }
		pieces[model.Name] = state
		for _, child in model:WaitForChild("Panels"):GetChildren() do
			local panel = child :: BasePart
			local grid = DirtGrid.new(panel.Size.X, panel.Size.Y, Config.CELL)
			DirtGrid.generate(grid, function()
				return rng:NextNumber()
			end, model:GetAttribute("Easy") == true)
			surfaces[panel.Name] = { grid = grid, piece = state, part = panel }
			state.start += DirtGrid.total(grid)
		end
		WorldBuilder.spawnClutter(model)
		-- one lost thing is hidden under the grime on each piece
		local panels = model.Panels:GetChildren()
		local chosen = panels[rng:NextInteger(1, #panels)].Name
		local grid = surfaces[chosen].grid
		treasures[chosen] = rng:NextInteger(1, grid.cols * grid.rows)
	end
	roomDone = false
	round += 1
	deadline = os.clock() + Config.ROUND_SECONDS
	mum("Guests are coming! Start with the coffee table, love.")
	remote:FireAllClients("snapshot", snapshot(), progressTable(), true)
end

local function cluttered(surfaceId: string, model: Instance): boolean
	for _, item in model:WaitForChild("Clutter"):GetChildren() do
		if item:GetAttribute("Surface") == surfaceId then
			return true
		end
	end
	return false
end

local function inReach(player: Player, position: Vector3): boolean
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return hrp ~= nil and (hrp.Position - position).Magnitude <= Config.MAX_REACH
end

local function pay(player: Player, amount: number)
	local s = states[player]
	if s then
		s.coins += amount
		remote:FireClient(player, "coins", amount)
		sendStats(player)
	end
end

local function finishPiece(name: string, p: PieceState)
	p.done = true
	for id, surface in surfaces do
		if surface.piece == p then
			DirtGrid.clear(surface.grid)
			remote:FireAllClients("surface", id, DirtGrid.encode(surface.grid))
		end
	end
	remote:FireAllClients("progress", name, 1)
	local left = 0
	for _, other in pieces do
		if not other.done then
			left += 1
		end
	end
	for player in states do
		pay(player, Config.PIECE_BONUS)
	end
	local title = p.model:GetAttribute("Title") :: string
	remote:FireAllClients("complete", name, title, Config.PIECE_BONUS)
	if left > 0 then
		mum(("Lovely! Just %d more to go."):format(left))
		return
	end
	roomDone = true
	mum("The whole house is spotless! Thank you, sweetheart.")
	for player in states do
		pay(player, Config.ROOM_BONUS)
	end
	remote:FireAllClients("room", Config.ROOM_BONUS, 3)
	task.delay(Config.RESET_DELAY, newRound)
end

local function timeUp()
	roomDone = true
	local sum, count = 0, 0
	for _, p in pieces do
		sum += pieceProgress(p)
		count += 1
	end
	local share = sum / math.max(1, count)
	local stars = share >= 0.75 and 2 or (share >= 0.35 and 1 or 0)
	local bonus = math.floor(Config.ROOM_BONUS * share)
	mum(stars > 0 and "The guests are here! Not bad at all." or "Oh no, the guests are here already!")
	for player in states do
		pay(player, bonus)
	end
	remote:FireAllClients("room", bonus, stars)
	task.delay(Config.RESET_DELAY, newRound)
end

local function isUnit(n: any): boolean
	return type(n) == "number" and n >= 0 and n <= 1 -- also rejects NaN
end

local function stroke(player: Player, id: any, u1: any, v1: any, u2: any, v2: any)
	local s = states[player]
	if not s or roomDone or type(id) ~= "string" then
		return
	end
	local surface = surfaces[id]
	if not surface or surface.piece.done or not (isUnit(u1) and isUnit(v1) and isUnit(u2) and isUnit(v2)) then
		return
	end
	local p = surface.piece
	if not inReach(player, surface.part.Position) or cluttered(id, p.model) then
		return
	end
	local now = os.clock()
	s.tokens = math.min(10, s.tokens + (now - s.tokenTime) * 21)
	s.tokenTime = now
	if s.tokens < 1 or s.work >= statValue(s, "Capacity") then
		return
	end
	s.tokens -= 1
	if now - s.lastScrub > Config.COMBO_GAP then
		s.comboTime = 0
	end

	-- every stroke is worth the same time, so lag can't make server and client disagree
	local dt = Config.STROKE_INTERVAL
	local grid = surface.grid
	local x1, y1, x2, y2 = u1 * grid.width, v1 * grid.height, u2 * grid.width, v2 * grid.height
	if (x2 - x1) ^ 2 + (y2 - y1) ^ 2 > 9 then
		x1, y1 = x2, y2
	end
	local removed, changed = DirtGrid.scrub(grid, x1, y1, x2, y2, statValue(s, "Power"), statValue(s, "Speed") * dt)
	if removed <= 0 then
		return
	end

	local cells = {}
	for _, i in changed do
		table.insert(cells, i)
		table.insert(cells, grid.v[i])
	end
	remote:FireAllClients("cells", id, cells)

	s.lastScrub = now
	s.comboTime += dt
	local combo = 1 + math.min(math.floor(s.comboTime / Config.COMBO_STEP), 4) * 0.25
	s.work += dt
	p.removed += removed
	s.fraction += removed / p.start * (p.model:GetAttribute("Value") :: number) * combo

	local hidden = treasures[id]
	if hidden and grid.v[hidden] <= 0 then
		treasures[id] = nil
		local name = Config.Treasures[rng:NextInteger(1, #Config.Treasures)]
		pay(player, Config.TREASURE_COINS)
		remote:FireClient(player, "treasure", name, Config.TREASURE_COINS)
	end
	local whole = math.floor(s.fraction)
	if whole > 0 then
		s.fraction -= whole
		pay(player, whole)
	else
		sendStats(player)
	end

	local progress = pieceProgress(p)
	remote:FireAllClients("progress", p.model.Name, progress)
	if progress >= Config.CLEAN_AT then
		finishPiece(p.model.Name, p)
	end
end

remote.OnServerEvent:Connect(function(player: Player, action: any, a: any, b: any, c: any, d: any, e: any)
	local s = states[player]
	if not s then
		return
	end
	if action == "stroke" then
		stroke(player, a, b, c, d, e)
	elseif action == "pickup" and type(a) == "number" then
		for _, model in furniture:GetChildren() do
			for _, item in model:WaitForChild("Clutter"):GetChildren() do
				if item:GetAttribute("ClutterId") == a and inReach(player, (item :: BasePart).Position) then
					item:Destroy()
					pay(player, Config.CLUTTER_VALUE)
					return
				end
			end
		end
	elseif action == "upgrade" and type(a) == "string" then
		local upgrade = Config.Upgrades[a]
		if upgrade then
			local cost = upgrade.costs[s.levels[a]]
			if cost and s.coins >= cost then
				s.coins -= cost
				s.levels[a] += 1
				remote:FireClient(player, "bought")
				sendStats(player)
			end
		end
	elseif action == "tutorialDone" then
		s.tutorialDone = true
		sendStats(player)
	elseif action == "sync" then
		local now = os.clock()
		if now - (player:GetAttribute("LastSync") or 0) > 2 then
			player:SetAttribute("LastSync", now)
			remote:FireClient(player, "snapshot", snapshot(), progressTable(), false)
			sendStats(player)
		end
	end
end)

for _, child in world:GetChildren() do
	if child.Name == "Bucket" then
		(child:FindFirstChild("Pail") :: any).RinsePrompt.Triggered:Connect(function(player: Player)
			local s = states[player]
			if s and s.work > 0 then
				s.work = 0
				sendStats(player)
				remote:FireClient(player, "rinsed")
			end
		end)
	end
end

local function toLounge(character: Model)
	task.wait(0.2)
	character:PivotTo(CFrame.new(Config.ORIGIN + Vector3.new(-12, 4, 14)))
end

local function save(player: Player)
	local s = states[player]
	if s and s.canSave then
		SaveData.save(player, { coins = s.coins, levels = s.levels, tutorialDone = s.tutorialDone })
	end
end

local function join(player: Player)
	player.CharacterAdded:Connect(toLounge)
	if player.Character then
		task.spawn(toLounge, player.Character)
	end

	local loaded, data = SaveData.load(player)
	if player.Parent ~= Players then
		return
	end
	local leaderstats = player:FindFirstChild("leaderstats") or Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Parent = leaderstats
	leaderstats.Parent = player

	local levels = { Speed = 1, Power = 1, Capacity = 1 }
	local saved = type(data) == "table" and data or {}
	for key in levels do
		local level = type(saved.levels) == "table" and saved.levels[key]
		if type(level) == "number" then
			levels[key] = math.clamp(math.floor(level), 1, #Config.Upgrades[key].values)
		end
	end
	states[player] = {
		coins = type(saved.coins) == "number" and saved.coins or 0,
		fraction = 0,
		work = 0,
		levels = levels,
		tutorialDone = saved.tutorialDone == true,
		canSave = loaded,
		tokens = 10,
		tokenTime = os.clock(),
		comboTime = 0,
		lastScrub = 0,
		coinsValue = coins,
	}
	sendStats(player)
end

Players.PlayerRemoving:Connect(function(player)
	save(player)
	states[player] = nil
end)
game:BindToClose(function()
	for player in states do
		save(player)
	end
end)
task.spawn(function()
	while true do
		task.wait(90)
		for player in states do
			save(player)
		end
	end
end)

newRound()

task.spawn(function()
	while true do
		task.wait(1)
		if not roomDone then
			local left = math.max(0, math.ceil(deadline - os.clock()))
			remote:FireAllClients("timer", left)
			if left <= 0 then
				timeUp()
			end
		end
	end
end)

Players.PlayerAdded:Connect(join)
for _, player in Players:GetPlayers() do
	task.spawn(join, player)
end
