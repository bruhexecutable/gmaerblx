
if (-not (Test-Path "default.project.json")) { throw "Run this inside your CleanTheFurniture-rojo folder!" }

[IO.File]::WriteAllText((Join-Path $PWD "src\shared\Theme.luau"), @'
-- Cohesive warm sunlit cozy-studio palette shared by WorldBuilder and UI.
local Theme = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

Theme.World = {
	Wall = rgb(212, 220, 210),
	Wainscot = rgb(246, 239, 226),
	Trim = rgb(252, 249, 242),
	Ceiling = rgb(250, 245, 236),
	OakLight = rgb(206, 158, 108),
	OakMid = rgb(190, 142, 94),
	OakDark = rgb(174, 128, 82),
	Walnut = rgb(118, 76, 48),
	WalnutLight = rgb(156, 102, 64),
	TileLight = rgb(238, 234, 226),
	TileSage = rgb(196, 210, 202),

	Brass = rgb(214, 176, 104),
	Chrome = rgb(204, 210, 218),
	Charcoal = rgb(44, 46, 54),
	Glass = rgb(216, 238, 248),

	CouchMain = rgb(92, 138, 168),
	CouchDark = rgb(68, 108, 136),
	CouchPipe = rgb(204, 222, 234),
	ArmchairMain = rgb(214, 136, 70),
	ArmchairDark = rgb(180, 106, 48),
	ArmchairPipe = rgb(245, 208, 162),
	CabinetNavy = rgb(72, 98, 122),
	CabinetDoor = rgb(86, 114, 140),
	Marble = rgb(242, 236, 228),
	FridgeMint = rgb(158, 212, 196),
	FridgeTrim = rgb(112, 168, 154),
	FrontDoor = rgb(184, 78, 74),
	FrontDoorInset = rgb(156, 62, 60),
	Curtain = rgb(236, 198, 134),
	CurtainFold = rgb(220, 180, 116),

	Grass = rgb(116, 168, 92),
	GrassLight = rgb(138, 188, 106),
	Deck = rgb(166, 120, 82),
	Fence = rgb(188, 146, 104),
	FoliageA = rgb(84, 152, 84),
	FoliageB = rgb(108, 174, 96),
}

Theme.UI = {
	Ink = rgb(36, 35, 48),
	Surface = rgb(252, 248, 240),
	SurfaceMuted = rgb(236, 230, 218),
	Slate = rgb(44, 46, 62),
	SlateLight = rgb(64, 68, 88),
	Border = rgb(214, 204, 188),
	BorderDark = rgb(28, 27, 38),
	Shadow = rgb(18, 18, 26),
	White = rgb(255, 255, 255),
	TextMuted = rgb(118, 114, 128),

	Gold = rgb(242, 186, 56),
	GoldDark = rgb(194, 136, 24),
	Mint = rgb(72, 204, 134),
	MintDark = rgb(46, 158, 98),
	Sky = rgb(74, 168, 224),
	SkyDark = rgb(48, 126, 178),
	Coral = rgb(224, 92, 92),
	CoralDark = rgb(176, 60, 62),
	Rose = rgb(216, 108, 132),
	Amber = rgb(238, 156, 58),
}

return Theme
'@)

[IO.File]::WriteAllText((Join-Path $PWD "src\server\WorldBuilder.luau"), @'
-- Builds the sunlit lounge, exterior garden, furniture, Mum NPC, clutter and buckets.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("FurnitureShared")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))

local ORIGIN = Config.ORIGIN
local W = Theme.World

local WorldBuilder = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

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

