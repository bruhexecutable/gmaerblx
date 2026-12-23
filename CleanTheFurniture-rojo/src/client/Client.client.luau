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
local bubbleData = {}
for _, child in world:GetChildren() do
	if child.Name == "Bucket" then
		table.insert(pails, child:WaitForChild("Pail") :: BasePart)
		for _, sub in child:GetChildren() do
			if sub.Name == "Bubble" and sub:IsA("BasePart") then
				table.insert(bubbleData, {
					part = sub,
					baseY = (sub:GetAttribute("BaseY") :: number?) or sub.Position.Y,
					phase = (sub:GetAttribute("Phase") :: number?) or (#bubbleData * 0.9),
					size = sub.Size.X,
				})
			end
		end
	end
end

local mumModel = world:FindFirstChild("Mum")
local mumBase = mumModel and mumModel:GetPivot()
local mumTalk = -100
local mumCheer = -100
local mumHead = mumModel and mumModel:FindFirstChild("Head")
local mumBubble = mumHead and mumHead:FindFirstChild("Bubble")
local mumLabel = mumBubble and mumBubble:FindFirstChild("Text")
if mumLabel and mumLabel:IsA("TextLabel") then
	mumLabel:GetPropertyChangedSignal("Text"):Connect(function()
		mumTalk = os.clock()
	end)
end
-- =====================================================================
-- Mum's temper / horror state
-- =====================================================================
local WRATH_BLACKOUT, WRATH_END = 0.62, 2.55
local dread = 0
local moodAnger, moodShare, moodStage, moodLeft = 0, 0, 0, Config.ROUND_SECONDS
local wrathActive = false
local wrathStart = 0
local wrathCamPos, wrathLook = Vector3.zero, Vector3.new(0, 0, -1)
local outcome: string? = nil
local outcomeAt = 0
local scoldFlicker = 0
local lightning, lightningAt = 0, 0
local heartPulse, beatTimer, ambientTimer = 0, 0, 0
local savedWalk: number? = nil
local savedJumpH: number? = nil
local savedJumpP: number? = nil
local mumWalkX, mumWalkZ, mumFloorY = 0, 0, 0
local mumHomeX, mumHomeZ, homeYaw, mumYaw = 0, 0, 0, 0

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function smoothRange(a: number, b: number, x: number): number
	local t = clamp01((x - a) / (b - a))
	return t * t * (3 - 2 * t)
end

local function lerpNum(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function angleDelta(from: number, to: number): number
	return math.atan2(math.sin(to - from), math.cos(to - from))
end

local mumArms, mumBuns, mumBrows, mumMouths, mumEyes = {}, {}, {}, {}, {}
local ragePupils = {}
local rageGlow = Instance.new("PointLight")
rageGlow.Name = "RageGlow"
rageGlow.Color = Color3.fromRGB(255, 52, 38)
rageGlow.Range = 12
rageGlow.Brightness = 0
rageGlow.Enabled = false
rageGlow.Shadows = false
rageGlow.Parent = mumHead or mumModel
if mumModel and mumBase then
	homeYaw = math.atan2(-mumBase.LookVector.X, -mumBase.LookVector.Z)
	mumHomeX, mumHomeZ = mumBase.Position.X, mumBase.Position.Z
	mumWalkX, mumWalkZ, mumFloorY = mumHomeX, mumHomeZ, mumBase.Position.Y - 5.25
	mumYaw = homeYaw
	for _, d in mumModel:GetDescendants() do
		if d:IsA("BasePart") then
			local rel = mumBase:ToObjectSpace(d.CFrame)
			local n = d.Name
			if n == "Sleeve" or n == "Arm" or n == "Hand" then
				table.insert(mumArms, { part = d, base = rel, sx = rel.Position.X >= 0 and 1 or -1 })
			elseif n == "Bun" or n == "HairFlower" or n == "HairFlowerHeart" then
				table.insert(mumBuns, { part = d, base = rel })
			elseif n == "Brow" then
				table.insert(mumBrows, { part = d, base = rel })
			elseif n == "MouthSeg" then
				table.insert(mumMouths, { part = d, base = rel, sx = rel.Position.X >= 0 and 1 or -1 })
			elseif n == "Eye" then
				table.insert(mumEyes, { base = rel, sx = rel.Position.X >= 0 and 1 or -1 })
			end
		end
	end
	-- Glowing rage pupils that appear in front of her eyes as she gets angrier.
	for _, e in mumEyes do
		local pupil = Instance.new("Part")
		pupil.Name = "RagePupil"
		pupil.Shape = Enum.PartType.Ball
		pupil.Size = Vector3.new(0.2, 0.2, 0.2)
		pupil.Color = Color3.fromRGB(255, 64, 44)
		pupil.Material = Enum.Material.Neon
		pupil.Anchored = true
		pupil.CanCollide = false
		pupil.CanQuery = false
		pupil.CastShadow = false
		pupil.Transparency = 1
		pupil.Parent = mumModel
		table.insert(ragePupils, { part = pupil, sx = e.sx, rel = e.base.Position })
	end
end

local function animateMum(now: number, dt: number)
	if not (mumModel and mumBase) then
		return
	end
	local talkAge = now - mumTalk
	local cheerAge = now - mumCheer
	local excite = (talkAge >= 0 and talkAge < 5) and math.exp(-talkAge * 2.2) or 0
	local cheer = (cheerAge >= 0 and cheerAge < 6) and math.exp(-cheerAge * 1.6) or 0
	local anger = clamp01((dread - 0.14) / 0.62)
	local creepy = clamp01((dread - 0.34) / 0.42)
	local happy = 1 - anger
	local wrath = if wrathActive then 1 else 0
	local elapsed = if wrathActive then (now - wrathStart) else -1
	local lunge = elapsed >= WRATH_BLACKOUT and elapsed < WRATH_END

	local posX, posY, posZ, yaw, roll, lift = mumWalkX, mumFloorY, mumWalkZ, mumYaw, 0, 0

	if lunge then
		-- Jump-scare: she snaps right in front of the camera, trembles, then darts away.
		local look = wrathLook
		local dist
		if elapsed < 2.1 then
			local t = clamp01((elapsed - WRATH_BLACKOUT) / 0.43)
			local ease = 1 - (1 - t) ^ 3
			dist = 7.4 - 4.5 * ease
		else
			local t = clamp01((elapsed - 2.1) / 0.45)
			dist = 2.9 + 5.0 * t * t
		end
		posX = wrathCamPos.X + look.X * dist
		posY = wrathCamPos.Y + look.Y * dist - 5.25
		posZ = wrathCamPos.Z + look.Z * dist
		yaw = math.atan2(look.X, look.Z)
		local shake = 0.05 + 0.08 * clamp01((elapsed - WRATH_BLACKOUT) / 0.4)
		posX += math.noise(now * 38, 2.2) * shake
		posY += math.noise(now * 38, 5.5) * shake * 0.7
		posZ += math.noise(now * 38, 9.9) * shake
		yaw += math.noise(now * 17, 1.1) * 0.16
		roll = math.noise(now * 21, 7.2) * 0.2 + math.sin(now * 33) * 0.045
		lift = 0
	elseif not wrathActive then
		-- Normal play: she watches you, creeps closer when furious, drifts home when calm.
		local camPos = camera.CFrame.Position
		local dx, dz = camPos.X - mumWalkX, camPos.Z - mumWalkZ
		local dist = math.sqrt(dx * dx + dz * dz)
		local creep = clamp01((dread - 0.55) / 0.36)
		if creep > 0.02 and dist > 4.8 then
			local stepDist = math.min(dist - 4.8, (0.5 + 1.7 * creep) * dt)
			mumWalkX += dx / math.max(dist, 0.001) * stepDist
			mumWalkZ += dz / math.max(dist, 0.001) * stepDist
		else
			local hx, hz = mumHomeX - mumWalkX, mumHomeZ - mumWalkZ
			local hd = math.sqrt(hx * hx + hz * hz)
			if hd > 0.02 then
				local back = math.min(hd, 2.8 * dt)
				mumWalkX += hx / hd * back
				mumWalkZ += hz / hd * back
			end
		end
		local targetYaw = homeYaw
		local tracking = clamp01((dread - 0.2) / 0.28)
		if tracking > 0.01 and dist > 0.5 then
			local faceAngle = math.atan2(-dx, -dz)
			targetYaw = homeYaw + angleDelta(homeYaw, faceAngle) * tracking
		end
		mumYaw += angleDelta(mumYaw, targetYaw) * math.min(1, dt * (1.1 + 2.8 * tracking))

		local bob = math.sin(now * 1.3) * 0.025 * happy
		local hop = (math.abs(math.sin((now - mumTalk) * 8)) * 0.16 * excite + math.abs(math.sin((now - mumCheer) * 9)) * 0.3 * cheer) * happy
		local yawOsc = (math.sin(now * 0.7) * 0.035 + math.sin((now - mumTalk) * 4) * 0.05 * excite + math.sin((now - mumCheer) * 5) * 0.1 * cheer) * happy
		local tremble = anger * 0.028
		local twitch = 0
		if dread > 0.5 then
			twitch = math.noise(now * 7.5, 3.7) * 0.13 * clamp01((dread - 0.5) / 0.3)
		end
		posX, posY, posZ = mumWalkX, mumFloorY, mumWalkZ
		posX += math.noise(now * 26, 1.7) * tremble
		posZ += math.noise(now * 26, 8.3) * tremble
		yaw = mumYaw + yawOsc + twitch + math.noise(now * 22, 4.4) * tremble * 2.0
		roll = math.sin(now * 0.95) * 0.012 * happy + math.noise(now * 18, 6.1) * tremble * 1.8 + twitch * 0.55
		lift = bob + hop
	else
		-- Blackout before the scare: she waits at home in the dark.
		posX, posY, posZ, yaw, roll, lift = mumHomeX, mumFloorY, mumHomeZ, homeYaw, 0, 0
	end

	local rootCF = CFrame.new(posX, posY + lift, posZ) * CFrame.Angles(0, yaw, roll)
	mumModel:PivotTo(rootCF)

	local talk = math.min(1, math.max(excite, cheer)) * happy
	local deep = clamp01(math.max(anger, wrath))
	for _, a in mumArms do
		local sx = a.sx
		local idle = 0.1 + 0.05 * math.sin(now * 1.2 + sx * 1.4)
		local raised = 2.0 + math.sin(now * 12 + sx * 0.8) * 0.38
		local raise = idle + (raised - idle) * cheer * happy
		if anger > 0 then
			local angryTarget = 0.95 + 0.1 * math.sin(now * 26 + sx)
			if wrath > 0 then
				angryTarget = 2.35 + 0.25 * math.sin(now * 31 + sx * 1.3)
			end
			raise = raise + (angryTarget - raise) * anger
		end
		local swing = (math.sin(now * 1.1 + sx) * 0.06 + math.sin(now * 10 + sx * 2) * 0.14 * cheer) * happy
			+ math.noise(now * 24, sx * 3.3) * 0.12 * anger
		local shoulder = CFrame.new(sx * 1.25, -1.25, 0)
		local localCF = shoulder * CFrame.Angles(swing, 0, sx * raise) * shoulder:Inverse() * a.base
		a.part.CFrame = rootCF * localCF
	end
	for _, b in mumBuns do
		local bounce = (math.abs(math.sin((now - mumTalk) * 8)) * 0.13 * excite + math.abs(math.sin((now - mumCheer) * 9)) * 0.22 * cheer) * happy
			+ math.sin(now * 1.3 + 0.6) * 0.015
			+ math.noise(now * 27, 4.8) * 0.06 * anger
		b.part.CFrame = rootCF * (b.base + Vector3.new(0, bounce, 0))
	end
	for _, b in mumBrows do
		local sx = if b.base.Position.X >= 0 then 1 else -1
		local browLift = (0.04 + 0.12 * talk + math.sin(now * 2.2 + b.base.Position.X) * 0.015) * happy - 0.19 * anger - 0.05 * wrath
		local ang = sx * (0.12 + 0.68 * anger + 0.26 * wrath)
		local dx = -sx * 0.05 * anger
		b.part.CFrame = rootCF * (b.base + Vector3.new(dx, browLift, -0.04 * anger)) * CFrame.Angles(0, 0, ang)
	end
	local smile = (0.26 + 0.05 * math.sin((now - mumTalk) * 10) * excite + 0.12 * cheer) * (1 - deep)
	local frown = -(0.68 + 0.3 * wrath)
	for _, m in mumMouths do
		local sx = m.sx
		local ang = sx * (smile + frown * deep)
		local yOff = -0.075 * deep - 0.04 * wrath + math.sin(now * 30) * 0.012 * deep
		local xOff = sx * (0.02 * deep) + math.noise(now * 24, sx * 2.2) * 0.02 * deep
		m.part.CFrame = rootCF * (m.base + Vector3.new(xOff, yOff, 0)) * CFrame.Angles(0, 0, ang)
	end
	local eyeAmt = clamp01(math.max(creepy, wrath))
	for _, p in ragePupils do
		local wig = 0.02 * math.noise(now * 18, p.sx * 3.1) * deep
		local size = 0.21 + 0.045 * eyeAmt + 0.045 * wrath + (wrath * 0.025 * math.sin(now * 40 + p.sx))
		p.part.Size = Vector3.new(size, size, size)
		p.part.CFrame = rootCF * CFrame.new(p.rel.X + p.sx * wig, p.rel.Y, p.rel.Z - 0.065 - 0.02 * eyeAmt + p.sx * wig)
		p.part.Transparency = if eyeAmt <= 0.02 then 1 else (1 - math.clamp(eyeAmt * 1.15, 0, 0.94))
		p.part.Color = Color3.fromRGB(255, 70, 48):Lerp(Color3.fromRGB(255, 232, 200), 0.18 + 0.55 * wrath + 0.16 * math.sin(now * 30))
	end
	rageGlow.Enabled = eyeAmt > 0.1 or wrathActive
	rageGlow.Brightness = eyeAmt * 2.2 + wrath * 8.5 + (if wrathActive then 1.2 * (0.5 + 0.5 * math.sin(now * 28)) else 0)
	rageGlow.Range = 12 + 18 * wrath
end

for _, old in Lighting:GetChildren() do
	if old:IsA("PostEffect") or old:IsA("Atmosphere") or old:IsA("Sky") then
		old:Destroy()
	end
end

Lighting.ClockTime = 16.35
Lighting.GeographicLatitude = 28
Lighting.Brightness = 2
Lighting.Ambient = Color3.fromRGB(92, 88, 102)
Lighting.OutdoorAmbient = Color3.fromRGB(158, 146, 136)
Lighting.ExposureCompensation = -0.3
Lighting.EnvironmentDiffuseScale = 0.55
Lighting.EnvironmentSpecularScale = 0.9
Lighting.ShadowSoftness = 0.22
Lighting.GlobalShadows = true
Lighting.FogColor = Color3.fromRGB(236, 196, 150)
Lighting.FogStart = 160
Lighting.FogEnd = 900

local function effect(class: string, props: { [string]: any }): Instance
	local e = Instance.new(class)
	for k, value in props do
		(e :: any)[k] = value
	end
	e.Parent = Lighting
	return e
end

effect("Sky", { SunAngularSize = 11, MoonAngularSize = 9, StarCount = 600 })
local atmos = effect("Atmosphere", {
	Density = 0.3,
	Offset = 0.12,
	Color = Color3.fromRGB(248, 214, 176),
	Decay = Color3.fromRGB(226, 166, 128),
	Glare = 0.3,
	Haze = 1.5,
}) :: Atmosphere
local sunRays = effect("SunRaysEffect", { Intensity = 0.14, Spread = 0.8 }) :: SunRaysEffect
local grade = effect("ColorCorrectionEffect", {
	Saturation = 0.16,
	Contrast = 0.14,
	Brightness = -0.01,
	TintColor = Color3.fromRGB(255, 246, 234),
}) :: ColorCorrectionEffect
local bloom = effect("BloomEffect", { Intensity = 0.34, Size = 22, Threshold = 1.18 }) :: BloomEffect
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

-- =====================================================================
-- Ambience animator: everything tagged with an "Anim" attribute moves.
-- The server marks props ("Sway", "Bob", "Spin", "ClockHand", "Wobble",
-- "Pulse", "Glow", "Water", "TV", "Washer") and this brings them to life.
-- =====================================================================
local ambience: { any } = {}
local seenAnim: { [Instance]: boolean } = setmetatable({}, { __mode = "k" })
local specialSeen: { [Instance]: boolean } = setmetatable({}, { __mode = "k" })
local tvShows: { any } = {}
local washers: { any } = {}
local RAD = math.pi / 180

local function setupTV(screen: BasePart)
	if specialSeen[screen] then
		return
	end
	specialSeen[screen] = true

	local gui = Instance.new("SurfaceGui")
	gui.Name = "TVShow"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 56
	gui.LightInfluence = 0
	gui.Brightness = 1.2
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = screen

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BorderSizePixel = 0
	bg.ClipsDescendants = true
	bg.Parent = gui
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 158, 120)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(146, 98, 206)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(42, 72, 158)),
	})
	grad.Rotation = 20
	grad.Parent = bg

	local function shape(parent: Instance, name: string, pos: Vector2, size: Vector2, color: Color3, roundness: number?, z: number?): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(pos.X, pos.Y)
		f.Size = UDim2.fromScale(size.X, size.Y)
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		if z then
			f.ZIndex = z
		end
		f.Parent = parent
		if roundness then
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(roundness, 0)
			c.Parent = f
		end
		return f
	end

	local sun = shape(bg, "TVSun", Vector2.new(0.72, 0.28), Vector2.new(0.22, 0.42), Color3.fromRGB(255, 228, 130), 0.5, 2)
	local cloudA = shape(bg, "TVCloud", Vector2.new(0.2, 0.22), Vector2.new(0.26, 0.11), Color3.fromRGB(255, 244, 236), 0.5, 3)
	local cloudB = shape(bg, "TVCloud", Vector2.new(0.55, 0.44), Vector2.new(0.2, 0.09), Color3.fromRGB(255, 236, 228), 0.5, 3)
	local hillA = shape(bg, "TVHill", Vector2.new(0.22, 0.95), Vector2.new(0.8, 0.52), Color3.fromRGB(52, 150, 152), 0.5, 4)
	local hillB = shape(bg, "TVHill", Vector2.new(0.8, 0.98), Vector2.new(0.78, 0.46), Color3.fromRGB(84, 176, 110), 0.5, 5)
	local star = shape(bg, "TVStar", Vector2.new(0.12, 0.6), Vector2.new(0.075, 0.135), Color3.fromRGB(255, 248, 214), 0.3, 6)
	local ticker = shape(bg, "TVTicker", Vector2.new(0.5, 0.94), Vector2.new(1, 0.12), Color3.fromRGB(28, 30, 52), 0, 7)
	local stripes = {}
	for i = 0, 4 do
		stripes[i + 1] = shape(ticker, "TVStripe", Vector2.new(0.1 + i * 0.24, 0.5), Vector2.new(0.11, 0.42), (i % 2 == 0) and Color3.fromRGB(255, 214, 120) or Color3.fromRGB(255, 138, 122), 0.4, 8)
	end

	local light = Instance.new("SurfaceLight")
	light.Face = Enum.NormalId.Back
	light.Range = 18
	light.Angle = 120
	light.Brightness = 1.05
	light.Color = Color3.fromRGB(130, 180, 255)
	light.Parent = screen

	table.insert(tvShows, {
		screen = screen,
		grad = grad,
		sun = sun,
		cloudA = cloudA,
		cloudB = cloudB,
		hillA = hillA,
		hillB = hillB,
		star = star,
		ticker = ticker,
		stripes = stripes,
		light = light,
		phase = math.random() * 10,
		baseColors = {
			grad = { grad.Color.Keypoints[1].Value, grad.Color.Keypoints[2].Value, grad.Color.Keypoints[3].Value },
			sun = sun.BackgroundColor3,
			cloudA = cloudA.BackgroundColor3,
			cloudB = cloudB.BackgroundColor3,
			hillA = hillA.BackgroundColor3,
			hillB = hillB.BackgroundColor3,
			star = star.BackgroundColor3,
			ticker = ticker.BackgroundColor3,
			stripes = { stripes[1].BackgroundColor3, stripes[2].BackgroundColor3 },
		},
	})
