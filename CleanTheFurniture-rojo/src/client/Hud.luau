-- All the on-screen UI.
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local Hud = {}

local INK = Color3.fromRGB(38, 34, 52)
local WHITE = Color3.new(1, 1, 1)

local function make(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, val in props do
		(o :: any)[k] = val
	end
	o.Parent = parent
	return o
end

local function outline(parent: Instance, thickness: number, mode: Enum.ApplyStrokeMode?)
	make("UIStroke", { Color = INK, Thickness = thickness, ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Contextual }, parent)
end

-- light at the top, darker at the bottom, so flat boxes look chunky
local function shine(parent: Instance)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(196, 196, 204)) }, parent)
end

local function box(parent: Instance, props: { [string]: any }, color: Color3): Frame
	local f = make("Frame", props, parent)
	f.BackgroundColor3 = color
	shine(f)
	make("UICorner", { CornerRadius = UDim.new(0, 14) }, f)
	outline(f, 3, Enum.ApplyStrokeMode.Border)
	return f
end

local function text(parent: Instance, props: { [string]: any }): TextLabel
	local l = make("TextLabel", { BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextColor3 = WHITE, TextScaled = true, Size = UDim2.fromScale(1, 1) }, nil)
	for k, val in props do
		(l :: any)[k] = val
	end
	outline(l, 2)
	l.Parent = parent
	return l
end

local function button(parent: Instance, props: { [string]: any }, color: Color3, label: string): (TextButton, TextLabel)
	local b = make("TextButton", { Text = "", AutoButtonColor = true, BackgroundColor3 = color }, nil)
	for k, val in props do
		(b :: any)[k] = val
	end
	make("UICorner", { CornerRadius = UDim.new(0, 14) }, b)
	shine(b)
	outline(b, 3, Enum.ApplyStrokeMode.Border)
	local scale = make("UIScale", {}, b)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.08), { Scale = 0.92 }):Play()
		task.delay(0.1, function()
			TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end)
	end)
	local t = text(b, { Text = label, Size = UDim2.new(1, -12, 1, -12), Position = UDim2.fromOffset(6, 6) })
	b.Parent = parent
	return b, t
end