local function post(parent: Instance, name: string, height: number, d: number, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = part(parent, name, Vector3.new(height, d, d), cf * CFrame.Angles(0, 0, math.pi / 2), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ellipsoid(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = part(parent, name, size, cf, color, material)
	p.CanQuery = false
	p.CanCollide = false
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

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

local function leg(parent: Instance, cf: CFrame, height: number, d: number, woodColor: Color3)
	post(parent, "Leg", height - 0.16, d, cf * CFrame.new(0, (height + 0.16) / 2, 0), woodColor, Enum.Material.Wood)
	post(parent, "Ferrule", 0.18, d * 0.92, cf * CFrame.new(0, 0.09, 0), W.Brass, Enum.Material.Metal)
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

	local point = part(model, "PromptPoint", Vector3.new(1, 1, 1), frame * CFrame.new(cam.prompt), W.Trim)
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
			local p = part(panels, name .. "_" .. id, Vector3.new(w, h, 0.05), CFrame.lookAt(c + n * 0.04, c + n, frame:VectorToWorldSpace(up)), W.Trim)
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

local function sofa(p: Piece, seats: number, color: Color3, dark: Color3, trim: Color3, pillowColor: Color3?)
	local f, body = p.frame, p.body
	local inner = seats * 3.33
	local outer = inner + 3.2
	local function at(x: number, y: number, z: number)
		return f * CFrame.new(x, y, z)
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			leg(body, at(sx * (outer / 2 - 0.65), 0, sz * 1.8), 0.62, 0.5, W.Walnut)
		end
	end
	part(body, "Plinth", Vector3.new(outer - 1.2, 0.22, 3.8), at(0, 0.65, 0), W.Walnut, Enum.Material.Wood)
	soft(body, "Base", Vector3.new(inner + 0.4, 1.35, 4.4), at(0, 1.32, 0), 0.28, dark, Enum.Material.Fabric)
	soft(body, "Back", Vector3.new(inner + 0.4, 4.4, 0.9), at(0, 4, -1.8), 0.4, dark, Enum.Material.Fabric)

	for i = 1, seats do
		local x = (i - (seats + 1) / 2) * 3.33
		soft(body, "Seat", Vector3.new(3.26, 0.9, 3.4), at(x, 2.45, 0.5), 0.34, color, Enum.Material.Fabric)
		soft(body, "Cushion", Vector3.new(3.26, 3, 1.2), at(x, 4.4, -1.1), 0.5, color, Enum.Material.Fabric)
		part(body, "Piping", Vector3.new(2.75, 0.08, 0.08), at(x, 2.33, 2.21), trim, Enum.Material.Fabric)
		for _, bx in { -0.65, 0.65 } do
			ball(body, "Tuft", 0.16, at(x + bx, 4.5, -0.52), trim, Enum.Material.Fabric).CanQuery = false
		end
	end
	for _, sx in { -1, 1 } do
		local x = sx * (inner / 2 + 0.8)
		soft(body, "Arm", Vector3.new(1.6, 3.2, 4.6), at(x, 2.2, 0), 0.7, dark, Enum.Material.Fabric)
		part(body, "ArmPiping", Vector3.new(0.08, 0.08, 3.2), at(x - sx * 0.45, 3.62, 0.1), trim, Enum.Material.Fabric).CanQuery = false
		local side = sx < 0 and "LeftArm" or "RightArm"
		p.panel(side .. "Top", Vector3.new(x, 3.8, 0), UP, -FRONT, 0.95, 3.3)
		p.panel(side .. "Front", Vector3.new(x, 2.15, 2.3), FRONT, UP, 0.95, 1.9)
	end
	if pillowColor then
		local px = inner / 2 - 0.6
		ellipsoid(body, "Pillow", Vector3.new(1.35, 1.35, 0.65), at(-px, 3.5, -0.15) * CFrame.Angles(-0.22, 0.35, 0.12), pillowColor, Enum.Material.Fabric)
		if seats > 1 then
			ellipsoid(body, "Pillow", Vector3.new(1.3, 1.3, 0.62), at(px, 3.5, -0.15) * CFrame.Angles(-0.2, -0.35, -0.1), trim, Enum.Material.Fabric)
		end
	end

	p.panel("Seat", Vector3.new(0, 2.9, 0.6), UP, -FRONT, inner - 0.1, 2.6)
	p.panel("Back", Vector3.new(0, 4.35, -0.5), FRONT, UP, inner - 0.1, 2.3)
	p.panel("Base", Vector3.new(0, 1.3, 2.2), FRONT, UP, inner - 0.4, 0.8)
end

local function coffeeTable(p: Piece)
	local f, body = p.frame, p.body
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			leg(body, f * CFrame.new(sx * 2.9, 0, sz * 1.5), 1.72, 0.42, W.Walnut)
		end
	end
	soft(body, "Top", Vector3.new(7, 0.55, 4), f * CFrame.new(0, 1.95, 0), 0.22, W.WalnutLight, Enum.Material.Wood)
	part(body, "Apron", Vector3.new(5.8, 0.24, 3), f * CFrame.new(0, 1.58, 0), W.Walnut, Enum.Material.Wood)
	soft(body, "Shelf", Vector3.new(5.8, 0.24, 3), f * CFrame.new(0, 0.68, 0), 0.1, W.Walnut, Enum.Material.Wood)
	part(body, "Book1", Vector3.new(1.4, 0.18, 1.8), f * CFrame.new(-1.5, 0.89, 0.1) * CFrame.Angles(0, 0.18, 0), rgb(216, 108, 96)).CanQuery = false
	part(body, "Book2", Vector3.new(1.2, 0.15, 1.6), f * CFrame.new(-1.45, 1.05, 0.08) * CFrame.Angles(0, -0.1, 0), W.Wainscot).CanQuery = false
	part(body, "Coaster", Vector3.new(0.7, 0.06, 0.7), f * CFrame.new(1.7, 0.83, -0.3), W.Brass, Enum.Material.Metal).CanQuery = false

	p.panel("Top", Vector3.new(0, 2.225, 0), UP, -FRONT, 6.5, 3.5)
	p.panel("Edge", Vector3.new(0, 1.95, 2), FRONT, UP, 6.4, 0.45)
end

local function tvUnit(p: Piece)
	local f, body = p.frame, p.body
	local function at(x: number, y: number, z: number)
		return f * CFrame.new(x, y, z)
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -0.7, 0.7 } do
			leg(body, at(sx * 3.6, 0, sz), 0.52, 0.34, W.Charcoal)
		end
	end
	soft(body, "Cabinet", Vector3.new(8.4, 2.2, 2.4), at(0, 1.6, 0), 0.16, W.Walnut, Enum.Material.Wood)
	soft(body, "TopBoard", Vector3.new(8.8, 0.3, 2.7), at(0, 2.82, 0), 0.12, W.WalnutLight, Enum.Material.Wood)
	for _, sx in { -1, 1 } do
		soft(body, "Door", Vector3.new(3.9, 1.8, 0.18), at(sx * 2.03, 1.6, 1.2), 0.06, W.WalnutLight, Enum.Material.Wood)
		for slat = -4, 4 do
			part(body, "Slat", Vector3.new(0.08, 1.55, 0.04), at(sx * 2.03 + slat * 0.36, 1.6, 1.3), W.Walnut, Enum.Material.Wood).CanQuery = false
		end
		part(body, "Pull", Vector3.new(0.1, 0.46, 0.12), at(sx * 0.32, 1.6, 1.36), W.Brass, Enum.Material.Metal).CanQuery = false
	end
	part(body, "Soundbar", Vector3.new(4.2, 0.32, 0.5), at(0, 3.13, -0.1), W.Charcoal, Enum.Material.Fabric).CanQuery = false
	part(body, "Stand", Vector3.new(2.2, 0.12, 0.9), at(0, 3.03, -0.45), W.Charcoal, Enum.Material.Metal)
	part(body, "Neck", Vector3.new(0.42, 0.65, 0.22), at(0, 3.38, -0.55), W.Charcoal, Enum.Material.Metal)
	soft(body, "Television", Vector3.new(7.1, 4.1, 0.36), at(0, 5.6, -0.45), 0.12, W.Charcoal)
	local screen = part(body, "Screen", Vector3.new(6.6, 3.6, 0.05), at(0, 5.6, -0.25), rgb(24, 34, 48), Enum.Material.Glass)
	screen.Reflectance = 0.22
	local led = part(body, "PowerLED", Vector3.new(0.12, 0.06, 0.04), at(2.9, 3.63, -0.24), rgb(96, 232, 156), Enum.Material.Neon)
	led.CanQuery = false

	p.panel("Screen", Vector3.new(0, 5.6, -0.2), FRONT, UP, 6.4, 3.4)
	p.panel("Top", Vector3.new(0, 2.97, 0.6), UP, -FRONT, 8.2, 1.3)
	p.panel("Doors", Vector3.new(0, 1.6, 1.31), FRONT, UP, 7.6, 1.55)
end

local function piano(p: Piece)
	local f, body = p.frame, p.body
	local function at(x: number, y: number, z: number)
		return f * CFrame.new(x, y, z)
	end
	local ebony = rgb(44, 38, 46)
	local ebonyTrim = rgb(62, 54, 66)
	soft(body, "Case", Vector3.new(9, 3.8, 2), at(0, 2.5, -0.5), 0.18, ebony, Enum.Material.Wood)
	for _, sx in { -2.7, 0, 2.7 } do
		part(body, "Molding", Vector3.new(2.2, 1.2, 0.06), at(sx, 3.6, 0.52), ebonyTrim, Enum.Material.Wood).CanQuery = false
	end
	soft(body, "Lid", Vector3.new(9.3, 0.3, 2.3), at(0, 4.35, -0.5), 0.1, ebony, Enum.Material.Wood)
	soft(body, "Shelf", Vector3.new(9, 0.4, 1.2), at(0, 2.45, 1), 0.14, ebony, Enum.Material.Wood)
	part(body, "Felt", Vector3.new(8.5, 0.14, 0.1), at(0, 2.76, 0.62), rgb(164, 42, 48), Enum.Material.Fabric).CanQuery = false
	for i = 0, 25 do
		part(body, "Key", Vector3.new(0.29, 0.16, 0.9), at(-4.06 + i * 0.325, 2.72, 1.1), W.Trim)
		if i % 7 ~= 2 and i % 7 ~= 6 and i < 25 then
			part(body, "BlackKey", Vector3.new(0.18, 0.16, 0.55), at(-3.9 + i * 0.325, 2.86, 0.92), W.Charcoal)
		end
	end
	part(body, "MusicRest", Vector3.new(2.4, 0.12, 0.25), at(0, 2.95, 0.56), ebonyTrim).CanQuery = false
	part(body, "SheetL", Vector3.new(0.9, 1.1, 0.04), at(-0.48, 3.45, 0.54) * CFrame.Angles(-0.18, 0.08, 0), W.Trim).CanQuery = false
	part(body, "SheetR", Vector3.new(0.9, 1.1, 0.04), at(0.48, 3.45, 0.54) * CFrame.Angles(-0.18, -0.08, 0), W.Trim).CanQuery = false

	for _, sx in { -1, 1 } do
		leg(body, at(sx * 4.1, 0, 1.35), 2.3, 0.42, ebony)
	end
	for i = -1, 1 do
		soft(body, "Pedal", Vector3.new(0.28, 0.14, 0.8), at(i * 0.6, 0.55, 0.8), 0.06, W.Brass, Enum.Material.Metal)
	end
	p.panel("Lid", Vector3.new(0, 4.5, -0.5), UP, -FRONT, 8.8, 1.9)
	p.panel("Front", Vector3.new(0, 3.55, 0.5), FRONT, UP, 8.4, 1.3)
	p.panel("Lower", Vector3.new(0, 1.35, 0.5), FRONT, UP, 8.4, 1.6)
end

local function fridge(p: Piece)
	local f, body = p.frame, p.body
	local function at(x: number, y: number, z: number)
		return f * CFrame.new(x, y, z)
	end
	soft(body, "Fridge", Vector3.new(4.8, 9.2, 3.2), at(0, 4.8, 0), 0.58, W.FridgeMint)
	part(body, "Gap", Vector3.new(4.4, 0.12, 0.06), at(0, 5.6, 1.6), W.FridgeTrim)
	part(body, "Badge", Vector3.new(1.1, 0.16, 0.06), at(0, 8.2, 1.62), W.Chrome, Enum.Material.Metal).CanQuery = false
	for _, y in { 6.6, 4.4 } do
		soft(body, "Handle", Vector3.new(0.2, 1.5, 0.28), at(-1.95, y, 1.8), 0.09, W.Chrome, Enum.Material.Metal)
		for _, dy in { -0.55, 0.55 } do
			part(body, "Bracket", Vector3.new(0.18, 0.14, 0.22), at(-1.95, y + dy, 1.68), W.Chrome, Enum.Material.Metal).CanQuery = false
		end
	end
	part(body, "Note1", Vector3.new(0.04, 0.7, 0.7), at(-2.42, 6.8, 0.2) * CFrame.Angles(0.08, 0, 0), rgb(252, 224, 128)).CanQuery = false
	part(body, "Note2", Vector3.new(0.04, 0.85, 0.65), at(-2.42, 5.9, -0.4) * CFrame.Angles(-0.06, 0, 0), rgb(246, 186, 196)).CanQuery = false
	ball(body, "Magnet", 0.2, at(-2.44, 7.05, 0.2), rgb(224, 92, 92)).CanQuery = false

	for _, sx in { -1, 1 } do
		post(body, "Foot", 0.3, 0.48, at(sx * 1.8, 0.15, 0.8), W.Charcoal, Enum.Material.Metal)
	end
	p.panel("Freezer", Vector3.new(0.3, 7.35, 1.6), FRONT, UP, 3.5, 3)
	p.panel("Door", Vector3.new(0.3, 3.1, 1.6), FRONT, UP, 3.5, 4.3)
end

local function counter(p: Piece)
	local f, body = p.frame, p.body
	local function at(x: number, y: number, z: number)
		return f * CFrame.new(x, y, z)
	end
	soft(body, "Cabinet", Vector3.new(9.2, 2.9, 3), at(0, 1.55, 0), 0.12, W.CabinetNavy)
	part(body, "Kickplate", Vector3.new(9, 0.3, 2.6), at(0, 0.15, -0.15), rgb(46, 62, 78))
	soft(body, "Worktop", Vector3.new(9.4, 0.4, 3.4), at(0, 3.2, 0.1), 0.12, W.Marble, Enum.Material.Marble)
	for i = -1, 1 do
		local dx = i * 3
		soft(body, "Door", Vector3.new(2.85, 2.35, 0.14), at(dx, 1.6, 1.5), 0.05, W.CabinetDoor)
		part(body, "Recess", Vector3.new(2.15, 1.65, 0.04), at(dx, 1.6, 1.56), W.CabinetNavy).CanQuery = false
		post(body, "Knob", 0.18, 0.24, at(dx + 0.9, 2.45, 1.66) * CFrame.Angles(math.pi / 2, 0, 0), W.Brass, Enum.Material.Metal)
	end
	part(body, "Splashback", Vector3.new(9.4, 2.4, 0.16), at(0, 4.6, -1.52), W.Trim)
	for row = 0, 3 do
		for col = -6, 6 do
			local xOff = col * 0.72 + ((row % 2) * 0.36)
			if math.abs(xOff) < 4.3 then
				local tileColor = ((row + col) % 3 == 0) and W.TileSage or W.TileLight
				part(body, "SubwayTile", Vector3.new(0.66, 0.52, 0.05), at(xOff, 3.72 + row * 0.58, -1.42), tileColor).CanQuery = false
			end
		end
	end
	post(body, "Canister", 1.15, 0.95, at(-3.7, 3.98, -0.95), rgb(216, 114, 96))
	post(body, "CanisterLid", 0.14, 1.0, at(-3.7, 4.58, -0.95), W.OakLight, Enum.Material.Wood)
	post(body, "Canister", 0.9, 0.85, at(-2.55, 3.85, -1.0), W.FridgeMint)
	post(body, "CanisterLid", 0.14, 0.9, at(-2.55, 4.32, -1.0), W.OakLight, Enum.Material.Wood)
	part(body, "Board", Vector3.new(1.5, 1.8, 0.14), at(3.5, 4.3, -1.25) * CFrame.Angles(-0.14, -0.1, 0), W.OakMid, Enum.Material.Wood).CanQuery = false

	p.panel("Top", Vector3.new(0.3, 3.42, 0.55), UP, -FRONT, 8.2, 2.2)
	p.panel("Doors", Vector3.new(0, 1.55, 1.6), FRONT, UP, 8.6, 2.1)
end

local function stove(p: Piece)
	local f, body = p.frame, p.body
	local function at(x: number, y: number, z: number)
		return f * CFrame.new(x, y, z)
	end
	soft(body, "Oven", Vector3.new(5, 3.1, 3), at(0, 1.65, 0), 0.14, rgb(238, 236, 230))
	part(body, "ControlPanel", Vector3.new(4.9, 0.5, 0.14), at(0, 2.95, 1.52), W.Chrome, Enum.Material.Metal)
	for i = -2, 2 do
		if i ~= 0 then
			post(body, "Dial", 0.16, 0.28, at(i * 0.85, 2.95, 1.64) * CFrame.Angles(math.pi / 2, 0, 0), W.Charcoal, Enum.Material.Metal).CanQuery = false
		end
	end
	local cooktop = part(body, "Cooktop", Vector3.new(4.8, 0.14, 2.8), at(0, 3.25, 0), W.Charcoal, Enum.Material.Glass)
	cooktop.Reflectance = 0.2
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			post(body, "Burner", 0.06, 0.96, at(sx * 1.2, 3.33, sz * 0.7), rgb(76, 78, 88), Enum.Material.Metal)
			part(body, "GrateA", Vector3.new(1.3, 0.1, 0.09), at(sx * 1.2, 3.39, sz * 0.7), W.Charcoal, Enum.Material.Metal).CanQuery = false
			part(body, "GrateB", Vector3.new(0.09, 0.1, 1.3), at(sx * 1.2, 3.39, sz * 0.7), W.Charcoal, Enum.Material.Metal).CanQuery = false
		end
	end
	local win = part(body, "Window", Vector3.new(3.5, 1.4, 0.08), at(0, 1.35, 1.51), rgb(34, 38, 48), Enum.Material.Glass)
	win.Reflectance = 0.25
	part(body, "Rack", Vector3.new(2.9, 0.06, 0.05), at(0, 1.25, 1.46), W.Chrome, Enum.Material.Metal).CanQuery = false
	soft(body, "Handle", Vector3.new(3.8, 0.2, 0.26), at(0, 2.45, 1.66), 0.09, W.Chrome, Enum.Material.Metal)
	soft(body, "Hood", Vector3.new(5.2, 0.9, 2.4), at(0, 8.4, -0.4), 0.18, W.Chrome, Enum.Material.Metal)
	part(body, "Chimney", Vector3.new(1.7, 4.2, 1.3), at(0, 10.9, -0.85), W.Chrome, Enum.Material.Metal)
	local hoodGlow = part(body, "HoodLight", Vector3.new(3.4, 0.08, 0.4), at(0, 7.93, -0.6), rgb(255, 240, 200), Enum.Material.Neon)
	hoodGlow.CastShadow = false
	local spot = Instance.new("SpotLight")
	spot.Color = rgb(255, 232, 190)
	spot.Face = Enum.NormalId.Bottom
	spot.Angle = 75
	spot.Range = 14
	spot.Brightness = 0.9
	spot.Parent = hoodGlow

	p.panel("Top", Vector3.new(0, 3.4, 0), UP, -FRONT, 4.6, 2.6)
	p.panel("Door", Vector3.new(0, 1.35, 1.57), FRONT, UP, 4.6, 2.3)
end

local function diningTable(p: Piece)
	local f, body = p.frame, p.body
	local function at(x: number, y: number, z: number)
		return f * CFrame.new(x, y, z)
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			leg(body, at(sx * 4.2, 0, sz * 2), 2.92, 0.54, W.Walnut)
		end
	end
	part(body, "Apron", Vector3.new(8.8, 0.42, 4.3), at(0, 2.64, 0), W.Walnut, Enum.Material.Wood)
	soft(body, "Top", Vector3.new(10, 0.55, 5.4), at(0, 3.1, 0), 0.22, W.OakLight, Enum.Material.Wood)
	p.panel("Top", Vector3.new(0, 3.4, 0), UP, -FRONT, 9.5, 5)
	p.panel("Edge", Vector3.new(0, 3.1, 2.7), FRONT, UP, 9.4, 0.45)
end

local function chair(p: Piece, color: Color3)
	local f, body = p.frame, p.body
	local function at(x: number, y: number, z: number)
		return f * CFrame.new(x, y, z)
	end
	for _, sx in { -1, 1 } do
		leg(body, at(sx * 1.2, 0, 1.2), 1.82, 0.36, W.Walnut)
		leg(body, at(sx * 1.35, 0, -1.3), 1.82, 0.36, W.Walnut)
		post(body, "BackLeg", 3.6, 0.36, at(sx * 1.35, 3.6, -1.3), W.Walnut, Enum.Material.Wood)
	end
	soft(body, "Seat", Vector3.new(3, 0.55, 3), at(0, 2, 0), 0.24, color, Enum.Material.Fabric)
	soft(body, "Backrest", Vector3.new(3, 2.8, 0.45), at(0, 3.95, -1.3), 0.2, color, Enum.Material.Fabric)
	p.panel("Seat", Vector3.new(0, 2.3, 0.15), UP, -FRONT, 2.6, 2.4)
	p.panel("Back", Vector3.new(0, 3.95, -1.07), FRONT, UP, 2.6, 2.4)
end

local function washer(p: Piece)
	local f, body = p.frame, p.body
	local function at(x: number, y: number, z: number)
		return f * CFrame.new(x, y, z)
	end
	soft(body, "Machine", Vector3.new(4.2, 4.4, 3.4), at(0, 2.3, 0), 0.28, W.Trim)
	local turn = CFrame.Angles(math.pi / 2, 0, 0)
	post(body, "DrumBack", 0.08, 2.0, at(0, 1.9, 1.58) * turn, rgb(146, 154, 166), Enum.Material.Metal)
	post(body, "DoorRing", 0.08, 2.65, at(0, 1.9, 1.69) * turn, W.Chrome, Enum.Material.Metal)
	local glass = post(body, "DoorGlass", 0.08, 1.95, at(0, 1.9, 1.71) * turn, rgb(146, 198, 230), Enum.Material.Glass)
	glass.Transparency = 0.45
	glass.Reflectance = 0.25
	part(body, "Controls", Vector3.new(3.6, 0.65, 0.08), at(0, 3.9, 1.69), W.Charcoal)
	part(body, "Drawer", Vector3.new(1.1, 0.45, 0.06), at(-1.15, 3.9, 1.74), W.Wainscot)
	post(body, "Dial", 0.14, 0.42, at(0.2, 3.9, 1.75) * turn, W.Chrome, Enum.Material.Metal)
	part(body, "Display", Vector3.new(0.85, 0.28, 0.04), at(1.25, 3.9, 1.74), rgb(92, 212, 236), Enum.Material.Neon).CanQuery = false

	p.panel("Top", Vector3.new(0, 4.52, 0), UP, -FRONT, 3.6, 3)
	p.panel("Front", Vector3.new(0, 1.9, 1.72), FRONT, UP, 3.6, 3)
end

local function glassDoor(p: Piece)
	local f, body = p.frame, p.body
	local function at(x: number, y: number, z: number)
		return f * CFrame.new(x, y, z)
	end
	for _, x in { -4.8, 4.8 } do
		soft(body, "Post", Vector3.new(0.6, 11.8, 0.8), at(x, 5.9, 0), 0.12, W.Trim)
	end
	for _, y in { 0.3, 11.9 } do
		soft(body, "Beam", Vector3.new(10.2, 0.6, 0.8), at(0, y, 0), 0.12, W.Trim)
	end
	part(body, "CenterMullion", Vector3.new(0.28, 11.2, 0.22), at(0, 6.1, -0.08), W.Trim).CanQuery = false
	part(body, "Handle", Vector3.new(0.14, 1.4, 0.22), at(-0.45, 5.2, 0.06), W.Brass, Enum.Material.Metal).CanQuery = false
	local glass = part(body, "Glass", Vector3.new(9, 11, 0.06), at(0, 6.1, -0.02), W.Glass, Enum.Material.Glass)
	glass.Transparency = 0.78
	glass.Reflectance = 0.15
	glass.CastShadow = false

	part(body, "CurtainRod", Vector3.new(12.2, 0.22, 0.22), at(0, 12.7, 0.65), W.Walnut, Enum.Material.Wood).CanQuery = false
	for _, sx in { -1, 1 } do
		for k = 0, 2 do
			local cx = sx * (5.1 + k * 0.48)
			local d = post(body, "Curtain", 12.2, 0.85, at(cx, 6.3, 0.65 + (k % 2) * 0.15), k % 2 == 0 and W.Curtain or W.CurtainFold, Enum.Material.Fabric)
			d.CanQuery = false
		end
	end

	p.panel("Pane", Vector3.new(0, 6.1, 0.1), FRONT, UP, 8.8, 10.8)
end

local function stylizedTree(parent: Instance, cf: CFrame, scale: number)
	post(parent, "Trunk", 7 * scale, 1.4 * scale, cf * CFrame.new(0, 3.5 * scale, 0), W.Walnut, Enum.Material.Wood)
	local clusters = {
		{ Vector3.new(0, 8.5, 0), Vector3.new(7, 5.5, 7), W.FoliageA },
		{ Vector3.new(-2.2, 7.2, 1.4), Vector3.new(4.8, 4.2, 4.8), W.FoliageB },
		{ Vector3.new(2.1, 7.5, -1.2), Vector3.new(5.2, 4.4, 5.2), W.FoliageB },
		{ Vector3.new(0.4, 10.4, 0.4), Vector3.new(4.5, 3.8, 4.5), W.FoliageB },
	}
	for _, c in clusters do
		ellipsoid(parent, "Canopy", c[2] * scale, cf * CFrame.new(c[1] * scale), c[3], Enum.Material.Grass)
	end
end

local function exteriorGarden(root: Instance, base: CFrame)
	local garden = Instance.new("Folder")
	garden.Name = "ExteriorGarden"
	garden.Parent = root
	local function at(x: number, y: number, z: number)
		return base * CFrame.new(x, y, z)
	end

	part(garden, "Lawn", Vector3.new(170, 1, 160), at(-25, -0.7, -15), W.Grass, Enum.Material.Grass)
	part(garden, "Deck", Vector3.new(14, 0.5, 22), at(-47.5, -0.15, 25), W.Deck, Enum.Material.WoodPlanks)
	for i = -5, 5 do
		part(garden, "DeckRail", Vector3.new(0.25, 2.2, 0.25), at(-54.2, 1.1, 25 + i * 2), W.Trim, Enum.Material.Wood)
	end
	part(garden, "TopRail", Vector3.new(0.45, 0.25, 22), at(-54.2, 2.3, 25), W.Trim, Enum.Material.Wood)

	for i = 0, 22 do
		part(garden, "FenceBack", Vector3.new(4.9, 6.5, 0.35), at(-68 + i * 5, 3.1, -56), W.Fence, Enum.Material.WoodPlanks)
	end
	for i = 0, 18 do
		part(garden, "FenceLeft", Vector3.new(0.35, 6.5, 4.9), at(-68, 3.1, -54 + i * 5), W.Fence, Enum.Material.WoodPlanks)
	end

	for i = 0, 7 do
		local fx = -24 + i * 3.4
		ellipsoid(garden, "Hedge", Vector3.new(3.8, 3.2, 3.4), at(fx, 1.2, -39), (i % 2 == 0) and W.FoliageA or W.FoliageB, Enum.Material.Grass)
		if i % 2 == 0 then
			ball(garden, "Bloom", 0.55, at(fx + 0.4, 2.4, -37.8), i % 4 == 0 and rgb(246, 152, 166) or rgb(252, 214, 96)).CanQuery = false
		end
	end
	for i = 0, 5 do
		local pz = 6 + i * 3.6
		part(garden, "SteppingStone", Vector3.new(2.2, 0.16, 1.5), at(-48 + (i % 2) * 0.8, 0.02, pz) * CFrame.Angles(0, (i % 3) * 0.12, 0), W.TileLight, Enum.Material.Cobblestone)
	end

	stylizedTree(garden, at(-22, -0.2, -48), 1.35)
	stylizedTree(garden, at(-2, -0.2, -50), 1.1)
	stylizedTree(garden, at(-56, -0.2, -26), 1.45)
	stylizedTree(garden, at(-58, -0.2, 6), 1.2)
	stylizedTree(garden, at(-54, -0.2, 42), 1.3)
end

local function room(root: Instance, base: CFrame)
	local r = Instance.new("Folder")
	r.Name = "Room"
	r.Parent = root
	local function at(x: number, y: number, z: number)
		return base * CFrame.new(x, y, z)
	end
	local function box(name: string, size: Vector3, x: number, y: number, z: number, color: Color3, material: Enum.Material?)
		return part(r, name, size, at(x, y, z), color, material)
	end

	local W_HALF, BACK, FRONTZ, H = 40, -30, 38, 22
	local depth, mid = FRONTZ - BACK, (FRONTZ + BACK) / 2

	box("Subfloor", Vector3.new(W_HALF * 2, 1, depth), 0, -0.55, mid, W.Walnut, Enum.Material.Wood)
	local shades = { W.OakLight, W.OakMid, W.OakDark, W.OakMid }
	for i = 0, 19 do
		local x = -38 + i * 4
		local split = BACK + 8 + (i * 17) % 50
		box("Plank", Vector3.new(3.92, 0.1, split - BACK), x, -0.05, (BACK + split) / 2, shades[i % 4 + 1], Enum.Material.WoodPlanks)
		box("Plank", Vector3.new(3.92, 0.1, FRONTZ - split - 0.1), x, -0.05, (split + FRONTZ) / 2 + 0.05, shades[(i + 2) % 4 + 1], Enum.Material.WoodPlanks)
	end
	for i = 0, 7 do
		for j = 0, 2 do
			box("Tile", Vector3.new(3.92, 0.12, 3.92), 10 + i * 4, -0.03, BACK + 2.1 + j * 4, (i + j) % 2 == 0 and W.TileLight or W.TileSage, Enum.Material.Marble)
		end
	end

	box("BackWallL", Vector3.new(20.2, H, 1), -29.9, H / 2, BACK - 0.5, W.Wall)
	box("BackWallR", Vector3.new(44.2, H, 1), 17.9, H / 2, BACK - 0.5, W.Wall)
	box("BackWallBot", Vector3.new(15.6, 7.7, 1), -12, 3.85, BACK - 0.5, W.Wall)
	box("BackWallTop", Vector3.new(15.6, 4.7, 1), -12, 19.65, BACK - 0.5, W.Wall)

	box("FrontWall", Vector3.new(W_HALF * 2, H, 1), 0, H / 2, FRONTZ + 0.5, W.Wall)
	box("RightWall", Vector3.new(1, H, depth), W_HALF + 0.5, H / 2, mid, W.Wall)

	box("LeftWallBack", Vector3.new(1, H, 51.2), -W_HALF - 0.5, H / 2, -4.4, W.Wall)
	box("LeftWallFront", Vector3.new(1, H, 7.2), -W_HALF - 0.5, H / 2, 34.4, W.Wall)
	box("LeftWallHeader", Vector3.new(1, 10, 9.6), -W_HALF - 0.5, 17, 26, W.Wall)

	local function trim(name: string, height: number, y: number, thick: number, color: Color3)
		box(name, Vector3.new(W_HALF * 2, height, thick), 0, y, BACK + thick / 2, color)
		box(name, Vector3.new(W_HALF * 2, height, thick), 0, y, FRONTZ - thick / 2, color)
		box(name, Vector3.new(thick, height, depth), W_HALF - thick / 2, y, mid, color)
		if y >= 12.2 then
			box(name, Vector3.new(thick, height, depth), -W_HALF + thick / 2, y, mid, color)
		else
			box(name, Vector3.new(thick, height, 51.2), -W_HALF + thick / 2, y, -4.4, color)
			box(name, Vector3.new(thick, height, 7.2), -W_HALF + thick / 2, y, 34.4, color)
		end
	end
	trim("Wainscot", 4.2, 2.1, 0.2, W.Wainscot)
	trim("Rail", 0.32, 4.35, 0.42, W.Trim)
	trim("Skirting", 0.68, 0.34, 0.38, W.Trim)
	trim("Crown", 0.68, H - 0.34, 0.65, W.Trim)

	box("Ceiling", Vector3.new(W_HALF * 2 + 2, 1, depth + 2), 0, H + 0.5, mid, W.Ceiling)
	for i = -3, 3 do
		box("RoofBeam", Vector3.new(1.3, 0.9, depth), i * 12, H - 0.45, mid, W.WalnutLight, Enum.Material.Wood)
	end
	for _, x in { -18, 6, 30 } do
		for _, z in { -16, 6, 26 } do
			post(r, "LightRim", 0.25, 3.8, at(x, H - 0.12, z), W.Walnut, Enum.Material.Wood)
			local glow = post(r, "CeilingLight", 0.35, 3.0, at(x, H - 0.26, z), rgb(255, 244, 218), Enum.Material.Neon)
			glow.CastShadow = false
			local light = Instance.new("PointLight")
			light.Color = rgb(255, 232, 198)
			light.Range = 42
			light.Brightness = 1.05
			light.Parent = glow
		end
	end

	local function rug(x: number, z: number, width: number, length: number, edge: Color3, middle: Color3)
		soft(r, "RugEdge", Vector3.new(width, 0.14, length), at(x, 0.05, z), 0.06, edge, Enum.Material.Fabric)
		soft(r, "RugBand", Vector3.new(width - 2, 0.16, length - 2), at(x, 0.06, z), 0.06, W.Wainscot, Enum.Material.Fabric)
		soft(r, "RugMiddle", Vector3.new(width - 3.6, 0.18, length - 3.6), at(x, 0.07, z), 0.06, middle, Enum.Material.Fabric)
	end
	rug(-12, -1, 20, 15, rgb(196, 88, 84), rgb(224, 146, 118))
	rug(18, 4, 16, 14, rgb(76, 108, 144), rgb(138, 174, 204))
	rug(0, 26, 14, 9, rgb(116, 152, 98), rgb(172, 196, 142))

	local winGlass = box("WindowGlass", Vector3.new(15.2, 9.2, 0.08), -12, 12.5, BACK - 0.1, W.Glass, Enum.Material.Glass)
	winGlass.Transparency = 0.82
	winGlass.Reflectance = 0.14
	winGlass.CastShadow = false
	box("FrameTop", Vector3.new(16.4, 0.7, 1.2), -12, 17.3, BACK - 0.2, W.Trim)
	box("Sill", Vector3.new(17.2, 0.65, 1.7), -12, 7.65, BACK + 0.15, W.Trim)
	for _, x in { -19.8, -12, -4.2 } do
		box("Upright", Vector3.new(0.55, 9.6, 1.0), x, 12.5, BACK - 0.15, W.Trim)
	end
	box("Crossbar", Vector3.new(15.6, 0.36, 0.8), -12, 13, BACK - 0.15, W.Trim)
	box("CurtainPole", Vector3.new(23, 0.28, 0.28), -12, 18.2, BACK + 0.9, W.Walnut, Enum.Material.Wood)
	for _, sx in { -1, 1 } do
		for k = 0, 3 do
			post(r, "Curtain", 11.8, 1.25, at(-12 + sx * (8.4 + k * 0.85), 12.3, BACK + 0.85 + (k % 2) * 0.22), k % 2 == 0 and W.Curtain or W.CurtainFold, Enum.Material.Fabric)
		end
	end

	local sunPool1 = part(r, "WindowBounce", Vector3.new(1, 1, 1), at(-12, 12.5, BACK + 1.5), W.Trim)
	sunPool1.Transparency = 1
	sunPool1.CanCollide = false
	sunPool1.CanQuery = false
	local s1 = Instance.new("SpotLight")
	s1.Color = rgb(255, 240, 206)
	s1.Face = Enum.NormalId.Back
	s1.Angle = 95
	s1.Range = 46
	s1.Brightness = 1.4
	s1.Parent = sunPool1

	soft(r, "DoorFrame", Vector3.new(8.4, 14.4, 0.5), at(18, 7.2, FRONTZ - 0.25), 0.15, W.Trim)
	soft(r, "FrontDoor", Vector3.new(7, 13.4, 0.5), at(18, 6.7, FRONTZ - 0.45), 0.15, W.FrontDoor, Enum.Material.Wood)
	for _, y in { 9.6, 4 } do
		soft(r, "DoorPanel", Vector3.new(5, 4.2, 0.2), at(18, y, FRONTZ - 0.7), 0.08, W.FrontDoorInset, Enum.Material.Wood)
	end
	ball(r, "DoorKnob", 0.55, at(15.4, 6.6, FRONTZ - 0.95), W.Brass, Enum.Material.Metal)

	local function picture(cf: CFrame, width: number, height: number, bg: Color3, accentA: Color3, accentB: Color3)
		part(r, "PictureFrame", Vector3.new(width, height, 0.28), cf, W.Walnut, Enum.Material.Wood)
		part(r, "Mat", Vector3.new(width - 0.5, height - 0.5, 0.32), cf, W.Trim)
		part(r, "Art", Vector3.new(width - 1.3, height - 1.3, 0.36), cf, bg)
		part(r, "ArtShapeA", Vector3.new((width - 1.6) * 0.55, (height - 1.6) * 0.45, 0.38), cf * CFrame.new(-width * 0.1, -height * 0.1, 0), accentA)
		ball(r, "ArtSun", math.min(width, height) * 0.22, cf * CFrame.new(width * 0.12, height * 0.14, 0.06), accentB)
	end
	picture(at(1, 12, BACK + 0.2), 5.4, 6.4, rgb(244, 232, 220), rgb(216, 126, 114), rgb(238, 192, 102))
	picture(at(8.5, 13.5, BACK + 0.2), 4.4, 4.4, rgb(224, 234, 236), rgb(96, 146, 174), rgb(224, 152, 92))
	for i, z in { -14, 2, 18 } do
		picture(at(-W_HALF + 0.2, 13, z) * CFrame.Angles(0, math.pi / 2, 0), 6, 5, rgb(242, 236, 224), i == 2 and rgb(222, 168, 92) or rgb(118, 162, 146), rgb(206, 110, 96))
		picture(at(W_HALF - 0.2, 13, z) * CFrame.Angles(0, -math.pi / 2, 0), 5, 6, rgb(236, 230, 224), i == 2 and rgb(146, 132, 176) or rgb(124, 168, 128), rgb(232, 184, 98))
	end

	for _, x in { 19, 25, 37 } do
		soft(r, "WallCupboard", Vector3.new(5.6, 4.4, 2), at(x, 10.5, BACK + 1), 0.12, W.CabinetNavy)
		part(r, "CupboardDoorL", Vector3.new(2.55, 3.9, 0.08), at(x - 1.35, 10.5, BACK + 2.02), W.CabinetDoor)
		part(r, "CupboardDoorR", Vector3.new(2.55, 3.9, 0.08), at(x + 1.35, 10.5, BACK + 2.02), W.CabinetDoor)
		for _, sx in { -0.35, 0.35 } do
			ball(r, "CupboardKnob", 0.26, at(x + sx, 9.3, BACK + 2.12), W.Brass, Enum.Material.Metal)
		end
	end

	local books = { rgb(196, 92, 86), rgb(82, 134, 174), rgb(228, 180, 76), rgb(114, 164, 122), rgb(156, 122, 176) }
	local function shelf(cf: CFrame)
		local function add(name: string, size: Vector3, x: number, y: number, z: number, color: Color3, material: Enum.Material?)
			part(r, name, size, cf * CFrame.new(x, y, z), color, material)
		end
		for _, x in { -3, 3 } do
			add("ShelfSide", Vector3.new(0.4, 9, 2), x, 4.5, 0, W.Walnut, Enum.Material.Wood)
		end
		for level = 0, 3 do
			local y = 0.3 + level * 2.9
			add("Shelf", Vector3.new(6.4, 0.35, 2), 0, y, 0, W.WalnutLight, Enum.Material.Wood)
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
	shelf(at(-W_HALF + 1.2, 0, -18) * CFrame.Angles(0, math.pi / 2, 0))
	shelf(at(-16, 0, FRONTZ - 1.2) * CFrame.Angles(0, math.pi, 0))
	shelf(at(-24, 0, FRONTZ - 1.2) * CFrame.Angles(0, math.pi, 0))

	local function plant(x: number, z: number, s: number)
		post(r, "Pot", 1.8 * s, 1.8 * s, at(x, 0.9 * s, z), rgb(212, 126, 94))
		post(r, "PotRim", 0.3 * s, 2.05 * s, at(x, 1.8 * s, z), rgb(228, 146, 112))
		post(r, "Soil", 0.1 * s, 1.65 * s, at(x, 1.88 * s, z), rgb(72, 52, 38), Enum.Material.Ground)
		post(r, "Stem", 1.8 * s, 0.22 * s, at(x, 2.7 * s, z), rgb(84, 122, 62))
		for i = 1, 6 do
			local ang = i * (math.pi / 3)
			local leafCf = at(x + math.cos(ang) * 0.9 * s, (3.6 + (i % 2) * 0.6) * s, z + math.sin(ang) * 0.9 * s)
				* CFrame.Angles(0, -ang, 0.45)
			ellipsoid(r, "Leaf", Vector3.new(1.8, 0.22, 1.1) * s, leafCf, (i % 2 == 0) and W.FoliageB or W.FoliageA, Enum.Material.Grass)
		end
		ellipsoid(r, "TopLeaf", Vector3.new(1.3, 1.6, 1.3) * s, at(x, 4.4 * s, z), W.FoliageB, Enum.Material.Grass)
	end
	plant(-36, -26, 1.6)
	plant(7, -27, 1)
	plant(36, 34, 1.5)
	plant(-36, 34, 1.3)
	plant(10, 35, 1.1)

	post(r, "LampBase", 0.24, 2.1, at(-24, 0.12, -20), W.Brass, Enum.Material.Metal)
	post(r, "LampPole", 7.4, 0.24, at(-24, 3.9, -20), W.Brass, Enum.Material.Metal)
	local shade = post(r, "LampShade", 1.9, 2.8, at(-24, 8.2, -20), W.Wainscot, Enum.Material.Fabric)
	post(r, "LampTrim", 0.2, 2.9, at(-24, 7.35, -20), W.Brass, Enum.Material.Metal)
	local lamp = Instance.new("PointLight")
	lamp.Color = rgb(255, 208, 144)
	lamp.Range = 20
	lamp.Brightness = 0.9
	lamp.Parent = shade

	local face = CFrame.Angles(math.pi / 2, 0, 0)
	post(r, "ClockRim", 0.3, 3.4, at(30, 16, BACK + 0.2) * face, W.Walnut, Enum.Material.Wood)
	post(r, "ClockFace", 0.34, 2.8, at(30, 16, BACK + 0.2) * face, W.Trim)
	box("HourHand", Vector3.new(0.16, 0.9, 0.1), 30, 16.4, BACK + 0.45, W.Charcoal)
	box("MinuteHand", Vector3.new(1.1, 0.14, 0.1), 30.5, 16, BACK + 0.45, W.Charcoal)
end

local function mumNpc(root: Instance, at: CFrame)
	local mum = Instance.new("Model")
	mum.Name = "Mum"
	mum.Parent = root
	local skin, hair = rgb(246, 202, 168), rgb(104, 58, 38)
	local jeans, top = rgb(78, 102, 148), rgb(216, 104, 128)
	local function o(x: number, y: number, z: number)
		return at * CFrame.new(x, y, z)
	end
	for _, sx in { -1, 1 } do
		soft(mum, "Shoe", Vector3.new(0.85, 0.45, 1.2), o(sx * 0.48, 0.23, -0.15), 0.2, rgb(86, 66, 76))
		post(mum, "Leg", 1.8, 0.75, o(sx * 0.45, 1.3, 0), jeans, Enum.Material.Fabric)
		post(mum, "Sleeve", 0.9, 0.72, o(sx * 1.35, 3.55, 0) * CFrame.Angles(0, 0, sx * 0.22), top, Enum.Material.Fabric)
		post(mum, "Arm", 1.4, 0.55, o(sx * 1.56, 2.55, 0) * CFrame.Angles(0, 0, sx * 0.12), skin)
		ball(mum, "Hand", 0.65, o(sx * 1.65, 1.8, 0), skin)
	end
	soft(mum, "Hips", Vector3.new(1.9, 0.8, 1.15), o(0, 2.3, 0), 0.35, jeans, Enum.Material.Fabric)
	soft(mum, "Torso", Vector3.new(2.05, 1.9, 1.2), o(0, 3.3, 0), 0.5, top, Enum.Material.Fabric)
	soft(mum, "Apron", Vector3.new(1.45, 2, 0.14), o(0, 2.75, -0.62), 0.06, W.Wainscot, Enum.Material.Fabric)
	part(mum, "Pocket", Vector3.new(0.8, 0.45, 0.06), o(0, 2.35, -0.71), top, Enum.Material.Fabric)
	post(mum, "Neck", 0.4, 0.55, o(0, 4.35, 0), skin)

	local head = ball(mum, "Head", 1.9, o(0, 5.25, 0), skin)
	ball(mum, "HairTop", 1.95, o(0, 5.55, 0.22), hair)
	ball(mum, "Bun", 1.05, o(0, 6.6, 0.4), hair)
	ball(mum, "HairBack", 1.5, o(0, 4.95, 0.55), hair)
	for _, sx in { -1, 1 } do
		ball(mum, "HairSide", 0.8, o(sx * 0.82, 5.35, 0.1), hair)
		ball(mum, "Sclera", 0.3, o(sx * 0.34, 5.3, -0.84), W.Trim).CanQuery = false
		ball(mum, "Eye", 0.2, o(sx * 0.34, 5.3, -0.92), rgb(44, 34, 32)).CanQuery = false
		ball(mum, "EyeShine", 0.07, o(sx * 0.38, 5.36, -0.99), W.Trim).CanQuery = false
		part(mum, "Brow", Vector3.new(0.28, 0.06, 0.06), o(sx * 0.34, 5.54, -0.88) * CFrame.Angles(0, 0, -sx * 0.12), hair).CanQuery = false
		ball(mum, "Cheek", 0.24, o(sx * 0.55, 4.98, -0.8), rgb(246, 152, 152))
	end
	part(mum, "Smile", Vector3.new(0.46, 0.08, 0.08), o(0, 4.82, -0.88), rgb(186, 78, 88))
	mum.PrimaryPart = head

	local gui = Instance.new("BillboardGui")
	gui.Name = "Bubble"
	gui.Size = UDim2.fromScale(9.2, 2.3)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 3.1, 0)
	gui.MaxDistance = 70
	gui.Parent = head
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = W.Trim
	label.TextColor3 = rgb(40, 38, 52)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextWrapped = true
	label.Parent = gui
	Instance.new("UICorner", label).CornerRadius = UDim.new(0.25, 0)
	local stroke = Instance.new("UIStroke")
	stroke.Color = rgb(214, 204, 188)
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = label
	local pad = Instance.new("UIPadding", label)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0.05, 0), UDim.new(0.05, 0)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.12, 0), UDim.new(0.12, 0)
