-- Builds the lounge out of parts, so there are no assets to upload.
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("FurnitureShared"):WaitForChild("Config"))
local ORIGIN = Config.ORIGIN

local WorldBuilder = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local WOOD = rgb(176, 112, 66)
local WOOD_DARK = rgb(128, 78, 46)
local CREAM = rgb(255, 244, 222)
local WHITE = rgb(250, 250, 250)

-- everything is described relative to a "frame", which keeps rotated furniture easy
local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function ball(parent: Instance, name: string, d: number, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = part(parent, name, Vector3.new(d, d, d), cf, color, material)
	p.Shape = Enum.PartType.Ball
	return p
end

-- a cylinder standing upright
local function post(parent: Instance, name: string, height: number, d: number, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = part(parent, name, Vector3.new(height, d, d), cf * CFrame.Angles(0, 0, math.pi / 2), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- A box with every edge and corner rounded: 3 slabs, 12 edge rods, 8 corner balls.
local function soft(parent: Instance, name: string, size: Vector3, cf: CFrame, r: number, color: Color3, material: Enum.Material?)
	r = math.min(r, size.X / 2 - 0.02, size.Y / 2 - 0.02, size.Z / 2 - 0.02)
	local ix, iy, iz = size.X - 2 * r, size.Y - 2 * r, size.Z - 2 * r
	local function slab(s: Vector3)
		part(parent, name, s, cf, color, material)
	end
	slab(Vector3.new(size.X, iy, iz))
	slab(Vector3.new(ix, size.Y, iz))
	slab(Vector3.new(ix, iy, size.Z))
	local function rod(length: number, offset: Vector3, turn: CFrame)
		local p = part(parent, name, Vector3.new(length, 2 * r, 2 * r), cf * CFrame.new(offset) * turn, color, material)
		p.Shape = Enum.PartType.Cylinder
	end
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			rod(ix, Vector3.new(0, a * iy / 2, b * iz / 2), CFrame.new(0, 0, 0))
			rod(iy, Vector3.new(a * ix / 2, 0, b * iz / 2), CFrame.Angles(0, 0, math.pi / 2))
			rod(iz, Vector3.new(a * ix / 2, b * iy / 2, 0), CFrame.Angles(0, math.pi / 2, 0))
			for _, c in { -1, 1 } do
				ball(parent, name, 2 * r, cf * CFrame.new(a * ix / 2, b * iy / 2, c * iz / 2), color, material)
			end
		end
	end
end

local function prompt(parent: Instance, name: string, action: string, object: string, hold: number)
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.MaxActivationDistance = 11
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

------------------------------------------------------------------ furniture

type Piece = {
	model: Model,
	body: Folder,
	frame: CFrame,
	panel: (string, Vector3, Vector3, Vector3, number, number) -> (),
	clutter: (string, string, Vector3) -> (),
}

local function piece(parent: Instance, name: string, title: string, order: number, value: number, frame: CFrame, cam: { target: Vector3, halfW: number, halfH: number, prompt: Vector3, dir: Vector3? }): Piece
	local model = Instance.new("Model")
	model.Name = name
	local body = Instance.new("Folder")
	body.Name = "Body"
	body.Parent = model
	local panels = Instance.new("Folder")
	panels.Name = "Panels"
	panels.Parent = model
	local clutter = Instance.new("Folder")
	clutter.Name = "Clutter"
	clutter.Parent = model
	local spots = Instance.new("Folder")
	spots.Name = "Spots"
	spots.Parent = model

	model:SetAttribute("Title", title)
	model:SetAttribute("Order", order)
	model:SetAttribute("Value", value)
	model:SetAttribute("CamTarget", frame:PointToWorldSpace(cam.target))
	model:SetAttribute("CamDir", frame:VectorToWorldSpace((cam.dir or Vector3.new(0, 0.66, 0.75)).Unit))
	model:SetAttribute("HalfW", cam.halfW)
	model:SetAttribute("HalfH", cam.halfH)
	model:SetAttribute("PanelCount", 0)

	local point = part(model, "PromptPoint", Vector3.new(1, 1, 1), frame * CFrame.new(cam.prompt), WHITE)
	point.Transparency = 1
	point.CanCollide = false
	point.CanQuery = false
	prompt(point, "ScrubPrompt", "Scrub", title, 0)
	model.Parent = parent

	return {
		model = model,
		body = body,
		frame = frame,
		panel = function(id, center, normal, up, w, h)
			local n = frame:VectorToWorldSpace(normal)
			local c = frame:PointToWorldSpace(center)
			local p = part(panels, name .. "_" .. id, Vector3.new(w, h, 0.05), CFrame.lookAt(c + n * 0.04, c + n, frame:VectorToWorldSpace(up)), WHITE)
			p.Transparency = 1
			p.CanCollide = false
			p.CanTouch = false
			p.CastShadow = false
			model:SetAttribute("PanelCount", model:GetAttribute("PanelCount") + 1)
		end,
		clutter = function(surface, kind, at)
			local marker = Instance.new("CFrameValue")
			marker.Name = kind
			marker.Value = frame * CFrame.new(at)
			marker:SetAttribute("Surface", name .. "_" .. surface)
			marker.Parent = spots
		end,
	}
end

local UP, FRONT = Vector3.yAxis, Vector3.zAxis

local function sofa(p: Piece, seats: number, color: Color3, dark: Color3, trim: Color3)
	local f, body = p.frame, p.body
	local inner = seats * 3.33
	local outer = inner + 3.2
	local function at(x, y, z)
		return f * CFrame.new(x, y, z)
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			post(body, "Leg", 0.6, 0.55, at(sx * (outer / 2 - 0.6), 0.3, sz * 1.8), WOOD_DARK, Enum.Material.Wood)
		end
	end
	soft(body, "Base", Vector3.new(inner + 0.4, 1.4, 4.4), at(0, 1.3, 0), 0.3, dark, Enum.Material.Fabric)
	soft(body, "Back", Vector3.new(inner + 0.4, 4.4, 0.9), at(0, 4, -1.8), 0.4, dark, Enum.Material.Fabric)
	for i = 1, seats do
		local x = (i - (seats + 1) / 2) * 3.33
		soft(body, "Seat", Vector3.new(3.3, 0.9, 3.4), at(x, 2.45, 0.5), 0.34, color, Enum.Material.Fabric)
		soft(body, "Cushion", Vector3.new(3.3, 3, 1.2), at(x, 4.4, -1.1), 0.5, color, Enum.Material.Fabric)
		part(body, "Piping", Vector3.new(2.7, 0.09, 0.09), at(x, 2.33, 2.21), trim)
	end
	for _, sx in { -1, 1 } do
		local x = sx * (inner / 2 + 0.8)
		soft(body, "Arm", Vector3.new(1.6, 3.2, 4.6), at(x, 2.2, 0), 0.7, dark, Enum.Material.Fabric)
		local side = sx < 0 and "LeftArm" or "RightArm"
		p.panel(side .. "Top", Vector3.new(x, 3.8, 0), UP, -FRONT, 0.95, 3.3)
		p.panel(side .. "Front", Vector3.new(x, 2.15, 2.3), FRONT, UP, 0.95, 1.9)
	end
	p.panel("Seat", Vector3.new(0, 2.9, 0.6), UP, -FRONT, inner - 0.1, 2.6)
	p.panel("Back", Vector3.new(0, 4.35, -0.5), FRONT, UP, inner - 0.1, 2.3)
	p.panel("Base", Vector3.new(0, 1.3, 2.2), FRONT, UP, inner - 0.4, 0.8)
end

local function coffeeTable(p: Piece)
	local f, body = p.frame, p.body
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			post(body, "Leg", 1.7, 0.45, f * CFrame.new(sx * 2.9, 0.85, sz * 1.5), WOOD_DARK, Enum.Material.Wood)
		end
	end
	soft(body, "Top", Vector3.new(7, 0.55, 4), f * CFrame.new(0, 1.95, 0), 0.22, WOOD, Enum.Material.Wood)
	soft(body, "Shelf", Vector3.new(5.8, 0.25, 3), f * CFrame.new(0, 0.7, 0), 0.1, WOOD_DARK, Enum.Material.Wood)
	p.panel("Top", Vector3.new(0, 2.225, 0), UP, -FRONT, 6.5, 3.5)
	p.panel("Edge", Vector3.new(0, 1.95, 2), FRONT, UP, 6.4, 0.45)
end

local function tvUnit(p: Piece)
	local f, body = p.frame, p.body
	local function at(x, y, z)
		return f * CFrame.new(x, y, z)
	end
	for _, sx in { -1, 1 } do
		post(body, "Foot", 0.5, 0.4, at(sx * 3.6, 0.25, 0), rgb(50, 50, 60))
	end
	soft(body, "Cabinet", Vector3.new(8.4, 2.2, 2.4), at(0, 1.6, 0), 0.18, WOOD, Enum.Material.Wood)
	soft(body, "TopBoard", Vector3.new(8.8, 0.3, 2.7), at(0, 2.82, 0), 0.12, WOOD_DARK, Enum.Material.Wood)
	for _, sx in { -1, 1 } do
		soft(body, "Door", Vector3.new(3.9, 1.8, 0.2), at(sx * 2.03, 1.6, 1.2), 0.08, rgb(196, 134, 82), Enum.Material.Wood)
		ball(body, "Knob", 0.28, at(sx * 0.35, 1.6, 1.42), rgb(255, 208, 90), Enum.Material.Metal)
	end
	part(body, "Stand", Vector3.new(2, 0.15, 1), at(0, 3.05, -0.3), rgb(45, 45, 55))
	part(body, "Neck", Vector3.new(0.5, 0.7, 0.25), at(0, 3.4, -0.45), rgb(45, 45, 55))
	soft(body, "Television", Vector3.new(7, 4, 0.4), at(0, 5.6, -0.45), 0.15, rgb(35, 35, 45))
	part(body, "Screen", Vector3.new(6.5, 3.5, 0.05), at(0, 5.6, -0.23), rgb(70, 130, 190), Enum.Material.Glass)
	p.panel("Screen", Vector3.new(0, 5.6, -0.2), FRONT, UP, 6.4, 3.4)
	p.panel("Top", Vector3.new(0, 2.97, 0.6), UP, -FRONT, 8.2, 1.3)
	p.panel("Doors", Vector3.new(0, 1.6, 1.31), FRONT, UP, 7.6, 1.55)
end

local METAL = rgb(196, 202, 214)
local DARK = rgb(46, 46, 58)

local function piano(p: Piece)
	local f, body = p.frame, p.body
	local function at(x, y, z)
		return f * CFrame.new(x, y, z)
	end
	local black = rgb(52, 46, 66)
	soft(body, "Case", Vector3.new(9, 3.8, 2), at(0, 2.5, -0.5), 0.2, black)
	soft(body, "Lid", Vector3.new(9.3, 0.3, 2.3), at(0, 4.35, -0.5), 0.12, black)
	soft(body, "Shelf", Vector3.new(9, 0.4, 1.2), at(0, 2.45, 1), 0.15, black)
	for i = 0, 25 do
		part(body, "Key", Vector3.new(0.29, 0.16, 0.9), at(-4.06 + i * 0.325, 2.72, 1.1), WHITE)
		if i % 7 ~= 2 and i % 7 ~= 6 and i < 25 then
			part(body, "BlackKey", Vector3.new(0.18, 0.16, 0.55), at(-3.9 + i * 0.325, 2.86, 0.92), DARK)
		end
	end
	for _, sx in { -1, 1 } do
		post(body, "Leg", 2.3, 0.45, at(sx * 4.1, 1.15, 1.35), black)
	end
	for i = -1, 1 do
		soft(body, "Pedal", Vector3.new(0.3, 0.15, 0.8), at(i * 0.6, 0.6, 0.8), 0.07, rgb(255, 208, 90), Enum.Material.Metal)
	end
	p.panel("Lid", Vector3.new(0, 4.5, -0.5), UP, -FRONT, 8.8, 1.9)
	p.panel("Front", Vector3.new(0, 3.55, 0.5), FRONT, UP, 8.4, 1.3)
	p.panel("Lower", Vector3.new(0, 1.35, 0.5), FRONT, UP, 8.4, 1.6)
end

local function fridge(p: Piece)
	local f, body = p.frame, p.body
	local function at(x, y, z)
		return f * CFrame.new(x, y, z)
	end
	local mint = rgb(128, 214, 200)
	soft(body, "Fridge", Vector3.new(4.8, 9.2, 3.2), at(0, 4.8, 0), 0.6, mint)
	part(body, "Gap", Vector3.new(4.4, 0.14, 0.05), at(0, 5.6, 1.6), rgb(70, 140, 132))
	for _, y in { 6.6, 4.4 } do
		soft(body, "Handle", Vector3.new(0.22, 1.5, 0.3), at(-1.95, y, 1.8), 0.1, METAL, Enum.Material.Metal)
	end
	for _, sx in { -1, 1 } do
		post(body, "Foot", 0.3, 0.5, at(sx * 1.8, 0.15, 0.8), DARK)
	end
	p.panel("Freezer", Vector3.new(0.3, 7.35, 1.6), FRONT, UP, 3.5, 3)
	p.panel("Door", Vector3.new(0.3, 3.1, 1.6), FRONT, UP, 3.5, 4.3)
end

local function counter(p: Piece)
	local f, body = p.frame, p.body
	local function at(x, y, z)
		return f * CFrame.new(x, y, z)
	end
	local blue = rgb(84, 130, 190)
	soft(body, "Cabinet", Vector3.new(9.2, 2.9, 3), at(0, 1.55, 0), 0.12, blue)
	soft(body, "Worktop", Vector3.new(9.4, 0.4, 3.4), at(0, 3.2, 0.1), 0.12, rgb(236, 232, 226), Enum.Material.Marble)
	for i = -1, 1 do
		soft(body, "Door", Vector3.new(2.9, 2.4, 0.16), at(i * 3, 1.6, 1.5), 0.06, rgb(100, 150, 212))
		post(body, "Knob", 0.2, 0.28, at(i * 3, 2.6, 1.68) * CFrame.Angles(math.pi / 2, 0, 0), METAL, Enum.Material.Metal)
	end
	part(body, "Splashback", Vector3.new(9.4, 2.4, 0.2), at(0, 4.6, -1.5), rgb(250, 248, 240))
	for i = -4, 4 do
		part(body, "Grout", Vector3.new(0.06, 2.4, 0.04), at(i, 4.6, -1.39), rgb(200, 200, 196))
	end
	post(body, "Canister", 1.2, 1, at(-3.8, 4, -0.8), rgb(244, 120, 110))
	post(body, "Canister", 0.9, 0.9, at(-2.6, 3.85, -0.9), rgb(255, 200, 80))
	p.panel("Top", Vector3.new(0.3, 3.42, 0.55), UP, -FRONT, 8.2, 2.2)
	p.panel("Doors", Vector3.new(0, 1.55, 1.6), FRONT, UP, 8.6, 2.1)
end

local function stove(p: Piece)
	local f, body = p.frame, p.body
	local function at(x, y, z)
		return f * CFrame.new(x, y, z)
	end
	soft(body, "Oven", Vector3.new(5, 3.1, 3), at(0, 1.65, 0), 0.15, rgb(238, 240, 246))
	part(body, "Cooktop", Vector3.new(4.8, 0.14, 2.8), at(0, 3.25, 0), rgb(56, 58, 70), Enum.Material.Glass)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			post(body, "Burner", 0.06, 1, at(sx * 1.2, 3.33, sz * 0.7), rgb(96, 98, 112))
		end
	end
	part(body, "Window", Vector3.new(3.6, 1.5, 0.08), at(0, 1.4, 1.5), rgb(50, 56, 76), Enum.Material.Glass)
	soft(body, "Handle", Vector3.new(3.8, 0.22, 0.28), at(0, 2.75, 1.66), 0.1, METAL, Enum.Material.Metal)
	soft(body, "Hood", Vector3.new(5.2, 1, 2.4), at(0, 8.4, -0.4), 0.2, METAL, Enum.Material.Metal)
	part(body, "Chimney", Vector3.new(1.8, 4, 1.4), at(0, 10.9, -0.8), METAL, Enum.Material.Metal)
	p.panel("Top", Vector3.new(0, 3.4, 0), UP, -FRONT, 4.6, 2.6)
	p.panel("Door", Vector3.new(0, 1.35, 1.57), FRONT, UP, 4.6, 2.3)
end

local function diningTable(p: Piece)
	local f, body = p.frame, p.body
	local function at(x, y, z)
		return f * CFrame.new(x, y, z)
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			post(body, "Leg", 2.9, 0.6, at(sx * 4.2, 1.45, sz * 2), WOOD_DARK, Enum.Material.Wood)
		end
	end
	soft(body, "Top", Vector3.new(10, 0.55, 5.4), at(0, 3.1, 0), 0.22, WOOD, Enum.Material.Wood)
	p.panel("Top", Vector3.new(0, 3.4, 0), UP, -FRONT, 9.5, 5)
	p.panel("Edge", Vector3.new(0, 3.1, 2.7), FRONT, UP, 9.4, 0.45)
end

local function chair(p: Piece, color: Color3)
	local f, body = p.frame, p.body
	local function at(x, y, z)
		return f * CFrame.new(x, y, z)
	end
	for _, sx in { -1, 1 } do
		post(body, "Leg", 1.8, 0.4, at(sx * 1.2, 0.9, 1.2), WOOD_DARK, Enum.Material.Wood)
		post(body, "BackLeg", 5.4, 0.4, at(sx * 1.35, 2.7, -1.3), WOOD_DARK, Enum.Material.Wood)
	end
	soft(body, "Seat", Vector3.new(3, 0.55, 3), at(0, 2, 0), 0.24, color, Enum.Material.Fabric)
	soft(body, "Backrest", Vector3.new(3, 2.8, 0.45), at(0, 3.95, -1.3), 0.2, color, Enum.Material.Fabric)
	p.panel("Seat", Vector3.new(0, 2.3, 0.15), UP, -FRONT, 2.6, 2.4)
	p.panel("Back", Vector3.new(0, 3.95, -1.07), FRONT, UP, 2.6, 2.4)
end

local function washer(p: Piece)
	local f, body = p.frame, p.body
	local function at(x, y, z)
		return f * CFrame.new(x, y, z)
	end
	soft(body, "Machine", Vector3.new(4.2, 4.4, 3.4), at(0, 2.3, 0), 0.3, rgb(240, 244, 250))
	local turn = CFrame.Angles(math.pi / 2, 0, 0)
	post(body, "DoorRing", 0.06, 2.6, at(0, 1.9, 1.69) * turn, METAL, Enum.Material.Metal)
	post(body, "DoorGlass", 0.08, 1.9, at(0, 1.9, 1.69) * turn, rgb(110, 180, 236), Enum.Material.Glass)
	part(body, "Controls", Vector3.new(3.6, 0.6, 0.06), at(0, 3.9, 1.7), rgb(70, 80, 110))
	post(body, "Dial", 0.14, 0.45, at(1.2, 3.9, 1.76) * turn, WHITE)
	p.panel("Top", Vector3.new(0, 4.52, 0), UP, -FRONT, 3.6, 3)
	p.panel("Front", Vector3.new(0, 1.9, 1.72), FRONT, UP, 3.6, 3)
end

local function glassDoor(p: Piece)
	local f, body = p.frame, p.body
	local function at(x, y, z)
		return f * CFrame.new(x, y, z)
	end
	part(body, "Garden", Vector3.new(9.2, 6.4, 0.1), at(0, 3.4, -0.2), rgb(132, 206, 108))
	part(body, "Sky", Vector3.new(9.2, 5, 0.1), at(0, 9.1, -0.2), rgb(146, 212, 255))
	for i = -2, 2 do
		part(body, "Fence", Vector3.new(1.5, 3, 0.12), at(i * 1.8, 5, -0.16), rgb(206, 150, 98), Enum.Material.WoodPlanks)
	end
	for _, x in { -4.8, 4.8 } do
		soft(body, "Post", Vector3.new(0.6, 11.8, 0.7), at(x, 5.9, 0), 0.15, WHITE)
	end
	for _, y in { 0.3, 11.9 } do
		soft(body, "Beam", Vector3.new(10.2, 0.6, 0.7), at(0, y, 0), 0.15, WHITE)
	end
	part(body, "Glass", Vector3.new(9, 11, 0.08), at(0, 6.1, 0), rgb(200, 232, 255), Enum.Material.Glass).Transparency = 0.7
	p.panel("Pane", Vector3.new(0, 6.1, 0.1), FRONT, UP, 8.8, 10.8)
end

------------------------------------------------------------------ room


local function room(root: Instance, base: CFrame)
	local r = Instance.new("Folder")
	r.Name = "Room"
	r.Parent = root
	local function at(x, y, z)
		return base * CFrame.new(x, y, z)
	end
	local function box(name, size, x, y, z, color, material)
		return part(r, name, size, at(x, y, z), color, material)
	end
	-- the shell never casts shadows, so daylight still reaches inside
	local function shell(name, size, x, y, z, color, material)
		local p = box(name, size, x, y, z, color, material)
		p.CastShadow = false
		return p
	end

	local W, BACK, FRONTZ, H = 40, -30, 38, 22
	local depth, mid = FRONTZ - BACK, (FRONTZ + BACK) / 2

	shell("Subfloor", Vector3.new(W * 2, 1, depth), 0, -0.55, mid, rgb(120, 78, 48))
	local shades = { rgb(214, 158, 100), rgb(202, 146, 90), rgb(224, 170, 112), rgb(194, 138, 86) }
	for i = 0, 19 do
		local x = -38 + i * 4
		local split = BACK + 8 + (i * 17) % 50
		box("Plank", Vector3.new(3.9, 0.1, split - BACK), x, -0.05, (BACK + split) / 2, shades[i % 4 + 1])
		box("Plank", Vector3.new(3.9, 0.1, FRONTZ - split - 0.1), x, -0.05, (split + FRONTZ) / 2 + 0.05, shades[(i + 2) % 4 + 1])
	end
	-- kitchen tiles
	for i = 0, 7 do
		for j = 0, 2 do
			box("Tile", Vector3.new(3.9, 0.12, 3.9), 10 + i * 4, -0.03, BACK + 2.1 + j * 4, (i + j) % 2 == 0 and rgb(236, 240, 244) or rgb(150, 186, 214))
		end
	end

	local wall = rgb(150, 204, 196)
	shell("BackWall", Vector3.new(W * 2, H, 1), 0, H / 2, BACK - 0.5, wall)
	shell("FrontWall", Vector3.new(W * 2, H, 1), 0, H / 2, FRONTZ + 0.5, wall)
	shell("LeftWall", Vector3.new(1, H, depth), -W - 0.5, H / 2, mid, wall)
	shell("RightWall", Vector3.new(1, H, depth), W + 0.5, H / 2, mid, wall)

	-- wainscot, rails and skirting on all four walls
	local function trim(name, height, y, thick, color)
		box(name, Vector3.new(W * 2, height, thick), 0, y, BACK + thick / 2, color)
		box(name, Vector3.new(W * 2, height, thick), 0, y, FRONTZ - thick / 2, color)
		box(name, Vector3.new(thick, height, depth), -W + thick / 2, y, mid, color)
		box(name, Vector3.new(thick, height, depth), W - thick / 2, y, mid, color)
	end
	trim("Wainscot", 4.2, 2.1, 0.2, CREAM)
	trim("Rail", 0.35, 4.35, 0.45, WHITE)
	trim("Skirting", 0.7, 0.35, 0.4, WHITE)
	trim("Crown", 0.7, H - 0.35, 0.7, WHITE)

	-- roof with timber beams and ceiling lights
	shell("Ceiling", Vector3.new(W * 2 + 2, 1, depth + 2), 0, H + 0.5, mid, rgb(255, 248, 232))
	for i = -3, 3 do
		shell("RoofBeam", Vector3.new(1.4, 1, depth), i * 12, H - 0.5, mid, WOOD, Enum.Material.Wood)
	end
	for _, x in { -18, 6, 30 } do
		for _, z in { -16, 6, 26 } do
			post(r, "LightRim", 0.3, 4, at(x, H - 0.15, z), WOOD_DARK)
			local glow = post(r, "CeilingLight", 0.4, 3.2, at(x, H - 0.3, z), rgb(255, 244, 214), Enum.Material.Neon)
			glow.CastShadow = false
			local light = Instance.new("PointLight")
			light.Color = rgb(255, 232, 196)
			light.Range = 34
			light.Brightness = 0.7
			light.Parent = glow
		end
	end

	-- rugs
	local function rug(x, z, width, length, edge, middle)
		soft(r, "RugEdge", Vector3.new(width, 0.16, length), at(x, 0.06, z), 0.07, edge, Enum.Material.Fabric)
		soft(r, "RugBand", Vector3.new(width - 2, 0.18, length - 2), at(x, 0.07, z), 0.07, CREAM, Enum.Material.Fabric)
		soft(r, "RugMiddle", Vector3.new(width - 3.6, 0.2, length - 3.6), at(x, 0.08, z), 0.07, middle, Enum.Material.Fabric)
	end
	rug(-12, -1, 20, 15, rgb(214, 80, 84), rgb(240, 132, 104))
	rug(18, 4, 16, 14, rgb(72, 120, 180), rgb(120, 170, 220))
	rug(0, 26, 14, 9, rgb(120, 170, 90), rgb(172, 206, 120))

	-- big window behind the couch
	box("Sky", Vector3.new(15, 9, 0.1), -12, 12.5, BACK + 0.1, rgb(140, 208, 255))
	for i, d in { 5.5, 4.4, 6, 4 } do
		post(r, "Bush", 0.08, d, at(-18 + i * 2.8, 8.6, BACK + 0.2) * CFrame.Angles(math.pi / 2, 0, 0), i % 2 == 0 and rgb(104, 184, 92) or rgb(130, 204, 104))
	end
	for _, c in { { -16, 15 }, { -15, 15.5 }, { -14, 15 }, { -8, 14 }, { -7.2, 14.2 } } do
		post(r, "Cloud", 0.06, 1.7, at(c[1], c[2], BACK + 0.22) * CFrame.Angles(math.pi / 2, 0, 0), WHITE)
	end
	box("FrameTop", Vector3.new(16.2, 0.7, 0.8), -12, 17.3, BACK + 0.4, WHITE)
	box("Sill", Vector3.new(17, 0.7, 1.4), -12, 7.7, BACK + 0.7, WHITE)
	for _, x in { -19.8, -12, -4.2 } do
		box("Upright", Vector3.new(0.6, 9.6, 0.7), x, 12.5, BACK + 0.35, WHITE)
	end
	box("Crossbar", Vector3.new(15.6, 0.4, 0.6), -12, 13, BACK + 0.35, WHITE)
	box("CurtainPole", Vector3.new(23, 0.35, 0.35), -12, 18.2, BACK + 1, WOOD_DARK)
	for _, sx in { -1, 1 } do
		for k = 0, 3 do
			post(r, "Curtain", 11.8, 1.3, at(-12 + sx * (8.4 + k * 0.9), 12.3, BACK + 0.9 + (k % 2) * 0.25), k % 2 == 0 and rgb(255, 184, 76) or rgb(244, 164, 60), Enum.Material.Fabric)
		end
	end

	-- front door
	soft(r, "DoorFrame", Vector3.new(8.4, 14.4, 0.5), at(18, 7.2, FRONTZ - 0.25), 0.15, WHITE)
	soft(r, "FrontDoor", Vector3.new(7, 13.4, 0.5), at(18, 6.7, FRONTZ - 0.45), 0.15, rgb(214, 74, 78), Enum.Material.Wood)
	for _, y in { 9.6, 4 } do
		soft(r, "DoorPanel", Vector3.new(5, 4.2, 0.2), at(18, y, FRONTZ - 0.7), 0.08, rgb(190, 58, 66), Enum.Material.Wood)
	end
	ball(r, "DoorKnob", 0.6, at(15.4, 6.6, FRONTZ - 0.95), rgb(255, 208, 90), Enum.Material.Metal)

	-- framed pictures
	local function picture(cf: CFrame, width, height, art)
		part(r, "PictureFrame", Vector3.new(width, height, 0.3), cf, WOOD_DARK, Enum.Material.Wood)
		part(r, "Mat", Vector3.new(width - 0.5, height - 0.5, 0.34), cf, WHITE)
		part(r, "Art", Vector3.new(width - 1.3, height - 1.3, 0.38), cf, art)
		ball(r, "Sun", 0.9, cf * CFrame.new(0.4, 0.5, 0.1), rgb(255, 214, 80))
		part(r, "Hill", Vector3.new(width - 1.4, height * 0.2, 0.42), cf * CFrame.new(0, -height * 0.18, 0), rgb(96, 170, 100))
	end
	picture(at(1, 12, BACK + 0.2), 5.4, 6.4, rgb(244, 150, 160))
	picture(at(8.5, 13.5, BACK + 0.2), 4.4, 4.4, rgb(120, 180, 236))
	for i, z in { -14, 2, 18 } do
		picture(at(-W + 0.2, 13, z) * CFrame.Angles(0, math.pi / 2, 0), 6, 5, i == 2 and rgb(250, 200, 110) or rgb(150, 190, 236))
		picture(at(W - 0.2, 13, z) * CFrame.Angles(0, -math.pi / 2, 0), 5, 6, i == 2 and rgb(190, 160, 232) or rgb(150, 210, 150))
	end

	-- kitchen cupboards up high
	for _, x in { 19, 25, 37 } do
		soft(r, "WallCupboard", Vector3.new(5.6, 4.4, 2), at(x, 10.5, BACK + 1), 0.15, rgb(84, 130, 190))
		box("CupboardLine", Vector3.new(0.08, 3.9, 0.05), x, 10.5, BACK + 2.02, rgb(50, 90, 140))
		for _, sx in { -0.4, 0.4 } do
			ball(r, "CupboardKnob", 0.3, at(x + sx, 9.4, BACK + 2.1), METAL, Enum.Material.Metal)
		end
	end

	-- bookshelves along the left wall and front
	local books = { rgb(232, 90, 90), rgb(80, 150, 230), rgb(250, 196, 70), rgb(110, 190, 120), rgb(170, 120, 210) }
	local function shelf(cf: CFrame)
		local function add(name, size, x, y, z, color, material)
			part(r, name, size, cf * CFrame.new(x, y, z), color, material)
		end
		for _, x in { -3, 3 } do
			add("ShelfSide", Vector3.new(0.4, 9, 2), x, 4.5, 0, WOOD_DARK, Enum.Material.Wood)
		end
		for level = 0, 3 do
			local y = 0.3 + level * 2.9
			add("Shelf", Vector3.new(6.4, 0.35, 2), 0, y, 0, WOOD, Enum.Material.Wood)
			if level < 3 then
				local x, n = -2.6, 0
				while x < 2.1 do
					n += 1
					local bw = 0.35 + ((n * 7 + level * 3) % 4) * 0.1
					local bh = 1.5 + ((n * 5 + level) % 4) * 0.25
					add("Book", Vector3.new(bw, bh, 1.4), x + bw / 2, y + 0.17 + bh / 2, 0.1, books[(n + level * 2) % 5 + 1])
					x += bw + 0.05
					if n % 5 == 0 then
						x += 0.7
					end
				end
			end
		end
	end
	shelf(at(-W + 1.2, 0, -18) * CFrame.Angles(0, math.pi / 2, 0))
	shelf(at(-16, 0, FRONTZ - 1.2) * CFrame.Angles(0, math.pi, 0))
	shelf(at(-24, 0, FRONTZ - 1.2) * CFrame.Angles(0, math.pi, 0))

	local function plant(x, z, s)
		post(r, "Pot", 1.8 * s, 1.8 * s, at(x, 0.9 * s, z), rgb(222, 120, 84))
		post(r, "PotRim", 0.3 * s, 2.1 * s, at(x, 1.8 * s, z), rgb(236, 140, 100))
		post(r, "Stem", 1.6 * s, 0.25 * s, at(x, 2.6 * s, z), rgb(90, 130, 60))
		for i, o in { { 0, 4.1, 0 }, { 0.9, 3.4, 0.2 }, { -0.9, 3.5, -0.2 }, { 0.3, 3.2, 0.8 }, { -0.3, 3.3, -0.8 } } do
			ball(r, "Leaves", (i == 1 and 1.9 or 1.5) * s, at(x + o[1] * s, o[2] * s, z + o[3] * s), i % 2 == 0 and rgb(92, 178, 92) or rgb(72, 156, 84), Enum.Material.Grass)
		end
	end
	plant(-36, -26, 1.6)
	plant(7, -27, 1)
	plant(36, 34, 1.5)
	plant(-36, 34, 1.3)
	plant(10, 35, 1.1)

	-- floor lamp
	post(r, "LampBase", 0.3, 2, at(-24, 0.15, -20), rgb(60, 60, 72))
	post(r, "LampPole", 7.4, 0.3, at(-24, 4, -20), rgb(60, 60, 72), Enum.Material.Metal)
	local shade = post(r, "LampShade", 1.9, 2.8, at(-24, 8.2, -20), rgb(255, 232, 176))
	post(r, "LampTrim", 0.25, 2.9, at(-24, 7.35, -20), rgb(244, 164, 60))
	local lamp = Instance.new("PointLight")
	lamp.Color = rgb(255, 208, 140)
	lamp.Range = 16
	lamp.Parent = shade

	-- clock
	local face = CFrame.Angles(math.pi / 2, 0, 0)
	post(r, "ClockRim", 0.3, 3.4, at(30, 16, BACK + 0.2) * face, WOOD_DARK)
	post(r, "ClockFace", 0.34, 2.8, at(30, 16, BACK + 0.2) * face, WHITE)
	box("HourHand", Vector3.new(0.18, 0.9, 0.1), 30, 16.4, BACK + 0.45, DARK)
	box("MinuteHand", Vector3.new(1.1, 0.14, 0.1), 30.5, 16, BACK + 0.45, DARK)
end

local function mumNpc(root: Instance, at: CFrame)
	local mum = Instance.new("Model")
	mum.Name = "Mum"
	mum.Parent = root
	local skin, hair = rgb(248, 202, 168), rgb(110, 62, 40)
	local jeans, top = rgb(86, 110, 176), rgb(240, 110, 146)
	local function o(x, y, z)
		return at * CFrame.new(x, y, z)
	end
	for _, sx in { -1, 1 } do
		soft(mum, "Shoe", Vector3.new(0.85, 0.45, 1.2), o(sx * 0.48, 0.23, -0.15), 0.2, rgb(90, 66, 80))
		post(mum, "Leg", 1.8, 0.75, o(sx * 0.45, 1.3, 0), jeans)
		post(mum, "Sleeve", 0.9, 0.72, o(sx * 1.35, 3.55, 0) * CFrame.Angles(0, 0, sx * 0.22), top)
		post(mum, "Arm", 1.4, 0.55, o(sx * 1.56, 2.55, 0) * CFrame.Angles(0, 0, sx * 0.12), skin)
		ball(mum, "Hand", 0.65, o(sx * 1.65, 1.8, 0), skin)
	end
	soft(mum, "Hips", Vector3.new(1.9, 0.8, 1.15), o(0, 2.3, 0), 0.35, jeans)
	soft(mum, "Torso", Vector3.new(2.05, 1.9, 1.2), o(0, 3.3, 0), 0.5, top)
	soft(mum, "Apron", Vector3.new(1.45, 2, 0.14), o(0, 2.75, -0.62), 0.06, CREAM)
	part(mum, "Pocket", Vector3.new(0.8, 0.45, 0.06), o(0, 2.35, -0.71), top)
	post(mum, "Neck", 0.4, 0.55, o(0, 4.35, 0), skin)
	local head = ball(mum, "Head", 1.9, o(0, 5.25, 0), skin)
	ball(mum, "HairTop", 1.95, o(0, 5.55, 0.22), hair)
	ball(mum, "Bun", 1.05, o(0, 6.6, 0.4), hair)
	ball(mum, "HairBack", 1.5, o(0, 4.95, 0.55), hair)
	for _, sx in { -1, 1 } do
		ball(mum, "HairSide", 0.8, o(sx * 0.82, 5.35, 0.1), hair)
		ball(mum, "Eye", 0.24, o(sx * 0.34, 5.3, -0.9), rgb(50, 36, 34))
		ball(mum, "Cheek", 0.24, o(sx * 0.55, 4.98, -0.8), rgb(250, 150, 150))
	end
	part(mum, "Smile", Vector3.new(0.5, 0.09, 0.08), o(0, 4.8, -0.88), rgb(190, 80, 90))
	mum.PrimaryPart = head

	local gui = Instance.new("BillboardGui")
	gui.Name = "Bubble"
	gui.Size = UDim2.fromScale(9, 2.2)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
	gui.MaxDistance = 70
	gui.Parent = head
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = WHITE
	label.TextColor3 = rgb(48, 40, 60)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextWrapped = true
	label.Parent = gui
	Instance.new("UICorner", label).CornerRadius = UDim.new(0.25, 0)
	local pad = Instance.new("UIPadding", label)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0.04, 0), UDim.new(0.04, 0)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.1, 0), UDim.new(0.1, 0)
end

function WorldBuilder.build()
	local root = Instance.new("Folder")
	root.Name = "FurnitureGame"
	local base = CFrame.new(ORIGIN)
	room(root, base)

	local furniture = Instance.new("Folder")
	furniture.Name = "Furniture"
	furniture.Parent = root

	local function turned(x: number, z: number, degrees: number): CFrame
		return base * CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(degrees), 0)
	end
	local function cam(target: Vector3, halfW: number, halfH: number, reach: number, dir: Vector3?)
		return { target = target, halfW = halfW, halfH = halfH, prompt = Vector3.new(0, 2, reach), dir = dir }
	end
	local tall = Vector3.new(0, 0.3, 1)

	local coffee = piece(furniture, "CoffeeTable", "Coffee table", 1, 40, turned(-12, -1, 0), cam(Vector3.new(0, 1.9, 0), 4.3, 2.9, 3.4))
	coffeeTable(coffee)
	coffee.model:SetAttribute("Easy", true)
	coffee.clutter("Top", "Cup", Vector3.new(-2, 2.68, -0.6))
	coffee.clutter("Top", "Crumbs", Vector3.new(2.3, 2.35, 0.5))

	local couch = piece(furniture, "Couch", "Couch", 2, 90, turned(-12, -13, 0), cam(Vector3.new(0, 2.6, 0.5), 7.2, 3.8, 4))
	sofa(couch, 3, rgb(72, 164, 230), rgb(52, 130, 200), rgb(170, 220, 255))
	couch.clutter("Seat", "Sock", Vector3.new(-3, 3.08, 0.6))
	couch.clutter("Seat", "Plate", Vector3.new(0.4, 3.02, 1.2))
	couch.clutter("Seat", "Cup", Vector3.new(3.3, 3.35, 0.3))
	couch.clutter("RightArmTop", "Cup", Vector3.new(5.8, 4.25, 0.4))

	local armchair = piece(furniture, "Armchair", "Armchair", 3, 60, turned(-28, -5, 55), cam(Vector3.new(0, 2.6, 0.5), 4.2, 3.8, 4))
	sofa(armchair, 1, rgb(250, 170, 70), rgb(230, 138, 48), rgb(255, 218, 150))
	armchair.clutter("Seat", "Sock", Vector3.new(0.4, 3.08, 0.8))

	local tv = piece(furniture, "TVUnit", "TV unit", 4, 50, turned(-36, 10, 90), cam(Vector3.new(0, 4, 0), 5, 4.3, 3.6))
	tvUnit(tv)
	tv.clutter("Top", "Cup", Vector3.new(-3, 3.4, 0.7))
	tv.clutter("Top", "Crumbs", Vector3.new(2.6, 3.08, 0.7))

	local dining = piece(furniture, "DiningTable", "Dining table", 5, 80, turned(18, 4, 0), cam(Vector3.new(0, 3.2, 0.3), 5.6, 3.8, 4.4, Vector3.new(0, 0.85, 0.55)))
	diningTable(dining)
	dining.clutter("Top", "Plate", Vector3.new(-3, 3.45, 0.8))
	dining.clutter("Top", "Plate", Vector3.new(2.6, 3.45, -0.9))
	dining.clutter("Top", "Cup", Vector3.new(0.4, 3.85, -1.4))
	dining.clutter("Top", "Crumbs", Vector3.new(1.4, 3.48, 1.3))
	dining.clutter("Top", "Crumbs", Vector3.new(-1.2, 3.48, -0.6))

	for i, spot in { { 30, -2, rgb(240, 110, 146) }, { 30, 11, rgb(130, 200, 110) } } do
		local seat = piece(furniture, "Chair" .. i, "Dining chair " .. i, 5 + i, 35, turned(spot[1] :: number, spot[2] :: number, -90), cam(Vector3.new(0, 3, 0), 2.8, 3.2, 2.8))
		chair(seat, spot[3] :: Color3)
		seat.clutter("Seat", i == 1 and "Sock" or "Crumbs", Vector3.new(0, 2.42, 0.4))
	end

	local keys = piece(furniture, "Piano", "Piano", 8, 70, turned(1, -27.6, 0), cam(Vector3.new(0, 2.9, 0.3), 5.2, 3.4, 4, Vector3.new(0, 0.5, 0.87)))
	piano(keys)
	keys.clutter("Lid", "Cup", Vector3.new(2.6, 4.97, -0.5))

	local cold = piece(furniture, "Fridge", "Fridge", 9, 60, turned(12.5, -28, 0), cam(Vector3.new(0, 5, 1), 3.4, 5.2, 4.4, tall))
	fridge(cold)

	local bench = piece(furniture, "Counter", "Kitchen counter", 10, 70, turned(22, -28.2, 0), cam(Vector3.new(0, 2.7, 0.8), 5.2, 3, 4, Vector3.new(0, 0.6, 0.8)))
	counter(bench)
	bench.clutter("Top", "Plate", Vector3.new(1.2, 3.47, 0.5))
	bench.clutter("Top", "Crumbs", Vector3.new(3.2, 3.5, 0.9))

	local cooker = piece(furniture, "Stove", "Stove", 11, 55, turned(31.6, -28.2, 0), cam(Vector3.new(0, 2.5, 0.6), 3.2, 3, 3.8, Vector3.new(0, 0.6, 0.8)))
	stove(cooker)

	local wash = piece(furniture, "Washer", "Washing machine", 12, 50, turned(37.8, 24, -90), cam(Vector3.new(0, 2.8, 0.6), 3, 3.4, 3.8, Vector3.new(0, 0.6, 0.8)))
	washer(wash)
	wash.clutter("Top", "Sock", Vector3.new(0.6, 4.68, 0.3))

	local slider = piece(furniture, "GlassDoor", "Glass door", 13, 120, turned(-39.2, 26, 90), cam(Vector3.new(0, 6, 0), 5.6, 6.4, 3, Vector3.new(0, 0.15, 1)))
	glassDoor(slider)

	mumNpc(root, CFrame.lookAt(ORIGIN + Vector3.new(-3, 0, 9), ORIGIN + Vector3.new(-8, 0, 20)))

	-- two rinse buckets, so the bigger house isn't a long walk
	local function addBucket(x: number, z: number)
		local bucket = Instance.new("Model")
		bucket.Name = "Bucket"
		bucket.Parent = root
		local spot = base * CFrame.new(x, 0, z)
		local pail = post(bucket, "Pail", 2, 2.5, spot * CFrame.new(0, 1, 0), rgb(238, 74, 74))
		post(bucket, "Band", 0.2, 2.6, spot * CFrame.new(0, 0.5, 0), rgb(200, 52, 60))
		post(bucket, "Rim", 0.22, 2.8, spot * CFrame.new(0, 2.02, 0), WHITE)
		post(bucket, "Water", 0.1, 2.4, spot * CFrame.new(0, 2.12, 0), rgb(110, 204, 255))
		for i, b in { { 0.3, 0.2 }, { -0.4, 0.3 }, { 0, -0.4 }, { 0.6, -0.3 }, { -0.6, -0.2 } } do
			ball(bucket, "Bubble", 0.35 + (i % 3) * 0.12, spot * CFrame.new(b[1], 2.25, b[2]), WHITE)
		end
		for _, sx in { -1, 1 } do
			post(bucket, "Handle", 1.3, 0.14, spot * CFrame.new(sx * 1.2, 2.6, 0) * CFrame.Angles(0, 0, sx * 0.35), rgb(150, 150, 160), Enum.Material.Metal)
		end
		part(bucket, "Grip", Vector3.new(2, 0.2, 0.2), spot * CFrame.new(0, 3.2, 0), rgb(150, 150, 160), Enum.Material.Metal)
		bucket.PrimaryPart = pail
		prompt(pail, "RinsePrompt", "Rinse sponge", "Bucket", 1.2)
	end
	addBucket(-2, 4)
	addBucket(24, -14)

	for _, d in root:GetDescendants() do
		-- tiny trim shouldn't block the player or cast noisy shadows
		if d:IsA("BasePart") and math.min(d.Size.X, d.Size.Y, d.Size.Z) < 0.12 then
			d.CanCollide = false
		end
	end
	for _, model in root:GetDescendants() do
		if model:IsA("Model") then
			pcall(function()
				(model :: Model).ModelStreamingMode = Enum.ModelStreamingMode.Persistent
			end)
		end
	end

	root.Parent = workspace
	return root