function Hud.new(playerGui: Instance, config: any, pieceList: { { name: string, title: string } }, onUpgrade: (string) -> ())
	local hud = {}
	local screen = make("ScreenGui", { Name = "Hud", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
	local scale = make("UIScale", {}, nil)
	local root = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, screen)
	scale.Parent = root
	local function rescale()
		local view = workspace.CurrentCamera.ViewportSize
		local s = math.clamp(math.min(view.X / 1100, view.Y / 620), 0.55, 1.4)
		scale.Scale = s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	rescale()

	local coinBox = box(root, { Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(180, 54) }, Color3.fromRGB(255, 190, 40))
	local coinIcon = make("Frame", { Position = UDim2.fromOffset(8, 7), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = Color3.fromRGB(255, 222, 70) }, coinBox)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, coinIcon)
	outline(coinIcon, 3, Enum.ApplyStrokeMode.Border)
	text(coinIcon, { Text = "$" })
	local coinText = text(coinBox, { Text = "0", Size = UDim2.new(1, -62, 1, -10), Position = UDim2.fromOffset(54, 5) })

	local bar = box(root, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 16), Size = UDim2.fromOffset(400, 36) }, Color3.fromRGB(78, 72, 104))
	local fill = make("Frame", { BackgroundColor3 = Color3.fromRGB(96, 224, 106), BorderSizePixel = 0, Size = UDim2.fromScale(0, 1) }, bar)
	make("UICorner", { CornerRadius = UDim.new(0, 14) }, fill)
	local barText = text(bar, { Text = "HOUSE 0%", ZIndex = 2, Size = UDim2.new(1, 0, 1, -6), Position = UDim2.fromOffset(0, 3) })

	local job = box(root, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 92), Size = UDim2.fromOffset(230, 48 + #pieceList * 23) }, Color3.fromRGB(240, 110, 146))
	text(job, { Text = "MUM'S LIST", Size = UDim2.new(1, -16, 0, 28), Position = UDim2.fromOffset(8, 8) })
	local lines = {}
	for i, entry in pieceList do
		lines[entry.name] = text(job, { Text = entry.title, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -24, 0, 20), Position = UDim2.fromOffset(14, 17 + i * 23) })
	end

	local meter = box(root, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -100), Size = UDim2.fromOffset(260, 28) }, Color3.fromRGB(250, 220, 90))
	local meterFill = make("Frame", { BackgroundColor3 = Color3.fromRGB(128, 92, 48), BorderSizePixel = 0, Size = UDim2.fromScale(0, 1) }, meter)
	make("UICorner", { CornerRadius = UDim.new(0, 14) }, meterFill)
	local meterText = text(meter, { Text = "SPONGE DIRT 0%", ZIndex = 2 })

	local panel = box(root, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 40), Size = UDim2.fromOffset(250, 250), Visible = false }, Color3.fromRGB(92, 120, 220))
	text(panel, { Text = "UPGRADES", Size = UDim2.new(1, -16, 0, 30), Position = UDim2.fromOffset(8, 8) })
	local rows = {}
	for i, key in config.UpgradeOrder do
		local b, t = button(panel, { Position = UDim2.fromOffset(12, 46 + (i - 1) * 66), Size = UDim2.new(1, -24, 0, 56) }, Color3.fromRGB(86, 196, 96), key)
		b.Activated:Connect(function()
			onUpgrade(key)
		end)
		rows[key] = { button = b, label = t }
	end
	local toggle = button(root, { Position = UDim2.fromOffset(16, 80), Size = UDim2.fromOffset(170, 48) }, Color3.fromRGB(92, 120, 220), "UPGRADES")
	toggle.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)

	hud.exit = button(root, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, -90, 1, -24), Size = UDim2.fromOffset(150, 60), Visible = false }, Color3.fromRGB(232, 80, 80), "EXIT")
	hud.scan = button(root, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 90, 1, -24), Size = UDim2.fromOffset(150, 60), Visible = false }, Color3.fromRGB(60, 170, 220), "SCAN (H)")

	local banner = text(root, { Text = "", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.26), Size = UDim2.fromOffset(620, 84), Visible = false })
	local guide = box(root, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -140), Size = UDim2.fromOffset(460, 46), Visible = false }, Color3.fromRGB(92, 120, 220))
	local guideText = text(guide, { Size = UDim2.new(1, -20, 1, -14), Position = UDim2.fromOffset(10, 7) })
	local hint = text(root, { Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 60), Size = UDim2.fromOffset(520, 30) })

	function hud.stats(data: any)
		coinText.Text = tostring(data.coins)
		meterFill.Size = UDim2.fromScale(data.dirt, 1)
		meterText.Text = data.dirt >= 1 and "FULL! RINSE IT" or ("SPONGE DIRT %d%%"):format(data.dirt * 100)
		for key, row in rows do
			local upgrade = config.Upgrades[key]
			local level = data.levels[key]
			local cost = upgrade.costs[level]
			row.label.Text = cost and ("%s Lv%d  $%d"):format(upgrade.label, level, cost) or (upgrade.label .. " MAX")
			row.button.BackgroundColor3 = (cost and data.coins >= cost) and Color3.fromRGB(86, 196, 96) or Color3.fromRGB(128, 128, 140)
		end
	end

	-- progress: how clean each piece is; focus: the one you're scrubbing, if any
	function hud.progress(progress: { [string]: number }, focus: string?)
		local sum = 0
		for _, entry in pieceList do
			local p = progress[entry.name] or 0
			sum += p
			local line = lines[entry.name]
			line.Text = p >= 1 and ("✔ " .. entry.title) or ("%s  %d%%"):format(entry.title, math.floor(p * 100))
			line.TextColor3 = p >= 1 and Color3.fromRGB(190, 255, 180) or WHITE
		end
		local shown = sum / #pieceList
		local label = "HOUSE"
		for _, entry in pieceList do
			if entry.name == focus then
				shown, label = progress[focus] or 0, string.upper(entry.title)
			end
		end
		TweenService:Create(fill, TweenInfo.new(0.15), { Size = UDim2.fromScale(shown, 1) }):Play()
		barText.Text = ("%s %d%%"):format(label, math.floor(shown * 100))
	end

	local clock = box(root, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 40), Size = UDim2.fromOffset(230, 42) }, Color3.fromRGB(92, 120, 220))
	local clockText = text(clock, { Text = "GUESTS IN 12:00", Size = UDim2.new(1, -16, 1, -12), Position = UDim2.fromOffset(8, 6) })
	function hud.timer(seconds: number)
		clockText.Text = ("GUESTS IN %d:%02d"):format(seconds // 60, seconds % 60)
		clockText.TextColor3 = seconds <= 60 and Color3.fromRGB(255, 130, 120) or WHITE
	end

	local comboText = text(root, { Text = "", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -190), Size = UDim2.fromOffset(300, 44), TextColor3 = Color3.fromRGB(255, 225, 70), Visible = false })
	function hud.combo(multiplier: number)
		comboText.Visible = multiplier > 1
		comboText.Text = ("COMBO x%s"):format(tostring(multiplier))
	end

	-- the first thing a new player sees: the whole game in one card
	function hud.intro()
		local card = box(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(520, 380), ZIndex = 10 }, Color3.fromRGB(255, 244, 222))
		text(card, { Text = "MUM HAS GUESTS COMING!", TextColor3 = Color3.fromRGB(240, 110, 146), Size = UDim2.new(1, -30, 0, 46), Position = UDim2.fromOffset(15, 16) })
		local steps = {
			{ "1", "Pick up the mess", Color3.fromRGB(240, 110, 146) },
			{ "2", "Hold and drag to scrub", Color3.fromRGB(60, 170, 220) },
			{ "3", "Earn coins and get a bigger sponge", Color3.fromRGB(255, 176, 40) },
		}
		for i, step in steps do
			local row = box(card, { Position = UDim2.fromOffset(30, 12 + i * 66), Size = UDim2.new(1, -60, 0, 54) }, step[3] :: Color3)
			text(row, { Text = step[1] :: string, Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(8, 7) })
			text(row, { Text = step[2] :: string, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -70, 0, 30), Position = UDim2.fromOffset(58, 12) })
		end
		local go = button(card, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -20), Size = UDim2.fromOffset(300, 68) }, Color3.fromRGB(86, 196, 96), "LET'S CLEAN!")
		go.Activated:Connect(function()
			card:Destroy()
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
		banner.Size = UDim2.fromOffset(200, 30)
		TweenService:Create(banner, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(620, 84) }):Play()
		task.delay(2.2, function()
			if id == bannerId then
				banner.Visible = false
			end
		end)
	end

	function hud.hint(message: string)
		hint.Text = message
	end

	-- coins that fly from the sponge to the counter
	function hud.coinFly(amount: number, from: Vector2)
		local s = scale.Scale
		local pop = text(root, { Text = "+$" .. amount, TextColor3 = Color3.fromRGB(255, 225, 70), Size = UDim2.fromOffset(70, 32), Position = UDim2.fromOffset(from.X / s, from.Y / s), AnchorPoint = Vector2.new(0.5, 0.5) })
		local tween = TweenService:Create(pop, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromOffset(110, 44) })
		tween.Completed:Connect(function()
			pop:Destroy()
		end)
		tween:Play()
	end

	return hud
end

return Hud