end

local function setupWasher(glass: BasePart)
	if specialSeen[glass] then
		return
	end
	specialSeen[glass] = true
	local model = glass:FindFirstAncestor("Washer")
	local dir = model and (model:GetAttribute("CamDir") :: Vector3?) or Vector3.new(0, 0, 1)
	dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude < 0.01 then
		dir = Vector3.new(0, 0, 1)
	end
	dir = dir.Unit

	local anchor = Instance.new("Part")
	anchor.Name = "WasherSuds"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1.3, 1.3, 0.2)
	anchor.CFrame = CFrame.lookAt(glass.Position + dir * 0.16, glass.Position + dir * 2)
	anchor.Parent = workspace

	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(244, 252, 255), Color3.fromRGB(176, 226, 252))
	e.LightEmission = 0.3
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.45, 0.34),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(0.45, 0.9)
	e.Speed = NumberRange.new(0.15, 0.85)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-70, 70)
	e.Rate = 9
	e.ZOffset = 0.3
	e.Parent = anchor

	table.insert(washers, {
		glass = glass,
		anchor = anchor,
		emitter = e,
		baseColor = glass.Color,
		phase = math.random() * 10,
	})
end

local function setupEffect(anchor: BasePart)
	if specialSeen[anchor] then
		return
	end
	local kind = anchor:GetAttribute("Effect")
	if kind ~= "Steam" then
		return
	end
	specialSeen[anchor] = true
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 250, 244), Color3.fromRGB(232, 234, 242))
	e.LightEmission = 0.08
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.5, 0.3),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.82),
		NumberSequenceKeypoint.new(0.4, 0.62),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(1.4, 2.4)
	e.Speed = NumberRange.new(0.22, 0.5)
	e.SpreadAngle = Vector2.new(10, 10)
	e.Acceleration = Vector3.new(0.15, 0.7, 0.05)
	e.Rate = 5
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-25, 25)
	e.Parent = anchor