end

function WorldBuilder.build()
	local root = Instance.new("Folder")
	root.Name = "FurnitureGame"
	local base = CFrame.new(ORIGIN)
	exteriorGarden(root, base)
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
	sofa(couch, 3, W.CouchMain, W.CouchDark, W.CouchPipe, rgb(224, 174, 82))
	couch.clutter("Seat", "Sock", Vector3.new(-3, 3.08, 0.6))
	couch.clutter("Seat", "Plate", Vector3.new(0.4, 3.02, 1.2))
	couch.clutter("Seat", "Cup", Vector3.new(3.3, 3.35, 0.3))
	couch.clutter("RightArmTop", "Cup", Vector3.new(5.8, 4.25, 0.4))

	local armchair = piece(furniture, "Armchair", "Armchair", 3, 60, turned(-28, -5, 55), cam(Vector3.new(0, 2.6, 0.5), 4.2, 3.8, 4))
	sofa(armchair, 1, W.ArmchairMain, W.ArmchairDark, W.ArmchairPipe, W.Wainscot)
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

	for i, spot in { { 30, -2, rgb(206, 114, 132) }, { 30, 11, rgb(126, 174, 128) } } do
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

	local function addBucket(x: number, z: number)
		local bucket = Instance.new("Model")
		bucket.Name = "Bucket"
		bucket.Parent = root
		local spot = base * CFrame.new(x, 0, z)
		local pail = post(bucket, "Pail", 2, 2.5, spot * CFrame.new(0, 1, 0), rgb(214, 78, 76))
		post(bucket, "Band", 0.2, 2.6, spot * CFrame.new(0, 0.5, 0), rgb(176, 56, 56))
		post(bucket, "Rim", 0.22, 2.8, spot * CFrame.new(0, 2.02, 0), W.Trim)
		local water = post(bucket, "Water", 0.1, 2.4, spot * CFrame.new(0, 2.1, 0), rgb(118, 208, 248), Enum.Material.Glass)
		water.Transparency = 0.25
		water.Reflectance = 0.3
		for i, b in { { 0.3, 0.2 }, { -0.4, 0.3 }, { 0, -0.4 }, { 0.6, -0.3 }, { -0.6, -0.2 }, { 0.2, 0.55 } } do
			local bub = ball(bucket, "Bubble", 0.34 + (i % 3) * 0.11, spot * CFrame.new(b[1], 2.22, b[2]), W.Trim)
			bub:SetAttribute("BaseY", ORIGIN.Y + 2.22)
			bub:SetAttribute("Phase", i * 1.1)
		end
		for _, sx in { -1, 1 } do
			post(bucket, "Handle", 1.3, 0.12, spot * CFrame.new(sx * 1.2, 2.6, 0) * CFrame.Angles(0, 0, sx * 0.35), W.Chrome, Enum.Material.Metal)
		end
		part(bucket, "Grip", Vector3.new(2, 0.2, 0.2), spot * CFrame.new(0, 3.2, 0), W.Chrome, Enum.Material.Metal)
		bucket.PrimaryPart = pail
		prompt(pail, "RinsePrompt", "Rinse sponge", "Bucket", 1.2)
	end
	addBucket(-2, 4)
	addBucket(24, -14)

	for _, d in root:GetDescendants() do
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
	local main = part(folder, "Crumbs", Vector3.new(0.45, 0.2, 0.4), cf, rgb(206, 152, 82))
	for i = 1, 6 do
		local bit = part(
			main,
			"Bit",
			Vector3.new(0.16, 0.12, 0.16),
			cf * CFrame.new(math.cos(i * 2.1) * 0.55, -0.03, math.sin(i * 2.1) * 0.45) * CFrame.Angles(0.2 * i, i, 0),
			rgb(186, 130, 64)
		)
		bit.CanCollide = false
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
			p = part(folder, "Sock", Vector3.new(1.25, 0.28, 0.54), cf * CFrame.Angles(0, 0.6, 0), W.Trim, Enum.Material.Fabric)
			local cuff = part(p, "Cuff", Vector3.new(0.24, 0.3, 0.56), p.CFrame * CFrame.new(-0.5, 0, 0), rgb(92, 138, 168), Enum.Material.Fabric)
			cuff.CanCollide = false
			local toe = part(p, "Toe", Vector3.new(0.5, 0.28, 0.85), p.CFrame * CFrame.new(0.62, 0, 0.18), rgb(216, 94, 96), Enum.Material.Fabric)
			toe.CanCollide = false
		elseif kind == "Plate" then
			p = post(folder, "Plate", 0.14, 1.6, cf, W.Trim)
			local rim = post(p, "Ring", 0.16, 1.15, cf, rgb(120, 164, 198))
			rim.CanCollide = false
			local middle = post(p, "Middle", 0.18, 0.9, cf, W.Trim)
			middle.CanCollide = false
		elseif kind == "Cup" then
			p = post(folder, "Cup", 0.88, 0.76, cf, rgb(224, 108, 104))
			local saucer = post(p, "Saucer", 0.08, 1.15, cf * CFrame.new(0, -0.4, 0), W.Trim)
			saucer.CanCollide = false
			local handle = part(p, "Handle", Vector3.new(0.14, 0.45, 0.28), cf * CFrame.new(0.45, 0.02, 0), rgb(224, 108, 104))
			handle.CanCollide = false
			local drink = post(p, "Drink", 0.06, 0.62, cf * CFrame.new(0, 0.44, 0), rgb(112, 68, 36))
			drink.CanCollide = false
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
'@)

