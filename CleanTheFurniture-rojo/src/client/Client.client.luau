-- Camera, sponge, input and effects.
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
for _, child in world:GetChildren() do
	if child.Name == "Bucket" then
		table.insert(pails, child:WaitForChild("Pail") :: BasePart)
	end
end

-- bright, warm, slightly punchy
Lighting.ClockTime = 14
Lighting.Brightness = 2
Lighting.Ambient = Color3.fromRGB(140, 128, 120)
Lighting.OutdoorAmbient = Color3.fromRGB(160, 160, 170)
Lighting.ExposureCompensation = 0.05
local function effect(class: string, props: { [string]: any })
	local e = Instance.new(class)
	for k, value in props do
		(e :: any)[k] = value
	end
	e.Parent = Lighting
end
effect("ColorCorrectionEffect", { Saturation = 0.18, Contrast = 0.08, TintColor = Color3.fromRGB(255, 250, 242) })
effect("BloomEffect", { Intensity = 0.25, Size = 18, Threshold = 1.6 })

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

-- the sponge and its foam
local sponge = Instance.new("Part")
sponge.Name = "Sponge"
sponge.Size = Vector3.new(1.2, 0.8, 0.45)
sponge.Color = Color3.fromRGB(255, 220, 70)
sponge.Material = Enum.Material.Sand
sponge.Anchored = true
sponge.CanCollide = false
sponge.CanQuery = false
local scourer = sponge:Clone()
scourer.Name = "Scourer"
scourer.Size = Vector3.new(1.2, 0.8, 0.14)
scourer.Color = Color3.fromRGB(60, 160, 90)

local foam = Instance.new("ParticleEmitter")
foam.Texture = "rbxasset://textures/particles/smoke_main.dds"
foam.Color = ColorSequence.new(Color3.new(1, 1, 1))
foam.LightEmission = 0.5
foam.Size = NumberSequence.new(0.35, 0.05)
foam.Transparency = NumberSequence.new(0.15, 1)
foam.Lifetime = NumberRange.new(0.35, 0.7)
foam.Speed = NumberRange.new(0.5, 2)
foam.SpreadAngle = Vector2.new(180, 180)
foam.Rate = 45
foam.Enabled = false
foam.Parent = sponge