end

local function registerAnim(part: BasePart)
	if seenAnim[part] then
		return
	end
	local kind = part:GetAttribute("Anim")
	if type(kind) ~= "string" then
		return
	end
	if kind == "TV" then
		setupTV(part)
		return
	elseif kind == "Washer" then
		setupWasher(part)
		return
	end
	seenAnim[part] = true

	local amp = (part:GetAttribute("AnimAmp") :: number?) or 1
	local phase = (part:GetAttribute("AnimPhase") :: number?) or (part.Position.X * 0.37 + part.Position.Z * 0.53 + part.Position.Y * 0.11)
	local speed = (part:GetAttribute("AnimSpeed") :: number?) or 1
	local axis = (part:GetAttribute("AnimAxis") :: string?) or "Y"
	local piv = (part:GetAttribute("AnimPivot") :: CFrame?) or part.CFrame
	local parts = { { part = part, base = part.CFrame } }

	local entry: any = {
		kind = kind,
		part = part,
		parts = parts,
		amp = amp,
		phase = phase,
		speed = speed,
		axis = axis,
		pivot = piv,
		pivotInv = piv:Inverse(),
		dead = false,
	}
	if kind == "Wobble" then
		for _, d in part:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(parts, { part = d, base = d.CFrame })
			end
		end
		entry.center = part.Position
	elseif kind == "Glow" then
		local lights = {}
		for _, c in part:GetChildren() do
			if c:IsA("PointLight") or c:IsA("SpotLight") or c:IsA("SurfaceLight") then
				table.insert(lights, { light = c, base = c.Brightness })
			end
		end
		entry.lights = lights
		entry.baseColor = part.Color
		entry.dim = Color3.new(part.Color.R * 0.7, part.Color.G * 0.66, part.Color.B * 0.58)
		entry.hot = part.Color:Lerp(Color3.new(1, 1, 1), 0.28)
	elseif kind == "Pulse" then
		entry.baseSize = part.Size
	elseif kind == "Water" then
		entry.baseTransparency = part.Transparency
		entry.baseReflectance = part.Reflectance
	end
	part.AncestryChanged:Connect(function()
		if not part:IsDescendantOf(workspace) then
			entry.dead = true
		end
	end)
	table.insert(ambience, entry)
end

local function scanAnimations(container: Instance)
	for _, d in container:GetDescendants() do
		if d:IsA("BasePart") then
			if d:GetAttribute("Anim") then
				registerAnim(d)
			end
			if d:GetAttribute("Effect") then
				setupEffect(d)
			end
		end
	end
end
scanAnimations(world)