[IO.File]::WriteAllText((Join-Path $PWD "src\client\DirtRenderer.luau"), @'
-- Paints organic layered dirt on each panel with feathered edges, coffee-ring stain rims,
-- and a sweeping holographic scan wave. Falls back to frames if EditableImage is off.
local AssetService = game:GetService("AssetService")

local Renderer = {}
Renderer.__index = Renderer

local PX = 4

local DUST = { 174, 156, 134 }
local STAIN = { 118, 76, 44 }
local GUNK = { 72, 78, 42 }

local function mix(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function smoothstep(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function shade(depth: number, grain: number): (number, number, number, number)
	if depth <= 0.02 then
		return 0, 0, 0, 0
	end
	local organic = math.max(0, depth + grain * 0.12 * math.min(1, depth * 2))
	if organic <= 0.02 then
		return 0, 0, 0, 0
	end

	local r, g, b, alpha
	if organic <= 1 then
		r, g, b = DUST[1], DUST[2], DUST[3]
		alpha = 0.66 * smoothstep(0.02, 0.9, organic)
	elseif organic <= 2 then
		local t = organic - 1
		r, g, b = mix(DUST[1], STAIN[1], t), mix(DUST[2], STAIN[2], t), mix(DUST[3], STAIN[3], t)
		local ring = math.sin(t * math.pi) * 0.16
		r, g, b = r * (1 - ring), g * (1 - ring), b * (1 - ring)
		alpha = mix(0.66, 0.88, t)
	else
		local t = math.min(1, organic - 2)
		r, g, b = mix(STAIN[1], GUNK[1], t), mix(STAIN[2], GUNK[2], t), mix(STAIN[3], GUNK[3], t)
		alpha = mix(0.88, 0.96, t)
	end

	local k = 1 + grain * 0.16
	return math.clamp(r * k, 0, 255), math.clamp(g * k, 0, 255), math.clamp(b * k, 0, 255), math.clamp(alpha + grain * 0.1 * alpha, 0, 1)
end

function Renderer.new(panel: BasePart, grid: any, parent: Instance)
	local self = setmetatable({ grid = grid, panel = panel, scanUntil = 0, dirty = true }, Renderer)

	local gui = Instance.new("SurfaceGui")
	gui.Name = "Dirt_" .. panel.Name
	gui.Adornee = panel
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(grid.cols * PX, grid.rows * PX)
	gui.LightInfluence = 1
	gui.ResetOnSpawn = false
	gui.Parent = parent
	self.gui = gui

	local w, h = grid.cols * PX, grid.rows * PX
	local ok, image = pcall(function()
		return AssetService:CreateEditableImage({ Size = Vector2.new(w, h) })
	end)
	if ok and image then
		local ok2 = pcall(function()
			local label = Instance.new("ImageLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.ImageContent = Content.fromObject(image)
			label.Parent = gui
		end)
		if ok2 then
			self.image = image
			self.pixels = buffer.create(w * h * 4)
			local grain = table.create(w * h, 0)
			local seed = #panel.Name * 0.73
			for y = 0, h - 1 do
				for x = 0, w - 1 do
					local broad = math.noise(x / 11, y / 11, seed) * 1.15
					local fine = math.noise(x / 3.7, y / 3.7, seed + 5) * 0.55
					local speck = math.random() < 0.045 and -1.4 or 0
					grain[y * w + x + 1] = broad + fine + (math.random() - 0.5) * 0.45 + speck
				end
			end
			self.grain = grain
		end
	end

	if not self.image then
		local frames = table.create(grid.cols * grid.rows)
		for row = 1, grid.rows do
			for col = 1, grid.cols do
				local f = Instance.new("Frame")
				f.BorderSizePixel = 0
				f.Position = UDim2.fromOffset((col - 1) * PX, (row - 1) * PX)
				f.Size = UDim2.fromOffset(PX, PX)
				f.Parent = gui
				frames[(row - 1) * grid.cols + col] = f
			end
		end
		self.frames = frames
		self.changed = {}
		self.all = true
	end
	return self
end

function Renderer:touch(index: number?)
	self.dirty = true
	if self.frames then
		if index then
			self.changed[index] = true
		else
			self.all = true
		end
	end
end

function Renderer:scan(seconds: number)
	self.scanUntil = os.clock() + seconds
	self:touch(nil)
end

function Renderer:render()
	local now = os.clock()
	local scanning = now < self.scanUntil
	if scanning ~= self.wasScanning then
		self.wasScanning = scanning
		self.gui.LightInfluence = scanning and 0.25 or 1
		self:touch(nil)
	end
	if not self.dirty and not scanning then
		return
	end
	self.dirty = false
	local grid = self.grid
	local cols, rows, v = grid.cols, grid.rows, grid.v
	local pulse = 0.65 + 0.35 * math.sin(now * 9)

	if self.frames then
		local function paint(i: number)
			local r, g, b, a = shade(v[i], math.noise(i * 0.37, 0.5) * 1.2)
			if scanning and v[i] > 0 then
				r, g, b, a = 90, 235, 255, pulse
			end
			local f = self.frames[i]
			f.BackgroundColor3 = Color3.fromRGB(r, g, b)
			f.BackgroundTransparency = 1 - a
		end
		if self.all or scanning then
			for i = 1, cols * rows do
				paint(i)
			end
		else
			for i in self.changed do
				paint(i)
			end
		end
		self.all = false
		table.clear(self.changed)
		return
	end

	local w, h = cols * PX, rows * PX
	local pixels, grain = self.pixels, self.grain
	local wavePos = ((now * 1.1) % 1.4) - 0.2

	for y = 0, h - 1 do
		local gy = math.clamp((y + 0.5) / PX - 0.5, 0, rows - 1)
		local y0 = math.floor(gy)
		local y1 = math.min(rows - 1, y0 + 1)
		local ty = gy - y0
		local sweep = 0
		if scanning then
			local ny = y / math.max(1, h - 1)
			sweep = math.max(0, 1 - math.abs(ny - wavePos) * 5.5)
		end
		for x = 0, w - 1 do
			local gx = math.clamp((x + 0.5) / PX - 0.5, 0, cols - 1)
			local x0 = math.floor(gx)
			local x1 = math.min(cols - 1, x0 + 1)
			local tx = gx - x0
			local top = mix(v[y0 * cols + x0 + 1], v[y0 * cols + x1 + 1], tx)
			local bottom = mix(v[y1 * cols + x0 + 1], v[y1 * cols + x1 + 1], tx)
			local depth = mix(top, bottom, ty)
			local r, g, b, a = shade(depth, grain[y * w + x + 1])

			if scanning and depth > 0.04 then
				local glow = math.max(0.45 * pulse, sweep)
				r = mix(90, 255, sweep)
				g = mix(228, 244, sweep)
				b = mix(255, 130, sweep)
				a = math.clamp(glow, 0.35, 0.96)
			end

			local o = (y * w + x) * 4
			buffer.writeu8(pixels, o, math.clamp(math.floor(r + 0.5), 0, 255))
			buffer.writeu8(pixels, o + 1, math.clamp(math.floor(g + 0.5), 0, 255))
			buffer.writeu8(pixels, o + 2, math.clamp(math.floor(b + 0.5), 0, 255))
			buffer.writeu8(pixels, o + 3, math.clamp(math.floor(a * 255 + 0.5), 0, 255))
		end
	end
	self.image:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), pixels)
end

return Renderer
'@)

[IO.File]::WriteAllText((Join-Path $PWD "src\client\Hud.luau"), @'
-- Cozy-modern studio HUD with soft cards, level pips, collapsible checklist and context dock.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local Theme = require(ReplicatedStorage:WaitForChild("FurnitureShared"):WaitForChild("Theme"))
local C = Theme.UI

local Hud = {}

local function make(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, val in props do
		(o :: any)[k] = val
	end
	o.Parent = parent
	return o
end

local function corner(parent: Instance, radius: number)
	make("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

local function stroke(parent: Instance, color: Color3, thickness: number, transparency: number?)
	make("UIStroke", {
		Color = color,
		Thickness = thickness,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

local function shadow(parent: Instance, radius: number, offset: number?)
	local s = make("Frame", {
		Name = "DropShadow",
		BackgroundColor3 = C.Shadow,
		BackgroundTransparency = 0.72,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.fromOffset(0, offset or 4),
		ZIndex = math.max(0, (parent :: GuiObject).ZIndex - 1),
	}, parent)
	corner(s, radius)
end

local function card(parent: Instance, props: { [string]: any }, bg: Color3?, border: Color3?, radius: number?): Frame
	local r = radius or 14
	local f = make("Frame", {
		BackgroundColor3 = bg or C.Surface,
		BorderSizePixel = 0,
		ZIndex = props.ZIndex or 2,
	}, nil)
	for k, val in props do
		(f :: any)[k] = val
	end
	corner(f, r)
	stroke(f, border or C.Border, 1.5)
	shadow(f, r, 4)
	f.Parent = parent
	return f
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local l = make("TextLabel", {
		BackgroundTransparency = 1,
		Font = props.Font or Enum.Font.GothamBold,
		TextColor3 = props.TextColor3 or C.Ink,
		TextSize = props.TextSize or 16,
		TextScaled = false,
		Size = UDim2.fromScale(1, 1),
		ZIndex = (parent :: GuiObject).ZIndex + 1,
	}, nil)
	for k, val in props do
		(l :: any)[k] = val
	end
	l.Parent = parent
	return l
end

local function pillButton(parent: Instance, props: { [string]: any }, color: Color3, border: Color3, title: string): (TextButton, TextLabel)
	local r = props.Radius or 12
	props.Radius = nil
	local b = make("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = props.ZIndex or 4,
	}, nil)
	for k, val in props do
		(b :: any)[k] = val
	end
	corner(b, r)
	stroke(b, border, 2)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(232, 232, 238)),
	}, b)

	local scale = make("UIScale", {}, b)
	b.MouseEnter:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { Scale = 1.03 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.14, Enum.EasingStyle.Quad), { Scale = 1 }):Play()
	end)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.06), { Scale = 0.94 }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end)

	local t = label(b, {
		Text = title,
		Font = Enum.Font.FredokaOne,
		TextColor3 = C.White,
		TextSize = props.TextSize or 18,
		Size = UDim2.new(1, -16, 1, -8),
		Position = UDim2.fromOffset(8, 4),
	})
	make("UIStroke", { Color = border, Thickness = 1.5, Transparency = 0.2 }, t)
	b.Parent = parent
	return b, t