local function burst(position: Vector3, count: number)
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.Transparency = 1
	holder.Size = Vector3.new(9, 3, 3)
	holder.Position = position
	holder.Parent = workspace
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 250, 180))
	e.LightEmission = 1
	e.Size = NumberSequence.new(0.7, 0)
	e.Lifetime = NumberRange.new(0.6, 1.2)
	e.Speed = NumberRange.new(2, 5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.Parent = holder
	e:Emit(count)
	task.delay(1.5, holder.Destroy, holder)
end

-- "rinse here" marker over the bucket
local marker = Instance.new("BillboardGui")
marker.Size = UDim2.fromOffset(150, 46)
marker.StudsOffsetWorldSpace = Vector3.new(0, 3.5, 0)
marker.AlwaysOnTop = true
marker.Adornee = pail
marker.Enabled = false
marker.ResetOnSpawn = false
local markerText = Instance.new("TextLabel")
markerText.Size = UDim2.fromScale(1, 1)
markerText.BackgroundColor3 = Color3.fromRGB(60, 170, 220)
markerText.TextColor3 = Color3.new(1, 1, 1)
markerText.Font = Enum.Font.FredokaOne
markerText.TextScaled = true
markerText.Text = "RINSE HERE ▼"
markerText.Parent = marker
marker.Parent = playerGui

local function humanoid(): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

-- frame the whole couch whatever the screen shape
local function focusCFrame(): CFrame
	local view = camera.ViewportSize
	local aspect = view.X / math.max(1, view.Y)
	local halfV = math.tan(math.rad(camera.FieldOfView) / 2)
	local model = pieces[focusName :: string]
	local halfW = model:GetAttribute("HalfW") :: number
	local halfH = model:GetAttribute("HalfH") :: number
	local distance = math.max(halfW / (halfV * aspect), halfH / halfV)
	local target = model:GetAttribute("CamTarget") :: Vector3
	local direction = model:GetAttribute("CamDir") :: Vector3
	return CFrame.lookAt(target + direction * distance, target)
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
	end
	hud.progress(progress, focusName)
	holding, last = false, nil
	hud.exit.Visible = on
	hud.scan.Visible = on
	ProximityPromptService.Enabled = not on
	GuiService.TouchControlsEnabled = not on -- so the thumbstick doesn't eat your scrubbing
	if on and h then
		savedSpeed, savedJump, savedPower = h.WalkSpeed, h.JumpHeight, h.JumpPower
		h.WalkSpeed, h.JumpHeight, h.JumpPower = 0, 0, 0
		camera.CameraType = Enum.CameraType.Scriptable
		TweenService:Create(camera, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { CFrame = focusCFrame() }):Play()
		pointer = camera.ViewportSize / 2
		sponge.Parent, scourer.Parent = workspace, workspace
		sponge.CFrame = CFrame.new(pieces[focusName :: string]:GetAttribute("CamTarget") :: Vector3 + Vector3.new(0, 2, 0))
		scourer.CFrame = sponge.CFrame
	else
		if h then
			h.WalkSpeed, h.JumpHeight, h.JumpPower = savedSpeed, savedJump, savedPower
		end
		camera.CameraType = Enum.CameraType.Custom
		sponge.Parent, scourer.Parent = nil, nil
		foam.Enabled = false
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

-- panel hit -> position on the panel as 0..1 from its top-left
local function uv(panel: BasePart, world_: Vector3): (number, number)
	local p = panel.CFrame:PointToObjectSpace(world_)
	return math.clamp(0.5 - p.X / panel.Size.X, 0, 1), math.clamp(0.5 - p.Y / panel.Size.Y, 0, 1)
end

-- the ray can stop on the furniture first, so compare both hits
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
		hud.banner(message, Color3.fromRGB(255, 190, 60))
	end
end

local function tryPickup(screen: Vector2): boolean
	local hit = cast(screen)
	local id = hit and hit.Instance:GetAttribute("ClutterId")
	if id then
		remote:FireServer("pickup", id)
		burst(hit.Position, 6)
		coinSound:Play()
		return true
	end
	return false
end

local function scrubStep(dt: number)
	local hit = panelHit(pointer)
	if hit then
		local normal = hit.Instance.CFrame.LookVector
		local up = hit.Instance.CFrame.UpVector
		local wobble = holding and math.sin(os.clock() * 22) * 0.12 or 0
		local lift = holding and 0.25 or 0.6
		local base = CFrame.lookAt(hit.Position + normal * lift, hit.Position + normal * (lift + 1), up)
		local goal = base * CFrame.new(wobble, 0, 0) * CFrame.Angles(0, 0, wobble)
		sponge.CFrame = sponge.CFrame:Lerp(goal, math.min(1, dt * 30))
		scourer.CFrame = sponge.CFrame * CFrame.new(0, 0, -0.29)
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
			-- predict locally so the dirt moves the moment you do
			local grid = grids[id]
			local removed, changed = DirtGrid.scrub(grid, from.u * grid.width, from.v * grid.height, u * grid.width, v * grid.height,
				Config.Upgrades.Power.values[stats.levels.Power], Config.Upgrades.Speed.values[stats.levels.Speed] * Config.STROKE_INTERVAL)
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
				hud.banner("ALREADY SPOTLESS!", Color3.fromRGB(120, 255, 140))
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
			hud.banner("NEW MESS!", Color3.fromRGB(255, 170, 80))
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
		hud.banner(string.upper(b) .. " CLEAN!", Color3.fromRGB(120, 255, 140))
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
			hud.banner(("%s  +$%d"):format(stars, a), Color3.fromRGB(255, 220, 70))
			doneSound:Play()
		end)
	elseif kind == "timer" then
		hud.timer(a)
	elseif kind == "treasure" then
		hud.banner(("YOU FOUND %s! +$%d"):format(string.upper(a), b), Color3.fromRGB(255, 220, 70))
		burst(sponge.Position, 30)
		doneSound:Play()
	elseif kind == "bought" then
		bought = true
		rinseSound:Play()
	elseif kind == "rinsed" then
		hud.banner("SPONGE RINSED!", Color3.fromRGB(120, 210, 255))
		rinseSound:Play()
	end
end)

-- tutorial: one instruction at a time, with a glowing line to where you need to go
local beamStart, beamEnd = Instance.new("Attachment"), Instance.new("Attachment")
local beam = Instance.new("Beam")
beam.Attachment0, beam.Attachment1 = beamStart, beamEnd
beam.Color = ColorSequence.new(Color3.fromRGB(255, 225, 60))
beam.Width0, beam.Width1 = 0.6, 0.6
beam.FaceCamera = true
beam.LightEmission = 0.6
beam.Transparency = NumberSequence.new(0.2)
beam.Parent = workspace
beamEnd.Parent = workspace.Terrain

local function point(target: BasePart?)
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if target and hrp and not focused then
		beamStart.Parent = hrp
		beamEnd.WorldPosition = target.Position
		beam.Enabled = true
	else
		beam.Enabled = false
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
					message = "Follow the yellow line and tap SCRUB."
					target = model:FindFirstChild("PromptPoint") :: BasePart
				end
			else
				local model = pieces[focusName :: string]
				local clutter = model:FindFirstChild("Clutter")
				if clutter and #clutter:GetChildren() > 0 then
					message = "Tap the mess to pick it up."
				else
					message = "Hold and drag to scrub the dirt off."
				end
			end
		end
		if os.clock() - lastScrubAt > Config.COMBO_GAP then
			hud.combo(1)
		end
		hud.guide(message)
		point(target)
	end
end)

RunService.RenderStepped:Connect(function(dt)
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
		-- hide your own character so it doesn't block the couch
		for _, d in (player.Character :: Model):GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				(d :: any).LocalTransparencyModifier = 1
			end
		end
		scrubStep(dt)
	else
		scrubSound.Volume = 0
	end
end)

-- redraw dirt at 30 fps at most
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

-- ask for the current state, and re-check it now and then
remote:FireServer("sync")
task.spawn(function()
	while true do
		task.wait(6)
		if not holding then
			remote:FireServer("sync")
		end
	end
end)