-- Every light that isn't driven by a Glow/TV/Washer animator gets dimmed and
-- flickered by the horror grade (the window "sun pool" fades out as night falls).
local worldLights = {}
do
	for _, d in world:GetDescendants() do
		if d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight") then
			local p = d.Parent
			local k = (p and p:IsA("BasePart")) and p:GetAttribute("Anim") or nil
			if d.Name ~= "RageGlow" and k ~= "Glow" and k ~= "TV" and k ~= "Washer" then
				table.insert(worldLights, { light = d, base = d.Brightness, phase = #worldLights * 1.37 + 0.6 })
			end
		end
	end
end

world.DescendantAdded:Connect(function(d)
	if d:IsA("BasePart") then
		task.defer(function()
			if d.Parent == nil then
				return
			end
			if d:GetAttribute("Anim") then
				registerAnim(d)
			end
			if d:GetAttribute("Effect") then
				setupEffect(d)
			end
		end)
		d:GetAttributeChangedSignal("Anim"):Connect(function()
			if d:GetAttribute("Anim") then
				registerAnim(d)
			end
		end)
	end
end)

local function stepAmbience(now: number)
	for i = #ambience, 1, -1 do
		local e = ambience[i]
		if e.dead or not e.part:IsDescendantOf(workspace) then
			table.remove(ambience, i)
			continue
		end
		local kind = e.kind
		local amp, phase, speed = e.amp, e.phase, e.speed

		if kind == "Sway" then
			local a = math.rad(amp) * math.sin(now * (0.9 + speed * 0.55) + phase)
			local b = math.rad(amp) * 0.42 * math.sin(now * (1.35 + speed * 0.6) + phase * 1.7 + 1.1)
			local rot
			if e.axis == "X" then
				rot = CFrame.Angles(a, 0, b)
			elseif e.axis == "Z" then
				rot = CFrame.Angles(0, b, a)
			else
				rot = CFrame.Angles(b, a, b * 0.55)
			end
			local delta = e.pivot * rot * e.pivotInv
			for _, p in e.parts do
				p.part.CFrame = delta * p.base
			end
		elseif kind == "Bob" then
			local delta = CFrame.new(0, amp * math.sin(now * (1.2 + speed * 0.7) + phase), 0)
			for _, p in e.parts do
				p.part.CFrame = delta * p.base
			end
		elseif kind == "Spin" then
			local ang = math.rad(amp * now) + phase
			local rot
			if e.axis == "X" then
				rot = CFrame.Angles(ang, 0, 0)
			elseif e.axis == "Z" then
				rot = CFrame.Angles(0, 0, ang)
			else
				rot = CFrame.Angles(0, ang, 0)
			end
			local delta = e.pivot * rot * e.pivotInv
			for _, p in e.parts do
				p.part.CFrame = delta * p.base
			end
		elseif kind == "ClockHand" then
			local ang = -(math.rad(amp * now) + phase)
			local delta = e.pivot * CFrame.Angles(0, 0, ang) * e.pivotInv
			for _, p in e.parts do
				p.part.CFrame = delta * p.base
			end
		elseif kind == "Wobble" then
			local w = now * speed
			local ax = math.rad(amp) * math.sin(w * 1.8 + phase) * 0.75
			local ay = math.rad(amp) * 0.65 * math.sin(w * 1.15 + phase * 0.7)
			local az = math.rad(amp) * math.sin(w * 2.05 + phase + 1) * 0.85
			local c = e.center
			local delta = CFrame.new(c)
				* CFrame.Angles(ax, ay, az)
				* CFrame.new(-c.X, -c.Y + 0.05 + 0.05 * math.sin(w * 2.2 + phase), -c.Z)
			for _, p in e.parts do
				p.part.CFrame = delta * p.base
			end
		elseif kind == "Glow" then
			local s = math.sin(now * (0.75 + speed * 0.9) + phase)
			local angry = clamp01((dread - 0.16) / 0.62)
			local dim = 1 - 0.4 * dread
			local fl = 1
			if dread > 0.24 then
				local n = math.noise(now * (8 + 12 * angry) + phase * 7.31, phase * 3.1 + 1.7)
				fl = 1 - clamp01((n - 0.22) / 0.42) * (0.25 + 0.72 * angry)
			end
			if wrathActive then
				fl *= 0.22
			end
			if scoldFlicker > 0.05 then
				fl *= 1 - math.min(1, scoldFlicker * 1.5) * (0.55 + 0.45 * math.abs(math.sin(now * 34 + phase)))
			end
			for _, l in e.lights do
				l.light.Brightness = l.base * (1 + amp * 0.01 * s) * dim * fl
			end
			local k = math.clamp(s, -1, 1) * 0.26
			local col = (e.baseColor :: Color3):Lerp(k >= 0 and e.hot or e.dim, math.abs(k))
			local redMix = clamp01((dread - 0.3) / 0.45) * 0.9
			if redMix > 0 then
				col = col:Lerp(Color3.fromRGB(255, 62, 44), redMix)
			end
			e.part.Color = col
		elseif kind == "Pulse" then
			local s = 1 + amp * 0.01 * math.sin(now * (1.2 + speed) + phase)
			local base = e.baseSize :: Vector3
			e.part.Size = Vector3.new(base.X * s, base.Y * s, base.Z * s)
		elseif kind == "Water" then
			e.part.Transparency = math.clamp(e.baseTransparency + 0.07 * math.sin(now * 1.7 * speed + phase), 0, 1)
			e.part.Reflectance = math.clamp(e.baseReflectance + 0.12 * math.sin(now * 1.15 * speed + phase + 1), 0, 1)
		end
	end

	for _, tv in tvShows do
		if not tv.screen:IsDescendantOf(workspace) then
			continue
		end
		local t = now + tv.phase
		tv.grad.Rotation = (t * 13) % 360
		tv.grad.Offset = Vector2.new(math.sin(t * 0.37) * 0.14, 0)
		tv.sun.Position = UDim2.fromScale(0.7 + math.sin(t * 0.5) * 0.05, 0.3 + math.sin(t * 1.3) * 0.04)
		local sunPulse = 1 + 0.09 * math.sin(t * 2.1)
		tv.sun.Size = UDim2.fromScale(0.22 * sunPulse, 0.42 * sunPulse)
		local hop = math.abs(math.sin(t * 3.4))
		tv.star.Position = UDim2.fromScale(-0.08 + ((t * 0.15) % 1.3), 0.72 - hop * 0.36 + math.sin(t * 1.1) * 0.05)
		tv.star.Size = UDim2.fromScale(0.075, 0.135)
		tv.star.Rotation = (t * 85) % 360
		tv.hillA.Position = UDim2.fromScale(0.2 + math.sin(t * 0.6) * 0.06, 0.95)
		tv.hillB.Position = UDim2.fromScale(0.8 + math.sin(t * 0.5 + 2) * 0.06, 0.98)
		tv.cloudA.Position = UDim2.fromScale(((t * 0.035) % 1.45) - 0.2, 0.2 + math.sin(t * 0.7) * 0.03)
		tv.cloudB.Position = UDim2.fromScale(((t * 0.024 + 0.5) % 1.45) - 0.2, 0.44 + math.sin(t * 0.6 + 1) * 0.03)
		for i, s in tv.stripes do
			s.Position = UDim2.fromScale(((t * 0.45 + i * 0.27) % 1.35) - 0.15, 0.5)
		end
		tv.light.Brightness = 1.0 * (0.85 + 0.15 * math.sin(t * 9.3) * math.sin(t * 2.7))
		tv.light.Color = Color3.fromRGB(120, 170, 255):Lerp(Color3.fromRGB(255, 190, 140), 0.5 + 0.5 * math.sin(t * 0.45))
		tv.screen.Color = tv.screen.Color:Lerp(tv.light.Color, 0.08)

		-- Horror override: the cheerful cartoon is replaced by a red, glitching face.
		local tvHorror = clamp01((dread - 0.46) / 0.2)
		if wrathActive then
			tvHorror = 1
		end
		if tvHorror > 0.01 then
			local bc = tv.baseColors
			local flick = 0.5 + 0.5 * math.sin(t * (17 + 9 * tvHorror)) * math.sin(t * 5.3 + 1.2)
			local c0 = bc.grad[1]:Lerp(Color3.fromRGB(96, 0, 0), tvHorror)
			local c1 = bc.grad[2]:Lerp(Color3.new(0, 0, 0), tvHorror)
			local c2 = bc.grad[3]:Lerp(Color3.fromRGB(34, 0, 4), tvHorror)
			tv.grad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, c0),
				ColorSequenceKeypoint.new(0.45, c1),
				ColorSequenceKeypoint.new(1, c2),
			})
			tv.grad.Rotation = ((t * 13) % 360) + math.noise(t * 8.1, 1.1) * 70 * tvHorror
			tv.grad.Offset = Vector2.new(lerpNum(math.sin(t * 0.37) * 0.14, math.noise(t * 11.7, 2.3) * 0.26, tvHorror), 0)
			local eyeRed = Color3.fromRGB(255, 58, 40):Lerp(Color3.fromRGB(255, 196, 164), flick * 0.12)
			tv.sun.BackgroundColor3 = bc.sun:Lerp(eyeRed, tvHorror)
			tv.star.BackgroundColor3 = bc.star:Lerp(eyeRed, tvHorror)
			local blink = 1 - 0.4 * math.max(0, math.sin(t * 1.7)) * (if math.noise(t * 3.1, 5) > 0.25 then 1 else 0)
			local eyePulse = 1 + 0.12 * math.sin(t * 13)
			local e1x = 0.39 + math.noise(t * 2.2, 4) * 0.02
			local e2x = 0.61 + math.noise(t * 2.2, 9) * 0.02
			local ey = 0.4 + math.noise(t * 2.6, 6) * 0.025
			tv.sun.Position = tv.sun.Position:Lerp(UDim2.fromScale(e1x, ey), tvHorror)
			tv.star.Position = tv.star.Position:Lerp(UDim2.fromScale(e2x, ey), tvHorror)
			tv.sun.Size = UDim2.fromScale(lerpNum(0.22 * sunPulse, 0.145 * eyePulse, tvHorror), lerpNum(0.42 * sunPulse, 0.2 * blink * eyePulse, tvHorror))
			tv.star.Size = UDim2.fromScale(lerpNum(0.075, 0.145 * eyePulse, tvHorror), lerpNum(0.135, 0.2 * blink * eyePulse, tvHorror))
			tv.star.Rotation = ((t * 85) % 360) * (1 - tvHorror)
			tv.cloudA.BackgroundColor3 = bc.cloudA:Lerp(Color3.fromRGB(26, 0, 2), tvHorror)
			tv.cloudB.BackgroundColor3 = bc.cloudB:Lerp(Color3.fromRGB(18, 0, 2), tvHorror)
			tv.hillA.BackgroundColor3 = bc.hillA:Lerp(Color3.fromRGB(12, 0, 2), tvHorror)
			tv.hillB.BackgroundColor3 = bc.hillB:Lerp(Color3.fromRGB(8, 0, 2), tvHorror)
			tv.ticker.BackgroundColor3 = bc.ticker:Lerp(Color3.fromRGB(10, 0, 0), tvHorror)
			for i, s in tv.stripes do
				local base = bc.stripes[(i % 2 == 0) and 2 or 1]
				local target = if i % 2 == 0 then Color3.fromRGB(255, 44, 32) else Color3.new(0, 0, 0)
				s.BackgroundColor3 = base:Lerp(target, tvHorror)
			end
			tv.light.Color = Color3.fromRGB(120, 170, 255):Lerp(Color3.fromRGB(255, 46, 34), tvHorror)
			tv.light.Brightness = lerpNum(tv.light.Brightness, (1.2 + 0.5 * flick) * (if wrathActive then 1.3 else 1), tvHorror)
			tv.screen.Color = tv.screen.Color:Lerp(tv.light.Color, 0.12)
		elseif tv.wasHorror then
			local bc = tv.baseColors
			tv.sun.BackgroundColor3 = bc.sun
			tv.star.BackgroundColor3 = bc.star
			tv.cloudA.BackgroundColor3 = bc.cloudA
			tv.cloudB.BackgroundColor3 = bc.cloudB
			tv.hillA.BackgroundColor3 = bc.hillA
			tv.hillB.BackgroundColor3 = bc.hillB
			tv.ticker.BackgroundColor3 = bc.ticker
			for i, s in tv.stripes do
				s.BackgroundColor3 = bc.stripes[(i % 2 == 0) and 2 or 1]
			end
			tv.grad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, bc.grad[1]),
				ColorSequenceKeypoint.new(0.45, bc.grad[2]),
				ColorSequenceKeypoint.new(1, bc.grad[3]),
			})
		end
		tv.wasHorror = tvHorror > 0.01
	end

	for _, w in washers do
		if not w.glass:IsDescendantOf(workspace) then
			if w.anchor.Parent then
				w.anchor:Destroy()
			end
			continue
		end
		local t = now + w.phase
		local slosh = 0.5 + 0.5 * math.sin(t * 2.2)
		w.glass.Color = (w.baseColor :: Color3):Lerp(Color3.fromRGB(226, 246, 255), 0.25 + 0.4 * slosh)
		w.glass.Reflectance = 0.25 + 0.16 * slosh
		w.glass.Transparency = 0.45 + 0.06 * math.sin(t * 3.1)
		w.emitter.Rate = 7 + 4 * slosh
	end
end

-- Client-side garden water spray, pollen and butterflies.
do
	local function emitter(anchor: BasePart, props: { [string]: any }): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		for k, v in props do
			(e :: any)[k] = v
		end
		e.Parent = anchor
		return e
	end

	local spray = Instance.new("Part")
	spray.Name = "SprinklerSpray"
	spray.Anchored = true
	spray.CanCollide = false
	spray.CanQuery = false
	spray.CastShadow = false
	spray.Transparency = 1
	spray.Size = Vector3.new(1, 0.2, 1)
	spray.Position = Config.ORIGIN + Vector3.new(-61.5, 1.85, 19)
	spray.Parent = workspace
	emitter(spray, {
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		Color = ColorSequence.new(Color3.fromRGB(232, 248, 255), Color3.fromRGB(150, 214, 250)),
		LightEmission = 0.45,
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12),
			NumberSequenceKeypoint.new(0.4, 0.26),
			NumberSequenceKeypoint.new(1, 0.05),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(0.75, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(0.85, 1.3),
		Speed = NumberRange.new(5.5, 7.6),
		SpreadAngle = Vector2.new(180, 7),
		Acceleration = Vector3.new(0, -24, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-90, 90),
		Rate = 75,
		Brightness = 0.6,
	})

	local pollen = Instance.new("Part")
	pollen.Name = "GardenPollen"
	pollen.Anchored = true
	pollen.CanCollide = false
	pollen.CanQuery = false
	pollen.CastShadow = false
	pollen.Transparency = 1
	pollen.Size = Vector3.new(30, 7, 9)
	pollen.Position = Config.ORIGIN + Vector3.new(-12, 4.6, -35.5)
	pollen.Parent = workspace
	emitter(pollen, {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Color = ColorSequence.new(Color3.fromRGB(255, 240, 180), Color3.fromRGB(255, 255, 230)),
		LightEmission = 1,
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.2, 0.16),
			NumberSequenceKeypoint.new(0.8, 0.12),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 0.25),
			NumberSequenceKeypoint.new(0.75, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(6, 11),
		Speed = NumberRange.new(0.05, 0.3),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0.06, 0.08, 0.02),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-30, 30),
		Rate = 7,
	})