end

function Hud.new(playerGui: Instance, config: any, pieceList: { { name: string, title: string } }, onUpgrade: (string) -> ())
	local hud = {}
	local screen = make("ScreenGui", {
		Name = "Hud",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, playerGui)

	local scale = make("UIScale", {}, nil)
	local root = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, screen)
	scale.Parent = root
	local function rescale()
		local view = workspace.CurrentCamera.ViewportSize
		local s = math.clamp(math.min(view.X / 1180, view.Y / 660), 0.55, 1.35)
		scale.Scale = s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	rescale()

	local coinCard = card(root, { Position = UDim2.fromOffset(18, 16), Size = UDim2.fromOffset(168, 48) }, C.Slate, C.BorderDark, 24)
	local coinBadge = make("Frame", {
		Position = UDim2.fromOffset(6, 6),
		Size = UDim2.fromOffset(36, 36),
		BackgroundColor3 = C.Gold,
		ZIndex = 3,
	}, coinCard)
	corner(coinBadge, 18)
	stroke(coinBadge, C.GoldDark, 2)
	label(coinBadge, { Text = "$", Font = Enum.Font.FredokaOne, TextColor3 = C.Ink, TextSize = 20 })
	local coinText = label(coinCard, {
		Text = "0",
		Font = Enum.Font.FredokaOne,
		TextColor3 = C.White,
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, -56, 1, 0),
		Position = UDim2.fromOffset(50, 0),
	})

	local upgradeToggle = pillButton(root, {
		Position = UDim2.fromOffset(18, 74),
		Size = UDim2.fromOffset(168, 40),
		TextSize = 15,
		Radius = 12,
	}, C.Sky, C.SkyDark, "UPGRADES")

	local panel = card(root, {
		Position = UDim2.fromOffset(18, 124),
		Size = UDim2.fromOffset(268, 268),
		Visible = false,
		ZIndex = 6,
	}, C.Surface, C.Border, 16)
	label(panel, {
		Text = "SPONGE UPGRADES",
		Font = Enum.Font.FredokaOne,
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, -24, 0, 26),
		Position = UDim2.fromOffset(14, 10),
	})

	local rows = {}
	for i, key in config.UpgradeOrder do
		local upg = config.Upgrades[key]
		local row = make("Frame", {
			BackgroundColor3 = C.SurfaceMuted,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(12, 42 + (i - 1) * 74),
			Size = UDim2.new(1, -24, 0, 64),
			ZIndex = 7,
		}, panel)
		corner(row, 12)

		label(row, {
			Text = upg.label,
			TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.new(0.56, 0, 0, 22),
			Position = UDim2.fromOffset(10, 8),
		})

		local pips = {}
		local maxLv = #upg.values
		for lv = 1, maxLv do
			local pip = make("Frame", {
				BackgroundColor3 = C.Border,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(10 + (lv - 1) * 18, 36),
				Size = UDim2.fromOffset(14, 8),
				ZIndex = 8,
			}, row)
			corner(pip, 4)
			pips[lv] = pip
		end

		local buyBtn, buyLbl = pillButton(row, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.fromOffset(92, 42),
			TextSize = 15,
			Radius = 10,
			ZIndex = 8,
		}, C.Mint, C.MintDark, "$0")
		buyBtn.Activated:Connect(function()
			onUpgrade(key)
		end)
		rows[key] = { button = buyBtn, label = buyLbl, pips = pips }
	end

	upgradeToggle.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)

	local progressCard = card(root, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 16),
		Size = UDim2.fromOffset(390, 46),
	}, C.Slate, C.BorderDark, 23)

	local track = make("Frame", {
		BackgroundColor3 = C.SlateLight,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(6, 6),
		Size = UDim2.new(1, -12, 1, -12),
		ClipsDescendants = true,
		ZIndex = 3,
	}, progressCard)
	corner(track, 17)
	local fill = make("Frame", {
		BackgroundColor3 = C.Mint,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
		ZIndex = 4,
	}, track)
	corner(fill, 17)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromRGB(130, 240, 176), C.MintDark),
	}, fill)

	local barText = label(progressCard, {
		Text = "WHOLE LOUNGE • 0%",
		Font = Enum.Font.FredokaOne,
		TextColor3 = C.White,
		TextSize = 17,
		ZIndex = 5,
	})
	make("UIStroke", { Color = C.BorderDark, Thickness = 1.5, Transparency = 0.2 }, barText)

	local clockPill = card(root, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 70),
		Size = UDim2.fromOffset(186, 30),
	}, C.Surface, C.Border, 15)
	local clockText = label(clockPill, {
		Text = "GUESTS IN 12:00",
		Font = Enum.Font.GothamBold,
		TextColor3 = C.Ink,
		TextSize = 13,
	})

	local listExpanded = true
	local listHeight = 46 + #pieceList * 26
	local job = card(root, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -18, 0, 16),
		Size = UDim2.fromOffset(238, listHeight),
		ClipsDescendants = true,
	}, C.Surface, C.Border, 16)

	local jobHeader = make("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = C.Rose,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 38),
		ZIndex = 3,
	}, job)
	corner(jobHeader, 14)
	make("Frame", {
		BackgroundColor3 = C.Rose,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 1, -10),
		Size = UDim2.new(1, 0, 0, 10),
		ZIndex = 3,
	}, jobHeader)
	local jobTitle = label(jobHeader, {
		Text = "MUM'S LIST  (0/" .. #pieceList .. ")",
		Font = Enum.Font.FredokaOne,
		TextColor3 = C.White,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(1, -44, 1, 0),
	})
	local chevron = label(jobHeader, {
		Text = "▾",
		TextColor3 = C.White,
		TextSize = 16,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(20, 20),
	})

	jobHeader.Activated:Connect(function()
		listExpanded = not listExpanded
		chevron.Text = listExpanded and "▾" or "▸"
		TweenService:Create(job, TweenInfo.new(0.22, Enum.EasingStyle.Quad), {
			Size = UDim2.fromOffset(238, listExpanded and listHeight or 38),
		}):Play()
	end)

	local lines = {}
	for i, entry in pieceList do
		local row = make("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(10, 42 + (i - 1) * 26),
			Size = UDim2.new(1, -20, 0, 22),
			ZIndex = 3,
		}, job)
		corner(row, 6)
		local nameLbl = label(row, {
			Text = entry.title,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(6, 0),
			Size = UDim2.new(1, -56, 0, 17),
		})
		local pctLbl = label(row, {
			Text = "0%",
			TextSize = 12,
			TextColor3 = C.TextMuted,
			TextXAlignment = Enum.TextXAlignment.Right,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.new(1, -6, 0, 17),
		})
		local miniTrack = make("Frame", {
			BackgroundColor3 = C.SurfaceMuted,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(6, 19),
			Size = UDim2.new(1, -12, 0, 3),
			ZIndex = 3,
		}, row)
		corner(miniTrack, 2)
		local miniFill = make("Frame", {
			BackgroundColor3 = C.Mint,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(0, 1),
			ZIndex = 4,
		}, miniTrack)
		corner(miniFill, 2)

		lines[entry.name] = { row = row, name = nameLbl, pct = pctLbl, fill = miniFill, title = entry.title }
	end

	local meter = card(root, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -86),
		Size = UDim2.fromOffset(270, 34),
	}, C.Slate, C.BorderDark, 17)
	local meterTrack = make("Frame", {
		BackgroundColor3 = C.SlateLight,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 1, -8),
		ClipsDescendants = true,
		ZIndex = 3,
	}, meter)
	corner(meterTrack, 13)
	local meterFill = make("Frame", {
		BackgroundColor3 = C.Sky,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
		ZIndex = 4,
	}, meterTrack)
	corner(meterFill, 13)
	local meterText = label(meter, {
		Text = "SPONGE DIRT • 0%",
		Font = Enum.Font.FredokaOne,
		TextColor3 = C.White,
		TextSize = 14,
		ZIndex = 5,
	})
	make("UIStroke", { Color = C.BorderDark, Thickness = 1.4, Transparency = 0.2 }, meterText)

	hud.exit = pillButton(root, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, -86, 1, -22),
		Size = UDim2.fromOffset(152, 50),
		Visible = false,
		TextSize = 17,
		Radius = 14,
	}, C.Coral, C.CoralDark, "EXIT  [SPACE]")

	hud.scan = pillButton(root, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 86, 1, -22),
		Size = UDim2.fromOffset(152, 50),
		Visible = false,
		TextSize = 17,
		Radius = 14,
	}, C.Sky, C.SkyDark, "SCAN  [H]")

	local guide = card(root, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -130),
		Size = UDim2.fromOffset(440, 40),
		Visible = false,
	}, C.Slate, C.Gold, 20)
	local guideText = label(guide, {
		Text = "",
		TextColor3 = C.White,
		TextSize = 14,
		Size = UDim2.new(1, -24, 1, 0),
		Position = UDim2.fromOffset(12, 0),
	})

	local comboText = label(root, {
		Text = "",
		Font = Enum.Font.FredokaOne,
		TextColor3 = C.Gold,
		TextSize = 26,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -176),
		Size = UDim2.fromOffset(260, 36),
		Visible = false,
		ZIndex = 6,
	})
	make("UIStroke", { Color = C.BorderDark, Thickness = 2.5 }, comboText)
	local comboScale = make("UIScale", {}, comboText)

	local banner = label(root, {
		Text = "",
		Font = Enum.Font.FredokaOne,
		TextSize = 36,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.24),
		Size = UDim2.fromOffset(640, 76),
		Visible = false,
		ZIndex = 9,
	})
	make("UIStroke", { Color = C.BorderDark, Thickness = 3 }, banner)
	local bannerScale = make("UIScale", {}, banner)

	local hint = label(root, {
		Text = "",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 108),
		Size = UDim2.fromOffset(520, 26),
		TextColor3 = C.White,
		TextSize = 14,
	})
	make("UIStroke", { Color = C.BorderDark, Thickness = 1.5 }, hint)

	local lastCoins = 0
	function hud.stats(data: any)
		coinText.Text = tostring(data.coins)
		if data.coins > lastCoins then
			TweenService:Create(coinBadge, TweenInfo.new(0.08), { Size = UDim2.fromOffset(40, 40) }):Play()
			task.delay(0.09, function()
				TweenService:Create(coinBadge, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(36, 36) }):Play()
			end)
		end
		lastCoins = data.coins

		local dirt = math.clamp(data.dirt, 0, 1)
		TweenService:Create(meterFill, TweenInfo.new(0.12), { Size = UDim2.fromScale(dirt, 1) }):Play()
		if dirt >= 1 then
			meterFill.BackgroundColor3 = C.Coral
			meterText.Text = "SPONGE FULL! RINSE AT BUCKET"
		elseif dirt >= 0.7 then
			meterFill.BackgroundColor3 = C.Amber
			meterText.Text = ("SPONGE DIRT • %d%%"):format(math.floor(dirt * 100))
		else
			meterFill.BackgroundColor3 = C.Sky
			meterText.Text = ("SPONGE DIRT • %d%%"):format(math.floor(dirt * 100))
		end

		for key, row in rows do
			local upgrade = config.Upgrades[key]
			local level = data.levels[key]
			local cost = upgrade.costs[level]
			for lv, pip in row.pips do
				pip.BackgroundColor3 = lv <= level and C.Mint or C.Border
			end
			if cost then
				row.label.Text = "$" .. tostring(cost)
				local canBuy = data.coins >= cost
				row.button.BackgroundColor3 = canBuy and C.Mint or C.TextMuted
			else
				row.label.Text = "MAX"
				row.button.BackgroundColor3 = C.GoldDark
			end
		end
	end

	function hud.progress(progress: { [string]: number }, focus: string?)
		local sum, doneCount = 0, 0
		for _, entry in pieceList do
			local p = progress[entry.name] or 0
			sum += p
			if p >= 1 then
				doneCount += 1
			end
			local item = lines[entry.name]
			local isFocus = focus == entry.name
			item.row.BackgroundTransparency = isFocus and 0.15 or 1
			item.row.BackgroundColor3 = Color3.fromRGB(224, 238, 248)
			if p >= 1 then
				item.name.Text = "✔ " .. item.title
				item.name.TextColor3 = C.MintDark
				item.pct.Text = "DONE"
				item.pct.TextColor3 = C.MintDark
			else
				item.name.Text = item.title
				item.name.TextColor3 = isFocus and C.SkyDark or C.Ink
				item.pct.Text = ("%d%%"):format(math.floor(p * 100))
				item.pct.TextColor3 = C.TextMuted
			end
			item.fill.Size = UDim2.fromScale(math.clamp(p, 0, 1), 1)
		end
		jobTitle.Text = ("MUM'S LIST  (%d/%d)"):format(doneCount, #pieceList)

		local shown = sum / #pieceList
		local lbl = "WHOLE LOUNGE"
		for _, entry in pieceList do
			if entry.name == focus then
				shown, lbl = progress[focus] or 0, string.upper(entry.title)
			end
		end
		TweenService:Create(fill, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(math.clamp(shown, 0, 1), 1) }):Play()
		barText.Text = ("%s • %d%%"):format(lbl, math.floor(shown * 100))
	end

	function hud.timer(seconds: number)
		clockText.Text = ("GUESTS IN %d:%02d"):format(seconds // 60, seconds % 60)
		if seconds <= 60 then
			clockPill.BackgroundColor3 = C.Coral
			clockText.TextColor3 = C.White
		elseif seconds <= 120 then
			clockPill.BackgroundColor3 = C.Amber
			clockText.TextColor3 = C.White
		else
			clockPill.BackgroundColor3 = C.Surface
			clockText.TextColor3 = C.Ink
		end
	end

	local lastCombo = 1
	function hud.combo(multiplier: number)
		comboText.Visible = multiplier > 1
		comboText.Text = ("COMBO x%s"):format(tostring(multiplier))
		if multiplier > lastCombo then
			comboScale.Scale = 1.35
			TweenService:Create(comboScale, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
		lastCombo = multiplier
	end

	function hud.intro()
		local backdrop = make("Frame", {
			BackgroundColor3 = C.Shadow,
			BackgroundTransparency = 0.42,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 10,
		}, root)

		local box = card(backdrop, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(500, 386),
			ZIndex = 11,
		}, C.Surface, C.Border, 20)

		label(box, {
			Text = "MUM HAS GUESTS COMING!",
			Font = Enum.Font.FredokaOne,
			TextColor3 = C.Rose,
			TextSize = 28,
			Size = UDim2.new(1, -32, 0, 42),
			Position = UDim2.fromOffset(16, 18),
		})
		label(box, {
			Text = "Get the lounge spotless before the clock runs out.",
			TextColor3 = C.TextMuted,
			TextSize = 14,
			Size = UDim2.new(1, -32, 0, 22),
			Position = UDim2.fromOffset(16, 58),
		})

		local steps = {
			{ "1", "Tap clutter to pick it up off the furniture", C.Rose },
			{ "2", "Hold & drag to scrub away dust, stains & gunk", C.Sky },
			{ "3", "Rinse your sponge at a bucket & buy upgrades", C.GoldDark },
		}
		for i, step in steps do
			local row = make("Frame", {
				BackgroundColor3 = C.SurfaceMuted,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(26, 36 + i * 64),
				Size = UDim2.new(1, -52, 0, 52),
				ZIndex = 12,
			}, box)
			corner(row, 14)
			local badge = make("Frame", {
				BackgroundColor3 = step[3] :: Color3,
				Position = UDim2.fromOffset(8, 8),
				Size = UDim2.fromOffset(36, 36),
				ZIndex = 13,
			}, row)
			corner(badge, 10)
			label(badge, { Text = step[1] :: string, Font = Enum.Font.FredokaOne, TextColor3 = C.White, TextSize = 20 })
			label(row, {
				Text = step[2] :: string,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextSize = 15,
				Position = UDim2.fromOffset(56, 0),
				Size = UDim2.new(1, -66, 1, 0),
			})
		end

		local go = pillButton(box, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -22),
			Size = UDim2.fromOffset(280, 58),
			TextSize = 22,
			Radius = 16,
			ZIndex = 12,
		}, C.Mint, C.MintDark, "LET'S CLEAN!")

		go.Activated:Connect(function()
			backdrop:Destroy()
		end)
		GuiService.SelectedObject = go
	end

	function hud.guide(message: string?)
		guide.Visible = message ~= nil
		guideText.Text = message or ""
	end

	local bannerId = 0
	function hud.banner(message: string, color: Color3)
		bannerId += 1
		local id = bannerId
		banner.Text = message
		banner.TextColor3 = color
		banner.Visible = true
		bannerScale.Scale = 0.65
		TweenService:Create(bannerScale, TweenInfo.new(0.32, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		task.delay(2.2, function()
			if id == bannerId then
				banner.Visible = false
			end
		end)
	end

	function hud.hint(message: string)
		hint.Text = message
	end

	function hud.coinFly(amount: number, from: Vector2)
		local s = scale.Scale
		local pop = label(root, {
			Text = "+$" .. amount,
			Font = Enum.Font.FredokaOne,
			TextColor3 = C.Gold,
			TextSize = 22,
			Size = UDim2.fromOffset(80, 32),
			Position = UDim2.fromOffset(from.X / s, from.Y / s),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 9,
		})
		make("UIStroke", { Color = C.BorderDark, Thickness = 2 }, pop)
		local tween = TweenService:Create(pop, TweenInfo.new(0.68, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromOffset(102, 40),
			TextTransparency = 0.15,
		})
		tween.Completed:Connect(function()
			pop:Destroy()
		end)
		tween:Play()
	end

	return hud
end

return Hud
'@)

[IO.File]::WriteAllText((Join-Path $PWD "src\client\Client.client.luau"), @'
-- Camera, Lighting, DepthOfField, dual-layer Sponge VFX, Clutter Highlights and input.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local GuiService = game:GetService("GuiService")
local HapticService = game:GetService("HapticService")
local Lighting = game:GetService("Lighting")

local Shared = ReplicatedStorage:WaitForChild("FurnitureShared")
local Config = require(Shared:WaitForChild("Config"))
local DirtGrid = require(Shared:WaitForChild("DirtGrid"))
local DirtRenderer = require(script.Parent:WaitForChild("DirtRenderer"))
local Hud = require(script.Parent:WaitForChild("Hud"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera = workspace.CurrentCamera
local remote = ReplicatedStorage:WaitForChild("FurnitureNet") :: RemoteEvent

local world = workspace:WaitForChild("FurnitureGame")
local furniture = world:WaitForChild("Furniture")
local pail = world:WaitForChild("Bucket"):WaitForChild("Pail") :: BasePart
local pails: { BasePart } = {}
local bucketBubbles: { BasePart } = {}
for _, child in world:GetChildren() do
	if child.Name == "Bucket" then
		table.insert(pails, child:WaitForChild("Pail") :: BasePart)
		for _, sub in child:GetChildren() do
			if sub.Name == "Bubble" and sub:IsA("BasePart") then
				table.insert(bucketBubbles, sub)
			end
		end
	end
end

for _, old in Lighting:GetChildren() do
	if old:IsA("PostEffect") or old:IsA("Atmosphere") or old:IsA("Sky") then
		old:Destroy()
	end
end

Lighting.ClockTime = 15.5
Lighting.GeographicLatitude = 26
Lighting.Brightness = 2.4
Lighting.Ambient = Color3.fromRGB(134, 128, 136)
Lighting.OutdoorAmbient = Color3.fromRGB(172, 174, 184)
Lighting.ExposureCompensation = 0.08
Lighting.EnvironmentDiffuseScale = 0.72
Lighting.EnvironmentSpecularScale = 0.85
Lighting.ShadowSoftness = 0.35

local function effect(class: string, props: { [string]: any }): Instance
	local e = Instance.new(class)
	for k, value in props do
		(e :: any)[k] = value
	end
	e.Parent = Lighting
	return e
end

effect("Sky", { SunAngularSize = 18, MoonAngularSize = 8, StarCount = 0 })
effect("Atmosphere", {
	Density = 0.24,
	Offset = 0.1,
	Color = Color3.fromRGB(238, 224, 206),
	Decay = Color3.fromRGB(218, 198, 176),
	Glare = 0.18,
	Haze = 0.8,
})
effect("SunRaysEffect", { Intensity = 0.09, Spread = 0.65 })
effect("ColorCorrectionEffect", {
	Saturation = 0.12,
	Contrast = 0.07,
	Brightness = 0.03,
	TintColor = Color3.fromRGB(255, 250, 244),
})
effect("BloomEffect", { Intensity = 0.26, Size = 20, Threshold = 1.4 })
local dof = effect("DepthOfFieldEffect", {
	Enabled = true,
	FarIntensity = 0,
	NearIntensity = 0,
	FocusDistance = 12,
	InFocusRadius = 14,
}) :: DepthOfFieldEffect

local grids: { [string]: any } = {}
local renderers: { [string]: any } = {}
local pieces: { [string]: Instance } = {}
local pieceList = {}
local progress: { [string]: number } = {}

while #furniture:GetChildren() < 13 do
	task.wait()
end
local ordered = furniture:GetChildren()
table.sort(ordered, function(a, b)
	return (a:GetAttribute("Order") :: number) < (b:GetAttribute("Order") :: number)
end)
for _, model in ordered do
	local panels = model:WaitForChild("Panels")
	while #panels:GetChildren() < (model:GetAttribute("PanelCount") :: number) do
		task.wait()
	end
	pieces[model.Name] = model
	progress[model.Name] = 0
	table.insert(pieceList, { name = model.Name, title = model:GetAttribute("Title") :: string })
	for _, child in panels:GetChildren() do
		local panel = child :: BasePart
		grids[panel.Name] = DirtGrid.new(panel.Size.X, panel.Size.Y, Config.CELL)
		renderers[panel.Name] = DirtRenderer.new(panel, grids[panel.Name], playerGui)
	end
end

local focusName: string? = nil
local stats = { coins = 0, dirt = 0, levels = { Speed = 1, Power = 1, Capacity = 1 }, tutorialDone = true }
local focused, holding = false, false
local pointer = Vector2.zero
local last: { id: string, u: number, v: number }? = nil
local lastSend, lastScrubAt, savedSpeed, savedJump, savedPower = 0, 0, 16, 7.2, 50
local focusEnterCF = CFrame.new()
local focusGoalCF = CFrame.new()
local focusStartTime = 0

local hud = Hud.new(playerGui, Config, pieceList, function(key)
	remote:FireServer("upgrade", key)
end)

local function sound(id: string, volume: number, speed: number, looped: boolean?): Sound
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = speed
	s.Looped = looped == true
	s.Parent = script
	return s
end
local scrubSound = sound(Config.Sounds.Scrub, 0, 1.6, true)
local coinSound = sound(Config.Sounds.Coin, 0.25, 1.6)
local rinseSound = sound(Config.Sounds.Rinse, 0.6, 1)
local doneSound = sound(Config.Sounds.Done, 0.7, 0.9)

local CLEAN_FOAM_COLOR = Color3.fromRGB(252, 214, 72)
local DIRTY_FOAM_COLOR = Color3.fromRGB(134, 114, 68)

local sponge = Instance.new("Part")
sponge.Name = "Sponge"
sponge.Size = Vector3.new(1.24, 0.82, 0.42)
sponge.Color = CLEAN_FOAM_COLOR
sponge.Material = Enum.Material.Sand
sponge.Anchored = true
sponge.CanCollide = false
sponge.CanQuery = false
sponge.CastShadow = false

local scourer = Instance.new("Part")
scourer.Name = "Scourer"
scourer.Size = Vector3.new(1.26, 0.84, 0.14)
scourer.Color = Color3.fromRGB(54, 146, 86)
scourer.Material = Enum.Material.Grass
scourer.Anchored = true
scourer.CanCollide = false
scourer.CanQuery = false
scourer.CastShadow = false

local sudsCap = Instance.new("Part")
sudsCap.Name = "SudsCap"
sudsCap.Size = Vector3.new(0.85, 0.55, 0.12)
sudsCap.Color = Color3.fromRGB(246, 252, 255)
sudsCap.Material = Enum.Material.SmoothPlastic
sudsCap.Transparency = 0.35
sudsCap.Anchored = true
sudsCap.CanCollide = false
sudsCap.CanQuery = false
sudsCap.CastShadow = false
local sudsMesh = Instance.new("SpecialMesh")
sudsMesh.MeshType = Enum.MeshType.Sphere
sudsMesh.Parent = sudsCap

local foam = Instance.new("ParticleEmitter")
foam.Texture = "rbxasset://textures/particles/smoke_main.dds"
foam.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(218, 244, 255))
foam.LightEmission = 0.35
foam.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.18),
	NumberSequenceKeypoint.new(0.35, 0.36),
	NumberSequenceKeypoint.new(1, 0.04),
})
foam.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.25),
	NumberSequenceKeypoint.new(1, 1),
})
foam.Lifetime = NumberRange.new(0.35, 0.75)
foam.Speed = NumberRange.new(0.6, 2.2)
foam.SpreadAngle = Vector2.new(160, 160)
foam.Rate = 55
foam.Enabled = false
foam.Parent = sponge

