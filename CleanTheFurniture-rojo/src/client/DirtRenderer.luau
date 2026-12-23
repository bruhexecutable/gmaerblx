-- Paints the dirt on each panel. Uses a smooth EditableImage, or a grid of
-- frames if Roblox won't give us one (permission off, or low memory).
local AssetService = game:GetService("AssetService")

local Renderer = {}
Renderer.__index = Renderer

local PX = 4 -- image pixels per dirt cell

local DUST = { 176, 146, 96 }
local STAIN = { 122, 84, 40 }
local GUNK = { 86, 92, 34 }

local function mix(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- colour and opacity for a dirt depth; grain is -1..1
local function shade(depth: number, grain: number): (number, number, number, number)
	if depth <= 0.02 then
		return 0, 0, 0, 0
	end
	local r, g, b, alpha
	if depth <= 1 then
		r, g, b, alpha = DUST[1], DUST[2], DUST[3], 0.68 * depth
	elseif depth <= 2 then
		local t = depth - 1
		r, g, b = mix(DUST[1], STAIN[1], t), mix(DUST[2], STAIN[2], t), mix(DUST[3], STAIN[3], t)
		alpha = mix(0.68, 0.88, t)
	else
		local t = math.min(1, depth - 2)
		r, g, b = mix(STAIN[1], GUNK[1], t), mix(STAIN[2], GUNK[2], t), mix(STAIN[3], GUNK[3], t)
		alpha = mix(0.88, 0.97, t)
	end
	local k = 1 + grain * 0.18
	return math.clamp(r * k, 0, 255), math.clamp(g * k, 0, 255), math.clamp(b * k, 0, 255), math.clamp(alpha + grain * 0.12 * alpha, 0, 1)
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
			for y = 0, h - 1 do
				for x = 0, w - 1 do
					local speck = math.random() < 0.06 and -1.6 or 0
					grain[y * w + x + 1] = math.noise(x / 6.3, y / 6.3, #panel.Name * 0.7) * 1.4 + (math.random() - 0.5) * 0.7 + speck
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
	local scanning = os.clock() < self.scanUntil
	if scanning ~= self.wasScanning then
		self.wasScanning = scanning
		self:touch(nil)
	end
	if not self.dirty and not scanning then
		return
	end
	self.dirty = false
	local grid = self.grid
	local cols, rows, v = grid.cols, grid.rows, grid.v
	local pulse = 0.6 + 0.4 * math.sin(os.clock() * 9)

	if self.frames then
		local function paint(i: number)
			local r, g, b, a = shade(v[i], math.noise(i * 0.37, 0.5) * 1.2)
			if scanning and v[i] > 0 then
				r, g, b, a = 255, 240, 40, pulse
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
	for y = 0, h - 1 do
		local gy = math.clamp((y + 0.5) / PX - 0.5, 0, rows - 1)
		local y0 = math.floor(gy)
		local y1 = math.min(rows - 1, y0 + 1)
		local ty = gy - y0
		for x = 0, w - 1 do
			local gx = math.clamp((x + 0.5) / PX - 0.5, 0, cols - 1)
			local x0 = math.floor(gx)
			local x1 = math.min(cols - 1, x0 + 1)
			local tx = gx - x0
			local top = mix(v[y0 * cols + x0 + 1], v[y0 * cols + x1 + 1], tx)
			local bottom = mix(v[y1 * cols + x0 + 1], v[y1 * cols + x1 + 1], tx)
			local depth = mix(top, bottom, ty)
			local r, g, b, a = shade(depth, grain[y * w + x + 1])
			if scanning and depth > 0.05 then
				r, g, b, a = 255, 240, 40, pulse
			end
			local o = (y * w + x) * 4
			buffer.writeu8(pixels, o, r)
			buffer.writeu8(pixels, o + 1, g)
			buffer.writeu8(pixels, o + 2, b)
			buffer.writeu8(pixels, o + 3, a * 255)
		end
	end
	self.image:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), pixels)
end

return Renderer