end

-- Fluttering butterflies around the garden flowers and deck.
local butterflies = {}
do
	local specs = {
		{ Vector3.new(-16, 3.4, -35.2), 4.2, 2.6, 0.5, 1.2, Color3.fromRGB(255, 176, 196) },
		{ Vector3.new(-8, 3.8, -35.8), 3.8, 2.4, -0.42, 1.05, Color3.fromRGB(255, 222, 120) },
		{ Vector3.new(-24, 3.2, -35.6), 4.4, 2.8, 0.36, 0.9, Color3.fromRGB(188, 164, 246) },
		{ Vector3.new(-4, 3.6, -34.8), 3.2, 2.2, -0.55, 1.35, Color3.fromRGB(140, 220, 250) },
		{ Vector3.new(-51.8, 3.6, 15.6), 2.8, 2.4, 0.6, 1.15, Color3.fromRGB(255, 166, 130) },
		{ Vector3.new(-51.6, 3.9, 34.2), 2.6, 2.6, -0.35, 0.95, Color3.fromRGB(255, 232, 150) },
		{ Vector3.new(-58.2, 4.3, 19.6), 3.6, 3.0, 0.28, 1.45, Color3.fromRGB(255, 190, 214) },
	}
	for i, sp in specs do
		local center = Config.ORIGIN + (sp[1] :: Vector3)
		local color = sp[6] :: Color3
		local body = Instance.new("Part")
		body.Name = "ButterflyBody"
		body.Shape = Enum.PartType.Ball
		body.Size = Vector3.new(0.2, 0.2, 0.5)
		body.Color = Color3.fromRGB(52, 44, 60)
		body.Material = Enum.Material.SmoothPlastic
		body.Anchored = true
		body.CanCollide = false
		body.CanQuery = false
		body.CastShadow = false
		body.Parent = workspace

		local wings = {}
		for _, sx in { -1, 1 } do
			local wing = Instance.new("Part")
			wing.Name = "ButterflyWing"
			wing.Size = Vector3.new(0.62, 0.05, 0.5)
			wing.Color = color
			wing.Material = Enum.Material.SmoothPlastic
			wing.Anchored = true
			wing.CanCollide = false
			wing.CanQuery = false
			wing.CastShadow = false
			wing.Parent = workspace
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = wing
			table.insert(wings, { part = wing, sx = sx })
		end
		table.insert(butterflies, {
			body = body,
			wings = wings,
			center = center,
			rx = sp[2] :: number,
			rz = sp[3] :: number,
			phase = sp[4] :: number,
			speed = sp[5] :: number,
			seed = i * 1.7,
		})
	end
end

local function stepButterflies(now: number)
	local bfade = clamp01((dread - 0.22) / 0.2)
	for _, b in butterflies do
		if bfade > 0.001 and b.body.Transparency >= 0.999 then
			continue
		end
		local t = now * b.speed
		local c, rx, rz = b.center, b.rx, b.rz
		local x = c.X + math.sin(t + b.phase) * rx + math.sin(t * 1.7 + b.seed) * 0.6
		local z = c.Z + math.cos(t * 0.8 + b.phase * 1.3) * rz + math.sin(t * 1.3 + b.seed * 2) * 0.5
		local y = c.Y + math.sin(t * 1.9 + b.seed) * 0.45 + math.sin(t * 0.7) * 0.2
		local pos = Vector3.new(x, y, z)
		local dx = math.cos(t + b.phase) * rx + math.cos(t * 1.7 + b.seed) * 1.02
		local dz = -math.sin(t * 0.8 + b.phase * 1.3) * rz * 0.8 + math.cos(t * 1.3 + b.seed * 2) * 0.65
		local heading = Vector3.new(dx, math.cos(t * 1.9 + b.seed) * 0.35, dz)
		if heading.Magnitude < 0.001 then
			heading = Vector3.new(1, 0, 0)
		end
		local cf = CFrame.lookAt(pos, pos + heading)
		local flap = math.sin(now * 15 + b.seed * 3) * 1.0
		b.body.CFrame = cf
		b.body.Transparency = bfade
		for _, w in b.wings do
			local sx = w.sx
			w.part.CFrame = cf * CFrame.new(sx * 0.06, 0, 0) * CFrame.Angles(0, sx * 0.25, sx * flap) * CFrame.new(sx * 0.32, 0, 0)
			w.part.Transparency = bfade
		end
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
local pickupSound = sound(Config.Sounds.Coin, 0.2, 2.25)
local rinseSound = sound(Config.Sounds.Rinse, 0.6, 1)
local doneSound = sound(Config.Sounds.Done, 0.7, 0.9)

local BLOOM_BASE, SAT_BASE, BRIGHT_BASE, RAYS_BASE = 0.34, 0.16, -0.01, 0.14
local shake, shakeSeed, flash = 0, math.random() * 1000, 0
local focusBloom, comboSmooth = 0, 0
local function addShake(amount: number)
	shake = math.min(2.2, math.max(shake, amount))
end
local function playTone(s: Sound, volume: number, pitch: number)
	s.Volume = volume
	s.PlaybackSpeed = pitch
	s.TimePosition = 0
	s:Play()
end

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
foam.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(214, 240, 255))
foam.LightEmission = 0.35
foam.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.16),
	NumberSequenceKeypoint.new(0.35, 0.46),
	NumberSequenceKeypoint.new(1, 0.05),
})
foam.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.2),
	NumberSequenceKeypoint.new(1, 1),
})
foam.Lifetime = NumberRange.new(0.4, 0.85)
foam.Speed = NumberRange.new(0.8, 2.6)
foam.SpreadAngle = Vector2.new(160, 160)
foam.Rotation = NumberRange.new(0, 360)
foam.RotSpeed = NumberRange.new(-90, 90)
foam.Rate = 60
foam.Enabled = false
foam.Parent = sponge

local glint = Instance.new("ParticleEmitter")
glint.Texture = "rbxasset://textures/particles/sparkles_main.dds"
glint.Color = ColorSequence.new(Color3.fromRGB(255, 248, 190), Color3.fromRGB(170, 244, 255))
glint.LightEmission = 1
glint.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.4),
	NumberSequenceKeypoint.new(0.3, 0.34),
	NumberSequenceKeypoint.new(1, 0),
})
glint.Lifetime = NumberRange.new(0.3, 0.65)
glint.Speed = NumberRange.new(1.2, 3.4)
glint.SpreadAngle = Vector2.new(180, 180)
glint.Rotation = NumberRange.new(0, 360)
glint.RotSpeed = NumberRange.new(-120, 120)
glint.Rate = 18
glint.Enabled = false
glint.Parent = sponge

local drip = Instance.new("ParticleEmitter")
drip.Texture = "rbxasset://textures/particles/smoke_main.dds"
drip.Color = ColorSequence.new(Color3.fromRGB(128, 102, 60))
drip.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.16),
	NumberSequenceKeypoint.new(1, 0.04),
})
drip.Transparency = NumberSequence.new(0.15, 0.95)
drip.Acceleration = Vector3.new(0, -18, 0)
drip.Lifetime = NumberRange.new(0.3, 0.55)
drip.Speed = NumberRange.new(0.3, 1.0)
drip.Rate = 12
drip.Enabled = false
drip.Parent = sponge

local flecks = Instance.new("ParticleEmitter")
flecks.Texture = "rbxasset://textures/particles/smoke_main.dds"
flecks.Color = ColorSequence.new(Color3.fromRGB(146, 112, 68), Color3.fromRGB(92, 86, 52))
flecks.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.14),
	NumberSequenceKeypoint.new(1, 0.03),
})
flecks.Transparency = NumberSequence.new(0.1, 0.9)
flecks.Acceleration = Vector3.new(0, -24, 0)
flecks.Lifetime = NumberRange.new(0.3, 0.6)
flecks.Speed = NumberRange.new(1.0, 3.2)
flecks.SpreadAngle = Vector2.new(80, 80)
flecks.Rate = 26
flecks.Enabled = false
flecks.Parent = sponge

local spongeLight = Instance.new("PointLight")
spongeLight.Color = Color3.fromRGB(255, 236, 206)
spongeLight.Range = 8
spongeLight.Brightness = 0
spongeLight.Enabled = false
spongeLight.Parent = sponge

local function burst(position: Vector3, count: number, palette: { Color3 }?, speed: number?, size: number?)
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
	local cols = palette or { Color3.fromRGB(255, 246, 170), Color3.fromRGB(160, 248, 220) }
	e.Color = ColorSequence.new(cols[1], cols[2] or cols[1])
	e.LightEmission = 1
	local big = size or 0.75
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, big * 0.35),
		NumberSequenceKeypoint.new(0.25, big),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Lifetime = NumberRange.new(0.55, 1.1)
	e.Speed = NumberRange.new((speed or 4.5) * 0.55, speed or 4.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-160, 160)
	e.Rate = 0
	e.Parent = holder
	e:Emit(count)
	task.delay(1.4, holder.Destroy, holder)
end

local function splash(position: Vector3)
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.Transparency = 1
	holder.Size = Vector3.new(4, 2, 4)
	holder.Position = position
	holder.Parent = workspace
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(224, 246, 255), Color3.fromRGB(132, 210, 250))
	e.LightEmission = 0.45
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(0.4, 0.52),
		NumberSequenceKeypoint.new(1, 0.06),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(0.45, 0.9)
	e.Speed = NumberRange.new(2.5, 6.5)
	e.SpreadAngle = Vector2.new(65, 65)
	e.Acceleration = Vector3.new(0, -16, 0)
	e.Rate = 0
	e.Parent = holder
	e:Emit(34)
	task.delay(1.2, holder.Destroy, holder)

	local ring = Instance.new("Part")
	ring.Name = "Ripple"
	ring.Shape = Enum.PartType.Ball
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(214, 244, 255)
	ring.Size = Vector3.new(1.2, 0.16, 1.2)
	ring.CFrame = CFrame.new(position)
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CastShadow = false
	ring.Transparency = 0.35
	ring.Parent = workspace
	TweenService:Create(ring, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(6.5, 0.1, 6.5), Transparency = 1 }):Play()
	task.delay(0.75, ring.Destroy, ring)
