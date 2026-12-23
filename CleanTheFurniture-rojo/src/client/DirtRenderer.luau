-- Paints organic layered dirt on each panel with feathered edges, coffee-ring stain rims,
-- and a sweeping holographic scan wave. Falls back to frames if EditableImage is off.
-- Enhanced: richer layering, feathered rims, satisfying clean reveal, natural noise patterns.
local AssetService = game:GetService("AssetService")

local Renderer = {}
Renderer.__index = Renderer

local PX = 4

-- Layer colors: Dust (light), Stain (medium), Gunk (dark)
local DUST = { 174, 156, 134 }
local STAIN = { 118, 76, 44 }
local GUNK = { 72, 78, 42 }

-- Enhanced: additional mid-layer for realistic buildup
local MID_TONE = { 130, 100, 70 }

local function mix(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Enhanced smoothstep with configurable curvature
local function smoothstep(e0: number, e1: number, x: number, curvature: number?): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	curvature = curvature or 1
	return t * t * (3 - 2 * t) * curvature + (1 - t) * (1 - t) * (3 * t - t * t) * (1 - curvature)
end

-- Enhanced: organic shading with more natural transitions
local function shade(depth: number, grain: number, layer: string?): (number, number, number, number)
	if depth <= 0.02 then
		return 0, 0, 0, 0
	end
	
	-- Organic buildup factor with grain modulation
	local organic = math.max(0, depth + grain * 0.12 * math.min(1, depth * 2))
	
	if organic <= 0.02 then
		return 0, 0, 0, 0
	end
	
	-- Determine which layer(s) are active based on depth
	local r, g, b, alpha
	
	if organic <= 1 then
		-- Dust layer: light, diffuse
		local dustAlpha = 0.72 * smoothstep(0.02, 0.9, organic)
		r, g, b = DUST[1], DUST[2], DUST[3]
		alpha = dustAlpha
	elseif organic <= 2 then
		-- Mid-layer: transitional buildup
		local t = organic - 1
		-- Mix dust → stain with organic curvature
		local mixFac = smoothstep(0, 1, t, 1.2)
		r, g, b = mix(DUST[1], STAIN[1], mixFac), mix(DUST[2], STAIN[2], mixFac), mix(DUST[3], STAIN[3], mixFac)
		-- Add mid-tone for realism
		r, g, b = mix(r, MID_TONE[1], 0.3), mix(g, MID_TONE[2], 0.3), mix(b, MID_TONE[3], 0.3)
		-- Coffee-ring effect: slightly darker at edges
		local ringFac = math.sin(t * math.pi) * 0.12
		r, g, b = r * (1 - ringFac * 0.5), g * (1 - ringFac * 0.5), b * (1 - ringFac * 0.5)
		alpha = mix(0.72, 0.88, t)
	elseif organic <= 3 then
		-- Stain layer: primary staining
		local t = organic - 1
		r, g, b = mix(STAIN[1], GUNK[1], t), mix(STAIN[2], GUNK[2], t), mix(STAIN[3], GUNK[3], t)
		-- Stain variation: natural irregularities
		local stainVar = math.sin(t * math.pi * 1.5) * 0.08
		r, g, b = r + stainVar, g + stainVar, b + stainVar
		-- Edge darkening for realistic stain accumulation
		local edgeDark = math.max(0, 1 - (organic - 1) * 0.5)
		r, g, b = r * edgeDark, g * edgeDark, b * edgeDark
		alpha = mix(0.78, 0.92, t)
	else
		-- Gunk layer: heavy buildup
		local t = math.min(1, organic - 2)
		r, g, b = mix(STAIN[1], GUNK[1], t), mix(STAIN[2], GUNK[2], t), mix(STAIN[3], GUNK[3], t)
		-- Gunk has slightly higher alpha for that 'grimy' look
		alpha = mix(0.88, 0.98, t)
		-- Add slight desaturation for realism
		local desat = 0.02 * t
		local gray = (r + g + b) / 3
		r, g, b = r - desat, g - desat, b - desat
	end
	
	-- Grain modulation
	local k = 1 + grain * 0.18
	return math.clamp(r * k, 0, 255), math.clamp(g * k, 0, 255), math.clamp(b * k, 0, 255), math.clamp(alpha + grain * 0.08 * (1 - alpha), 0, 1)
end

function Renderer.new(panel: BasePart, grid: any, parent: Instance)
	local self = setmetatable({ grid = grid, panel = panel, scanUntil = 0, dirty = true, cleanProgress = 0 }, Renderer)
	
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
			self.grain = table.create(w * h, 0)
			-- Natural dirt distribution using multi-octave noise
			local seed = 0
			for i = 1, #panel.Name do
				seed = seed * 31 + string.byte(panel.Name, i)
			end
			seed = (seed * 0.73 + panel.Size.X * panel.Size.Y * 0.13) % 1
			for y = 0, h - 1 do
				for x = 0, w - 1 do
					-- Multi-octave noise for organic dirt distribution
					local broad = math.noise(x / 12, y / 12, seed) * 1.2
					local medium = math.noise(x / 4, y / 4, seed + 7) * 0.6
					local fine = math.noise(x / 2.5, y / 2.5, seed + 13) * 0.35
					local speck = math.random() < 0.03 and -1.8 or 0
					self.grain[y * w + x + 1] = broad + medium + fine + (math.random() - 0.5) * 0.3 + speck
				end
			end
		end
	end
	
	if not self.image then
		-- Fallback: individual frames with enhanced coloring
		self.frames = table.create(grid.cols * grid.rows)
		for row = 1, grid.rows do
			for col = 1, grid.rows do
				local f = Instance.new("Frame")
				f.BorderSizePixel = 0
				f.Position = UDim2.fromOffset((col - 1) * PX, (row - 1) * PX)
				f.Size = UDim2.fromOffset(PX, PX)
				f.Parent = gui
				frames[(row - 1) * grid.cols + col] = f
			end
		end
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

function Renderer:clean(pct: number)
	-- Enhanced clean progress: 0 = dirty, 1 = clean
	self.cleanProgress = pct
	self.dirty = true
	-- Visual clean reveal animation
	if self.frames then
		self.all = true
	elseif self.image then
		self.dirty = true
	end
end

function Renderer:render()
	local now = os.clock()
	local scanning = now < self.scanUntil
	if scanning ~= self.wasScanning then
		self.wasScanning = scanning
		self.gui.LightInfluence = scanning and 0.2 or 1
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
			local layer = math.floor(v[i])
			local organic = v[i] - layer
			local r, g, b, a = shade(v[i], math.noise(i * 0.37, 0.5) * 1.1, layer == 2 and "stain" or layer == 3 and "gunk" or "dust")
			if scanning and v[i] > 0 then
				local twinkle = (i % 2 == 0) and pulse or (1.12 - pulse * 0.45)
				r, g, b, a = 96, 236, 255, math.clamp(twinkle, 0.35, 0.95)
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
	local wavePos = ((now * 0.92) % 1.5) - 0.25
	local invW = 1 / math.max(1, w - 1)
	local invH = 1 / math.max(1, h - 1)
	
	for y = 0, h - 1 do
		local gy = math.clamp((y + 0.5) / PX - 0.5, 0, rows - 1)
		local y0 = math.floor(gy)
		local y1 = math.min(rows - 1, y0 + 1)
		local ty = gy - y0
		local ny = y * invH * 0.65
		for x = 0, w - 1 do
			local gx = math.clamp((x + 0.5) / PX - 0.5, 0, cols - 1)
			local x0 = math.floor(gx)
			local x1 = math.min(cols - 1, x0 + 1)
			local tx = gx - x0
			local top = mix(v[y0 * cols + x0 + 1], v[y0 * cols + x1 + 1], tx)
			local bottom = mix(v[y1 * cols + x0 + 1], v[y1 * cols + x1 + 1], tx)
			local depth = mix(top, bottom, ty)
			local gi = self.grain[y * w + x + 1]
			local r, g, b, a = shade(depth, gi)
			
			-- Enhanced scan wave: more realistic sweeping motion
			if scanning and depth > 0.03 then
				local d = math.abs(x * invW * 0.4 + ny - wavePos)
				local sweep = math.max(0, 1 - d * 5.5)
				local halo = math.max(0, 1 - d * 2.1) * 0.28
				local sparkle = math.max(0, gi - 0.4) * 0.9
				local glow = math.min(0.98, math.max(0.5 * pulse + halo, sweep * 0.35 + sparkle * 0.25))
				r = mix(82, 255, sweep)
				g = mix(230, 250, sweep)
				b = mix(255, 220, sweep)
				a = math.clamp(glow, 0.35, 0.98)
			end
			
			-- Clean reveal effect: when panel is being cleaned, show a "sparkle" reveal
			local cleanReveal = 0
			if self.cleanProgress and self.cleanProgress > 0 then
				cleanReveal = math.min(1, self.cleanProgress * (1 - math.abs(math.cos(now * 6 - x * 0.5 - y * 0.5)) * 0.5))
			end
			
			local o = (y * w + x) * 4
			buffer.writeu8(pixels, o, math.clamp(math.floor(r + 0.5 + cleanReveal * 20), 0, 255))
			buffer.writeu8(pixels, o + 1, math.clamp(math.floor(g + 0.5 + cleanReveal * 20), 0, 255))
			buffer.writeu8(pixels, o + 2, math.clamp(math.floor(b + 0.5 + cleanReveal * 20), 0, 255))
			buffer.writeu8(pixels, o + 3, math.clamp(math.floor(a * 255 + 0.5), 0, 255))
		end
	end
	self.image:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), pixels)
end

return Renderer