local glint = Instance.new("ParticleEmitter")
glint.Texture = "rbxasset://textures/particles/sparkles_main.dds"
glint.Color = ColorSequence.new(Color3.fromRGB(255, 250, 200), Color3.fromRGB(190, 246, 255))
glint.LightEmission = 1
glint.Size = NumberSequence.new(0.32, 0)
glint.Lifetime = NumberRange.new(0.25, 0.5)
glint.Speed = NumberRange.new(1, 3)
glint.SpreadAngle = Vector2.new(180, 180)
glint.Rate = 18
glint.Enabled = false
glint.Parent = sponge

local drip = Instance.new("ParticleEmitter")
drip.Texture = "rbxasset://textures/particles/smoke_main.dds"
drip.Color = ColorSequence.new(Color3.fromRGB(122, 98, 56))
drip.Size = NumberSequence.new(0.14, 0.05)
drip.Transparency = NumberSequence.new(0.2, 0.9)
drip.Acceleration = Vector3.new(0, -18, 0)
drip.Lifetime = NumberRange.new(0.3, 0.55)
drip.Speed = NumberRange.new(0.2, 0.8)
drip.Rate = 12
drip.Enabled = false
drip.Parent = sponge

local function burst(position: Vector3, count: number)
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.Transparency = 1
	holder.Size = Vector3.new(7, 2.5, 2.5)
	holder.Position = position
	holder.Parent = workspace
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 246, 170), Color3.fromRGB(160, 248, 220))
	e.LightEmission = 1
	e.Size = NumberSequence.new(0.75, 0)
	e.Lifetime = NumberRange.new(0.55, 1.1)
	e.Speed = NumberRange.new(2, 5.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.Parent = holder
	e:Emit(count)
	task.delay(1.4, holder.Destroy, holder)
end

local marker = Instance.new("BillboardGui")
marker.Size = UDim2.fromOffset(146, 40)
marker.StudsOffsetWorldSpace = Vector3.new(0, 3.6, 0)
marker.AlwaysOnTop = true
marker.Adornee = pail
marker.Enabled = false
marker.ResetOnSpawn = false
local markerText = Instance.new("TextLabel")
markerText.Size = UDim2.fromScale(1, 1)
markerText.BackgroundColor3 = Color3.fromRGB(58, 162, 220)
markerText.TextColor3 = Color3.new(1, 1, 1)
markerText.Font = Enum.Font.FredokaOne
markerText.TextSize = 17
markerText.Text = "RINSE HERE ▼"
markerText.Parent = marker
Instance.new("UICorner", markerText).CornerRadius = UDim.new(0.5, 0)
local markerStroke = Instance.new("UIStroke")
markerStroke.Color = Color3.fromRGB(32, 92, 134)
markerStroke.Thickness = 2
markerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
markerStroke.Parent = markerText
marker.Parent = playerGui

local hoverHighlight = Instance.new("Highlight")
hoverHighlight.FillColor = Color3.fromRGB(255, 236, 130)
hoverHighlight.OutlineColor = Color3.fromRGB(255, 248, 210)
hoverHighlight.FillTransparency = 0.65
hoverHighlight.OutlineTransparency = 0
hoverHighlight.Parent = workspace

local targetHighlight = Instance.new("Highlight")
targetHighlight.FillColor = Color3.fromRGB(255, 220, 90)
targetHighlight.OutlineColor = Color3.fromRGB(255, 242, 150)
targetHighlight.FillTransparency = 0.84
targetHighlight.OutlineTransparency = 0.25
targetHighlight.Parent = workspace

local function humanoid(): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function focusCFrame(): (CFrame, number)
	local view = camera.ViewportSize
	local aspect = view.X / math.max(1, view.Y)
	local halfV = math.tan(math.rad(camera.FieldOfView) / 2)
	local model = pieces[focusName :: string]
	local halfW = model:GetAttribute("HalfW") :: number
	local halfH = model:GetAttribute("HalfH") :: number
	local distance = math.max(halfW / (halfV * aspect), halfH / halfV)
	local target = model:GetAttribute("CamTarget") :: Vector3
	local direction = model:GetAttribute("CamDir") :: Vector3
	return CFrame.lookAt(target + direction * distance, target), distance
end

local function setFocus(on: boolean)
	if on == focused then
		return
	end
	local h = humanoid()
	if on and (not h or h.Health <= 0) then
		return
	end
	focused = on
	if not on then
		focusName = nil
		hoverHighlight.Adornee = nil
	end
	hud.progress(progress, focusName)
	holding, last = false, nil
	hud.exit.Visible = on
	hud.scan.Visible = on
	ProximityPromptService.Enabled = not on
	GuiService.TouchControlsEnabled = not on

	if on and h then
		savedSpeed, savedJump, savedPower = h.WalkSpeed, h.JumpHeight, h.JumpPower
		h.WalkSpeed, h.JumpHeight, h.JumpPower = 0, 0, 0
		focusEnterCF = camera.CFrame
		local goalCF, dist = focusCFrame()
		focusGoalCF = goalCF
		focusStartTime = os.clock()
		camera.CameraType = Enum.CameraType.Scriptable
		pointer = camera.ViewportSize / 2
		sponge.Parent, scourer.Parent, sudsCap.Parent = workspace, workspace, workspace
		sponge.CFrame = CFrame.new(pieces[focusName :: string]:GetAttribute("CamTarget") :: Vector3 + Vector3.new(0, 2, 0))
		scourer.CFrame = sponge.CFrame
		sudsCap.CFrame = sponge.CFrame

		local halfW = pieces[focusName :: string]:GetAttribute("HalfW") :: number
		dof.FocusDistance = dist
		dof.InFocusRadius = math.max(8, halfW * 1.65)
		TweenService:Create(dof, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { FarIntensity = 0.36 }):Play()
	else
		if h then
			h.WalkSpeed, h.JumpHeight, h.JumpPower = savedSpeed, savedJump, savedPower
		end
		if player.Character then
			for _, d in player.Character:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") then
					(d :: any).LocalTransparencyModifier = 0
				end
			end
		end
		camera.CameraType = Enum.CameraType.Custom
		sponge.Parent, scourer.Parent, sudsCap.Parent = nil, nil, nil
		foam.Enabled, glint.Enabled, drip.Enabled = false, false, false
		TweenService:Create(dof, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { FarIntensity = 0 }):Play()
	end
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
local panelParams = RaycastParams.new()
panelParams.FilterType = Enum.RaycastFilterType.Include

local function aimAt(model: Instance)
	rayParams.FilterDescendantsInstances = { model }
	panelParams.FilterDescendantsInstances = { model:WaitForChild("Panels") }
end

local function cast(screen: Vector2): RaycastResult?
	local ray = camera:ScreenPointToRay(screen.X, screen.Y)
	return workspace:Raycast(ray.Origin, ray.Direction * 200, rayParams)
end

local function findClutterRoot(inst: Instance?): (Instance?, number?)
	local cur = inst
	while cur and cur ~= workspace do
		local id = cur:GetAttribute("ClutterId")
		if type(id) == "number" then
			return cur, id
		end
		cur = cur.Parent
	end
	return nil, nil
end

local function uv(panel: BasePart, world_: Vector3): (number, number)
	local p = panel.CFrame:PointToObjectSpace(world_)
	return math.clamp(0.5 - p.X / panel.Size.X, 0, 1), math.clamp(0.5 - p.Y / panel.Size.Y, 0, 1)
end

local function panelHit(screen: Vector2): RaycastResult?
	local ray = camera:ScreenPointToRay(screen.X, screen.Y)
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 200, panelParams)
	local solid = workspace:Raycast(ray.Origin, ray.Direction * 200, rayParams)
	if hit and solid and (hit.Position - ray.Origin).Magnitude > (solid.Position - ray.Origin).Magnitude + 0.6 then
		return nil
	end
	return hit