end

local marker = Instance.new("BillboardGui")
marker.Size = UDim2.fromOffset(164, 44)
marker.StudsOffsetWorldSpace = Vector3.new(0, 3.6, 0)
marker.AlwaysOnTop = true
marker.Adornee = pail
marker.Enabled = false
marker.ResetOnSpawn = false
local markerText = Instance.new("TextLabel")
markerText.Size = UDim2.fromScale(1, 1)
markerText.BackgroundColor3 = Color3.fromRGB(52, 164, 228)
markerText.TextColor3 = Color3.new(1, 1, 1)
markerText.Font = Enum.Font.FredokaOne
markerText.TextSize = 18
markerText.Text = "RINSE HERE ▼"
markerText.Parent = marker
Instance.new("UICorner", markerText).CornerRadius = UDim.new(0.5, 0)
local markerGradient = Instance.new("UIGradient")
markerGradient.Rotation = 90
markerGradient.Color = ColorSequence.new(Color3.fromRGB(116, 206, 255), Color3.fromRGB(40, 132, 200))
markerGradient.Parent = markerText
local markerStroke = Instance.new("UIStroke")
markerStroke.Color = Color3.fromRGB(24, 74, 112)
markerStroke.Thickness = 2.5
markerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
markerStroke.Parent = markerText
local markerScale = Instance.new("UIScale")
markerScale.Parent = markerText
marker.Parent = playerGui

-- Floating dust motes drifting through the sunbeam by the window.
local motesPart = Instance.new("Part")
motesPart.Name = "SunMotes"
motesPart.Anchored = true
motesPart.CanCollide = false
motesPart.CanQuery = false
motesPart.CastShadow = false
motesPart.Transparency = 1
motesPart.Size = Vector3.new(20, 11, 19)
motesPart.Position = Config.ORIGIN + Vector3.new(-11, 9.5, -18)
motesPart.Parent = workspace
local motes = Instance.new("ParticleEmitter")
motes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
motes.Color = ColorSequence.new(Color3.fromRGB(255, 232, 188), Color3.fromRGB(255, 244, 222))
motes.LightEmission = 1
motes.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.15, 0.15),
	NumberSequenceKeypoint.new(0.85, 0.12),
	NumberSequenceKeypoint.new(1, 0),
})
motes.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.2, 0.2),
	NumberSequenceKeypoint.new(0.8, 0.28),
	NumberSequenceKeypoint.new(1, 1),
})
motes.Lifetime = NumberRange.new(7, 12)
motes.Rate = 5
motes.Speed = NumberRange.new(0.04, 0.22)
motes.SpreadAngle = Vector2.new(180, 180)
motes.Acceleration = Vector3.new(0.07, 0.05, 0.04)
motes.Rotation = NumberRange.new(0, 360)
motes.RotSpeed = NumberRange.new(-30, 30)
motes.ZOffset = 0.1
motes.Parent = motesPart

-- Slow soap bubbles drifting up from each bucket.
for _, bucketPail in pails do
	local foamPart = Instance.new("Part")
	foamPart.Name = "BucketSuds"
	foamPart.Anchored = true
	foamPart.CanCollide = false
	foamPart.CanQuery = false
	foamPart.CastShadow = false
	foamPart.Transparency = 1
	foamPart.Size = Vector3.new(2, 0.1, 2)
	foamPart.Position = bucketPail.Position + Vector3.new(0, 1.32, 0)
	foamPart.Parent = workspace
	local suds = Instance.new("ParticleEmitter")
	suds.Texture = "rbxasset://textures/particles/smoke_main.dds"
	suds.Color = ColorSequence.new(Color3.fromRGB(240, 252, 255), Color3.fromRGB(176, 226, 252))
	suds.LightEmission = 0.25
	suds.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.18),
		NumberSequenceKeypoint.new(0.5, 0.3),
		NumberSequenceKeypoint.new(1, 0),
	})
	suds.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.7, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	suds.Lifetime = NumberRange.new(1.3, 2.4)
	suds.Rate = 3
	suds.Speed = NumberRange.new(0.1, 0.35)
	suds.SpreadAngle = Vector2.new(28, 28)
	suds.Acceleration = Vector3.new(0, 0.18, 0)
	suds.Rotation = NumberRange.new(0, 360)
	suds.RotSpeed = NumberRange.new(-30, 30)
	suds.Parent = foamPart
end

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
		TweenService:Create(camera, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = 66 }):Play()
		flash = math.max(flash, 0.16)
		addShake(0.2)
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
		TweenService:Create(camera, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = 70 }):Play()
		sponge.Parent, scourer.Parent, sudsCap.Parent = nil, nil, nil
		foam.Enabled, glint.Enabled, drip.Enabled, flecks.Enabled = false, false, false, false
		spongeLight.Enabled = false
		scrubSound.Volume = 0
		TweenService:Create(dof, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { FarIntensity = 0 }):Play()
	end
end

-- =====================================================================
-- Dread pipeline: lighting grade, lightning, blackouts, heartbeat, wrath
-- =====================================================================
local heartSound = sound("rbxasset://sounds/impact_water.mp3", 0, 0.42)
local heartTick = sound("rbxasset://sounds/electronicpingshort.wav", 0, 0.5)
local boltSound = sound("rbxasset://sounds/impact_explosion_03.mp3", 0.3, 0.46)
local stingSound = sound("rbxasset://sounds/impact_explosion_03.mp3", 0.55, 0.36)
local stingPing = sound("rbxasset://sounds/electronicpingshort.wav", 0.35, 0.32)
local scoldSound = sound("rbxasset://sounds/action_jump_land.mp3", 0.5, 0.48)
local growlSound = sound("rbxasset://sounds/action_falling.ogg", 0, 0.42, true)
local whisperSound = sound("rbxasset://sounds/action_footsteps_plastic.mp3", 0, 0.34, true)

