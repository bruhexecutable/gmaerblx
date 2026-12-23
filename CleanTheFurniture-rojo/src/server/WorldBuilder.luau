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

-- Marks a part for the client-side ambience animator.
-- kind: "Sway" | "Bob" | "Spin" | "ClockHand" | "Wobble" | "Pulse" | "Glow" | "Water" | "TV" | "Washer"
local function anim<T>(inst: T, kind: string, amp: number?, pivot: CFrame?, phase: number?, speed: number?, axis: string?, extra: { [string]: any }?): T
	local a = inst :: any
	a:SetAttribute("Anim", kind)
	if amp then
		a:SetAttribute("AnimAmp", amp)
	end
	if pivot then
		a:SetAttribute("AnimPivot", pivot)
	end
	if phase then
		a:SetAttribute("AnimPhase", phase)
	end
	if speed then
		a:SetAttribute("AnimSpeed", speed)
	end
	if axis then
		a:SetAttribute("AnimAxis", axis)
	end
	if extra then
		for k, v in extra do
			a:SetAttribute("Anim" .. k, v)
		end
	end
	return inst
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

-- A cylinder lying along the local X axis, or Y/Z when an axis is given.
local function roll(parent: Instance, name: string, axis: string, length: number, d: number, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local c = cf
	if axis == "Y" then
		c = cf * CFrame.Angles(0, 0, math.pi / 2)
	elseif axis == "Z" then
		c = cf * CFrame.Angles(0, math.pi / 2, 0)
	end
	local p = part(parent, name, Vector3.new(length, d, d), c, color, material)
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
			marker:SetAttribute("Surface", name)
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
		ball(body, "Tuft", 0.16, at(x, 4.58, -0.52), trim, Enum.Material.Fabric).CanQuery = false
		part(body, "Seam", Vector3.new(2.8, 0.05, 0.05), at(x, 2.93, 1.9), dark, Enum.Material.Fabric).CanQuery = false
	end
	for _, sx in { -1, 1 } do
		local x = sx * (inner / 2 + 0.8)
		soft(body, "Arm", Vector3.new(1.6, 3.2, 4.6), at(x, 2.2, 0), 0.7, dark, Enum.Material.Fabric)
		part(body, "ArmPiping", Vector3.new(0.08, 0.08, 3.2), at(x - sx * 0.45, 3.62, 0.1), trim, Enum.Material.Fabric).CanQuery = false
		roll(body, "ArmRoll", "Z", 3.7, 1.1, at(x, 3.62, 0.05), color, Enum.Material.Fabric).CanQuery = false
		local side = sx < 0 and "LeftArm" or "RightArm"
		p.panel(side .. "Top", Vector3.new(x, 3.8, 0), UP, -FRONT, 0.95, 3.3)
		p.panel(side .. "Front", Vector3.new(x, 2.15, 2.3), FRONT, UP, 0.95, 1.9)
	end
	roll(body, "BackRoll", "X", inner + 0.3, 0.95, at(0, 5.95, -1.35), color, Enum.Material.Fabric).CanQuery = false
	if pillowColor then
		local px = inner / 2 - 0.6
		ellipsoid(body, "Pillow", Vector3.new(1.35, 1.35, 0.65), at(-px, 3.5, -0.15) * CFrame.Angles(-0.22, 0.35, 0.12), pillowColor, Enum.Material.Fabric)
		if seats > 1 then
			ellipsoid(body, "Pillow", Vector3.new(1.3, 1.3, 0.62), at(px, 3.5, -0.15) * CFrame.Angles(-0.2, -0.35, -0.1), trim, Enum.Material.Fabric)
			roll(body, "Bolster", "X", 2.2, 0.72, at(0, 3.2, -0.28), trim, Enum.Material.Fabric).CanQuery = false
		end
	end
	-- A chunky woven throw draped over the backrest for a lived-in, cosy silhouette.
	local throwX = -inner / 2 + 1.85
	local throwColor = seats > 1 and W.Cream or W.TealDeep
	part(body, "ThrowTop", Vector3.new(1.75, 0.12, 1.25), at(throwX, 6.48, -1.32), throwColor, Enum.Material.Fabric).CanQuery = false
	part(body, "ThrowDrape", Vector3.new(1.75, 1.25, 0.12), at(throwX, 5.95, -0.82) * CFrame.Angles(-0.04, 0, 0), throwColor, Enum.Material.Fabric).CanQuery = false
	part(body, "ThrowStripe", Vector3.new(1.76, 0.1, 0.13), at(throwX, 5.55, -0.78) * CFrame.Angles(-0.04, 0, 0), W.Honey, Enum.Material.Fabric).CanQuery = false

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
	anim(screen, "TV")
	local led = part(body, "PowerLED", Vector3.new(0.12, 0.06, 0.04), at(2.9, 3.63, -0.24), rgb(96, 232, 156), Enum.Material.Neon)
	led.CanQuery = false
	anim(led, "Pulse", 18, nil, 0, 2.2)
	-- A wide framed print on the wall above the TV brings the TV wall to life.
	local artFrame = part(body, "PosterFrame", Vector3.new(2.4, 3, 0.12), at(0, 8.25, -3.8), W.Walnut, Enum.Material.Wood)
	artFrame.CanQuery = false
	part(body, "PosterArt", Vector3.new(1.95, 2.55, 0.05), artFrame.CFrame * CFrame.new(0, 0, 0.08), rgb(244, 226, 198)).CanQuery = false
	ball(body, "PosterSun", 0.95, artFrame.CFrame * CFrame.new(0.2, 0.35, 0.12), W.Terracotta).CanQuery = false
	part(body, "PosterHill", Vector3.new(1.95, 0.8, 0.05), artFrame.CFrame * CFrame.new(0, -0.6, 0.11), W.TealDeep).CanQuery = false
	post(body, "TinyPot", 0.55, 0.6, at(3.5, 3.24, -0.75), W.Terracotta)
	for i = 1, 5 do
		local a = i * 1.26
		anim(
			ellipsoid(body, "TinyLeaf", Vector3.new(0.28, 0.5, 0.22), at(3.5 + math.cos(a) * 0.16, 3.68, -0.75 + math.sin(a) * 0.16) * CFrame.Angles(math.sin(a) * 0.5, 0, math.cos(a) * 0.5), W.FoliageB, Enum.Material.Grass),
			"Sway",
			7,
			at(3.5, 3.56, -0.75),
			a,
			1.6
		)
	end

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
	spot.Brightness = 0.55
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
	anim(glass, "Washer")
	post(body, "DoorRim", 0.12, 2.25, at(0, 1.9, 1.74) * turn, W.Trim)
	part(body, "Controls", Vector3.new(3.6, 0.65, 0.08), at(0, 3.9, 1.69), W.Charcoal)
	part(body, "Drawer", Vector3.new(1.1, 0.45, 0.06), at(-1.15, 3.9, 1.74), W.Wainscot)
	post(body, "Dial", 0.14, 0.42, at(0.2, 3.9, 1.75) * turn, W.Chrome, Enum.Material.Metal)
	local display = part(body, "Display", Vector3.new(0.85, 0.28, 0.04), at(1.25, 3.9, 1.74), rgb(92, 212, 236), Enum.Material.Neon)
	display.CanQuery = false
	anim(display, "Glow", 26, nil, 0, 1.8)
	for i = -1, 1 do
		local btn = post(body, "Button", 0.06, 0.16, at(0.75 + i * 0.42, 3.9, 1.75) * turn, i == 0 and rgb(240, 160, 90) or W.Chrome, Enum.Material.Metal)
		btn.CanQuery = false
	end
	-- A little laundry basket beside the machine.
	soft(body, "Basket", Vector3.new(1.8, 1.5, 1.5), at(2.65, 0.75, 0.4), 0.22, W.Honey, Enum.Material.Fabric)
	for i, c in { rgb(236, 128, 138), W.CouchMain, W.Trim } do
		local cloth = ball(body, "Laundry", 0.75, at(2.4 + i * 0.28, 1.6, 0.3 + (i % 2) * 0.25), c, Enum.Material.Fabric)
		cloth.CanQuery = false
	end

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

	local rod = part(body, "CurtainRod", Vector3.new(12.2, 0.22, 0.22), at(0, 12.7, 0.65), W.Walnut, Enum.Material.Wood)
	rod.CanQuery = false
	anim(rod, "Sway", 0.4, at(0, 12.7, 0.65), 0.4, 0.85)
	for _, sx in { -1, 1 } do
		for _, cap in { -1, 1 } do
			ball(body, "Finial", 0.42, at(cap * 6.2, 12.7, 0.65), W.Brass, Enum.Material.Metal).CanQuery = false
		end
		for k = 0, 2 do
			local cx = sx * (5.1 + k * 0.48)
			local cz = 0.65 + (k % 2) * 0.15
			local d = post(body, "Curtain", 12.2, 0.85, at(cx, 6.3, cz), k % 2 == 0 and W.Curtain or W.CurtainFold, Enum.Material.Fabric)
			d.CanQuery = false
			anim(d, "Sway", 1.7, at(cx, 12.35, cz), k * 0.55 + sx * 0.35 + 1.2, 0.85)
		end
	end

	p.panel("Pane", Vector3.new(0, 6.1, 0.1), FRONT, UP, 8.8, 10.8)
end

local function stylizedTree(parent: Instance, cf: CFrame, scale: number, phase: number)
	local trunk = post(parent, "Trunk", 7 * scale, 1.4 * scale, cf * CFrame.new(0, 3.5 * scale, 0), W.Walnut, Enum.Material.Wood)
	local fork = cf * CFrame.new(0, 5.2 * scale, 0)
	-- A couple of forked branches give the tree a fuller silhouette.
	for i = 1, 3 do
		local a = i * 2.1 + phase
		local br = post(parent, "Branch", 3.6 * scale, 0.6 * scale, cf * CFrame.new(math.cos(a) * 0.8 * scale, 6.4 * scale, math.sin(a) * 0.8 * scale) * CFrame.Angles(math.sin(a) * 0.65, 0, math.cos(a) * 0.65), W.Walnut, Enum.Material.Wood)
		anim(br, "Sway", 1.4, fork, phase + i * 0.9, 0.85)
	end
	local clusters = {
		{ Vector3.new(0, 8.5, 0), Vector3.new(7, 5.5, 7), W.FoliageA },
		{ Vector3.new(-2.2, 7.2, 1.4), Vector3.new(4.8, 4.2, 4.8), W.FoliageB },
		{ Vector3.new(2.1, 7.5, -1.2), Vector3.new(5.2, 4.4, 5.2), W.FoliageB },
		{ Vector3.new(0.4, 10.4, 0.4), Vector3.new(4.5, 3.8, 4.5), W.FoliageB },
		{ Vector3.new(-3.4, 9.2, -1.6), Vector3.new(4.2, 3.6, 4.2), W.LeafDark },
		{ Vector3.new(3.0, 9.0, 2.2), Vector3.new(4.0, 3.4, 4.0), W.FoliageA },
	}
	for i, c in clusters do
		local leaf = ellipsoid(parent, "Canopy", c[2] * scale, cf * CFrame.new(c[1] * scale), c[3], Enum.Material.Grass)
		anim(leaf, "Sway", 1.6 + (i % 3) * 0.5, fork, phase + i * 0.8, 0.72 + (i % 2) * 0.12)
	end
end

-- A five-petal garden flower whose stem and head sway in the breeze.
local function flower(parent: Instance, pos: CFrame, color: Color3, size: number, phase: number, center: Color3?)
	local base = pos:PointToWorldSpace(Vector3.zero)
	local stem = post(parent, "FlowerStem", 1.25 * size, 0.11 * size, pos * CFrame.new(0, 0.62 * size, 0), W.FoliageA)
	anim(stem, "Sway", 4.5, CFrame.new(base), phase, 1.25)
	local headPivot = CFrame.new(base + Vector3.new(0, 1.2 * size, 0))
	for i = 0, 4 do
		local a = i * (math.pi * 2 / 5)
		local petalCf = pos * CFrame.new(math.cos(a) * 0.26 * size, 1.34 * size, math.sin(a) * 0.26 * size) * CFrame.Angles(0.35, -a, 0.3)
		local petal = ellipsoid(parent, "Petal", Vector3.new(0.5 * size, 0.14 * size, 0.34 * size), petalCf, color, Enum.Material.SmoothPlastic)
		anim(petal, "Sway", 7, headPivot, phase + 0.15, 1.4)
	end
	local hub = ball(parent, "FlowerHeart", 0.3 * size, pos * CFrame.new(0, 1.34 * size, 0), center or W.FlowerGold)
	anim(hub, "Sway", 7, headPivot, phase + 0.15, 1.4)
end

local function bush(parent: Instance, pos: CFrame, color: Color3, radius: number, phase: number)
	local b = ellipsoid(parent, "Bush", Vector3.new(radius * 2, radius * 1.5, radius * 2), pos, color, Enum.Material.Grass)
	anim(b, "Sway", 1.2, pos * CFrame.new(0, -radius * 0.6, 0), phase, 0.9)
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
	-- Potted flowers and a little bistro table make the deck feel lived in.
	for _, z in { 16, 34 } do
		post(garden, "DeckPot", 1.5, 1.6, at(-53.2, 0.75, z), W.Terracotta)
		post(garden, "DeckPotRim", 0.25, 1.8, at(-53.2, 1.55, z), rgb(228, 146, 112))
		local plant = post(garden, "DeckPlant", 1.3, 1.3, at(-53.2, 2.25, z), W.FoliageB, Enum.Material.Grass)
		anim(plant, "Sway", 4, at(-53.2, 1.6, z), z * 0.1, 1.1)
		for i = 1, 3 do
			local a = i * 2.1 + z
			local sprig = ellipsoid(garden, "DeckSprig", Vector3.new(0.35, 0.9, 0.35), at(-53.2 + math.cos(a) * 0.35, 2.75 + (i % 2) * 0.25, z + math.sin(a) * 0.35) * CFrame.Angles(math.sin(a) * 0.4, 0, math.cos(a) * 0.4), i == 2 and W.FlowerPink or W.FoliageA, Enum.Material.Grass)
			anim(sprig, "Sway", 6, at(-53.2, 1.6, z), a, 1.2)
		end
	end
	post(garden, "TableLeg", 2.3, 0.35, at(-51.4, 1.1, 29.8), W.Charcoal, Enum.Material.Metal)
	post(garden, "TableTop", 0.22, 3.1, at(-51.4, 2.32, 29.8), W.Trim, Enum.Material.Wood)
	post(garden, "TeaCup", 0.45, 0.55, at(-51.2, 2.65, 29.6), rgb(224, 108, 104))
	post(garden, "TeaSaucer", 0.06, 0.85, at(-51.2, 2.47, 29.6), W.Trim)

	for i = 0, 22 do
		part(garden, "FenceBack", Vector3.new(4.9, 6.5, 0.35), at(-68 + i * 5, 3.1, -56), W.Fence, Enum.Material.WoodPlanks)
	end
	for i = 0, 18 do
		part(garden, "FenceLeft", Vector3.new(0.35, 6.5, 4.9), at(-68, 3.1, -54 + i * 5), W.Fence, Enum.Material.WoodPlanks)
	end

	for i = 0, 7 do
		local fx = -24 + i * 3.4
		local hedge = ellipsoid(garden, "Hedge", Vector3.new(3.8, 3.2, 3.4), at(fx, 1.2, -39), (i % 2 == 0) and W.FoliageA or W.FoliageB, Enum.Material.Grass)
		anim(hedge, "Sway", 0.7, at(fx, 0.2, -39), i * 0.7, 0.8)
		if i % 2 == 0 then
			local bloom = ball(garden, "Bloom", 0.55, at(fx + 0.4, 2.4, -37.8), i % 4 == 0 and W.FlowerPink or W.FlowerGold)
			anim(bloom, "Bob", 0.14, nil, i * 0.9, 1.5)
		end
	end
	for i = 0, 5 do
		part(garden, "SteppingStone", Vector3.new(2.2, 0.16, 1.5), at(-48 + (i % 2) * 0.8, 0.02, 6 + i * 3.6) * CFrame.Angles(0, (i % 3) * 0.12, 0), W.TileLight, Enum.Material.Cobblestone)
	end

	stylizedTree(garden, at(-22, -0.2, -48), 1.35, 0.4)
	stylizedTree(garden, at(-2, -0.2, -50), 1.1, 2.2)
	stylizedTree(garden, at(-56, -0.2, -26), 1.45, 4.1)
	stylizedTree(garden, at(-58, -0.2, 6), 1.2, 1.3)
	stylizedTree(garden, at(-54, -0.2, 42), 1.3, 3.3)

	-- Flower border under the big window (seen from the lounge through the glass).
	local petals = { W.FlowerPink, W.FlowerGold, W.FlowerLilac, W.RoseDust, W.Cream, W.Honey }
	local flowerIndex = 0
	for row = 0, 1 do
		for i = 0, 13 do
			flowerIndex += 1
			local x = -27 + i * 1.9 + row * 0.8 + ((flowerIndex * 7) % 5) * 0.12
			local z = -34.2 - row * 1.7 + ((flowerIndex * 3) % 4) * 0.2
			local s = 0.95 + (flowerIndex % 4) * 0.14
			flower(garden, at(x, -0.2, z), petals[flowerIndex % #petals + 1], s, flowerIndex * 0.6)
		end
	end
	for i = 0, 7 do
		local x = -30 + i * 3.6
		bush(garden, at(x, 0.35, -35.4), i % 2 == 0 and W.LeafDark or W.FoliageA, 0.95 + (i % 3) * 0.18, i * 0.8)
	end
	-- Window box mounted under the window with trailing blooms.
	part(garden, "WindowBox", Vector3.new(15, 1.0, 1.3), at(-12, 6.9, -31.35), W.OakMid, Enum.Material.WoodPlanks)
	part(garden, "WindowBoxSoil", Vector3.new(14.4, 0.16, 0.95), at(-12, 7.42, -31.35), rgb(72, 52, 38), Enum.Material.Ground)
	for i = 0, 8 do
		local x = -18.2 + i * 1.55
		local col = petals[(i * 2 + 1) % #petals + 1]
		flower(garden, at(x, 7.48, -31.35 + ((i % 2) * 0.2 - 0.1)), col, 0.78 + (i % 3) * 0.1, i * 0.8 + 1.5)
		if i % 3 == 1 then
			local vine = post(garden, "Vine", 1.9 + (i % 2) * 0.5, 0.28, at(x, 6.25, -30.68), W.FoliageA, Enum.Material.Grass)
			anim(vine, "Sway", 5, at(x, 7.3, -30.7), i * 0.7, 1.1)
			local tip = ball(garden, "VineTip", 0.3, at(x, 5.35 - (i % 2) * 0.45, -30.68), W.FoliageB, Enum.Material.Grass)
			anim(tip, "Sway", 7, at(x, 7.3, -30.7), i * 0.7, 1.1)
		end
	end

	-- Bird bath with shimmering water and two little visitors.
	post(garden, "BirdBathBase", 0.5, 1.7, at(-17.5, 0, -37.6), W.TileLight, Enum.Material.Marble)
	post(garden, "BirdBathStem", 2.1, 0.85, at(-17.5, 1.15, -37.6), W.TileLight, Enum.Material.Marble)
	post(garden, "BirdBathBasin", 0.32, 3.1, at(-17.5, 2.3, -37.6), W.TileLight, Enum.Material.Marble)
	local bathWater = post(garden, "BirdBathWater", 0.08, 2.55, at(-17.5, 2.5, -37.6), W.Glass, Enum.Material.Glass)
	bathWater.Transparency = 0.3
	bathWater.Reflectance = 0.3
	anim(bathWater, "Water", 0, nil, 0.7, 1.1)
	local birdA = ball(garden, "Robin", 0.62, at(-18.15, 2.88, -37.2), rgb(226, 120, 86), Enum.Material.SmoothPlastic)
	anim(birdA, "Sway", 5, at(-18.15, 2.6, -37.3) * CFrame.Angles(0, 0.6, 0), 0.4, 1.6)
	local birdB = ball(garden, "Bluebird", 0.5, at(-16.9, 2.82, -38.1), rgb(96, 160, 214), Enum.Material.SmoothPlastic)
	anim(birdB, "Sway", 6, at(-16.9, 2.6, -38.0) * CFrame.Angles(0, -0.8, 0), 2.1, 1.4)
	for _, b in { { birdA, -17.85, 3.12, -37.05 }, { birdB, -16.7, 3.02, -38.2 } } do
		local beak = ball(garden, "Beak", 0.16, at(b[2], b[3], b[4]), W.Honey)
		beak.CanQuery = false
	end

	-- Spinning lawn sprinkler; the client adds arcing water droplets.
	local sx, sz = -61.5, 19
	post(garden, "SprinklerBase", 0.5, 1.1, at(sx, 0.2, sz), W.Charcoal, Enum.Material.Metal)
	post(garden, "SprinklerPost", 0.9, 0.36, at(sx, 0.85, sz), W.Brass, Enum.Material.Metal)
	local hub = at(sx, 1.38, sz)
	local hubCap = post(garden, "SprinklerHub", 0.36, 0.74, hub, rgb(238, 180, 88), Enum.Material.Metal)
	hubCap.CanQuery = false
	local armX = roll(garden, "SprinklerArm", "X", 3.4, 0.2, hub, W.Brass, Enum.Material.Metal)
	anim(armX, "Spin", 210, hub, 0.3)
	local armZ = roll(garden, "SprinklerArm", "Z", 3.4, 0.2, hub, W.Brass, Enum.Material.Metal)
	anim(armZ, "Spin", 210, hub, 0.3)
	for _, off in { Vector3.new(1.72, 0, 0), Vector3.new(-1.72, 0, 0), Vector3.new(0, 0, 1.72), Vector3.new(0, 0, -1.72) } do
		local noz = ball(garden, "SprinklerNozzle", 0.34, CFrame.new(hub.Position + off), W.Terracotta)
		noz.CanQuery = false
		anim(noz, "Spin", 210, hub, 0.3)
	end

	-- Warm garden lanterns line the path to the glass door.
	for i, pz in { 8.2, 20.6, 33 } do
		post(garden, "LanternPole", 4.6, 0.28, at(-45.2, 2.25, pz), W.Charcoal, Enum.Material.Metal)
		post(garden, "LanternBase", 0.3, 0.6, at(-45.2, 0.1, pz), W.Charcoal, Enum.Material.Metal)
		local cap = post(garden, "LanternCap", 0.3, 0.75, at(-45.2, 4.7, pz), W.Charcoal, Enum.Material.Metal)
		cap.CanQuery = false
		local lantern = post(garden, "LanternGlow", 0.8, 0.56, at(-45.2, 4.22, pz), W.LampGlow, Enum.Material.Neon)
		lantern.CanQuery = false
		anim(lantern, "Glow", 22, nil, i * 1.3, 1.6)
	end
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
			post(r, "LightMedallion", 0.2, 4.6, at(x, H - 0.1, z), W.Cream)
			post(r, "LightRim", 0.26, 4.15, at(x, H - 0.2, z), W.Brass, Enum.Material.Metal)
			local glow = post(r, "CeilingLight", 0.3, 3.05, at(x, H - 0.32, z), W.LampGlow, Enum.Material.Neon)
			glow.CastShadow = false
			anim(glow, "Glow", 9, nil, (x * 0.13 + z * 0.07), 0.7)
			local light = Instance.new("PointLight")
			light.Color = rgb(255, 226, 188)
			light.Range = 26
			light.Brightness = 0.52
			light.Parent = glow
		end
	end

	-- Two slow ceiling fans keep the air moving.
	local function ceilingFan(x: number, z: number, phase: number)
		post(r, "FanMount", 0.35, 1.3, at(x, H - 0.18, z), W.Walnut, Enum.Material.Wood)
		post(r, "FanDownrod", 1.15, 0.32, at(x, H - 0.85, z), W.Brass, Enum.Material.Metal)
		local hubCF = at(x, H - 1.52, z)
		local motor = post(r, "FanMotor", 0.72, 1.35, hubCF, W.Walnut, Enum.Material.Wood)
		motor.CanQuery = false
		local fanLight = post(r, "FanLightGlow", 0.22, 1.05, hubCF * CFrame.new(0, -0.5, 0), W.LampGlow, Enum.Material.Neon)
		fanLight.CastShadow = false
		fanLight.CanQuery = false
		anim(fanLight, "Glow", 12, nil, phase + 0.6, 0.7)
		local fanPoint = Instance.new("PointLight")
		fanPoint.Color = rgb(255, 224, 184)
		fanPoint.Range = 20
		fanPoint.Brightness = 0.35
		fanPoint.Parent = fanLight
		for i = 0, 4 do
			local a = i * (math.pi * 2 / 5)
			local bladeCF = hubCF * CFrame.Angles(0, a, 0) * CFrame.new(2.35, 0.05, 0) * CFrame.Angles(0.12, 0, 0)
			local blade = part(r, "FanBlade", Vector3.new(3.4, 0.12, 0.92), bladeCF, W.WalnutLight, Enum.Material.Wood)
			blade.CanQuery = false
			anim(blade, "Spin", 115, hubCF, phase, 1, "Y", { PhaseOffset = 0 })
			-- Blades must spin in lockstep, so pin their shared phase directly.
			blade:SetAttribute("AnimPhase", phase)
		end
	end
	ceilingFan(-30, 12.5, 0)
	ceilingFan(18, 15, 1.8)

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
	local pole = box("CurtainPole", Vector3.new(23, 0.28, 0.28), -12, 18.2, BACK + 0.9, W.Walnut, Enum.Material.Wood)
	pole.CanQuery = false
	for _, sx in { -1, 1 } do
		ball(r, "PoleFinial", 0.56, at(-12 + sx * 11.7, 18.2, BACK + 0.9), W.Brass, Enum.Material.Metal).CanQuery = false
		for k = 0, 3 do
			local cx = -12 + sx * (8.4 + k * 0.85)
			local cz = BACK + 0.85 + (k % 2) * 0.22
			local curtain = post(r, "Curtain", 11.8, 1.25, at(cx, 12.3, cz), k % 2 == 0 and W.Curtain or W.CurtainFold, Enum.Material.Fabric)
			curtain.CanQuery = false
			anim(curtain, "Sway", 1.5, at(cx, 18.1, cz), k * 0.5 + sx * 0.3 + 0.6, 0.8)
		end
	end
	-- Warm fairy lights draped in a gentle swag across the window frame.
	local wire = {}
	for i = 0, 11 do
		local t = i / 11
		local x = -22.2 + t * 20.4
		local droop = math.sin(t * math.pi)
		local p = Vector3.new(x, 18.12 - droop * 0.6 + ((i % 2) * 0.1), BACK + 1.12)
		wire[i + 1] = at(p.X, p.Y, p.Z).Position
		local bulb = ball(r, "FairyLight", 0.36, at(p.X, p.Y - 0.18, p.Z), i % 3 == 0 and W.LampGlow or (i % 3 == 1 and rgb(255, 200, 140) or rgb(255, 234, 170)), Enum.Material.Neon)
		bulb.CanQuery = false
		bulb.CastShadow = false
		anim(bulb, "Pulse", 24, nil, i * 0.7, 1.7)
	end
	for i = 1, #wire - 1 do
		local a, b = wire[i], wire[i + 1]
		local mid = (a + b) / 2
		local cord = part(r, "FairyCord", Vector3.new(0.06, 0.06, (b - a).Magnitude + 0.05), CFrame.lookAt(mid, mid + (b - a)), W.WalnutLight)
		cord.CanQuery = false
		cord.CanCollide = false
		cord.CastShadow = false
	end
	-- A pair of potted herbs on the window sill.
	for _, sx in { -1, 1 } do
		local px, pz = -12 + sx * 6.2, BACK + 0.45
		post(r, "SillPot", 0.85, 0.95, at(px, 8.42, pz), sx < 0 and W.Terracotta or W.FridgeMint)
		post(r, "SillPotRim", 0.16, 1.08, at(px, 8.86, pz), sx < 0 and rgb(228, 146, 112) or W.FridgeTrim)
		for i = 1, 5 do
			local a = i * 1.26 + (sx > 0 and 1 or 0)
			local leaf = ellipsoid(r, "HerbLeaf", Vector3.new(0.36, 0.72, 0.28), at(px + math.cos(a) * 0.22, 9.18, pz + math.sin(a) * 0.22) * CFrame.Angles(math.sin(a) * 0.55, 0, math.cos(a) * 0.55), (i % 2 == 0) and W.FoliageB or W.FoliageA, Enum.Material.Grass)
			anim(leaf, "Sway", 8, at(px, 8.9, pz), a + sx, 1.5)
		end
	end

	-- Sun sits just outside the window so the mullions cast real window-pane shadows.
	local sunPool1 = part(r, "WindowBounce", Vector3.new(1, 1, 1), at(-12, 12.5, BACK - 1.5), W.Trim)
	sunPool1.Transparency = 1
	sunPool1.CanCollide = false
	sunPool1.CanQuery = false
	local s1 = Instance.new("SpotLight")
	s1.Color = rgb(255, 214, 162)
	s1.Face = Enum.NormalId.Back
	s1.Angle = 82
	s1.Range = 62
	s1.Brightness = 2.4
	s1.Shadows = true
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

	local function plant(x: number, z: number, s: number, phase: number)
		local rootCf = at(x, 1.9 * s, z)
		post(r, "Pot", 1.8 * s, 1.8 * s, at(x, 0.9 * s, z), rgb(212, 126, 94))
		post(r, "PotRim", 0.3 * s, 2.05 * s, at(x, 1.8 * s, z), rgb(228, 146, 112))
		post(r, "PotBand", 0.24 * s, 1.9 * s, at(x, 0.55 * s, z), W.Cream)
		post(r, "Soil", 0.1 * s, 1.65 * s, at(x, 1.88 * s, z), rgb(72, 52, 38), Enum.Material.Ground)
		local stem = post(r, "Stem", 1.9 * s, 0.22 * s, at(x, 2.75 * s, z), rgb(84, 122, 62))
		anim(stem, "Sway", 2.4, rootCf, phase, 1.0)
		for i = 1, 8 do
			local ang = i * (math.pi / 4)
			local lift = 0.45 + (i % 2) * 0.3
			local leafCf = at(x + math.cos(ang) * 0.95 * s, (3.5 + (i % 2) * 0.65) * s, z + math.sin(ang) * 0.95 * s)
				* CFrame.Angles(0, -ang, lift)
			local leaf = ellipsoid(r, "Leaf", Vector3.new(1.85, 0.22, 1.1) * s, leafCf, (i % 2 == 0) and W.FoliageB or W.FoliageA, Enum.Material.Grass)
			anim(leaf, "Sway", 4.2, rootCf, phase + i * 0.6, 1.2 + (i % 3) * 0.08)
		end
		for i = 1, 2 do
			local top = ellipsoid(r, "TopLeaf", Vector3.new(1.3 - i * 0.18, 1.7, 1.3 - i * 0.18) * s, at(x + (i == 2 and 0.25 or 0) * s, (4.35 + (i - 1) * 0.75) * s, z) * CFrame.Angles(0.15 * i, 0, 0.1), i == 1 and W.FoliageB or W.LeafDark, Enum.Material.Grass)
			anim(top, "Sway", 3.8, rootCf, phase + 2.1 + i * 0.7, 1.1)
		end
	end
	plant(-36, -26, 1.6, 0.3)
	plant(7, -27, 1, 1.4)
	plant(36, 34, 1.5, 2.2)
	plant(-36, 34, 1.3, 3.0)
	plant(10, 35, 1.1, 3.9)

	-- Hanging macrame planters drifting from the ceiling.
	local function hangingPlant(x: number, z: number, drop: number, s: number, phase: number)
		local hook = at(x, H, z)
		local py = H - drop
		local cord = post(r, "HangerCord", drop - 0.7, 0.12 * s, at(x, H - (drop - 0.7) / 2, z), W.Linen, Enum.Material.Fabric)
		cord.CanQuery = false
		anim(cord, "Sway", 1.6, hook, phase, 0.72)
		local pot = post(r, "HangerPot", 1.35 * s, 1.5 * s, at(x, py, z), W.Cream)
		anim(pot, "Sway", 1.6, hook, phase, 0.72)
		local rim = post(r, "HangerRim", 0.22 * s, 1.72 * s, at(x, py + 0.62 * s, z), W.Terracotta)
		anim(rim, "Sway", 1.6, hook, phase, 0.72)
		local soil = post(r, "HangerSoil", 0.1 * s, 1.38 * s, at(x, py + 0.7 * s, z), rgb(72, 52, 38), Enum.Material.Ground)
		anim(soil, "Sway", 1.6, hook, phase, 0.72)
		for i = 1, 7 do
			local a = i * (math.pi * 2 / 7)
			local len = (1.6 + (i % 3) * 0.7) * s
			local vine = post(r, "HangerVine", len, 0.22 * s, at(x + math.cos(a) * 0.72 * s, py + 0.5 * s - len / 2, z + math.sin(a) * 0.72 * s), (i % 2 == 0) and W.FoliageB or W.LeafDark, Enum.Material.Grass)
			vine.CanQuery = false
			anim(vine, "Sway", 3.6, hook, phase + i * 0.45, 0.85 + (i % 2) * 0.14)
			local tip = ellipsoid(r, "HangerLeaf", Vector3.new(0.62, 0.24, 0.42) * s, at(x + math.cos(a) * 0.8 * s, py + 0.45 * s - len, z + math.sin(a) * 0.8 * s) * CFrame.Angles(0, -a, -0.5), (i % 3 == 0) and W.FoliageA or W.FoliageB, Enum.Material.Grass)
			anim(tip, "Sway", 4.2, hook, phase + i * 0.45 + 0.3, 0.9)
		end
		for i = 1, 4 do
			local a = i * (math.pi / 2)
			local top = ellipsoid(r, "HangerLeaf", Vector3.new(0.95, 0.24, 0.55) * s, at(x + math.cos(a) * 0.55 * s, py + 1.1 * s, z + math.sin(a) * 0.55 * s) * CFrame.Angles(0, -a, 0.45), W.FoliageB, Enum.Material.Grass)
			anim(top, "Sway", 4.5, hook, phase + i, 1.1)
		end
	end
	hangingPlant(-30.5, 24.4, 5.2, 1.05, 0.4)
	hangingPlant(-33.5, -24.5, 4.4, 0.95, 1.8)
	hangingPlant(36.4, -24.6, 5.6, 1.1, 3.1)

	-- Floating wall shelf with books and a trailing pothos between the frames.
	local shelfCf = at(13.4, 11.4, BACK + 0.65)
	part(r, "WallShelf", Vector3.new(4.6, 0.26, 1.2), shelfCf, W.WalnutLight, Enum.Material.Wood)
	for _, off in { -1.6, 1.6 } do
		part(r, "ShelfBracket", Vector3.new(0.18, 0.85, 0.9), shelfCf * CFrame.new(off, -0.5, -0.15), W.Charcoal, Enum.Material.Metal)
	end
	for i, col in { rgb(196, 92, 86), rgb(82, 134, 174), rgb(228, 180, 76), rgb(114, 164, 122) } do
		local bw = 0.34 + (i % 2) * 0.1
		part(r, "ShelfBook", Vector3.new(bw, 1.15 - (i % 3) * 0.12, 0.85), shelfCf * CFrame.new(-1.9 + i * 0.42, 0.7 - (i % 3) * 0.06, 0.05), col)
	end
	post(r, "ShelfPot", 0.72, 0.78, shelfCf * CFrame.new(1.55, 0.48, 0.05), W.FridgeMint)
	local shelfPotPivot = shelfCf * CFrame.new(1.55, 0.82, 0.05)
	for i = 1, 5 do
		local a = i * 1.26
		local len = 1.2 + (i % 3) * 0.5
		local vine = post(r, "ShelfVine", len, 0.2, shelfCf * CFrame.new(1.55 + math.cos(a) * 0.38, 0.5 - len / 2 + (i % 2) * 0.25, 0.05 + 0.25), (i % 2 == 0) and W.FoliageB or W.LeafDark, Enum.Material.Grass)
		anim(vine, "Sway", 4, shelfPotPivot, i * 0.7, 1.05)
		local leaf = ellipsoid(r, "ShelfLeaf", Vector3.new(0.62, 0.22, 0.42), shelfCf * CFrame.new(1.55 + math.cos(a) * 0.34, 0.62 + len * 0.3, 0.05 + 0.4) * CFrame.Angles(0.6, -a, 0.4), W.FoliageA, Enum.Material.Grass)
		anim(leaf, "Sway", 5, shelfPotPivot, i * 0.7 + 0.4, 1.2)
	end
	for i = 1, 3 do
		local a = i * 2.1
		local sprig = ellipsoid(r, "ShelfLeaf", Vector3.new(0.7, 0.22, 0.42), shelfCf * CFrame.new(1.55 + math.cos(a) * 0.32, 1.05 + (i % 2) * 0.2, 0.05 + math.sin(a) * 0.32) * CFrame.Angles(math.sin(a) * 0.5, -a, 0.5), W.FoliageB, Enum.Material.Grass)
		anim(sprig, "Sway", 6, shelfPotPivot, a, 1.35)
	end

	post(r, "LampBase", 0.24, 2.1, at(-24, 0.12, -20), W.Brass, Enum.Material.Metal)
	post(r, "LampPole", 7.4, 0.24, at(-24, 3.9, -20), W.Brass, Enum.Material.Metal)
	local shade = post(r, "LampShade", 1.9, 2.8, at(-24, 8.2, -20), W.Wainscot, Enum.Material.Fabric)
	anim(shade, "Glow", 12, nil, 0.4, 0.65)
	local shadeTrim = post(r, "LampTrim", 0.2, 2.9, at(-24, 7.35, -20), W.Brass, Enum.Material.Metal)
	shadeTrim.CanQuery = false
	local lamp = Instance.new("PointLight")
	lamp.Color = rgb(255, 200, 132)
	lamp.Range = 19
	lamp.Brightness = 0.72
	lamp.Parent = shade
	local bulb = ball(r, "LampBulb", 0.7, at(-24, 7.95, -20), W.LampGlow, Enum.Material.Neon)
	bulb.CanQuery = false
	anim(bulb, "Glow", 16, nil, 0.4, 0.65)

	-- Round side table beside the couch with a lamp, vase and a warm cuppa.
	local tx, tz = -20.4, -12.6
	post(r, "SideTableBase", 0.7, 1.5, at(tx, 0.4, tz), W.Walnut, Enum.Material.Wood)
	post(r, "SideTableStem", 1.55, 0.36, at(tx, 1.15, tz), W.Walnut, Enum.Material.Wood)
	local sideTop = post(r, "SideTableTop", 0.24, 3.2, at(tx, 2.0, tz), W.OakLight, Enum.Material.Wood)
	sideTop.CanQuery = false
	post(r, "SideLampBase", 0.2, 0.9, at(tx - 0.95, 2.22, tz - 0.55), W.Brass, Enum.Material.Metal)
	post(r, "SideLampPole", 1.15, 0.2, at(tx - 0.95, 2.85, tz - 0.55), W.Brass, Enum.Material.Metal)
	local sideShade = post(r, "SideLampShade", 0.95, 1.35, at(tx - 0.95, 3.68, tz - 0.55), W.Cream, Enum.Material.Fabric)
	local sideGlow = Instance.new("PointLight")
	sideGlow.Color = rgb(255, 208, 146)
	sideGlow.Range = 13
	sideGlow.Brightness = 0.55
	sideGlow.Parent = sideShade
	anim(sideShade, "Glow", 11, nil, 1.7, 0.8)
	local sideBulb = ball(r, "SideLampBulb", 0.42, at(tx - 0.95, 3.55, tz - 0.55), W.LampGlow, Enum.Material.Neon)
	sideBulb.CanQuery = false
	anim(sideBulb, "Glow", 15, nil, 1.7, 0.8)
	post(r, "Vase", 1.05, 0.62, at(tx + 0.75, 2.65, tz + 0.3), W.TealDeep, Enum.Material.Glass)
	post(r, "VaseRim", 0.16, 0.72, at(tx + 0.75, 3.18, tz + 0.3), W.TealDeep, Enum.Material.Glass)
	local vasePivot = at(tx + 0.75, 3.0, tz + 0.3)
	for i = 1, 4 do
		local a = i * 1.6
		local fx, fz = tx + 0.75 + math.cos(a) * 0.38, tz + 0.3 + math.sin(a) * 0.38
		local stem = post(r, "VaseStem", 1.55 + (i % 2) * 0.35, 0.09, at(fx, 3.9, fz) * CFrame.Angles(math.sin(a) * 0.25, 0, math.cos(a) * 0.25), W.FoliageA, Enum.Material.Grass)
		anim(stem, "Sway", 4.5, vasePivot, a, 1.3)
		local bloom = ball(r, "VaseBloom", 0.52, at(fx + math.cos(a) * 0.2, 4.72 + (i % 2) * 0.32, fz + math.sin(a) * 0.2), i % 2 == 0 and W.FlowerPink or W.FlowerGold)
		anim(bloom, "Sway", 5.5, vasePivot, a + 0.1, 1.35)
	end
	post(r, "SideMug", 0.52, 0.52, at(tx - 0.05, 2.4, tz + 0.85), W.RoseDust)
	part(r, "SideMugHandle", Vector3.new(0.2, 0.32, 0.12), at(tx + 0.3, 2.42, tz + 0.85), W.RoseDust)
	local steamAnchor = part(r, "SteamAnchor", Vector3.new(0.2, 0.2, 0.2), at(tx - 0.05, 2.72, tz + 0.85), W.Trim)
	steamAnchor.Transparency = 1
	steamAnchor.CanCollide = false
	steamAnchor.CanQuery = false
	steamAnchor.CastShadow = false
	steamAnchor:SetAttribute("Effect", "Steam")
	part(r, "SideBook", Vector3.new(1.1, 0.18, 0.8), at(tx + 0.15, 2.22, tz - 0.95) * CFrame.Angles(0, 0.4, 0), W.CouchMain)

	-- A pair of floor poufs by the bookcases.
	for i, pz in { 29.5, 33.4 } do
		soft(r, "Pouf", Vector3.new(2.5, 1.7, 2.5), at(-29.2 + (i % 2) * 0.5, 0.85, pz), 0.8, i == 1 and W.ArmchairMain or W.CouchMain, Enum.Material.Fabric)
		post(r, "PoufButton", 0.16, 0.36, at(-29.2 + (i % 2) * 0.5, 1.7, pz), W.Cream, Enum.Material.Fabric)
	end

	-- Wall clock face and hands. The client keeps time on them.
	local face = CFrame.Angles(math.pi / 2, 0, 0)
	post(r, "ClockRim", 0.3, 3.6, at(30, 16, BACK + 0.2) * face, W.Walnut, Enum.Material.Wood)
	post(r, "ClockInner", 0.34, 3.0, at(30, 16, BACK + 0.2) * face, W.Cream)
	post(r, "ClockFace", 0.36, 2.7, at(30, 16, BACK + 0.2) * face, W.Trim)
	for i = 0, 11 do
		local a = i * (math.pi / 6)
		local tick = part(r, "ClockTick", Vector3.new(0.1, i % 3 == 0 and 0.34 or 0.2, 0.06), at(30 + math.sin(a) * 1.08, 16 + math.cos(a) * 1.08, BACK + 0.42) * CFrame.Angles(0, 0, -a), W.Charcoal)
		tick.CanQuery = false
	end
	local clockPivot = at(30, 16, BACK + 0.48)
	local hourHand = box("HourHand", Vector3.new(0.16, 0.9, 0.1), 30, 16.4, BACK + 0.48, W.Charcoal)
	anim(hourHand, "ClockHand", 0.5, clockPivot, 235, 1)
	local minuteHand = box("MinuteHand", Vector3.new(1.1, 0.14, 0.1), 30.5, 16, BACK + 0.5, W.Charcoal)
	anim(minuteHand, "ClockHand", 6, clockPivot, 40, 1)
	local clockHub = ball(r, "ClockHub", 0.32, clockPivot, W.Brass, Enum.Material.Metal)
	clockHub.CanQuery = false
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
		ball(mum, "Earring", 0.2, o(sx * 0.98, 5.02, -0.05), W.Brass, Enum.Material.Metal).CanQuery = false
	end
	for _, sx in { -1, 1 } do
		part(mum, "MouthSeg", Vector3.new(0.24, 0.07, 0.08), o(sx * 0.11, 4.82, -0.9), rgb(186, 78, 88)).CanQuery = false
	end
	ball(mum, "HairFlower", 0.42, o(0.58, 6.62, 0.16), W.RoseDust).CanQuery = false
	ball(mum, "HairFlowerHeart", 0.2, o(0.58, 6.62, -0.02), W.FlowerGold).CanQuery = false
	ball(mum, "ApronHeart", 0.26, o(0, 3.62, -0.64), W.RoseDust).CanQuery = false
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
		anim(water, "Water", 0, nil, 0, 1.3)
		for i, b in { { 0.3, 0.2 }, { -0.4, 0.3 }, { 0, -0.4 }, { 0.6, -0.3 }, { -0.6, -0.2 }, { 0.2, 0.55 } } do
			local bub = ball(bucket, "Bubble", 0.34 + (i % 3) * 0.11, spot * CFrame.new(b[1], 2.22, b[2]), W.Trim)
			bub:SetAttribute("BaseY", ORIGIN.Y + 2.22)
			bub:SetAttribute("Phase", i * 1.1)
			bub.CanQuery = false
		end
		for _, sx in { -1, 1 } do
			local handle = post(bucket, "Handle", 1.3, 0.12, spot * CFrame.new(sx * 1.2, 2.6, 0) * CFrame.Angles(0, 0, sx * 0.35), W.Chrome, Enum.Material.Metal)
			anim(handle, "Sway", 2.2, spot * CFrame.new(sx * 1.2, 3.15, 0), sx * 0.8, 1.1)
		end
		local grip = part(bucket, "Grip", Vector3.new(2, 0.2, 0.2), spot * CFrame.new(0, 3.2, 0), W.Chrome, Enum.Material.Metal)
		anim(grip, "Bob", 0.05, nil, 0.5, 1.1)
		-- A bar of soap and a scrub brush resting against the bucket.
		soft(bucket, "Soap", Vector3.new(0.9, 0.34, 0.55), spot * CFrame.new(1.55, 0.2, 0.4) * CFrame.Angles(0, 0.4, 0), 0.15, W.FlowerPink)
		post(bucket, "BrushHandle", 1.5, 0.22, spot * CFrame.new(-1.45, 0.35, 0.5) * CFrame.Angles(0, 0.5, 1.25), W.OakLight, Enum.Material.Wood)
		soft(bucket, "BrushHead", Vector3.new(0.9, 0.34, 0.5), spot * CFrame.new(-1.95, 0.17, 0.62) * CFrame.Angles(0, 0.5, 0), 0.12, W.Brass, Enum.Material.Metal)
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
		p:SetAttribute("Anim", "Wobble")
		p:SetAttribute("AnimAmp", kind == "Sock" and 3.5 or 2.2)
		p:SetAttribute("AnimSpeed", kind == "Sock" and 1.5 or 2.0)
		p:SetAttribute("AnimPhase", nextClutter * 1.3)
	end
end

return WorldBuilder