end

local function cluttered(id: string): boolean
	local model = focusName and pieces[focusName]
	if model then
		for _, item in model:WaitForChild("Clutter"):GetChildren() do
			if item:GetAttribute("Surface") == id then
				return true
			end
		end
	end
	return false
end

local function scanDirt()
	for id, r in renderers do
		if focusName and string.find(id, focusName .. "_", 1, true) == 1 then
			r:scan(3)
		end
	end
end

local lastWarn = 0
local function warnOnce(message: string)
	if os.clock() - lastWarn > 1.5 then
		lastWarn = os.clock()
		hud.banner(message, Color3.fromRGB(255, 196, 72))
	end
end

local function tryPickup(screen: Vector2): boolean
	local hit = cast(screen)
	local clutterInst, id = findClutterRoot(hit and hit.Instance)
	if clutterInst and id then
		remote:FireServer("pickup", id)
		burst((hit :: RaycastResult).Position, 8)
		coinSound:Play()
		hoverHighlight.Adornee = nil
		return true
	end
	return false
end

local lastSpongeGoal = Vector3.zero
local function scrubStep(dt: number)
	local dirtFrac = math.clamp(stats.dirt, 0, 1)
	sponge.Color = CLEAN_FOAM_COLOR:Lerp(DIRTY_FOAM_COLOR, dirtFrac)
	drip.Enabled = dirtFrac >= 0.85

	if not holding then
		local hoverHit = cast(pointer)
		local clutterRoot = findClutterRoot(hoverHit and hoverHit.Instance)
		hoverHighlight.Adornee = clutterRoot
	else
		hoverHighlight.Adornee = nil
	end

	local hit = panelHit(pointer)
	if hit then
		local normal = hit.Instance.CFrame.LookVector
		local up = hit.Instance.CFrame.UpVector
		local wobble = holding and math.sin(os.clock() * 24) * 0.1 or 0
		local lift = holding and 0.24 or 0.58
		local vel = (hit.Position - lastSpongeGoal) / math.max(0.008, dt)
		lastSpongeGoal = hit.Position
		local tiltX = math.clamp(vel:Dot(hit.Instance.CFrame.RightVector) * 0.012, -0.25, 0.25)
		local tiltY = math.clamp(vel:Dot(up) * 0.012, -0.25, 0.25)
		local base = CFrame.lookAt(hit.Position + normal * lift, hit.Position + normal * (lift + 1), up)
		local goal = base * CFrame.new(wobble, 0, 0) * CFrame.Angles(tiltY, -tiltX, wobble)
		sponge.CFrame = sponge.CFrame:Lerp(goal, math.min(1, dt * 32))
		scourer.CFrame = sponge.CFrame * CFrame.new(0, 0, -0.27)
		sudsCap.CFrame = sponge.CFrame * CFrame.new(0, 0, 0.22)
	end

	local active = false
	if holding and hit then
		local id = hit.Instance.Name
		if stats.dirt >= 1 then
			warnOnce("SPONGE FULL! RINSE AT THE BUCKET")
		elseif cluttered(id) then
			warnOnce("PICK UP THE CLUTTER FIRST!")
		elseif DirtGrid.total(grids[id]) > 0 then
			active = true
		end
		if active and os.clock() - lastSend >= Config.STROKE_INTERVAL then
			lastSend = os.clock()
			local u, v = uv(hit.Instance :: BasePart, hit.Position)
			local from = (last and last.id == id) and last or { id = id, u = u, v = v }
			remote:FireServer("stroke", id, from.u, from.v, u, v)
			local grid = grids[id]
			local removed, changed = DirtGrid.scrub(
				grid,
				from.u * grid.width,
				from.v * grid.height,
				u * grid.width,
				v * grid.height,
				Config.Upgrades.Power.values[stats.levels.Power],
				Config.Upgrades.Speed.values[stats.levels.Speed] * Config.STROKE_INTERVAL
			)
			for _, i in changed do
				renderers[id]:touch(i)
			end
			if removed > 0 then
				lastScrubAt = os.clock()
			end
			last = { id = id, u = u, v = v }
		end
	else
		last = nil
	end

	local scrubbing = os.clock() - lastScrubAt < 0.15
	foam.Enabled = scrubbing
	glint.Enabled = scrubbing
	sudsCap.Transparency = scrubbing and 0.25 or 0.85
	scrubSound.Volume = scrubbing and 0.35 or 0
	if scrubbing and not scrubSound.IsPlaying then
		scrubSound:Play()
	end