local function kf(x: number, v: { number }): number
	local f = clamp01(x) * (#v - 1)
	local i = math.min(#v - 1, math.floor(f))
	return v[i + 1] + (v[i + 2] - v[i + 1]) * (f - i)
end
local function kc(x: number, v: { Color3 }): Color3
	local f = clamp01(x) * (#v - 1)
	local i = math.min(#v - 1, math.floor(f))
	return v[i + 1]:Lerp(v[i + 2], f - i)
end

local CLOCK_K = { 16.35, 17.25, 18.75, 20.6, 23.0 }
local BRIGHT_K = { 2.0, 1.72, 1.25, 0.78, 0.45 }
local EXPO_K = { -0.3, -0.34, -0.42, -0.5, -0.56 }
local AMB_K = {
	Color3.fromRGB(92, 88, 102),
	Color3.fromRGB(78, 72, 96),
	Color3.fromRGB(52, 46, 74),
	Color3.fromRGB(32, 26, 46),
	Color3.fromRGB(20, 14, 26),
}
local OUT_K = {
	Color3.fromRGB(158, 146, 136),
	Color3.fromRGB(142, 124, 122),
	Color3.fromRGB(104, 82, 92),
	Color3.fromRGB(66, 44, 56),
	Color3.fromRGB(40, 22, 30),
}
local FOG_K = {
	Color3.fromRGB(236, 196, 150),
	Color3.fromRGB(218, 152, 128),
	Color3.fromRGB(140, 86, 88),
	Color3.fromRGB(84, 36, 46),
	Color3.fromRGB(46, 10, 18),
}
local FOG_START_K = { 160, 150, 110, 70, 48 }
local FOG_END_K = { 900, 820, 560, 380, 260 }
local ATMO_DENS_K = { 0.3, 0.33, 0.4, 0.48, 0.55 }
local ATMO_OFF_K = { 0.12, 0.14, 0.2, 0.24, 0.28 }
local ATMO_COL_K = {
	Color3.fromRGB(248, 214, 176),
	Color3.fromRGB(240, 176, 140),
	Color3.fromRGB(178, 104, 104),
	Color3.fromRGB(112, 44, 54),
	Color3.fromRGB(70, 14, 22),
}
local ATMO_DEC_K = {
	Color3.fromRGB(226, 166, 128),
	Color3.fromRGB(210, 118, 104),
	Color3.fromRGB(112, 52, 72),
	Color3.fromRGB(58, 16, 30),
	Color3.fromRGB(30, 4, 10),
}
local ATMO_GLARE_K = { 0.3, 0.28, 0.18, 0.1, 0.05 }
local ATMO_HAZE_K = { 1.5, 1.7, 2.2, 2.8, 3.4 }
local TINT_K = {
	Color3.fromRGB(255, 246, 234),
	Color3.fromRGB(255, 232, 220),
	Color3.fromRGB(255, 212, 206),
	Color3.fromRGB(255, 178, 174),
	Color3.fromRGB(255, 144, 140),
}
local SAT_ADD_K = { 0, -0.08, -0.22, -0.36, -0.5 }
local CONTRAST_K = { 0.14, 0.17, 0.22, 0.28, 0.34 }
local GB_ADD_K = { 0, -0.008, -0.02, -0.032, -0.04 }
local BLOOM_ADD_K = { 0, 0.08, 0.26, 0.52, 0.78 }
local BLOOM_SIZE_K = { 22, 24, 28, 32, 36 }
local BLOOM_THRESH_K = { 1.18, 1.12, 1.04, 0.96, 0.9 }

local nextBoltAt = 0
local wrathFovPushed = false

local function finishWrath()
	wrathActive = false
	outcome = "mad"
	outcomeAt = os.clock()
	scoldFlicker = 0
	hud.shade(0)
	hud.dread(0.85, 0, 1)
	camera.CameraType = Enum.CameraType.Custom
	TweenService:Create(camera, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = 70 }):Play()
	local h = humanoid()
	if h then
		h.WalkSpeed = savedWalk or 16
		h.JumpHeight = savedJumpH or 7.2
		h.JumpPower = savedJumpP or 50
		h.CameraOffset = Vector3.zero
	end
	addShake(1.6)
	hud.flash(Color3.fromRGB(120, 10, 18), 0.55)
end

local function startWrath()
	if wrathActive then
		return
	end
	wrathCamPos = camera.CFrame.Position
	wrathLook = camera.CFrame.LookVector
	if focused then
		setFocus(false)
	end
	local h = humanoid()
	if h then
		savedWalk, savedJumpH, savedJumpP = h.WalkSpeed, h.JumpHeight, h.JumpPower
		h.WalkSpeed, h.JumpHeight, h.JumpPower = 0, 0, 0
		h.CameraOffset = Vector3.zero
	end
	wrathActive = true
	wrathStart = os.clock()
	outcome = "mad"
	outcomeAt = wrathStart
	wrathFovPushed = false
	moodAnger, moodStage = 1, 4
	hud.mood(1, 4)
	hud.glitch(1)
	hud.flash(Color3.fromRGB(140, 12, 20), 0.55)
	playTone(stingSound, 0.75, 0.36)
	playTone(stingPing, 0.4, 0.3)
	playTone(scoldSound, 0.5, 0.42)
	addShake(2.2)
	whisperSound.Volume = 0
	growlSound.Volume = 0
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(wrathCamPos, wrathCamPos + wrathLook)
	TweenService:Create(camera, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = 58 }):Play()
	task.delay(WRATH_BLACKOUT, function()
		if not wrathActive then
			return
		end
		hud.stamp("MUM IS FURIOUS!", Color3.fromRGB(255, 76, 62), 1.5)
		hud.flash(Color3.fromRGB(255, 228, 214), 0.75)
		playTone(stingSound, 0.85, 0.5)
		playTone(heartSound, 0.75, 0.5)
		playTone(scoldSound, 0.55, 0.36)
		addShake(2.2)
	end)
end

local function stepHorror(now: number, dt: number): (number, number)
	if outcome == "mad" and not wrathActive and now - outcomeAt > 12 then
		outcome = nil
		moodAnger, moodStage = 0, 0
		hud.mood(0, 0)
	end
	local target = 0
	if wrathActive then
		target = 1
	elseif outcome == "mad" then
		target = 0.8 + 0.08 * math.sin(now * 2.1)
	elseif outcome == "happy" then
		target = 0
	else
		target = clamp01(moodAnger * 1.1 + (moodStage >= 4 and 0.06 or 0))
	end
	local rate = if target > dread then 1.15 else 0.75
	dread += (target - dread) * math.min(1, dt * rate)
	local d = dread
	local angry = clamp01((d - 0.16) / 0.6)

	-- flicker + blackouts
	local fl = 1
	if d > 0.2 then
		local n = math.noise(now * (4.5 + 7.5 * angry), 3.71)
		local n2 = math.noise(now * (11 + 14 * angry), 9.13)
		local dip = clamp01((n - 0.16) / 0.46) * (0.35 + 0.65 * clamp01((n2 + 0.35) / 0.6))
		fl = 1 - dip * (0.2 + 0.72 * angry)
	end
	scoldFlicker = math.max(0, scoldFlicker - dt * 1.1)
	if scoldFlicker > 0.04 then
		fl *= 1 - math.min(1, scoldFlicker) * (0.4 + 0.6 * math.abs(math.sin(now * 34)))
	end
	if wrathActive then
		fl *= 0.1
	end

	-- lightning
	lightning = math.max(0, lightning - dt * 3.6)
	if not wrathActive and d > 0.34 and now >= nextBoltAt then
		nextBoltAt = now + 3.8 + math.random() * 6.5 - 1.8 * d
		lightning = 1
		hud.flash(Color3.fromRGB(216, 224, 255), 0.2 + 0.22 * d)
		hud.glitch(0.3 + 0.45 * d)
		addShake(0.45 + 0.5 * d)
		local vol = 0.22 + 0.34 * d
		task.delay(0.5 + math.random() * 0.9, function()
			playTone(boltSound, vol, 0.44 + math.random() * 0.1)
		end)
	end
	local bolt = lightning * lightning * (0.62 + 0.38 * math.abs(math.sin(now * 61)))

	-- lighting + atmosphere
	Lighting.ClockTime = kf(d, CLOCK_K)
	Lighting.Brightness = kf(d, BRIGHT_K) * fl + bolt * 2.6
	Lighting.Ambient = kc(d, AMB_K)
	Lighting.OutdoorAmbient = kc(d, OUT_K):Lerp(Color3.fromRGB(206, 214, 240), bolt * 0.7)
	Lighting.ExposureCompensation = kf(d, EXPO_K)
	Lighting.FogColor = kc(d, FOG_K):Lerp(Color3.fromRGB(186, 190, 226), bolt * 0.75)
	Lighting.FogStart = kf(d, FOG_START_K)
	Lighting.FogEnd = kf(d, FOG_END_K)
	atmos.Density = kf(d, ATMO_DENS_K)
	atmos.Offset = kf(d, ATMO_OFF_K)
	atmos.Color = kc(d, ATMO_COL_K)
	atmos.Decay = kc(d, ATMO_DEC_K)
	atmos.Glare = kf(d, ATMO_GLARE_K)
	atmos.Haze = kf(d, ATMO_HAZE_K)

	-- world lights
	local dimW = (1 - 0.5 * d) * (if wrathActive then 0.12 else 1)
	for _, l in worldLights do
		local lf = 1
		if d > 0.22 then
			local n = math.noise(now * (6.5 + 10 * angry) + l.phase, l.phase * 2.3 + 4.2)
			local dip = clamp01((n - 0.2) / 0.42)
			lf = 1 - dip * (0.18 + 0.78 * angry)
			if scoldFlicker > 0.04 or lightning > 0.35 then
				lf *= 0.4 + 0.6 * math.abs(math.sin(now * 41 + l.phase))
			end
		end
		l.light.Brightness = l.base * dimW * lf
	end

	motes.Enabled = d < 0.36

	-- heartbeat + whispers
	heartPulse = math.max(0, heartPulse - dt * 3.2)
	if d > 0.2 and not wrathActive then
		local intensity = clamp01((d - 0.2) / 0.62)
		beatTimer += dt * lerpNum(0.85, 2.15, intensity)
		if beatTimer >= 1 then
			beatTimer -= 1
			heartPulse = 1
			playTone(heartSound, 0.16 + 0.5 * intensity, 0.66 + 0.28 * intensity)
			playTone(heartTick, 0.02 + 0.075 * intensity, 0.48 + 0.16 * intensity)
		end
	else
		beatTimer = 0.6
	end
	local whisperVol = if wrathActive then 0 else (if d > 0.3 then 0.035 + 0.26 * clamp01((d - 0.3) / 0.5) else 0)
	whisperSound.Volume = whisperVol
	if whisperVol > 0 and not whisperSound.IsPlaying then
		whisperSound:Play()
	elseif whisperVol <= 0 and whisperSound.IsPlaying then
		whisperSound:Stop()
	end
	local growlVol = if wrathActive then 0 else (if d > 0.52 then 0.2 * clamp01((d - 0.52) / 0.36) else 0)
	growlSound.Volume = growlVol
	if growlVol > 0 and not growlSound.IsPlaying then
		growlSound:Play()
	elseif growlVol <= 0 and growlSound.IsPlaying then
		growlSound:Stop()
	end

	-- HUD overlays / scripted wrath sequence
	if not wrathActive then
		local redness = clamp01((d - 0.26) / 0.5)
		hud.dread(d, heartPulse * (0.35 + 0.65 * clamp01((d - 0.2) / 0.55)), redness)
		if d > 0.62 and math.noise(now * 5.3, 2.8) > 0.52 then
			hud.glitch((d - 0.62) * 1.6)
		end
	else
		local elapsed = now - wrathStart
		local base = CFrame.lookAt(wrathCamPos, wrathCamPos + wrathLook)
		if elapsed < WRATH_BLACKOUT then
			hud.shade(clamp01(elapsed / 0.12))
			hud.dread(1, 0.3, 1)
			camera.CFrame = base
			wrathFovPushed = false
		elseif elapsed < WRATH_END then
			local tLunge = clamp01((elapsed - WRATH_BLACKOUT) / 0.42)
			local ease = 1 - (1 - tLunge) ^ 3
			local shakeAmp = 0.03 + 0.13 * ease
			if elapsed > 2.08 then
				shakeAmp = shakeAmp * (1 - clamp01((elapsed - 2.08) / 0.4)) + 0.02
			end
			local sx = math.noise(now * 43, 2.2) * shakeAmp
			local sy = math.noise(now * 43, 7.9) * shakeAmp
			local roll = math.noise(now * 29, 5.1) * 0.085 * (0.35 + ease)
			camera.CFrame = base * CFrame.new(sx, sy, 0) * CFrame.Angles(math.noise(now * 31, 3.3) * 0.035 * ease, math.noise(now * 35, 8.8) * 0.04 * ease, roll)
			hud.shade(0.42 * (1 - 0.45 * ease))
			hud.dread(1, 0.82 + 0.18 * math.sin(now * 34), 1)
			hud.glitch(0.5 + 0.45 * math.abs(math.sin(now * 8.5)))
			if elapsed > 2.02 and not wrathFovPushed then
				wrathFovPushed = true
				TweenService:Create(camera, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = 44 }):Play()
			end
		else
			finishWrath()
		end
	end

	-- camera micro-jitter when dread is high and you're just walking around
	local h = humanoid()
	if h and not focused and not wrathActive then
		local j = if outcome == "mad" then 0 else clamp01((d - 0.42) / 0.4)
		h.CameraOffset = Vector3.new(math.noise(now * 19, 1.3) * 0.09 * j, math.noise(now * 17, 7.7) * 0.07 * j + math.sin(now * 1.9) * 0.025 * d * (1 - j), 0)
	end
	return d, bolt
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
		burst((hit :: RaycastResult).Position, 14, { Color3.fromRGB(255, 232, 140), Color3.fromRGB(255, 168, 96) }, 4.2, 0.55)
		playTone(pickupSound, 0.22 + math.random() * 0.06, 1.9 + math.random() * 0.35)
		addShake(0.3)
		hoverHighlight.Adornee = nil
		return true
	end
	return false
end

local lastSpongeGoal = Vector3.zero
local function scrubStep(dt: number)
	local dirtFrac = math.clamp(stats.dirt, 0, 1)
	local combo = math.clamp(stats.combo or 1, 1, 2)
	local heat = combo - 1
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
		local wobble = holding and math.sin(os.clock() * (22 + combo * 3)) * (0.09 + heat * 0.03) or 0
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
				addShake(0.07 + heat * 0.08)
			end
			last = { id = id, u = u, v = v }
		end
	else
		last = nil
	end

	local scrubbing = os.clock() - lastScrubAt < 0.15
	foam.Enabled = scrubbing
	glint.Enabled = scrubbing
	flecks.Enabled = scrubbing and dirtFrac < 0.95
	foam.Rate = 48 + combo * 16
	glint.Rate = 14 + combo * 9
	flecks.Rate = 18 + combo * 10
	glint.Color = ColorSequence.new(
		Color3.fromRGB(255, 248, 190):Lerp(Color3.fromRGB(255, 206, 96), heat),
		Color3.fromRGB(170, 244, 255):Lerp(Color3.fromRGB(255, 150, 110), heat)
	)
	sudsCap.Transparency = scrubbing and 0.2 or 0.85
	spongeLight.Enabled = scrubbing
	spongeLight.Brightness = scrubbing and (0.35 + combo * 0.2) or 0
	scrubSound.Volume = scrubbing and (0.26 + combo * 0.045) or 0
	scrubSound.PlaybackSpeed = 1.4 + combo * 0.09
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
remote.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any, d: any)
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
			if wrathActive then
				finishWrath()
			end
			outcome = nil
			moodAnger, moodStage, moodShare = 0, 0, 0
			scoldFlicker, lightning, heartPulse = 0, 0, 0
			hud.mood(0, 0)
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
		playTone(coinSound, math.clamp(0.2 + a * 0.004, 0.2, 0.4), 1.5 + math.random() * 0.35)
		if a >= 20 then
			flash = math.max(flash, 0.3)
		end
	elseif kind == "progress" then
		progress[a] = b
		hud.progress(progress, focusName)
	elseif kind == "complete" then
		hud.banner(string.upper(b) .. " CLEAN!", Color3.fromRGB(110, 240, 160))
		local at = (pieces[a]:GetAttribute("CamTarget") :: Vector3) + Vector3.new(0, 1.5, 0)
		burst(at, 110, { Color3.fromRGB(120, 245, 170), Color3.fromRGB(255, 238, 150) }, 6.5, 0.9)
		task.delay(0.16, function()
			burst(at + Vector3.new(0, 0.8, 0), 46, { Color3.fromRGB(255, 220, 120), Color3.fromRGB(255, 255, 255) }, 4.5, 0.6)
		end)
		flash = 1
		addShake(1.0)
		playTone(doneSound, 0.75, 0.95)
		buzz()
		mumCheer = os.clock()
		if focusName == a then
			task.delay(2, function()
				if focusName == a then
					setFocus(false)
				end
			end)
		end
	elseif kind == "room" then
		if b <= 0 then
			startWrath()
		else
			outcome = "happy"
			outcomeAt = os.clock()
			moodAnger, moodStage = 0, 0
			hud.mood(0, 0)
			task.delay(2, function()
				local stars = string.rep("★", b) .. string.rep("☆", 3 - b)
				hud.banner(("%s  +$%d"):format(stars, a), Color3.fromRGB(255, 218, 78))
				playTone(doneSound, 0.8, 0.8)
				flash = math.max(flash, 0.9)
				addShake(0.8)
				mumCheer = os.clock()
				local front = camera.CFrame.Position + camera.CFrame.LookVector * 5
				burst(front, 50, { Color3.fromRGB(255, 226, 130), Color3.fromRGB(255, 170, 110) }, 5.5, 0.8)
			end)
		end
	elseif kind == "mood" then
		moodAnger = clamp01(a)
		moodLeft = b
		moodShare = c
		moodStage = d or 0
		if not wrathActive and outcome ~= "mad" and outcome ~= "happy" then
			hud.mood(moodAnger, moodStage, moodShare, moodLeft)
		end
	elseif kind == "scold" then
		if not wrathActive then
			local lines = { "CLEAN. NOW.", "MUM IS WATCHING", "DON'T TEST ME" }
			scoldFlicker = 1
			hud.stamp(lines[math.clamp(a or 1, 1, 3)], Color3.fromRGB(255, 78, 64), 1.5)
			hud.flash(Color3.fromRGB(150, 16, 24), 0.5)
			hud.glitch(0.8)
			addShake(1.4)
			lightning = math.max(lightning, 0.75)
			nextBoltAt = os.clock() + 2.5
			playTone(scoldSound, 0.65, 0.46 + 0.06 * (a or 1))
			playTone(stingSound, 0.5, 0.34)
			playTone(stingPing, 0.3, 0.3)
		end
	elseif kind == "timer" then
		hud.timer(a)
	elseif kind == "treasure" then
		hud.banner(("YOU FOUND %s! +$%d"):format(string.upper(a), b), Color3.fromRGB(255, 218, 78))
		local at = focused and sponge.Position or (camera.CFrame.Position + camera.CFrame.LookVector * 3.5 - Vector3.new(0, 0.8, 0))
		burst(at + Vector3.new(0, 0.6, 0), 48, { Color3.fromRGB(255, 228, 120), Color3.fromRGB(255, 255, 255) }, 5.2, 0.85)
		flash = math.max(flash, 0.85)
		addShake(0.8)
		playTone(doneSound, 0.75, 1.15)
		playTone(coinSound, 0.28, 1.9)
		mumCheer = os.clock()
	elseif kind == "bought" then
		bought = true
		flash = math.max(flash, 0.45)
		mumCheer = os.clock()
		playTone(rinseSound, 0.5, 1.25)
		playTone(coinSound, 0.22, 1.75)
		local at = focused and sponge.Position or (camera.CFrame.Position + camera.CFrame.LookVector * 3.5 - Vector3.new(0, 0.5, 0))
		burst(at, 20, { Color3.fromRGB(140, 255, 190), Color3.fromRGB(255, 240, 170) }, 4, 0.6)
	elseif kind == "rinsed" then
		hud.banner("SPONGE RINSED!", Color3.fromRGB(120, 214, 255))
		local bestPail, bestDist = pail, math.huge
		local character = player.Character
		local hrp = character and (character:FindFirstChild("HumanoidRootPart") :: BasePart?)
		if hrp then
			for _, other in pails do
				local d = (other.Position - hrp.Position).Magnitude
				if d < bestDist then
					bestPail, bestDist = other, d
				end
			end
		end
		splash(bestPail.Position + Vector3.new(0, 1.35, 0))
		flash = math.max(flash, 0.25)
		playTone(rinseSound, 0.7, 1.05)
		mumCheer = os.clock()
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
	animateMum(now, dt)
	stepAmbience(now)
	stepButterflies(now)
	for _, info in bubbleData do
		local bub = info.part
		local bob = math.sin(now * 2.4 + info.phase)
		local p = bub.Position
		bub.Position = Vector3.new(p.X, info.baseY + bob * 0.045, p.Z)
		local s = info.size * (1 + bob * 0.06)
		bub.Size = Vector3.new(s, s, s)
	end

	if marker.Enabled then
		marker.StudsOffsetWorldSpace = Vector3.new(0, 3.6 + math.sin(now * 2.6) * 0.16, 0)
		markerScale.Scale = 1 + math.sin(now * 5.2) * 0.035
	end
	if hoverHighlight.Adornee then
		hoverHighlight.FillTransparency = 0.6 + math.sin(now * 6) * 0.1
	end
	if targetHighlight.Adornee then
		targetHighlight.FillTransparency = 0.82 + math.sin(now * 4.2) * 0.06
	end

	local comboNow = focused and math.clamp((stats.combo or 1) - 1, 0, 1.25) or 0
	comboSmooth += (comboNow - comboSmooth) * math.min(1, dt * 6)
	focusBloom += ((focused and 1 or 0) - focusBloom) * math.min(1, dt * 7)
	flash = math.max(0, flash - dt * 2.3)
	shake = math.max(0, shake - dt * (2.6 + shake * 3.2))
	local hDread, hBolt = stepHorror(now, dt)
	bloom.Intensity = BLOOM_BASE + focusBloom * 0.1 + comboSmooth * 0.07 + flash * 0.55 + kf(hDread, BLOOM_ADD_K) + hBolt * 0.75
	bloom.Size = kf(hDread, BLOOM_SIZE_K)
	bloom.Threshold = kf(hDread, BLOOM_THRESH_K)
	grade.Saturation = SAT_BASE + focusBloom * 0.05 + comboSmooth * 0.04 + flash * 0.1 + kf(hDread, SAT_ADD_K)
	grade.Contrast = kf(hDread, CONTRAST_K)
	grade.TintColor = kc(hDread, TINT_K)
	grade.Brightness = BRIGHT_BASE + flash * 0.045 + kf(hDread, GB_ADD_K) + hBolt * 0.08
	sunRays.Intensity = RAYS_BASE * (1 - 0.72 * hDread) + focusBloom * 0.02 + hBolt * 0.45
	dof.NearIntensity = 0.32 * hDread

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
		local parallax = CFrame.new(nx * 0.28, -ny * 0.2, 0)
			* CFrame.Angles(math.rad(-ny * 1.2 * alpha), math.rad(-nx * 1.5 * alpha), 0)
		local breath = math.sin(now * 0.85) * 0.12
		local shx = if shake > 0 then math.noise(now * 36, shakeSeed) * shake else 0
		local shy = if shake > 0 then math.noise(now * 36, shakeSeed + 17) * shake else 0
		local shz = if shake > 0 then math.noise(now * 36, shakeSeed + 41) * shake else 0
		local shakeCF = CFrame.new(shx * 0.3, shy * 0.22 + breath, 0) * CFrame.Angles(shy * 0.016, shx * 0.018, shz * 0.012)
		camera.CFrame = focusEnterCF:Lerp(focusGoalCF * parallax * shakeCF, alpha)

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