end

local nextClutter = 0

local function crumbs(folder: Instance, cf: CFrame): Part
	local main = part(folder, "Crumbs", Vector3.new(0.45, 0.2, 0.4), cf, rgb(214, 160, 84))
	for i = 1, 5 do
		local bit = part(main, "Bit", Vector3.new(0.16, 0.12, 0.16), cf * CFrame.new(math.cos(i * 2.2) * 0.55, -0.03, math.sin(i * 2.2) * 0.45) * CFrame.Angles(0, i, 0), rgb(196, 138, 66))
		bit.CanCollide = false
		bit.CanQuery = false
	end
	return main
end

function WorldBuilder.spawnClutter(model: Instance)
	local folder = model:FindFirstChild("Clutter") :: Folder
	folder:ClearAllChildren()
	for _, marker in (model:FindFirstChild("Spots") :: Folder):GetChildren() do
		local cf = (marker :: CFrameValue).Value
		local kind = marker.Name
		local p: Part
		if kind == "Sock" then
			p = part(folder, "Sock", Vector3.new(1.3, 0.3, 0.55), cf * CFrame.Angles(0, 0.6, 0), WHITE, Enum.Material.Fabric)
			local toe = part(p, "Toe", Vector3.new(0.5, 0.3, 0.9), p.CFrame * CFrame.new(0.65, 0, 0.2), rgb(238, 80, 90), Enum.Material.Fabric)
			toe.CanCollide = false
			toe.CanQuery = false
		elseif kind == "Plate" then
			p = post(folder, "Plate", 0.14, 1.6, cf, WHITE)
			local rim = post(p, "Ring", 0.16, 1.1, cf, rgb(110, 170, 240))
			rim.CanQuery = false
			local middle = post(p, "Middle", 0.18, 0.9, cf, WHITE)
			middle.CanQuery = false
		elseif kind == "Cup" then
			p = post(folder, "Cup", 0.9, 0.75, cf, rgb(255, 98, 110))
			local drink = post(p, "Drink", 0.06, 0.6, cf * CFrame.new(0, 0.46, 0), rgb(120, 70, 36))
			drink.CanQuery = false
		else
			p = crumbs(folder, cf)
		end
		nextClutter += 1
		p.CanCollide = false
		p:SetAttribute("ClutterId", nextClutter)
		p:SetAttribute("Surface", marker:GetAttribute("Surface"))
	end
end

return WorldBuilder