end

local function press(position: Vector2)
	if not focused then
		return
	end
	pointer = position
	if not tryPickup(position) then
		holding = true
	end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonB then
		setFocus(false)
	end
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		press(Vector2.new(input.Position.X, input.Position.Y))
	elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
		press(pointer)
	elseif input.KeyCode == Enum.KeyCode.H and focused then
		scanDirt()
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if focused and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		pointer = Vector2.new(input.Position.X, input.Position.Y)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.ButtonR2 then
		holding = false
	end
end)

hud.exit.Activated:Connect(function()
	setFocus(false)
end)
hud.scan.Activated:Connect(scanDirt)
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "ScrubPrompt" then
		GuiService.SelectedObject = nil
		local model = prompt.Parent and prompt.Parent.Parent
		if model and pieces[model.Name] and not focused then
			if (progress[model.Name] or 0) >= 1 then
				hud.banner("ALREADY SPOTLESS!", Color3.fromRGB(120, 245, 160))
				return
			end
			focusName = model.Name
			aimAt(model)
			setFocus(true)
		end
	end
end)
player.CharacterAdded:Connect(function()
	setFocus(false)
end)

local function buzz()
	pcall(function()
		HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, 0.6)
		task.delay(0.25, function()
			HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, 0)
		end)
	end)
end

local bought, introShown = false, false
player.CameraMaxZoomDistance = 22
remote.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any)
	if kind == "cells" then
		local grid, renderer = grids[a], renderers[a]
		for k = 1, #b, 2 do
			local i, value = b[k], b[k + 1]
			if value < grid.v[i] then
				grid.v[i] = value
				renderer:touch(i)
			end
		end
	elseif kind == "surface" then
		DirtGrid.decode(grids[a], b)
		renderers[a]:touch(nil)
	elseif kind == "snapshot" then
		for id, data in a do
			DirtGrid.decode(grids[id], data)
			renderers[id]:touch(nil)
		end
		progress = b
		hud.progress(progress, focusName)
		if c then
			hud.banner("NEW MESS!", Color3.fromRGB(255, 178, 86))
		end
	elseif kind == "stats" then
		local wasFull = stats.dirt >= 1
		stats = a
		hud.stats(a)
		hud.combo(a.combo)
		if not a.tutorialDone and not introShown then
			introShown = true
			hud.intro()
		end
		marker.Enabled = a.dirt >= 1
		if a.dirt >= 1 and not wasFull and focused then
			warnOnce("SPONGE FULL! RINSE AT THE BUCKET")
			holding = false
			task.delay(1, setFocus, false)
		end
	elseif kind == "coins" then
		local from = focused and camera:WorldToScreenPoint(sponge.Position) or nil
		hud.coinFly(a, from and Vector2.new(from.X, from.Y) or camera.ViewportSize / 2)
		coinSound:Play()
	elseif kind == "progress" then
		progress[a] = b
		hud.progress(progress, focusName)
	elseif kind == "complete" then
		hud.banner(string.upper(b) .. " CLEAN!", Color3.fromRGB(110, 240, 160))
		burst(pieces[a]:GetAttribute("CamTarget") :: Vector3 + Vector3.new(0, 1.5, 0), 80)
		doneSound:Play()
		buzz()
		if focusName == a then
			task.delay(2, function()
				if focusName == a then
					setFocus(false)
				end
			end)
		end
	elseif kind == "room" then
		task.delay(2, function()
			local stars = string.rep("★", b) .. string.rep("☆", 3 - b)
			hud.banner(("%s  +$%d"):format(stars, a), Color3.fromRGB(255, 218, 78))
			doneSound:Play()
		end)
	elseif kind == "timer" then
		hud.timer(a)
	elseif kind == "treasure" then
		hud.banner(("YOU FOUND %s! +$%d"):format(string.upper(a), b), Color3.fromRGB(255, 218, 78))
		burst(sponge.Position, 30)
		doneSound:Play()
	elseif kind == "bought" then
		bought = true
		rinseSound:Play()
	elseif kind == "rinsed" then
		hud.banner("SPONGE RINSED!", Color3.fromRGB(120, 214, 255))
		rinseSound:Play()
	end
end)

local beamStart, beamEnd = Instance.new("Attachment"), Instance.new("Attachment")
local beam = Instance.new("Beam")
beam.Attachment0, beam.Attachment1 = beamStart, beamEnd
beam.Color = ColorSequence.new(Color3.fromRGB(255, 224, 96), Color3.fromRGB(120, 226, 255))
beam.Width0, beam.Width1 = 0.28, 0.28
beam.FaceCamera = true
beam.LightEmission = 0.75
beam.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.75),
	NumberSequenceKeypoint.new(0.25, 0.2),
	NumberSequenceKeypoint.new(0.85, 0.2),
	NumberSequenceKeypoint.new(1, 0.7),
})
beam.Parent = workspace
beamEnd.Parent = workspace.Terrain

local function point(target: BasePart?, highlightTarget: Instance?)
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if target and hrp and not focused then
		beamStart.Parent = hrp
		beamEnd.WorldPosition = target.Position
		beam.Enabled = true
		targetHighlight.Adornee = highlightTarget
	else
		beam.Enabled = false
		targetHighlight.Adornee = nil
	end
end

local function nextPiece(): Instance?
	for _, entry in pieceList do
		if (progress[entry.name] or 0) < 1 then
			return pieces[entry.name]
		end
	end
	return nil
end

task.spawn(function()
	local finished = false
	while true do
		task.wait(0.2)
		local message: string? = nil
		local target: BasePart? = nil
		local hlTarget: Instance? = nil
		if stats.dirt >= 1 then
			message, target = "Sponge is full. Rinse it at a red bucket!", pail
			local character = player.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				for _, other in pails do
					if (other.Position - hrp.Position).Magnitude < (target.Position - hrp.Position).Magnitude then
						target = other
					end
				end
			end
			hlTarget = target.Parent
		elseif not stats.tutorialDone and not finished then
			local upgrade = Config.Upgrades
			local affordable = false
			for _, key in Config.UpgradeOrder do
				local cost = upgrade[key].costs[stats.levels[key]]
				affordable = affordable or (cost ~= nil and stats.coins >= cost)
			end
			if bought then
				finished = true
				remote:FireServer("tutorialDone")
			elseif affordable and not focused then
				message = "You've got coins! Tap UPGRADES and buy one."
			elseif not focused then
				local model = nextPiece()
				if model then
					message = "Follow the trail and press SCRUB."
					target = model:FindFirstChild("PromptPoint") :: BasePart
					hlTarget = model
				end
			else
				local model = pieces[focusName :: string]
				local clutter = model:FindFirstChild("Clutter")
				if clutter and #clutter:GetChildren() > 0 then
					message = "Tap the clutter to pick it up first."
				else
					message = "Hold and drag to scrub the dirt off."
				end
			end
		end
		if os.clock() - lastScrubAt > Config.COMBO_GAP then
			hud.combo(1)
		end
		hud.guide(message)
		point(target, hlTarget)
	end
end)

RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	for _, bub in bucketBubbles do
		local baseY = bub:GetAttribute("BaseY") :: number?
		local phase = bub:GetAttribute("Phase") :: number?
		if baseY and phase then
			local p = bub.Position
			bub.Position = Vector3.new(p.X, baseY + math.sin(now * 2.4 + phase) * 0.045, p.Z)
		end
	end

	if focused then
		local h = humanoid()
		if not h or h.Health <= 0 then
			setFocus(false)
			return
		end
		for _, state in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			if state.KeyCode == Enum.KeyCode.Thumbstick1 and state.Position.Magnitude > 0.2 then
				pointer += Vector2.new(state.Position.X, -state.Position.Y) * dt * 600
				pointer = Vector2.new(math.clamp(pointer.X, 0, camera.ViewportSize.X), math.clamp(pointer.Y, 0, camera.ViewportSize.Y))
			end
		end

		local alpha = TweenService:GetValue(math.clamp((now - focusStartTime) / 0.45, 0, 1), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local view = camera.ViewportSize
		local nx = (pointer.X / math.max(1, view.X) - 0.5) * 2
		local ny = (pointer.Y / math.max(1, view.Y) - 0.5) * 2
		local parallax = CFrame.Angles(math.rad(-ny * 1.1 * alpha), math.rad(-nx * 1.4 * alpha), 0)
		camera.CFrame = focusEnterCF:Lerp(focusGoalCF * parallax, alpha)

		if player.Character then
			for _, d in player.Character:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") then
					(d :: any).LocalTransparencyModifier = 1
				end
			end
		end
		scrubStep(dt)
	else
		scrubSound.Volume = 0
	end
end)

task.spawn(function()
	while true do
		local drawn = 0
		for _, r in renderers do
			if r.dirty or r.scanUntil > os.clock() then
				drawn += 1
				if drawn % 5 == 0 then
					task.wait()
				end
			end
			r:render()
		end
		task.wait(1 / 30)
	end
end)

remote:FireServer("sync")
task.spawn(function()
	while true do
		task.wait(6)
		if not holding then
			remote:FireServer("sync")
		end
	end
end)
'@)

Compress-Archive -Path * -DestinationPath "..\CleanTheFurniture-rojo-upgraded.zip" -Force
Write-Host "Updated all 5 files and created ..\CleanTheFurniture-rojo-upgraded.zip"